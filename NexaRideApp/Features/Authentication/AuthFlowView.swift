//
//  AuthFlowView.swift
//  NexaRideApp
//

import SwiftUI

/// Navigation container for login, registration, email verification, and password recovery.
struct AuthFlowView: View {
    enum Route: Hashable {
        case register
        case verifyEmail(PendingVerification)
        case forgotPassword
    }

    let dependencies: AppDependencies
    let onAuthenticated: (User) -> Void
    @State private var path: [Route] = []
    @State private var loginViewModel: LoginViewModel

    init(dependencies: AppDependencies, onAuthenticated: @escaping (User) -> Void) {
        self.dependencies = dependencies
        self.onAuthenticated = onAuthenticated
        self.loginViewModel = LoginViewModel(
            login: dependencies.login,
            social: SocialSignInHandler(useCase: dependencies.socialLogin, manager: dependencies.socialAuth),
            onAuthenticated: onAuthenticated
        )
    }

    var body: some View {
        NavigationStack(path: $path) {
            LoginView(
                viewModel: loginViewModel,
                onRegister: { path.append(.register) },
                onForgotPassword: { path.append(.forgotPassword) },
                onNeedsVerification: { path.append(.verifyEmail($0)) }
            )
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .register:
                    RegisterView(
                        viewModel: RegisterViewModel(
                            register: dependencies.register,
                            social: SocialSignInHandler(useCase: dependencies.socialLogin, manager: dependencies.socialAuth),
                            onAuthenticated: onAuthenticated
                        ),
                        onLogin: { path.removeAll() },
                        onVerificationRequired: { path.append(.verifyEmail($0)) }
                    )
                case .verifyEmail(let pending):
                    VerifyEmailView(viewModel: VerifyEmailViewModel(
                        pending: pending,
                        useCase: dependencies.verifyEmail,
                        onAuthenticated: onAuthenticated
                    ))
                case .forgotPassword:
                    ForgotPasswordView(
                        viewModel: ForgotPasswordViewModel(passwordReset: dependencies.passwordReset),
                        onFinished: { path.removeAll() }
                    )
                }
            }
        }
        .tint(NexaColor.primary)
    }
}
