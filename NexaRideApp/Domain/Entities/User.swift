//
//  User.swift
//  NexaRideApp
//

import Foundation

nonisolated enum UserRole: String, Hashable {
    case customer
    case provider
}

/// The signed-in NexaRide account. Roles are informational only — the backend enforces permissions.
nonisolated struct User: Identifiable, Hashable {
    let id: UUID
    var fullName: String
    var email: String
    var phone: String?
    var avatarURL: URL?
    var isVerified: Bool
    var roles: Set<UserRole>

    var firstName: String {
        fullName.split(separator: " ").first.map(String.init) ?? fullName
    }

    /// The experience to land on after sign-in. Providers default to their dashboard.
    var primaryRole: UserRole {
        roles.contains(.provider) ? .provider : .customer
    }
}
