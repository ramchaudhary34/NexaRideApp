//
//  ForgotPasswordViewModel.swift
//  NexaRideApp
//

import Foundation
import Observation

/// Drives the reset flow: request link → paste token/link from the email → new password → done.
@Observable
final class ForgotPasswordViewModel {
    enum Step: Int, CaseIterable {
        case request, verify, newPassword, success
    }

    enum Field: Hashable {
        case email, code, password, confirmPassword
    }

    private static let resendCooldown = 30

    private(set) var step: Step = .request
    /// Tracks navigation direction so step transitions slide the right way.
    private(set) var isMovingForward = true

    var email = ""
    /// The reset token, or the whole link from the email.
    var code = ""
    var password = ""
    var confirmPassword = ""

    private(set) var errors: [Field: String] = [:]
    private(set) var resendSecondsRemaining = 0
    let submission = AuthSubmission()

    @ObservationIgnored private let passwordReset: PasswordResetUseCase
    @ObservationIgnored private var countdownTask: Task<Void, Never>?

    init(passwordReset: PasswordResetUseCase) {
        self.passwordReset = passwordReset
    }

    var passwordStrength: AuthValidator.PasswordStrength {
        AuthValidator.strength(of: password)
    }

    private var token: String { PasswordResetUseCase.extractToken(from: code) }

    // MARK: - Steps

    func requestCode() async {
        errors[.email] = AuthValidator.emailError(email)
        guard errors[.email] == nil else {
            submission.fail()
            return
        }

        let sent: Bool? = await submission.run(onFieldErrors: { [weak self] fieldErrors in
            self?.errors[.email] = fieldErrors.values.first
        }) {
            try await passwordReset.requestLink(email: email)
            return true
        }
        guard sent == true else { return }

        startResendCountdown()
        move(to: .verify)
    }

    func resendCode() async {
        guard resendSecondsRemaining == 0 else { return }
        let sent: Bool? = await submission.run {
            try await passwordReset.requestLink(email: email)
            return true
        }
        if sent == true { startResendCountdown() }
    }

    func confirmCode() {
        guard !token.isEmpty else {
            errors[.code] = "Paste the reset link or code from the email."
            submission.fail()
            return
        }
        errors[.code] = nil
        move(to: .newPassword)
    }

    func resetPassword() async {
        errors[.password] = AuthValidator.newPasswordError(password)
        errors[.confirmPassword] = AuthValidator.confirmPasswordError(password, confirmPassword)
        guard errors[.password] == nil, errors[.confirmPassword] == nil else {
            submission.fail()
            return
        }

        let done: Bool? = await submission.run(onFieldErrors: { [weak self] fieldErrors in
            self?.applyServerErrors(fieldErrors)
        }) {
            do {
                try await passwordReset.reset(token: token, newPassword: password)
                return true
            } catch let error as APIError where error.code == nil && (error.errorDescription ?? "").localizedCaseInsensitiveContains("token") {
                // Expired or mistyped token: send the user back to that step.
                errors[.code] = error.errorDescription
                move(to: .verify)
                return nil
            }
        }
        guard done == true else { return }

        countdownTask?.cancel()
        move(to: .success)
    }

    /// Returns `false` when already at the first step so the view can pop navigation instead.
    func goBack() -> Bool {
        switch step {
        case .request, .success:
            return false
        case .verify:
            move(to: .request)
        case .newPassword:
            move(to: .verify)
        }
        return true
    }

    // MARK: - Helpers

    private func move(to newStep: Step) {
        isMovingForward = newStep.rawValue > step.rawValue
        submission.bannerMessage = nil
        step = newStep
    }

    private func startResendCountdown() {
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

    private func applyServerErrors(_ fieldErrors: [String: String]) {
        for (key, message) in fieldErrors {
            switch key {
            case "token":
                errors[.code] = message
                move(to: .verify)
            case "password", "confirm_password":
                errors[.password] = message
            default:
                break
            }
        }
    }
}
