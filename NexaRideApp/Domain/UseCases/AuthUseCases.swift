//
//  AuthUseCases.swift
//  NexaRideApp
//

import Foundation

struct LoginUseCase {
    let repository: AuthRepository

    func callAsFunction(email: String, password: String) async throws -> User {
        try await repository.login(email: Self.normalize(email), password: password)
    }

    static func normalize(_ email: String) -> String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}

struct RegisterUseCase {
    let repository: AuthRepository

    func callAsFunction(_ details: RegistrationDetails) async throws -> PendingVerification {
        try await repository.register(details)
    }
}

struct VerifyEmailUseCase {
    let repository: AuthRepository

    func verify(_ pending: PendingVerification, code: String) async throws -> User {
        try await repository.verifyEmail(pending, code: code.trimmingCharacters(in: .whitespaces))
    }

    func resend(email: String) async throws {
        try await repository.resendVerification(email: email)
    }
}

struct SocialLoginUseCase {
    let repository: AuthRepository

    func apple(_ credential: AppleCredential) async throws -> User {
        try await repository.signInWithApple(credential)
    }

    func google(idToken: String) async throws -> User {
        try await repository.signInWithGoogle(idToken: idToken)
    }
}

struct PasswordResetUseCase {
    let repository: AuthRepository

    func requestLink(email: String) async throws {
        try await repository.requestPasswordReset(email: LoginUseCase.normalize(email))
    }

    func reset(token: String, newPassword: String) async throws {
        try await repository.resetPassword(token: token, newPassword: newPassword)
    }

    /// Accepts the raw token or the whole link from the email (`…/reset-password?token=…`).
    static func extractToken(from input: String) -> String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if let components = URLComponents(string: trimmed),
           let token = components.queryItems?.first(where: { $0.name == "token" })?.value,
           !token.isEmpty {
            return token
        }
        return trimmed
    }
}

struct RestoreSessionUseCase {
    let repository: AuthRepository

    /// Returns `nil` when no session is stored. Throws on transient failures so the caller can retry.
    func callAsFunction() async throws -> User? {
        guard repository.hasStoredSession else { return nil }
        do {
            return try await repository.fetchCurrentUser()
        } catch APIError.unauthorized {
            await repository.logout()
            return nil
        }
    }
}

struct LogoutUseCase {
    let repository: AuthRepository

    func callAsFunction() async {
        await repository.logout()
    }
}
