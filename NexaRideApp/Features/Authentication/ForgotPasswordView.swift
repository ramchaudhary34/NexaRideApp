//
//  ForgotPasswordView.swift
//  NexaRideApp
//

import SwiftUI

struct ForgotPasswordView: View {
    let onFinished: () -> Void
    @State private var viewModel: ForgotPasswordViewModel
    @FocusState private var focus: ForgotPasswordViewModel.Field?
    @Environment(\.dismiss) private var dismiss

    init(viewModel: ForgotPasswordViewModel, onFinished: @escaping () -> Void) {
        self.onFinished = onFinished
        self.viewModel = viewModel
    }

    var body: some View {
        let submission = viewModel.submission

        AuthScaffold(title: title, subtitle: subtitle, showsLogo: false) {
            StepProgress(current: viewModel.step)

            StepHeroIcon(step: viewModel.step)

            if let message = submission.bannerMessage {
                ErrorBanner(message: message) {
                    withAnimation { submission.bannerMessage = nil }
                }
            }

            ZStack {
                stepContent
                    .id(viewModel.step)
                    .transition(stepTransition)
            }
            .shake(trigger: submission.failureCount)
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: viewModel.step)
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: submission.bannerMessage)
        .sensoryFeedback(.error, trigger: submission.failureCount)
        .sensoryFeedback(.success, trigger: viewModel.step == .success)
        .navigationBarBackButtonHidden()
        .toolbar {
            if viewModel.step != .success {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        focus = nil
                        if !viewModel.goBack() { dismiss() }
                    } label: {
                        Image(systemName: "chevron.left")
                    }
                    .accessibilityLabel("Back")
                }
            }
        }
        .onChange(of: viewModel.step) { _, step in
            switch step {
            case .verify: focus = .code
            case .newPassword: focus = .password
            default: break
            }
        }
    }

    // MARK: - Step content

    @ViewBuilder
    private var stepContent: some View {
        @Bindable var viewModel = viewModel
        let isLoading = viewModel.submission.isLoading

        switch viewModel.step {
        case .request:
            VStack(spacing: 18) {
                AuthTextField(
                    title: "Email",
                    systemImage: "envelope.fill",
                    text: $viewModel.email,
                    field: .email,
                    focus: $focus,
                    error: viewModel.errors[.email],
                    keyboard: .emailAddress,
                    contentType: .username,
                    submitLabel: .send,
                    onSubmit: requestCode
                )
                PrimaryButton(title: "Send Reset Link", systemImage: "paperplane.fill", isLoading: isLoading, action: requestCode)
            }

        case .verify:
            VStack(spacing: 18) {
                AuthTextField(
                    title: "Reset link or code",
                    systemImage: "link",
                    text: $viewModel.code,
                    field: .code,
                    focus: $focus,
                    error: viewModel.errors[.code],
                    contentType: .oneTimeCode,
                    submitLabel: .continue,
                    onSubmit: { viewModel.confirmCode() }
                )

                Button {
                    if let pasted = UIPasteboard.general.string {
                        viewModel.code = pasted
                    }
                } label: {
                    Label("Paste from clipboard", systemImage: "doc.on.clipboard")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(NexaColor.primary)

                PrimaryButton(title: "Continue", systemImage: "arrow.right") {
                    viewModel.confirmCode()
                }

                Button {
                    Task { await viewModel.resendCode() }
                } label: {
                    if viewModel.resendSecondsRemaining > 0 {
                        Text("Resend link in \(viewModel.resendSecondsRemaining)s")
                            .contentTransition(.numericText(countsDown: true))
                    } else {
                        Text("Resend link")
                    }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(viewModel.resendSecondsRemaining > 0 ? NexaColor.textSecondary : NexaColor.primary)
                .disabled(viewModel.resendSecondsRemaining > 0 || isLoading)
                .animation(.default, value: viewModel.resendSecondsRemaining)
            }

        case .newPassword:
            VStack(spacing: 14) {
                AuthTextField(
                    title: "New password",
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
                }
                AuthTextField(
                    title: "Confirm new password",
                    systemImage: "lock.rotation",
                    text: $viewModel.confirmPassword,
                    field: .confirmPassword,
                    focus: $focus,
                    error: viewModel.errors[.confirmPassword],
                    isSecure: true,
                    contentType: .newPassword,
                    submitLabel: .done,
                    onSubmit: resetPassword
                )
                PrimaryButton(title: "Update Password", systemImage: "key.fill", isLoading: isLoading, action: resetPassword)
                    .padding(.top, 4)
            }

        case .success:
            VStack(spacing: 18) {
                Text("You can now sign in with your new password.")
                    .font(.body)
                    .foregroundStyle(NexaColor.textSecondary)
                    .multilineTextAlignment(.center)
                PrimaryButton(title: "Back to Sign In", systemImage: "arrow.right", action: onFinished)
            }
        }
    }

    private var stepTransition: AnyTransition {
        let forward = viewModel.isMovingForward
        return .asymmetric(
            insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)
        )
    }

    private var title: LocalizedStringKey {
        switch viewModel.step {
        case .request: "Forgot password?"
        case .verify: "Check your email"
        case .newPassword: "Set a new password"
        case .success: "All set!"
        }
    }

    private var subtitle: LocalizedStringKey {
        switch viewModel.step {
        case .request: "Enter your account email and we'll send you a reset link."
        case .verify: "Open the link we sent to \(viewModel.email), or copy it and paste it here."
        case .newPassword: "Choose a strong password you haven't used before."
        case .success: "Your password has been updated."
        }
    }

    private func requestCode() {
        focus = nil
        Task {
            await viewModel.requestCode()
            if viewModel.errors[.email] != nil { focus = .email }
        }
    }

    private func resetPassword() {
        focus = nil
        Task { await viewModel.resetPassword() }
    }
}

