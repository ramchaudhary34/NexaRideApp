//
//  APIError.swift
//  NexaRideApp
//

import Foundation

/// Standardized, user-safe networking errors.
enum APIError: Error, Equatable {
    case networkUnavailable
    /// 401. `message` is the backend's user-facing text (e.g. "Invalid email or password").
    case unauthorized(message: String? = nil)
    /// 403. `code` identifies cases the app reacts to, e.g. `EMAIL_NOT_VERIFIED`.
    case forbidden(code: String? = nil, message: String? = nil)
    case notFound(message: String? = nil)
    /// 400 / 409 / 422. `fieldErrors` maps backend field names (snake_case) to their first message.
    case validationFailed(message: String?, fieldErrors: [String: String], code: String? = nil)
    case server(statusCode: Int)
    case decoding
    case cancelled
    case unknown

    /// Machine-readable error code from the backend, if any.
    var code: String? {
        switch self {
        case .forbidden(let code, _): code
        case .validationFailed(_, _, let code): code
        default: nil
        }
    }

    var isUnauthorized: Bool {
        if case .unauthorized = self { return true }
        return false
    }
}

/// Backend error codes the app handles specially.
enum APIErrorCode {
    static let emailNotVerified = "EMAIL_NOT_VERIFIED"
    static let invalidOTP = "INVALID_OTP"
}

extension APIError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .networkUnavailable:
            "You appear to be offline. Check your connection and try again."
        case .unauthorized(let message):
            message ?? "Your session has expired. Please sign in again."
        case .forbidden(_, let message):
            message ?? "You don't have permission to do that."
        case .notFound(let message):
            message ?? "We couldn't find what you were looking for."
        case .validationFailed(let message, let fieldErrors, _):
            // Prefer a specific field message over the generic "Validation failed".
            (message == "Validation failed" ? nil : message) ?? fieldErrors.values.sorted().first ?? message ?? "Please check the details you entered."
        case .server:
            "Something went wrong on our side. Please try again shortly."
        case .decoding:
            "We received an unexpected response. Please try again."
        case .cancelled:
            "The request was cancelled."
        case .unknown:
            "Something went wrong. Please try again."
        }
    }
}

/// Error envelope returned by the Go backend:
/// `{ "success": false, "code": "…", "message": "…", "errors": { "field": ["…"] } }`
nonisolated struct APIErrorResponseDTO: Decodable {
    let message: String?
    let code: String?
    let errors: [String: [String]]?

    var firstFieldErrors: [String: String] {
        (errors ?? [:]).compactMapValues(\.first)
    }
}
