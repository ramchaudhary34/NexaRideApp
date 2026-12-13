//
//  LoginViewModel.swift
//  NexaRideApp
//

import AuthenticationServices
import Foundation
import Observation

@Observable
final class LoginViewModel {
    enum Field: Hashable {
        case email, password
    }

    var email = "" { didSet { revalidateIfNeeded() } }
    var password = "" { didSet { revalidateIfNeeded() } }
    private(set) var errors: [Field: String] = [:]
    /// Set when the backend reports the email isn't verified yet; the view routes to verification.
    var pendingVerification: PendingVerification?
    let submission = AuthSubmission()

    @ObservationIgnored private var hasAttemptedSubmit = false
    @ObservationIgnored private let login: LoginUseCase
    @ObservationIgnored private let social: SocialSignInHandler
    @ObservationIgnored private let onAuthenticated: (User) -> Void

    init(login: LoginUseCase, social: SocialSignInHandler, onAuthenticated: @escaping (User) -> Void) {
        self.login = login
        self.social = social
        self.onAuthenticated = onAuthenticated
    }

    /// The first invalid field, used to move focus after a failed submit.
    var firstInvalidField: Field? {
        [Field.email, .password].first { errors[$0] != nil }
    }

    func submit() async {
        hasAttemptedSubmit = true
        guard validate() else {
            submission.fail()
            return
        }

        let email = LoginUseCase.normalize(email)
        let user = await submission.run(onFieldErrors: applyServerErrors) {
            do {
                return try await login(email: email, password: password)
            } catch let error as APIError where error.code == APIErrorCode.emailNotVerified {
                // The backend has just emailed a fresh code; continue to verification.
                pendingVerification = PendingVerification(email: email, codeExpiresIn: nil, devCode: nil, phone: nil)
                return nil
            }
        }
        if let user { onAuthenticated(user) }
    }

    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) {
        social.prepare(request)
    }

    func handleApple(_ result: Result<ASAuthorization, Error>) async {
        if let user = await submission.run({ try await social.apple(result) }) {
            onAuthenticated(user)
        }
    }

    func signInWithGoogle() async {
        if let user = await submission.run({ try await social.google() }) {
            onAuthenticated(user)
        }
    }

    // MARK: - Validation

    @discardableResult
    private func validate() -> Bool {
        var newErrors: [Field: String] = [:]
        newErrors[.email] = AuthValidator.emailError(email)
        newErrors[.password] = AuthValidator.loginPasswordError(password)
        errors = newErrors
        return newErrors.isEmpty
    }

    /// Only show live validation after the first submit, so users aren't scolded while typing.
    private func revalidateIfNeeded() {
        if hasAttemptedSubmit { validate() }
    }

    private func applyServerErrors(_ fieldErrors: [String: String]) {
        for (key, message) in fieldErrors {
            switch key {
            case "email": errors[.email] = message
            case "password": errors[.password] = message
            default: break
            }
        }
    }
}