/// Three-segment progress bar for the reset flow.
private struct StepProgress: View {
    let current: ForgotPasswordViewModel.Step

    var body: some View {
        HStack(spacing: 8) {
            ForEach([ForgotPasswordViewModel.Step.request, .verify, .newPassword], id: \.self) { step in
                Capsule()
                    .fill(step.rawValue <= current.rawValue ? AnyShapeStyle(NexaColor.primary) : AnyShapeStyle(NexaColor.textSecondary.opacity(0.2)))
                    .frame(height: 6)
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: current)
        .accessibilityElement()
        .accessibilityLabel("Step \(min(current.rawValue + 1, 3)) of 3")
    }
}

/// Large glyph that morphs between steps and celebrates on success.
private struct StepHeroIcon: View {
    let step: ForgotPasswordViewModel.Step

    private var symbol: String {
        switch step {
        case .request: "key.horizontal.fill"
        case .verify: "envelope.badge.fill"
        case .newPassword: "lock.rotation"
        case .success: "checkmark.seal.fill"
        }
    }

    var body: some View {
        ZStack {
            // Celebration ripples, only on success.
            if step == .success {
                ForEach(0..<3, id: \.self) { ring in
                    Circle()
                        .stroke(NexaColor.success.opacity(0.5), lineWidth: 2)
                        .phaseAnimator([false, true]) { content, expanded in
                            content
                                .scaleEffect(expanded ? 1.9 : 0.9)
                                .opacity(expanded ? 0 : 0.8)
                        } animation: { _ in
                            .easeOut(duration: 1.6).delay(Double(ring) * 0.35)
                        }
                }
                .frame(width: 84, height: 84)
            }

            Circle()
                .fill(step == .success ? AnyShapeStyle(NexaColor.success) : AnyShapeStyle(NexaColor.primary))
                .frame(width: 84, height: 84)

            Image(systemName: symbol)
                .font(.system(size: 36, weight: .semibold))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace.magic(fallback: .downUp)))
                .symbolEffect(.bounce, value: step)
        }
        .frame(height: 120)
        .accessibilityHidden(true)
    }
}
