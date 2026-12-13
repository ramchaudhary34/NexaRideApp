//
//  LocalStorageManager.swift
//  NexaRideApp
//

import Foundation

/// Non-sensitive local flags. Never store passwords or tokens here — use `KeychainManager`.
final class LocalStorageManager {
    private enum Key {
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var hasCompletedOnboarding: Bool {
        get { defaults.bool(forKey: Key.hasCompletedOnboarding) }
        set { defaults.set(newValue, forKey: Key.hasCompletedOnboarding) }
    }
}
