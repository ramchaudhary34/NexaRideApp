//
//  APIClient.swift
//  NexaRideApp
//

import Foundation

@MainActor
protocol APIClientProtocol: AnyObject {
    func request<T: Decodable>(_ endpoint: APIEndpoint, as type: T.Type) async throws -> T
    /// Performs a request whose response body is ignored.
    func send(_ endpoint: APIEndpoint) async throws
}

/// Centralized HTTP client. Attaches auth headers, maps errors, and refreshes expired tokens.
final class APIClient: APIClientProtocol {
    private let baseURL: URL
    private let session: URLSession
    private let tokenManager: TokenManager

    /// A single in-flight refresh shared by all callers, preventing concurrent refresh races.
    private var refreshTask: Task<AuthTokens, Error>?

    /// Invoked when the refresh token is rejected and the user must sign in again.
    var onSessionExpired: (() -> Void)?

    init(baseURL: URL, tokenManager: TokenManager, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.tokenManager = tokenManager
        self.session = session
    }

    func request<T: Decodable>(_ endpoint: APIEndpoint, as type: T.Type) async throws -> T {
        let data = try await perform(endpoint, canRetryAfterRefresh: true)
        return try decode(T.self, from: data)
    }

    func send(_ endpoint: APIEndpoint) async throws {
        _ = try await perform(endpoint, canRetryAfterRefresh: true)
    }

    // MARK: - Request pipeline

    private func perform(_ endpoint: APIEndpoint, canRetryAfterRefresh: Bool) async throws -> Data {
        if endpoint.requiresAuthentication, tokenManager.tokens?.isAccessTokenExpired() == true {
            _ = try await refreshTokens()
        }

        let request = try buildRequest(for: endpoint)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw Self.map(error)
        }

        guard let httpResponse = response as? HTTPURLResponse else { throw APIError.unknown }

        if httpResponse.statusCode == 401, endpoint.requiresAuthentication, canRetryAfterRefresh {
            _ = try await refreshTokens()
            return try await perform(endpoint, canRetryAfterRefresh: false)
        }

        try validate(httpResponse, data: data)
        return data
    }

    private func buildRequest(for endpoint: APIEndpoint) throws -> URLRequest {
        var components = URLComponents(
            url: baseURL.appending(path: endpoint.path),
            resolvingAgainstBaseURL: false
        )
        if !endpoint.queryItems.isEmpty {
            components?.queryItems = endpoint.queryItems
        }
        guard let url = components?.url else { throw APIError.unknown }

        var request = URLRequest(url: url)
        request.httpMethod = endpoint.method.rawValue
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if let rawBody = endpoint.rawBody {
            request.httpBody = rawBody
        } else if let body = endpoint.body {
            request.httpBody = try Self.encoder.encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        if endpoint.requiresAuthentication {
            guard let accessToken = tokenManager.tokens?.accessToken else { throw APIError.unauthorized() }
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }

        for (field, value) in endpoint.headers {
            request.setValue(value, forHTTPHeaderField: field)
        }
        return request
    }

    private func validate(_ response: HTTPURLResponse, data: Data) throws {
        guard !(200..<300).contains(response.statusCode) else { return }

        let body = try? Self.decoder.decode(APIErrorResponseDTO.self, from: data)
        switch response.statusCode {
        case 400, 409, 422, 429:
            throw APIError.validationFailed(message: body?.message, fieldErrors: body?.firstFieldErrors ?? [:], code: body?.code)
        case 401: throw APIError.unauthorized(message: body?.message)
        case 403: throw APIError.forbidden(code: body?.code, message: body?.message)
        case 404: throw APIError.notFound(message: body?.message)
        case 500...: throw APIError.server(statusCode: response.statusCode)
        default: throw APIError.unknown
        }
    }

    /// Accepts either a bare payload or the common `{ "data": ... }` envelope until the contract is final.
    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        if let envelope = try? Self.decoder.decode(DataEnvelope<T>.self, from: data) {
            return envelope.data
        }
        do {
            return try Self.decoder.decode(T.self, from: data)
        } catch {
            throw APIError.decoding
        }
    }

    // MARK: - Token refresh

    @discardableResult
    func refreshTokens() async throws -> AuthTokens {
        if let refreshTask {
            return try await refreshTask.value
        }
        guard let refreshToken = tokenManager.tokens?.refreshToken else {
            expireSession()
            throw APIError.unauthorized()
        }

        let task = Task { () throws -> AuthTokens in
            let response = try await self.request(
                .refresh(RefreshTokenRequestDTO(refreshToken: refreshToken)),
                as: TokenResponseDTO.self
            )
            let tokens = response.toDomain()
            // Persist inside the task so every waiter sees the rotated tokens before retrying.
            try self.tokenManager.save(tokens)
            return tokens
        }
        refreshTask = task
        defer { refreshTask = nil }

        do {
            return try await task.value
        } catch let error as APIError {
            switch error {
            case .networkUnavailable, .server, .cancelled:
                // Transient failure: keep the session so the user can retry.
                throw error
            default:
                expireSession()
                throw APIError.unauthorized()
            }
        } catch {
            expireSession()
            throw APIError.unauthorized()
        }
    }

    private func expireSession() {
        tokenManager.clear()
        onSessionExpired?()
    }

    // MARK: - Coding

    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        // Go's time.Time marshals as RFC 3339, optionally with fractional seconds.
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            // Go emits up to nanosecond precision (e.g. ".898245"); drop the fraction if the
            // formatter can't parse that many digits.
            let withoutFraction = string.replacingOccurrences(of: #"\.\d+"#, with: "", options: .regularExpression)
            if let date = ISO8601DateFormatter.withFractionalSeconds.date(from: string)
                ?? ISO8601DateFormatter.standard.date(from: string)
                ?? ISO8601DateFormatter.standard.date(from: withoutFraction) {
                return date
            }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO 8601 date: \(string)")
        }
        return decoder
    }()

    private static func map(_ error: Error) -> APIError {
        guard let urlError = error as? URLError else { return .unknown }
        switch urlError.code {
        case .cancelled:
            return .cancelled
        case .notConnectedToInternet, .networkConnectionLost, .timedOut,
             .cannotConnectToHost, .cannotFindHost, .dataNotAllowed:
            return .networkUnavailable
        default:
            return .unknown
        }
    }
}

private nonisolated struct DataEnvelope<T: Decodable>: Decodable {
    let data: T
}

nonisolated private extension ISO8601DateFormatter {
    static let withFractionalSeconds: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    static let standard = ISO8601DateFormatter()
}
