//
//  AuthRepositoryImpl.swift
//  NexaRideApp
//

import Foundation
import UIKit

final class AuthRepositoryImpl: AuthRepository {
    private let apiClient: APIClientProtocol
    private let tokenManager: TokenManager
    /// Resolves relative media paths such as `/media/avatars/…`.
    private let mediaBaseURL: URL?

    init(apiClient: APIClientProtocol, tokenManager: TokenManager, mediaBaseURL: URL? = nil) {
        self.apiClient = apiClient
        self.tokenManager = tokenManager
        self.mediaBaseURL = mediaBaseURL
    }

    var hasStoredSession: Bool { tokenManager.hasSession }

    /// Shown in the user's session list (`GET /users/me/sessions`).
    private var deviceName: String { UIDevice.current.name }

    func login(email: String, password: String) async throws -> User {
        let response = try await apiClient.request(
            .login(LoginRequestDTO(email: email, password: password, deviceName: deviceName)),
            as: AuthResponseDTO.self
        )
        return try establishSession(with: response)
    }

    func register(_ details: RegistrationDetails) async throws -> PendingVerification {
        let body = RegisterRequestDTO(
            fullName: details.fullName,
            email: details.email,
            password: details.password,
            confirmPassword: details.password,
            acceptedTerms: details.acceptedTerms,
            deviceName: deviceName
        )
        let response = try await apiClient.request(.register(body), as: RegisterResponseDTO.self)
        return PendingVerification(
            email: response.user.email ?? details.email,
            codeExpiresIn: response.codeExpiresIn,
            devCode: response.devVerificationCode,
            phone: details.phone
        )
    }

    func verifyEmail(_ pending: PendingVerification, code: String) async throws -> User {
        let response = try await apiClient.request(
            .verifyEmail(VerifyEmailRequestDTO(email: pending.email, code: code, deviceName: deviceName)),
            as: AuthResponseDTO.self
        )
        var user = try establishSession(with: response)

        // Registration doesn't accept a phone number, so save it now (best effort).
        if let phone = pending.phone, !phone.isEmpty,
           let updated = try? await apiClient.request(.updateProfile(UpdateProfileRequestDTO(fullName: nil, phone: phone)), as: UserDTO.self) {
            user = updated.toDomain(mediaBaseURL: mediaBaseURL)
        }
        return user
    }

    func resendVerification(email: String) async throws {
        try await apiClient.send(.resendVerification(EmailRequestDTO(email: email)))
    }

    func signInWithApple(_ credential: AppleCredential) async throws -> User {
        let body = AppleSignInRequestDTO(
            identityToken: credential.identityToken,
            nonce: credential.rawNonce,
            fullName: credential.fullName,
            deviceName: deviceName
        )
        let response = try await apiClient.request(.appleSignIn(body), as: AuthResponseDTO.self)
        return try establishSession(with: response)
    }

    func signInWithGoogle(idToken: String) async throws -> User {
        let response = try await apiClient.request(
            .googleSignIn(GoogleSignInRequestDTO(idToken: idToken, deviceName: deviceName)),
            as: AuthResponseDTO.self
        )
        return try establishSession(with: response)
    }

    func requestPasswordReset(email: String) async throws {
        try await apiClient.send(.forgotPassword(EmailRequestDTO(email: email)))
    }

    func resetPassword(token: String, newPassword: String) async throws {
        try await apiClient.send(.resetPassword(
            ResetPasswordRequestDTO(token: token, password: newPassword, confirmPassword: newPassword)
        ))
    }

    func fetchCurrentUser() async throws -> User {
        try await apiClient.request(.currentUser, as: UserDTO.self).toDomain(mediaBaseURL: mediaBaseURL)
    }

    func logout() async {
        // Best effort: revoke the session server-side, but always clear the local session.
        if tokenManager.hasSession {
            try? await apiClient.send(.logout)
        }
        tokenManager.clear()
    }

    private func establishSession(with response: AuthResponseDTO) throws -> User {
        try tokenManager.save(response.tokens.toDomain())
        return response.user.toDomain(mediaBaseURL: mediaBaseURL)
    }
}
