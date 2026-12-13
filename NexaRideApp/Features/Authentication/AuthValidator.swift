//
//  AuthValidator.swift
//  NexaRideApp
//
//  Client-side validation for fast feedback. The backend remains the source of truth.
//

import Foundation

nonisolated enum AuthValidator {
    enum PasswordStrength: Int, Comparable {
        case empty, weak, fair, good, strong

        static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

        var label: String {
            switch self {
            case .empty: ""
            case .weak: "Weak"
            case .fair: "Fair"
            case .good: "Good"
            case .strong: "Strong"
            }
        }
    }

    static let minimumPasswordLength = 8

    static func isValidEmail(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.wholeMatch(of: /[A-Z0-9a-z._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}/) != nil
    }

    /// Nepal mobile numbers: 10 digits starting with 97/98, optionally prefixed with +977 / 977.
    static func isValidPhone(_ value: String) -> Bool {
        let digits = value.filter { !$0.isWhitespace && $0 != "-" }
        return digits.wholeMatch(of: /(\+?977)?9[78]\d{8}/) != nil
    }

    /// Login accepts either an email address or a phone number.
    static func identifierError(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "Enter your email or phone number." }
        if trimmed.contains("@") {
            return isValidEmail(trimmed) ? nil : "Enter a valid email address."
        }
        return isValidPhone(trimmed) ? nil : "Enter a valid email or Nepal phone number."
    }

    static func fullNameError(_ value: String) -> String? {
        value.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 ? nil : "Enter your full name."
    }

    static func emailError(_ value: String) -> String? {
        if value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Enter your email address." }
        return isValidEmail(value) ? nil : "Enter a valid email address."
    }

    static func phoneError(_ value: String) -> String? {
        if value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Enter your phone number." }
        return isValidPhone(value) ? nil : "Enter a valid Nepal mobile number."
    }

    static func loginPasswordError(_ value: String) -> String? {
        value.isEmpty ? "Enter your password." : nil
    }

    static func newPasswordError(_ value: String) -> String? {
        if value.count < minimumPasswordLength {
            return "Use at least \(minimumPasswordLength) characters."
        }
        if value.rangeOfCharacter(from: .letters) == nil || value.rangeOfCharacter(from: .decimalDigits) == nil {
            return "Include both letters and numbers."
        }
        return nil
    }

    static func confirmPasswordError(_ password: String, _ confirmation: String) -> String? {
        if confirmation.isEmpty { return "Confirm your password." }
        return password == confirmation ? nil : "Passwords don't match."
    }

    static func strength(of password: String) -> PasswordStrength {
        guard !password.isEmpty else { return .empty }
        var score = 0
        if password.count >= minimumPasswordLength { score += 1 }
        if password.count >= 12 { score += 1 }
        if password.rangeOfCharacter(from: .uppercaseLetters) != nil,
           password.rangeOfCharacter(from: .lowercaseLetters) != nil { score += 1 }
        if password.rangeOfCharacter(from: .decimalDigits) != nil { score += 1 }
        if password.rangeOfCharacter(from: .alphanumerics.inverted) != nil { score += 1 }

        switch score {
        case ...1: return .weak
        case 2: return .fair
        case 3: return .good
        default: return .strong
        }
    }
}
