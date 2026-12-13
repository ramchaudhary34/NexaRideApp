//
//  SocialAuthenticationManager.swift
//  NexaRideApp
//

import AuthenticationServices
import CryptoKit
import Foundation

enum SocialAuthError: LocalizedError {
    case missingIdentityToken
    case googleNotConfigured
    case cancelled

    var errorDescription: String? {
        switch self {
        case .missingIdentityToken: "We couldn't verify your Apple ID. Please try again."
        case .googleNotConfigured: "Google Sign-In isn't available yet."
        case .cancelled: nil
        }
    }
}

/// Supplies a Google ID token. Wire this to the GoogleSignIn SDK once it is added via SPM.
protocol GoogleSignInProviding {
    func signIn() async throws -> String
}

/// Placeholder used until the GoogleSignIn package and URL scheme are configured.
struct UnconfiguredGoogleSignInProvider: GoogleSignInProviding {
    func signIn() async throws -> String {
        throw SocialAuthError.googleNotConfigured
    }
}

/// Prepares Sign in with Apple requests and converts the result into a credential for the backend.
/// The backend must verify the identity token with Apple; nothing here is trusted on its own.
final class SocialAuthenticationManager {
    let google: GoogleSignInProviding
    private var currentNonce: String?

    init(google: GoogleSignInProviding = UnconfiguredGoogleSignInProvider()) {
        self.google = google
    }

    func prepare(_ request: ASAuthorizationAppleIDRequest) {
        let nonce = Self.randomNonce()
        currentNonce = nonce
        request.requestedScopes = [.fullName, .email]
        request.nonce = Self.sha256(nonce)
    }

    func credential(from result: Result<ASAuthorization, Error>) throws -> AppleCredential {
        defer { currentNonce = nil }

        let authorization: ASAuthorization
        switch result {
        case .success(let value):
            authorization = value
        case .failure(let error):
            if let authError = error as? ASAuthorizationError, authError.code == .canceled {
                throw SocialAuthError.cancelled
            }
            throw error
        }

        guard
            let appleID = authorization.credential as? ASAuthorizationAppleIDCredential,
            let tokenData = appleID.identityToken,
            let identityToken = String(data: tokenData, encoding: .utf8),
            let nonce = currentNonce
        else {
            throw SocialAuthError.missingIdentityToken
        }

        let name = appleID.fullName.flatMap {
            PersonNameComponentsFormatter().string(from: $0).nilIfEmpty
        }

        return AppleCredential(
            identityToken: identityToken,
            rawNonce: nonce,
            fullName: name
        )
    }

    private static func randomNonce(length: Int = 32) -> String {
        let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-._")
        var generator = SystemRandomNumberGenerator()
        return String((0..<length).map { _ in
            charset[Int.random(in: 0..<charset.count, using: &generator)]
        })
    }

    private static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
