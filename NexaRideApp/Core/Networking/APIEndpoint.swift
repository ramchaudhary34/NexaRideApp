import Foundation

/// A description of a single backend request. Feature modules add static factories in extensions.
struct APIEndpoint {
    var path: String
    var method: HTTPMethod = .get
    var queryItems: [URLQueryItem] = []
    var body: (any Encodable)?
    /// Pre-encoded body (e.g. multipart form data). Takes precedence over `body`.
    var rawBody: Data?
    var headers: [String: String] = [:]
    /// When `true`, the APIClient attaches the access token and transparently refreshes it on 401.
    var requiresAuthentication: Bool = true
}

// MARK: - Authentication endpoints (internal/auth/handler.go)

extension APIEndpoint {
    static func login(_ body: LoginRequestDTO) -> APIEndpoint {
        APIEndpoint(path: "/auth/login", method: .post, body: body, requiresAuthentication: false)
    }

    static func register(_ body: RegisterRequestDTO) -> APIEndpoint {
        APIEndpoint(path: "/auth/register", method: .post, body: body, requiresAuthentication: false)
    }

    static func verifyEmail(_ body: VerifyEmailRequestDTO) -> APIEndpoint {
        APIEndpoint(path: "/auth/verify-email", method: .post, body: body, requiresAuthentication: false)
    }

    static func resendVerification(_ body: EmailRequestDTO) -> APIEndpoint {
        APIEndpoint(path: "/auth/resend-verification", method: .post, body: body, requiresAuthentication: false)
    }

    static func refresh(_ body: RefreshTokenRequestDTO) -> APIEndpoint {
        APIEndpoint(path: "/auth/refresh", method: .post, body: body, requiresAuthentication: false)
    }

    /// Revokes the current session (identified by the bearer token).
    static let logout = APIEndpoint(path: "/auth/logout", method: .post)

    static func forgotPassword(_ body: EmailRequestDTO) -> APIEndpoint {
        APIEndpoint(path: "/auth/forgot-password", method: .post, body: body, requiresAuthentication: false)
    }

    static func resetPassword(_ body: ResetPasswordRequestDTO) -> APIEndpoint {
        APIEndpoint(path: "/auth/reset-password", method: .post, body: body, requiresAuthentication: false)
    }

    static func appleSignIn(_ body: AppleSignInRequestDTO) -> APIEndpoint {
        APIEndpoint(path: "/auth/apple", method: .post, body: body, requiresAuthentication: false)
    }

    static func googleSignIn(_ body: GoogleSignInRequestDTO) -> APIEndpoint {
        APIEndpoint(path: "/auth/google", method: .post, body: body, requiresAuthentication: false)
    }

    // MARK: Profile (internal/users/profile.go)

    static let currentUser = APIEndpoint(path: "/users/me")

    static func updateProfile(_ body: UpdateProfileRequestDTO) -> APIEndpoint {
        APIEndpoint(path: "/users/me", method: .patch, body: body)
    }

    static func changePassword(_ body: ChangePasswordRequestDTO) -> APIEndpoint {
        APIEndpoint(path: "/users/me/password", method: .patch, body: body)
    }

    static func deleteAccount(_ body: DeleteAccountRequestDTO) -> APIEndpoint {
        APIEndpoint(path: "/users/me", method: .delete, body: body)
    }
}
