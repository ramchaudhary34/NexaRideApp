//
//  AuthSubmission.swift
//  NexaRideApp
//
//  Shared request state for authentication forms: loading, banner errors, and
//  counters that drive shake animations and haptics.
//

import AuthenticationServices
import Foundation
import Observation

@Observable
final class AuthSubmission {
    private(set) var isLoading = false
    var bannerMessage: String?
    /// Incremented on every failure; views use it as a trigger for shake + error haptics.
    private(set) var failureCount = 0
    /// Incremented on every success; views use it as a trigger for success haptics.
    private(set) var successCount = 0

    /// Runs an operation that may authenticate the user.
    /// - Parameters:
    ///   - unauthorizedMessage: Shown when the backend answers 401 (e.g. wrong credentials).
    ///   - onFieldErrors: Receives backend validation errors keyed by field name.
    ///   - operation: Returns `nil` when the user cancelled (no error shown).
    /// - Returns: The value produced by `operation`, or `nil` on failure / cancellation.
    func run<T>(
        unauthorizedMessage: String? = nil,
        onFieldErrors: ([String: String]) -> Void = { _ in },
        _ operation: () async throws -> T?
    ) async -> T? {
        guard !isLoading else { return nil }
        isLoading = true
        bannerMessage = nil
        defer { isLoading = false }

        do {
            guard let value = try await operation() else { return nil }
            successCount += 1
            return value
        } catch {
            if case APIError.validationFailed(_, let fieldErrors, _) = error, !fieldErrors.isEmpty {
                onFieldErrors(fieldErrors)
            }
            if case APIError.unauthorized = error, let unauthorizedMessage {
                fail(unauthorizedMessage)
            } else {
                fail((error as? LocalizedError)?.errorDescription ?? APIError.unknown.errorDescription)
            }
            return nil
        }
    }

    /// Records a failure (e.g. client-side validation) so the UI can react.
    func fail(_ message: String? = nil) {
        failureCount += 1
        if let message {
            bannerMessage = message
        }
    }
}

/// Bridges Sign in with Apple / Google results to the backend via `SocialLoginUseCase`.
struct SocialSignInHandler {
    let useCase: SocialLoginUseCase
    let manager: SocialAuthenticationManager

    func prepare(_ request: ASAuthorizationAppleIDRequest) {
        manager.prepare(request)
    }

    /// Returns `nil` if the user dismissed the Apple sheet.
    func apple(_ result: Result<ASAuthorization, Error>) async throws -> User? {
        do {
            let credential = try manager.credential(from: result)
            return try await useCase.apple(credential)
        } catch SocialAuthError.cancelled {
            return nil
        }
    }

    func google() async throws -> User? {
        let idToken = try await manager.google.signIn()
        return try await useCase.google(idToken: idToken)
    }
}
