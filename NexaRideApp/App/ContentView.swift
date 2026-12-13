//
//  ContentView.swift
//  NexaRideApp
//
//  Created by Ram Rrakash Chaudhary on 10/12/2026.
//

import SwiftUI

/// App entry view: owns the coordinator and hosts the root navigation.
struct ContentView: View {
    @State private var coordinator: AppCoordinator

    init(dependencies: AppDependencies = AppDependencies()) {
        self.coordinator = AppCoordinator(dependencies: dependencies)
    }

    var body: some View {
        RootView()
            .environment(coordinator)
    }
}

// MARK: - Previews (all use the in-memory demo backend)

/// Full flow: splash → onboarding/login → app. Any credentials work.
#Preview("App (demo backend)") {
    ContentView(dependencies: .preview())
}

#Preview("Customer app") {
    signedInPreview(role: .customer)
}

#Preview("Provider app") {
    signedInPreview(role: .provider)
}

#Preview("Splash") {
    SplashView()
}

#Preview("Onboarding") {
    OnboardingView(onFinish: {})
}

#Preview("Login") {
    AuthFlowView(dependencies: .preview(), onAuthenticated: { _ in })
}

#Preview("Register") {
    let dependencies = AppDependencies.preview()
    NavigationStack {
        RegisterView(
            viewModel: RegisterViewModel(
                register: dependencies.register,
                social: SocialSignInHandler(useCase: dependencies.socialLogin, manager: dependencies.socialAuth),
                onAuthenticated: { _ in }
            ),
            onLogin: {},
            onVerificationRequired: { _ in }
        )
    }
    .tint(NexaColor.primary)
}

#Preview("Forgot Password") {
    NavigationStack {
        ForgotPasswordView(
            viewModel: ForgotPasswordViewModel(passwordReset: AppDependencies.preview().passwordReset),
            onFinished: {}
        )
    }
    .tint(NexaColor.primary)
}

@MainActor
private func signedInPreview(role: UserRole) -> some View {
    let dependencies = AppDependencies.preview()
    let coordinator = AppCoordinator(dependencies: dependencies)
    coordinator.didAuthenticate(MockData.user)
    coordinator.switchRole(to: role)
    return RootView()
        .environment(coordinator)
}
