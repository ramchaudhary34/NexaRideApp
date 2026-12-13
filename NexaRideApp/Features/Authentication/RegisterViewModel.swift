//
//  RegisterViewModel.swift
//  NexaRideApp
//

import AuthenticationServices
import Foundation
import Observation

@Observable
final class RegisterViewModel {
    enum Field: Hashable, CaseIterable {
        case fullName, email, phone, password, confirmPassword, terms
    }

    var fullName = "" { didSet { revalidateIfNeeded() } }
    var email = "" { didSet { revalidateIfNeeded() } }
    var phone = "" { didSet { revalidateIfNeeded() } }
    var password = "" { didSet { revalidateIfNeeded() } }
    var confirmPassword = "" { didSet { revalidateIfNeeded() } }
    var acceptedTerms = false { didSet { revalidateIfNeeded() } }

    private(set) var errors: [Field: String] = [:]
    /// Set after a successful registration; the view routes to email verification.
    var pendingVerification: PendingVerification?
    let submission = AuthSubmission()

    @ObservationIgnored private var hasAttemptedSubmit = false
    @ObservationIgnored private let register: RegisterUseCase
    @ObservationIgnored private let social: SocialSignInHandler
    @ObservationIgnored private let onAuthenticated: (User) -> Void

    init(register: RegisterUseCase, social: SocialSignInHandler, onAuthenticated: @escaping (User) -> Void) {
        self.register = register
        self.social = social
        self.onAuthenticated = onAuthenticated
    }

    var passwordStrength: AuthValidator.PasswordStrength {
        AuthValidator.strength(of: password)
    }

    var firstInvalidField: Field? {
        Field.allCases.first { errors[$0] != nil }
    }

    func submit() async {
        hasAttemptedSubmit = true
        guard validate() else {
            submission.fail()
            return
        }

        let normalizedPhone = phone.filter { !$0.isWhitespace && $0 != "-" }
        let details = RegistrationDetails(
            fullName: fullName.trimmingCharacters(in: .whitespacesAndNewlines),
            email: LoginUseCase.normalize(email),
            phone: normalizedPhone.isEmpty ? nil : normalizedPhone,
            password: password,
            acceptedTerms: acceptedTerms
        )
        if let pending = await submission.run(onFieldErrors: applyServerErrors, { try await register(details) }) {
            pendingVerification = pending
        }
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
        newErrors[.fullName] = AuthValidator.fullNameError(fullName)
        newErrors[.email] = AuthValidator.emailError(email)
        // Phone is optional at sign-up; it's saved to the profile after verification.
        if !phone.trimmingCharacters(in: .whitespaces).isEmpty {
            newErrors[.phone] = AuthValidator.phoneError(phone)
        }
        newErrors[.password] = AuthValidator.newPasswordError(password)
        newErrors[.confirmPassword] = AuthValidator.confirmPasswordError(password, confirmPassword)
        if !acceptedTerms {
            newErrors[.terms] = "Please accept the Terms and Privacy Policy."
        }
        errors = newErrors
        return newErrors.isEmpty
    }

    private func revalidateIfNeeded() {
        if hasAttemptedSubmit { validate() }
    }

    private func applyServerErrors(_ fieldErrors: [String: String]) {
        for (key, message) in fieldErrors {
            switch key {
            case "full_name", "name": errors[.fullName] = message
            case "email": errors[.email] = message
            case "phone": errors[.phone] = message
            case "password": errors[.password] = message
            case "confirm_password": errors[.confirmPassword] = message
            case "accepted_terms": errors[.terms] = message
            default: break
            }
        }
    }
}
