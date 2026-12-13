//
//  AuthAPITests.swift
//  NexaRideAppTests
//
//  Exercises APIClient + AuthRepositoryImpl against stubbed HTTP responses whose bodies were
//  captured from the NexaRide Go backend (see postman/NexaRide-Auth.postman_collection.json).
//

import Foundation
import Testing
@testable import NexaRideApp

// MARK: - Test doubles

/// A fake server for one test suite. Suites run in parallel, so each uses its own host name
/// and `StubURLProtocol` routes requests by host.
final class StubServer: @unchecked Sendable {
    let host: String
    var handler: ((URLRequest, Data?) -> StubURLProtocol.Reply)?
    var requests: [(request: URLRequest, body: Data?)] = []

    init(host: String) {
        self.host = host
        StubURLProtocol.servers[host] = self
    }

    var baseURL: URL { URL(string: "http://\(host)/api/v1")! }

    func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: configuration)
    }
}

/// Intercepts requests from stubbed sessions and answers from the matching `StubServer`.
final class StubURLProtocol: URLProtocol {
    struct Reply {
        let status: Int
        let body: String
    }

    nonisolated(unsafe) static var servers: [String: StubServer] = [:]

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let body = request.httpBody ?? request.httpBodyStream.map(Self.read)
        let server = request.url?.host().flatMap { Self.servers[$0] }
        server?.requests.append((request, body))
        let reply = server?.handler?(request, body) ?? Reply(status: 500, body: "{}")
        let response = HTTPURLResponse(url: request.url!, statusCode: reply.status, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(reply.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    private static func read(_ stream: InputStream) -> Data {
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4_096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(buffer, count: count)
        }
        return data
    }
}

final class InMemoryKeychain: KeychainStoring {
    private var storage: [String: Data] = [:]
    func data(forKey key: String) throws -> Data? { storage[key] }
    func set(_ data: Data, forKey key: String) throws { storage[key] = data }
    func removeValue(forKey key: String) throws { storage[key] = nil }
}

/// Captured backend payloads.
enum Fixtures {
    static let userJSON = """
    {"id":"42168657-4472-4399-a315-a190547f1533","full_name":"Probe User","email":"probe@example.com","phone":null,\
    "avatar_url":null,"role":"customer","status":"active","email_verified":true,"auth_provider":"email",\
    "created_at":"2026-12-10T16:09:07.898245+05:45"}
    """

    static func login(access: String = "at1", refresh: String = "rt1") -> String {
        """
        {"success":true,"message":"Login successful","data":{"user":\(userJSON),"tokens":{"access_token":"\(access)",\
        "refresh_token":"\(refresh)","token_type":"Bearer","expires_in":900,\
        "access_token_expires_at":"2099-12-10T16:24:07.898245+05:45","refresh_token_expires_at":"2099-12-10T16:09:07Z"},\
        "is_new_user":false}}
        """
    }

    static func tokens(access: String, refresh: String) -> String {
        """
        {"success":true,"message":"Token refreshed","data":{"access_token":"\(access)","refresh_token":"\(refresh)",\
        "token_type":"Bearer","expires_in":900,"access_token_expires_at":"2099-12-10T16:24:07.898245+05:45"}}
        """
    }

    static let register = """
    {"success":true,"message":"Registration successful. We've sent a 6-digit verification code to your email.",\
    "data":{"user":{"id":"42168657-4472-4399-a315-a190547f1533","full_name":"Probe User","email":"probe@example.com",\
    "phone":null,"avatar_url":null,"role":"customer","status":"pending_verification","email_verified":false,\
    "auth_provider":"email","created_at":"2026-12-10T16:09:07.898245+05:45"},"verification_required":true,\
    "code_expires_in":600,"dev_verification_code":"123456"}}
    """

    static let validation422 = """
    {"success":false,"message":"Validation failed","errors":{"confirm_password":["Does not match password"],\
    "email":["A valid email address is required"],"full_name":["Must be at least 2 characters"]}}
    """

    static let invalidCredentials = #"{"success":false,"message":"Invalid email or password"}"#
    static let emailNotVerified = #"{"success":false,"code":"EMAIL_NOT_VERIFIED","message":"Please verify your email address. A verification code has been sent to your email."}"#
    static let invalidOTP = #"{"success":false,"code":"INVALID_OTP","message":"Invalid or expired verification code"}"#
    static let invalidRefresh = #"{"success":false,"message":"Invalid or expired refresh token"}"#
    static let ok = #"{"success":true,"message":"ok"}"#
    static let profile = #"{"success":true,"message":"Profile","data":"# + userJSON + "}"
}

// MARK: - Tests

@MainActor
@Suite(.serialized)
struct AuthAPITests {
    let tokenManager = TokenManager(keychain: InMemoryKeychain())
    let stub = StubServer(host: "auth.stub")
    let client: APIClient
    let repository: AuthRepositoryImpl

