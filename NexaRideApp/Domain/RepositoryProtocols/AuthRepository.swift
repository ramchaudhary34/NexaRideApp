//
//  AuthRepository.swift
//  NexaRideApp
//

import Foundation

nonisolated struct RegistrationDetails {
    let fullName: String
    let email: String
    /// Not accepted by `/auth/register`; saved to the profile right after email verification.
    let phone: String?
    let password: String
    let acceptedTerms: Bool
}

/// Outcome of registration: the account exists but the email must be verified before sign-in.
nonisolated struct PendingVerification: Hashable {
    let email: String
    let codeExpiresIn: Int?
    /// Development-only code echoed by the backend in static OTP mode.
    let devCode: String?
    /// Phone to save once the user is signed in.
    let phone: String?
}

nonisolated struct AppleCredential {
    let identityToken: String
    let rawNonce: String
    let fullName: String?
}

protocol AuthRepository: AnyObject {
    var hasStoredSession: Bool { get }

    func login(email: String, password: String) async throws -> User
    func register(_ details: RegistrationDetails) async throws -> PendingVerification
    /// Verifies the emailed 6-digit code and signs the user in.
    func verifyEmail(_ pending: PendingVerification, code: String) async throws -> User
    func resendVerification(email: String) async throws
    func signInWithApple(_ credential: AppleCredential) async throws -> User
    func signInWithGoogle(idToken: String) async throws -> User
    /// Emails a reset link containing a one-time token.
    func requestPasswordReset(email: String) async throws
    func resetPassword(token: String, newPassword: String) async throws
    func fetchCurrentUser() async throws -> User
    func logout() async
}
