//
//  AuthDTOs.swift
//  NexaRideApp
//
//  Wire models for /auth and /users/me, matching the Go backend (internal/auth/dto.go,
//  internal/users/profile.go). Keys are camelCase here and converted to snake_case by `APIClient`.
//

import Foundation

// MARK: - Requests

nonisolated struct LoginRequestDTO: Encodable {
    let email: String
    let password: String
    let deviceName: String
}

nonisolated struct RegisterRequestDTO: Encodable {
    let fullName: String
    let email: String
    let password: String
    let confirmPassword: String
    let acceptedTerms: Bool
    let deviceName: String
}

nonisolated struct VerifyEmailRequestDTO: Encodable {
    let email: String
    let code: String
    let deviceName: String
}

nonisolated struct EmailRequestDTO: Encodable {
    let email: String
}

nonisolated struct RefreshTokenRequestDTO: Encodable {
    let refreshToken: String
}

nonisolated struct ResetPasswordRequestDTO: Encodable {
    let token: String
    let password: String
    let confirmPassword: String
}

nonisolated struct AppleSignInRequestDTO: Encodable {
    let identityToken: String
    /// Raw nonce whose SHA-256 is embedded in Apple's identity token; the backend verifies it.
    let nonce: String
    /// Apple only shares the name on the very first authorization.
    let fullName: String?
    let deviceName: String
}

nonisolated struct GoogleSignInRequestDTO: Encodable {
    let idToken: String
    let deviceName: String
}

nonisolated struct UpdateProfileRequestDTO: Encodable {
    let fullName: String?
    let phone: String?
}

nonisolated struct ChangePasswordRequestDTO: Encodable {
    let currentPassword: String
    let newPassword: String
}

nonisolated struct DeleteAccountRequestDTO: Encodable {
    let password: String
    let reason: String?
}

// MARK: - Responses

nonisolated struct TokenResponseDTO: Decodable {
    let accessToken: String
    let refreshToken: String
    /// Access-token lifetime in seconds.
    let expiresIn: Int?
    let accessTokenExpiresAt: Date?

    func toDomain(now: Date = .now) -> AuthTokens {
        AuthTokens(
            accessToken: accessToken,
            refreshToken: refreshToken,
            accessTokenExpiresAt: accessTokenExpiresAt ?? expiresIn.map { now.addingTimeInterval(TimeInterval($0)) }
        )
    }
}

/// `data` of login, verify-email, Google and Apple sign-in.
nonisolated struct AuthResponseDTO: Decodable {
    let user: UserDTO
    let tokens: TokenResponseDTO
    let isNewUser: Bool?
}

/// `data` of `POST /auth/register`. No tokens until the email is verified.
nonisolated struct RegisterResponseDTO: Decodable {
    let user: UserDTO
    let verificationRequired: Bool
    let codeExpiresIn: Int?
    /// Only present in development when the backend runs with `EMAIL_STATIC_OTP`.
    let devVerificationCode: String?
}

/// User / profile payload. `GET /users/me` adds fields that are optional here.
nonisolated struct UserDTO: Decodable {
    let id: UUID
    let fullName: String
    let email: String?
    let phone: String?
    let avatarUrl: String?
    let role: String
    let status: String?
    let emailVerified: Bool?
    let providerStatus: String?

    func toDomain(mediaBaseURL: URL? = nil) -> User {
        // Providers keep customer abilities, so they can switch experiences (PRD §4.3).
        let roles: Set<UserRole> = role.lowercased() == "provider" ? [.customer, .provider] : [.customer]
        let avatar = avatarUrl.flatMap { URL(string: $0, relativeTo: mediaBaseURL)?.absoluteURL }

        return User(
            id: id,
            fullName: fullName,
            email: email ?? "",
            phone: phone,
            avatarURL: avatar,
            isVerified: emailVerified ?? false,
            roles: roles
        )
    }
}
