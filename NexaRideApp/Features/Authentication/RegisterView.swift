//
//  RegisterView.swift
//  NexaRideApp
//

import SwiftUI

struct RegisterView: View {
    let onLogin: () -> Void
    let onVerificationRequired: (PendingVerification) -> Void
    @State private var viewModel: RegisterViewModel
    @FocusState private var focus: RegisterViewModel.Field?

    init(viewModel: RegisterViewModel, onLogin: @escaping () -> Void, onVerificationRequired: @escaping (PendingVerification) -> Void) {
        self.onLogin = onLogin
        self.onVerificationRequired = onVerificationRequired
        self.viewModel = viewModel
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        let submission = viewModel.submission

        AuthScaffold(
            title: "Create account",
            subtitle: "Join NexaRide and hit the road in minutes.",
            showsLogo: false
        ) {
            if let message = submission.bannerMessage {
                ErrorBanner(message: message) {
                    withAnimation { submission.bannerMessage = nil }
                }
            }

            VStack(spacing: 14) {
                AuthTextField(
                    title: "Full name",
                    systemImage: "person.fill",
                    text: $viewModel.fullName,
                    field: .fullName,
                    focus: $focus,
                    error: viewModel.errors[.fullName],
                    contentType: .name,
                    autocapitalization: .words,
                    onSubmit: { focus = .email }
                )

                AuthTextField(
                    title: "Email",
                    systemImage: "envelope.fill",
                    text: $viewModel.email,
                    field: .email,
                    focus: $focus,
                    error: viewModel.errors[.email],
                    keyboard: .emailAddress,
                    contentType: .emailAddress,
                    onSubmit: { focus = .phone }
                )

                AuthTextField(
                    title: "Phone number (optional)",
                    systemImage: "phone.fill",
                    text: $viewModel.phone,
                    field: .phone,
                    focus: $focus,
                    error: viewModel.errors[.phone],
                    keyboard: .phonePad,
                    contentType: .telephoneNumber
                )

                VStack(spacing: 10) {
                    AuthTextField(
                        title: "Password",
                        systemImage: "lock.fill",
                        text: $viewModel.password,
                        field: .password,
                        focus: $focus,
                        error: viewModel.errors[.password],
                        isSecure: true,
                        contentType: .newPassword,
                        onSubmit: { focus = .confirmPassword }
                    )

                    if !viewModel.password.isEmpty {
                        PasswordStrengthMeter(strength: viewModel.passwordStrength)
                            .padding(.horizontal, 6)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }

                AuthTextField(
                    title: "Confirm password",
                    systemImage: "lock.rotation",
                    text: $viewModel.confirmPassword,
                    field: .confirmPassword,
                    focus: $focus,
                    error: viewModel.errors[.confirmPassword],
                    isSecure: true,
                    contentType: .newPassword,
                    submitLabel: .done,
                    onSubmit: { focus = nil }
                )

                TermsCheckbox(isOn: $viewModel.acceptedTerms, error: viewModel.errors[.terms])
            }
            .shake(trigger: submission.failureCount)
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: viewModel.password.isEmpty)

            PrimaryButton(
                title: "Create Account",
                systemImage: "sparkles",
                isLoading: submission.isLoading,
                action: submit
            )

            LabeledDivider(title: "or sign up with")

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
                Text("Already have an account?")
                    .foregroundStyle(NexaColor.textSecondary)
                Button("Sign in", action: onLogin)
                    .fontWeight(.bold)
                    .foregroundStyle(NexaColor.primary)
            }
            .font(.subheadline)
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: submission.bannerMessage)
        .sensoryFeedback(.error, trigger: submission.failureCount)
        .sensoryFeedback(.success, trigger: submission.successCount)
        .onChange(of: viewModel.pendingVerification) { _, pending in
            if let pending { onVerificationRequired(pending) }
        }
    }

    private func submit() {
        focus = nil
        Task {
            await viewModel.submit()
            if let field = viewModel.firstInvalidField, field != .terms {
                focus = field
            }
        }
    }
}

/// Animated checkbox for accepting the terms and privacy policy.
private struct TermsCheckbox: View {
    @Binding var isOn: Bool
    var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                isOn.toggle()
            } label: {
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(error == nil ? NexaColor.textSecondary.opacity(0.5) : NexaColor.error, lineWidth: 1.5)
                            .background {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(isOn ? AnyShapeStyle(NexaColor.primary) : AnyShapeStyle(.clear))
                            }
                        if isOn {
                            Image(systemName: "checkmark")
                                .font(.caption.weight(.heavy))
                                .foregroundStyle(.white)
                                .transition(.scale(scale: 0.2).combined(with: .opacity))
                        }
                    }
                    .frame(width: 24, height: 24)
                    .scaleEffect(isOn ? 1.08 : 1)

                    Text("I agree to NexaRide's Terms of Service and Privacy Policy.")
                        .font(.footnote)
                        .foregroundStyle(NexaColor.textSecondary)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: isOn)
            .accessibilityAddTraits(isOn ? .isSelected : [])

            if let error {
                Text(error)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(NexaColor.error)
                    .padding(.leading, 36)
                    .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isOn)
        .animation(.easeInOut(duration: 0.2), value: error)
    }
}
