//
//  VerifyEmailView.swift
//  NexaRideApp
//
//  Enter the 6-digit code from the verification email (POST /auth/verify-email).
//

import SwiftUI

@Observable
final class VerifyEmailViewModel {
    static let codeLength = 6
    private static let resendCooldown = 60

    let pending: PendingVerification
    var code = "" {
        didSet {
            let sanitized = String(code.filter(\.isNumber).prefix(Self.codeLength))
            if sanitized != code { code = sanitized }
            if !code.isEmpty { errorMessage = nil }
        }
    }
    private(set) var errorMessage: String?
    private(set) var resendSecondsRemaining = 0
    private(set) var resentCount = 0
    let submission = AuthSubmission()

    @ObservationIgnored private let useCase: VerifyEmailUseCase
    @ObservationIgnored private let onAuthenticated: (User) -> Void
    @ObservationIgnored private var countdownTask: Task<Void, Never>?

    init(pending: PendingVerification, useCase: VerifyEmailUseCase, onAuthenticated: @escaping (User) -> Void) {
        self.pending = pending
        self.useCase = useCase
        self.onAuthenticated = onAuthenticated
        startCountdown()
    }

    var isComplete: Bool { code.count == Self.codeLength }

    func verify() async {
        guard isComplete else {
            errorMessage = "Enter the \(Self.codeLength)-digit code."
            submission.fail()
            return
        }
        let user = await submission.run {
            do {
                return try await useCase.verify(pending, code: code)
            } catch let error as APIError where error.code == APIErrorCode.invalidOTP {
                // Show inline under the code boxes instead of as a banner.
                errorMessage = error.errorDescription
                code = ""
                submission.fail()
                return nil
            }
        }
        if let user { onAuthenticated(user) }
    }

    func resend() async {
        guard resendSecondsRemaining == 0 else { return }
        let sent: Bool? = await submission.run {
            try await useCase.resend(email: pending.email)
            return true
        }
        if sent == true {
            resentCount += 1
            startCountdown()
        }
    }

    private func startCountdown() {
        countdownTask?.cancel()
        resendSecondsRemaining = Self.resendCooldown
        countdownTask = Task { [weak self] in
            while let self, self.resendSecondsRemaining > 0 {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                self.resendSecondsRemaining -= 1
            }
        }
    }
}

struct VerifyEmailView: View {
    @State private var viewModel: VerifyEmailViewModel
    @FocusState private var isCodeFocused: Bool

    init(viewModel: VerifyEmailViewModel) {
        self.viewModel = viewModel
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        let submission = viewModel.submission

        AuthScaffold(
            title: "Verify your email",
            subtitle: "Enter the 6-digit code we sent to \(viewModel.pending.email).",
            showsLogo: false
        ) {
            Image(systemName: "envelope.open.fill")
                .font(.system(size: 36, weight: .medium))
                .foregroundStyle(NexaColor.primary)
                .frame(width: 80, height: 80)
                .background(NexaColor.primarySoft, in: Circle())
                .symbolEffect(.bounce, value: viewModel.resentCount)
                .accessibilityHidden(true)

            if let message = submission.bannerMessage {
                ErrorBanner(message: message) { submission.bannerMessage = nil }
            }

            OTPCodeField(
                code: $viewModel.code,
                length: VerifyEmailViewModel.codeLength,
                hasError: viewModel.errorMessage != nil,
                isFocused: $isCodeFocused
            )
            .shake(trigger: submission.failureCount)

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(NexaColor.error)
                    .transition(.opacity)
            }

            #if DEBUG
            if let devCode = viewModel.pending.devCode {
                Button("Dev mode: use code \(devCode)") { viewModel.code = devCode }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(NexaColor.textSecondary)
            }
            #endif

            PrimaryButton(title: "Verify & Continue", systemImage: "checkmark.shield.fill", isLoading: submission.isLoading) {
                Task { await viewModel.verify() }
            }

            Button {
                Task { await viewModel.resend() }
            } label: {
                if viewModel.resendSecondsRemaining > 0 {
                    Text("Resend code in \(viewModel.resendSecondsRemaining)s")
                        .contentTransition(.numericText(countsDown: true))
                } else {
                    Text("Didn't get it? Resend code")
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(viewModel.resendSecondsRemaining > 0 ? NexaColor.textSecondary : NexaColor.primary)
            .disabled(viewModel.resendSecondsRemaining > 0 || submission.isLoading)
            .animation(.default, value: viewModel.resendSecondsRemaining)
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: viewModel.errorMessage)
        .sensoryFeedback(.error, trigger: submission.failureCount)
        .sensoryFeedback(.success, trigger: submission.successCount)
        .onAppear { isCodeFocused = true }
        // Submit automatically once all six digits are entered (including SMS/email autofill).
        .onChange(of: viewModel.isComplete) { _, isComplete in
            if isComplete { Task { await viewModel.verify() } }
        }
    }
}

#Preview {
    let dependencies = AppDependencies.preview()
    NavigationStack {
        VerifyEmailView(viewModel: VerifyEmailViewModel(
            pending: PendingVerification(email: "ram@example.com", codeExpiresIn: 600, devCode: "123456", phone: nil),
            useCase: dependencies.verifyEmail,
            onAuthenticated: { _ in }
        ))
    }
    .tint(NexaColor.primary)
}
