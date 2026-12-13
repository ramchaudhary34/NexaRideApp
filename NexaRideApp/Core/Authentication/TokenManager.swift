//
//  TokenManager.swift
//  NexaRideApp
//

import Foundation

/// Access/refresh token pair issued by the NexaRide backend.
nonisolated struct AuthTokens: Codable, Equatable {
    let accessToken: String
    let refreshToken: String
    /// Absolute expiry of the access token, if the backend reports one.
    let accessTokenExpiresAt: Date?

    /// Treat tokens as expired slightly early to avoid racing the server clock.
    func isAccessTokenExpired(now: Date = .now, leeway: TimeInterval = 30) -> Bool {
        guard let accessTokenExpiresAt else { return false }
        return accessTokenExpiresAt.addingTimeInterval(-leeway) <= now
    }
}

/// Owns the in-memory copy of the session tokens and persists them in the Keychain.
final class TokenManager {
    private static let storageKey = "nexaride.auth.tokens"

    private let keychain: KeychainStoring
    private(set) var tokens: AuthTokens?

    init(keychain: KeychainStoring) {
        self.keychain = keychain
        if let data = try? keychain.data(forKey: Self.storageKey) {
            tokens = try? JSONDecoder().decode(AuthTokens.self, from: data)
        }
    }

    var hasSession: Bool { tokens != nil }

    func save(_ tokens: AuthTokens) throws {
        let data = try JSONEncoder().encode(tokens)
        try keychain.set(data, forKey: Self.storageKey)
        self.tokens = tokens
    }

    func clear() {
        tokens = nil
        try? keychain.removeValue(forKey: Self.storageKey)
    }
}
