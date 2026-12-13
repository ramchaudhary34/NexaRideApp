//
//  LoginView.swift
//  NexaRideApp
//

import SwiftUI

struct LoginView: View {
    let onRegister: () -> Void
    let onForgotPassword: () -> Void
    let onNeedsVerification: (PendingVerification) -> Void
    @State private var viewModel: LoginViewModel
    @FocusState private var focus: LoginViewModel.Field?

    init(
        viewModel: LoginViewModel,
        onRegister: @escaping () -> Void,
        onForgotPassword: @escaping () -> Void,
        onNeedsVerification: @escaping (PendingVerification) -> Void
    ) {
        self.onRegister = onRegister
        self.onForgotPassword = onForgotPassword
        self.onNeedsVerification = onNeedsVerification
        self.viewModel = viewModel
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        let submission = viewModel.submission

        AuthScaffold(title: "Welcome back", subtitle: "Sign in to find your next ride.") {
            if let message = submission.bannerMessage {
                ErrorBanner(message: message) {
                    withAnimation { submission.bannerMessage = nil }
                }
            }

            VStack(spacing: 14) {
                AuthTextField(
                    title: "Email",
                    systemImage: "envelope.fill",
                    text: $viewModel.email,
                    field: .email,
                    focus: $focus,
                    error: viewModel.errors[.email],
                    keyboard: .emailAddress,
                    contentType: .username,
                    onSubmit: { focus = .password }
                )

                AuthTextField(
                    title: "Password",
                    systemImage: "lock.fill",
                    text: $viewModel.password,
                    field: .password,
                    focus: $focus,
                    error: viewModel.errors[.password],
                    isSecure: true,
                    contentType: .password,
                    submitLabel: .go,
                    onSubmit: submit
                )
            }
            .shake(trigger: submission.failureCount)

            HStack {
                Spacer()
                Button("Forgot password?", action: onForgotPassword)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NexaColor.primary)
            }

            PrimaryButton(
                title: "Sign In",
                systemImage: "arrow.right",
                isLoading: submission.isLoading,
                action: submit
            )

            LabeledDivider(title: "or continue with")

            SocialSignInButtons(
                isDisabled: submission.isLoading,
                onAppleRequest: viewModel.prepareAppleRequest,
                onAppleCompletion: { result in
                    Task { await viewModel.handleApple(result) }
                },
                onGoogle: {
                    Task { await viewModel.signInWithGoogle() }
                }
            )

            HStack(spacing: 4) {
                Text("New to NexaRide?")
                    .foregroundStyle(NexaColor.textSecondary)
                Button("Create account", action: onRegister)
                    .fontWeight(.bold)
                    .foregroundStyle(NexaColor.primary)
            }
            .font(.subheadline)
            .padding(.top, 4)
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: submission.bannerMessage)
        .sensoryFeedback(.error, trigger: submission.failureCount)
        .sensoryFeedback(.success, trigger: submission.successCount)
        .onChange(of: viewModel.pendingVerification) { _, pending in
            guard let pending else { return }
            onNeedsVerification(pending)
            viewModel.pendingVerification = nil
        }
    }

    private func submit() {
        focus = nil
        Task {
            await viewModel.submit()
            focus = viewModel.firstInvalidField
        }
    }
}
