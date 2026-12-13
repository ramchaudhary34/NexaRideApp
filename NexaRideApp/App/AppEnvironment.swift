//
//  AppEnvironment.swift
//  NexaRideApp
//

import Foundation

/// Describes which backend the app talks to.
/// Replace the staging / production hosts with real NexaRide infrastructure.
struct AppEnvironment {
    enum Kind {
        case development
        case staging
        case production
        /// In-memory demo backend used by previews, or by passing `-useMockData` as a launch argument.
        case mock
    }

    let kind: Kind
    let apiBaseURL: URL

    var usesMockData: Bool { kind == .mock }

    static var current: AppEnvironment {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-useMockData") ? .mock : .development
        #else
        return .production
        #endif
    }

    // Simulator can reach the Mac via localhost. For a physical device use the Mac's LAN address.
    static let development = AppEnvironment(
        kind: .development,
        apiBaseURL: URL(string: "http://localhost:8080/api/v1")!
    )

    static let staging = AppEnvironment(
        kind: .staging,
        apiBaseURL: URL(string: "https://staging-api.example.com/api/v1")!
    )

    static let production = AppEnvironment(
        kind: .production,
        apiBaseURL: URL(string: "https://api.example.com/api/v1")!
    )

    static let mock = AppEnvironment(
        kind: .mock,
        apiBaseURL: URL(string: "http://localhost")!
    )
}
