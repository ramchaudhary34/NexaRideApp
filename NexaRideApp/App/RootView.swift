//
//  RootView.swift
//  NexaRideApp
//

import SwiftUI

/// Switches between top-level app states with animated transitions.
struct RootView: View {
    @Environment(AppCoordinator.self) private var coordinator

    var body: some View {
        ZStack {
            switch coordinator.state {
            case .loading:
                SplashView()
                    .transition(.asymmetric(
                        insertion: .opacity,
                        removal: .opacity.combined(with: .scale(scale: 1.15))
                    ))

            case .onboarding:
                OnboardingView(onFinish: coordinator.completeOnboarding)
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))

            case .signedOut:
                AuthFlowView(
                    dependencies: coordinator.dependencies,
                    onAuthenticated: coordinator.didAuthenticate
                )
                .transition(.opacity.combined(with: .move(edge: .bottom)))

            case .signedIn:
                Group {
                    if coordinator.activeRole == .provider {
                        ProviderTabView(dependencies: coordinator.dependencies)
                            .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)).combined(with: .opacity))
                    } else {
                        CustomerTabView(dependencies: coordinator.dependencies)
                            .transition(.asymmetric(insertion: .move(edge: .leading), removal: .move(edge: .trailing)).combined(with: .opacity))
                    }
                }
                .animation(.smooth(duration: 0.5), value: coordinator.activeRole)
                .transition(.opacity.combined(with: .scale(scale: 1.05)))

            case .failed(let message):
                SessionErrorView(message: message) {
                    Task { await coordinator.start() }
                }
                .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.6), value: coordinator.state)
        .task { await coordinator.start() }
    }
}

/// Shown when the stored session couldn't be restored because of a transient error.
private struct SessionErrorView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        ZStack {
            NexaColor.background.ignoresSafeArea()

            VStack(spacing: 20) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 40, weight: .medium))
                    .foregroundStyle(NexaColor.primary)
                    .frame(width: 96, height: 96)
                    .background(NexaColor.primarySoft, in: Circle())
                    .symbolEffect(.pulse)
                    .accessibilityHidden(true)

                Text("Can't connect")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(NexaColor.secondary)

                Text(message)
                    .font(.body)
                    .foregroundStyle(NexaColor.textSecondary)
                    .multilineTextAlignment(.center)

                PrimaryButton(title: "Try Again", systemImage: "arrow.clockwise", action: onRetry)
                    .padding(.top, 8)
            }
            .padding(32)
        }
    }
}
