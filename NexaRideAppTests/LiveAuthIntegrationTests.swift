//
//  LiveAuthIntegrationTests.swift
//  NexaRideAppTests
//
//  End-to-end auth flow against a locally running NexaRide backend (http://localhost:8080)
//  started with EMAIL_STATIC_OTP=123456. Skipped automatically when the server isn't reachable.
//  Creates one throwaway `ios-test-…@example.com` account and deletes it at the end.
//

import Foundation
import Testing
@testable import NexaRideApp

private let liveBaseURL = URL(string: "http://localhost:8080/api/v1")!

private func backendIsReachable() async -> Bool {
    var request = URLRequest(url: URL(string: "http://localhost:8080/ready")!)
    request.timeoutInterval = 3
    guard let (_, response) = try? await URLSession.shared.data(for: request) else { return false }
    return (response as? HTTPURLResponse)?.statusCode == 200
}

@MainActor
@Suite(.serialized)
struct LiveAuthIntegrationTests {

    @Test(.timeLimit(.minutes(1)))
    func fullAuthLifecycleAgainstLocalBackend() async throws {
        guard await backendIsReachable() else {
            print("⚠️ Live backend not reachable at localhost:8080 — skipping live auth test.")
            return
        }

        let tokenManager = TokenManager(keychain: InMemoryKeychain())
        let client = APIClient(baseURL: liveBaseURL, tokenManager: tokenManager)
        let auth = AuthRepositoryImpl(apiClient: client, tokenManager: tokenManager, mediaBaseURL: URL(string: "http://localhost:8080/"))
        let account = RemoteAccountRepository(api: client)

        let email = "ios-test-\(Int(Date.now.timeIntervalSince1970))@example.com"
        let password = "Secret123"
        let newPassword = "NewSecret456"

        // 1. Validation errors come back per field.
        do {
            _ = try await auth.register(RegistrationDetails(fullName: "T", email: "not-an-email", phone: nil, password: "weak", acceptedTerms: false))
            Issue.record("Invalid registration should fail")
        } catch let APIError.validationFailed(_, fieldErrors, _) {
            #expect(fieldErrors["email"] != nil)
            #expect(fieldErrors["full_name"] != nil)
        }

        // 2. Register → pending verification, no tokens yet.
        let pending = try await auth.register(RegistrationDetails(
            fullName: "iOS Test", email: email, phone: "+9779841000099", password: password, acceptedTerms: true
        ))
        #expect(pending.email == email)
        #expect(pending.devCode == "123456", "server should be in static OTP mode")
        #expect(!tokenManager.hasSession)

        // 3. Duplicate email is rejected.
        await #expect(throws: APIError.self) {
            _ = try await auth.register(RegistrationDetails(fullName: "iOS Test", email: email, phone: nil, password: password, acceptedTerms: true))
        }

        // 4. Login before verification → EMAIL_NOT_VERIFIED (the app routes to the verify screen).
        do {
            _ = try await auth.login(email: email, password: password)
            Issue.record("Unverified login should fail")
        } catch let error as APIError {
            #expect(error.code == APIErrorCode.emailNotVerified)
        }

        // 5. Wrong OTP → INVALID_OTP.
        do {
            _ = try await auth.verifyEmail(pending, code: "000000")
            Issue.record("Wrong OTP should fail")
        } catch let error as APIError {
            #expect(error.code == APIErrorCode.invalidOTP)
        }

        // 6. Correct OTP signs in and saves the phone captured at registration.
        let verified = try await auth.verifyEmail(pending, code: pending.devCode ?? "123456")
        #expect(verified.email == email)
        #expect(verified.isVerified)
        #expect(verified.phone == "+9779841000099")
        #expect(tokenManager.hasSession)

        // 7. Authenticated profile fetch.
        let me = try await auth.fetchCurrentUser()
        #expect(me.id == verified.id)
        #expect(me.roles == [.customer])

        // 8. An invalid access token is transparently refreshed (with rotation) and the request retried.
        let original = try #require(tokenManager.tokens)
        try tokenManager.save(AuthTokens(accessToken: "invalid", refreshToken: original.refreshToken, accessTokenExpiresAt: nil))
        let afterRefresh = try await auth.fetchCurrentUser()
        #expect(afterRefresh.id == verified.id)
        #expect(tokenManager.tokens?.refreshToken != original.refreshToken, "refresh token should rotate")

        // 9. Profile update.
        let renamed = try await account.updateProfile(fullName: "iOS Tester", phone: "9841000098")
        #expect(renamed.fullName == "iOS Tester")

        // 10. Change password: wrong current is rejected, correct one succeeds.
        await #expect(throws: APIError.self) {
            try await account.changePassword(current: "Wrong1234", new: newPassword)
        }
        try await account.changePassword(current: password, new: newPassword)

        // 11. Logout revokes the session server-side.
        let revokedAccessToken = try #require(tokenManager.tokens?.accessToken)
        await auth.logout()
        #expect(!tokenManager.hasSession)
        var probe = URLRequest(url: liveBaseURL.appending(path: "/users/me"))
        probe.setValue("Bearer \(revokedAccessToken)", forHTTPHeaderField: "Authorization")
        let (_, probeResponse) = try await URLSession.shared.data(for: probe)
        #expect((probeResponse as? HTTPURLResponse)?.statusCode == 401)

        // 12. Old password no longer works; the new one does. Error message comes from the backend.
        await #expect(throws: APIError.unauthorized(message: "Invalid email or password")) {
            _ = try await auth.login(email: email, password: password)
        }
        let relogged = try await auth.login(email: email, password: newPassword)
        #expect(relogged.fullName == "iOS Tester")

        // 13. Forgot password always succeeds (no account enumeration); a bad reset token is rejected.
        try await auth.requestPasswordReset(email: email)
        do {
            try await auth.resetPassword(token: "not-a-real-token", newPassword: "Another789")
            Issue.record("Bad reset token should fail")
        } catch let error as APIError {
            #expect(error.errorDescription == "Invalid or expired password reset token")
        }

        // 14. Cleanup: delete the account, which revokes the session.
        try await account.deleteAccount(password: newPassword)
        await #expect(throws: APIError.self) {
            _ = try await auth.fetchCurrentUser()
        }
    }
}
