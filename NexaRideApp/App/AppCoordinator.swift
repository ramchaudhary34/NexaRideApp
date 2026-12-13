//
//  AppCoordinator.swift
//  NexaRideApp
//
//  Created by Ram Rrakash Chaudhary on 10/12/2026.
//

import Foundation
import Observation

/// Owns application-level navigation: splash → onboarding → authentication → role-based home.
@MainActor @Observable
final class AppCoordinator {
    enum State: Equatable {
        case loading
        case onboarding
        case signedOut
        case signedIn(User)
        case failed(String)
    }

    private(set) var state: State = .loading
    /// Which experience a signed-in user sees. Presentation only — the backend enforces permissions.
    private(set) var activeRole: UserRole = .customer
    @ObservationIgnored let dependencies: AppDependencies

    /// Keeps the splash on screen long enough for its animation to read as intentional.
    private let minimumSplashDuration: Duration = .seconds(1.6)

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        dependencies.apiClient.onSessionExpired = { [weak self] in
            self?.handleSessionExpired()
        }
    }

    var currentUser: User? {
        if case .signedIn(let user) = state { return user }
        return nil
    }

    func start() async {
        state = .loading
        let clock = ContinuousClock()
        let startedAt = clock.now

        let nextState: State
        do {
            if let user = try await dependencies.restoreSession() {
                nextState = .signedIn(user)
            } else {
                nextState = dependencies.localStorage.hasCompletedOnboarding ? .signedOut : .onboarding
            }
        } catch {
            nextState = .failed(error.localizedDescription)
        }

        let remaining = minimumSplashDuration - (clock.now - startedAt)
        if remaining > .zero {
            try? await Task.sleep(for: remaining)
        }
        apply(nextState)
    }

    func completeOnboarding() {
        dependencies.localStorage.hasCompletedOnboarding = true
        state = .signedOut
    }

    func didAuthenticate(_ user: User) {
        apply(.signedIn(user))
    }

    /// Updates the signed-in user after profile edits or provider registration.
    func updateUser(_ user: User) {
        guard case .signedIn = state else { return }
        state = .signedIn(user)
    }

    func switchRole(to role: UserRole) {
        guard let user = currentUser, user.roles.contains(role) else { return }
        activeRole = role
    }

    func logout() async {
        await dependencies.logout()
        activeRole = .customer
        state = .signedOut
    }

    /// Clears the local session after the backend confirmed account deletion.
    func accountDeleted() async {
        await dependencies.logout()
        activeRole = .customer
        state = .signedOut
    }

    private func apply(_ newState: State) {
        if case .signedIn(let user) = newState {
            activeRole = user.primaryRole
        }
        state = newState
    }

    private func handleSessionExpired() {
        if case .signedIn = state {
            state = .signedOut
        }
    }
}
