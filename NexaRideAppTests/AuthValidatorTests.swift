//
//  AuthValidatorTests.swift
//  NexaRideAppTests
//

import Foundation
import Testing
@testable import NexaRideApp

struct AuthValidatorTests {

    @Test(arguments: ["ram@example.com", "first.last+tag@nexa.com.np"])
    func acceptsValidEmails(_ email: String) {
        #expect(AuthValidator.isValidEmail(email))
    }

    @Test(arguments: ["", "ram@", "ram@example", "not an email"])
    func rejectsInvalidEmails(_ email: String) {
        #expect(!AuthValidator.isValidEmail(email))
    }

    @Test(arguments: ["9812345678", "+9779812345678", "977 9712345678"])
    func acceptsNepalPhoneNumbers(_ phone: String) {
        #expect(AuthValidator.isValidPhone(phone))
    }

    @Test(arguments: ["12345", "9612345678", "98123456789"])
    func rejectsInvalidPhoneNumbers(_ phone: String) {
        #expect(!AuthValidator.isValidPhone(phone))
    }

    @Test func identifierAcceptsEmailOrPhone() {
        #expect(AuthValidator.identifierError("ram@example.com") == nil)
        #expect(AuthValidator.identifierError("9812345678") == nil)
        #expect(AuthValidator.identifierError("   ") != nil)
        #expect(AuthValidator.identifierError("ram@") != nil)
    }

    @Test func newPasswordRequiresLengthLettersAndDigits() {
        #expect(AuthValidator.newPasswordError("short1") != nil)
        #expect(AuthValidator.newPasswordError("onlyletters") != nil)
        #expect(AuthValidator.newPasswordError("12345678") != nil)
        #expect(AuthValidator.newPasswordError("letters123") == nil)
    }

    @Test func confirmPasswordMustMatch() {
        #expect(AuthValidator.confirmPasswordError("abc12345", "") != nil)
        #expect(AuthValidator.confirmPasswordError("abc12345", "abc12346") != nil)
        #expect(AuthValidator.confirmPasswordError("abc12345", "abc12345") == nil)
    }

    @Test func passwordStrengthIncreasesWithComplexity() {
        #expect(AuthValidator.strength(of: "") == .empty)
        #expect(AuthValidator.strength(of: "abc") == .weak)
        #expect(AuthValidator.strength(of: "Abcdefgh1") == .good)
        #expect(AuthValidator.strength(of: "Abcdefgh1234!") == .strong)
    }
}