    init() {
        client = APIClient(baseURL: stub.baseURL, tokenManager: tokenManager, session: stub.makeSession())
        repository = AuthRepositoryImpl(apiClient: client, tokenManager: tokenManager)
    }

    private func json(_ data: Data?) -> [String: Any] {
        (data.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]) ?? [:]
    }

    @Test func loginSendsEmailAndStoresNestedTokens() async throws {
        stub.handler = { _, _ in .init(status: 200, body: Fixtures.login()) }

        let user = try await repository.login(email: "probe@example.com", password: "Secret123")

        #expect(user.fullName == "Probe User")
        #expect(user.isVerified)
        #expect(user.roles == [.customer])
        #expect(tokenManager.tokens?.accessToken == "at1")
        #expect(tokenManager.tokens?.refreshToken == "rt1")
        #expect(tokenManager.tokens?.accessTokenExpiresAt != nil, "microsecond timestamps must decode")

        let sent = try #require(stub.requests.first)
        #expect(sent.request.url?.path == "/api/v1/auth/login")
        let body = json(sent.body)
        #expect(body["email"] as? String == "probe@example.com")
        #expect(body["password"] as? String == "Secret123")
        #expect(body["device_name"] != nil)
        #expect(body["identifier"] == nil)
    }

    @Test func wrongPasswordSurfacesBackendMessage() async {
        stub.handler = { _, _ in .init(status: 401, body: Fixtures.invalidCredentials) }

        await #expect(throws: APIError.unauthorized(message: "Invalid email or password")) {
            try await repository.login(email: "probe@example.com", password: "nope")
        }
        #expect(tokenManager.tokens == nil)
    }

    @Test func unverifiedEmailExposesErrorCode() async {
        stub.handler = { _, _ in .init(status: 403, body: Fixtures.emailNotVerified) }

        do {
            _ = try await repository.login(email: "probe@example.com", password: "Secret123")
            Issue.record("Expected EMAIL_NOT_VERIFIED")
        } catch let error as APIError {
            #expect(error.code == APIErrorCode.emailNotVerified)
        } catch {
            Issue.record("Unexpected error \(error)")
        }
    }

    @Test func registerReturnsPendingVerificationWithoutTokens() async throws {
        stub.handler = { _, _ in .init(status: 201, body: Fixtures.register) }

        let pending = try await repository.register(RegistrationDetails(
            fullName: "Probe User", email: "probe@example.com", phone: "9812345678", password: "Secret123", acceptedTerms: true
        ))

        #expect(pending.email == "probe@example.com")
        #expect(pending.codeExpiresIn == 600)
        #expect(pending.devCode == "123456")
        #expect(pending.phone == "9812345678")
        #expect(tokenManager.tokens == nil)

        let body = json(stub.requests.first?.body)
        #expect(body["confirm_password"] as? String == "Secret123")
        #expect(body["accepted_terms"] as? Bool == true)
        #expect(body["phone"] == nil, "register doesn't accept phone")
    }

    @Test func validationErrorsKeepFirstMessagePerField() async {
        stub.handler = { _, _ in .init(status: 422, body: Fixtures.validation422) }

        do {
            _ = try await repository.register(RegistrationDetails(fullName: "T", email: "bad", phone: nil, password: "weak", acceptedTerms: false))
            Issue.record("Expected validation error")
        } catch let APIError.validationFailed(_, fieldErrors, _) {
            #expect(fieldErrors["email"] == "A valid email address is required")
            #expect(fieldErrors["confirm_password"] == "Does not match password")
            #expect(fieldErrors["full_name"] == "Must be at least 2 characters")
        } catch {
            Issue.record("Unexpected error \(error)")
        }
    }

    @Test func verifyEmailSignsInThenSavesPhone() async throws {
        stub.handler = { request, _ in
            switch request.url?.path {
            case "/api/v1/auth/verify-email": .init(status: 200, body: Fixtures.login())
            case "/api/v1/users/me": .init(status: 200, body: Fixtures.profile)
            default: .init(status: 404, body: "{}")
            }
        }
        let pending = PendingVerification(email: "probe@example.com", codeExpiresIn: 600, devCode: nil, phone: "9812345678")

        let user = try await repository.verifyEmail(pending, code: "123456")

        #expect(user.email == "probe@example.com")
        #expect(tokenManager.hasSession)
        let paths = stub.requests.map { "\($0.request.httpMethod ?? "") \($0.request.url?.path ?? "")" }
        #expect(paths == ["POST /api/v1/auth/verify-email", "PATCH /api/v1/users/me"])
        let verifyBody = json(stub.requests[0].body)
        #expect(verifyBody["code"] as? String == "123456")
        #expect(json(stub.requests[1].body)["phone"] as? String == "9812345678")
        #expect(stub.requests[1].request.value(forHTTPHeaderField: "Authorization") == "Bearer at1")
    }

    @Test func invalidOTPIsReportedWithCode() async {
        stub.handler = { _, _ in .init(status: 400, body: Fixtures.invalidOTP) }
        let pending = PendingVerification(email: "probe@example.com", codeExpiresIn: nil, devCode: nil, phone: nil)

        do {
            _ = try await repository.verifyEmail(pending, code: "000000")
            Issue.record("Expected INVALID_OTP")
        } catch let error as APIError {
            #expect(error.code == APIErrorCode.invalidOTP)
            #expect(error.errorDescription == "Invalid or expired verification code")
        } catch {
            Issue.record("Unexpected error \(error)")
        }
    }

    @Test func expiredAccessTokenIsRefreshedAndRequestRetried() async throws {
        try tokenManager.save(AuthTokens(accessToken: "stale", refreshToken: "rt1", accessTokenExpiresAt: nil))
        stub.handler = { request, _ in
            let auth = request.value(forHTTPHeaderField: "Authorization")
            switch request.url?.path {
            case "/api/v1/users/me":
                return auth == "Bearer at2" ? .init(status: 200, body: Fixtures.profile) : .init(status: 401, body: #"{"success":false,"message":"Invalid or expired access token"}"#)
            case "/api/v1/auth/refresh":
                return .init(status: 200, body: Fixtures.tokens(access: "at2", refresh: "rt2"))
            default:
                return .init(status: 404, body: "{}")
            }
        }

        let user = try await repository.fetchCurrentUser()

        #expect(user.fullName == "Probe User")
        #expect(tokenManager.tokens?.accessToken == "at2")
        #expect(tokenManager.tokens?.refreshToken == "rt2", "refresh tokens rotate")
        let refreshRequest = try #require(stub.requests.first { $0.request.url?.path == "/api/v1/auth/refresh" })
        #expect(json(refreshRequest.body)["refresh_token"] as? String == "rt1")
        #expect(stub.requests.count == 3)
    }

    @Test func rejectedRefreshTokenEndsSession() async throws {
        try tokenManager.save(AuthTokens(accessToken: "stale", refreshToken: "reused", accessTokenExpiresAt: nil))
        var expired = false
        client.onSessionExpired = { expired = true }
        stub.handler = { request, _ in
            request.url?.path == "/api/v1/auth/refresh"
                ? .init(status: 401, body: Fixtures.invalidRefresh)
                : .init(status: 401, body: #"{"success":false,"message":"Invalid or expired access token"}"#)
        }

        await #expect(throws: APIError.unauthorized()) {
            try await repository.fetchCurrentUser()
        }
        #expect(expired)
        #expect(tokenManager.tokens == nil)
    }

    @Test func logoutRevokesSessionWithBearerAndClearsTokens() async throws {
        try tokenManager.save(AuthTokens(accessToken: "at1", refreshToken: "rt1", accessTokenExpiresAt: nil))
        stub.handler = { _, _ in .init(status: 200, body: #"{"success":true,"message":"Logged out"}"#) }

        await repository.logout()

        let sent = try #require(stub.requests.first)
        #expect(sent.request.url?.path == "/api/v1/auth/logout")
        #expect(sent.request.value(forHTTPHeaderField: "Authorization") == "Bearer at1")
        #expect(tokenManager.tokens == nil)
    }

    @Test func resetPasswordSendsTokenAndConfirmation() async throws {
        stub.handler = { _, _ in .init(status: 200, body: Fixtures.ok) }

        try await repository.resetPassword(token: "abc123", newPassword: "NewSecret456")

        let body = json(stub.requests.first?.body)
        #expect(body["token"] as? String == "abc123")
        #expect(body["password"] as? String == "NewSecret456")
        #expect(body["confirm_password"] as? String == "NewSecret456")
    }

    @Test func resetTokenIsExtractedFromEmailLink() {
        #expect(PasswordResetUseCase.extractToken(from: "http://localhost:8080/reset-password?token=a%2Bb%3D") == "a+b=")
        #expect(PasswordResetUseCase.extractToken(from: "  rawToken123 \n") == "rawToken123")
    }

    @Test func providerRoleCanSwitchToCustomer() throws {
        let data = Data(Fixtures.userJSON.replacingOccurrences(of: #""role":"customer""#, with: #""role":"provider""#).utf8)
        let user = try APIClient.decoder.decode(UserDTO.self, from: data).toDomain()
        #expect(user.roles == [.customer, .provider])
        #expect(user.primaryRole == .provider)
    }
}
