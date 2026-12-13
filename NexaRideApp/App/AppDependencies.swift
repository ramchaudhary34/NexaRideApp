//
//  AppDependencies.swift
//  NexaRideApp
//

import Foundation

/// Composition root. Builds the object graph once and hands repositories / use cases to features.
final class AppDependencies {
    let environment: AppEnvironment
    let tokenManager: TokenManager
    let apiClient: APIClient
    let localStorage: LocalStorageManager
    let authRepository: AuthRepository
    let socialAuth: SocialAuthenticationManager

    let vehicles: VehicleRepository
    let favoritesRepository: FavoritesRepository
    let bookings: BookingRepository
    let payments: PaymentRepository
    let provider: ProviderRepository
    let notifications: NotificationRepository
    let support: SupportRepository
    let profile: ProfileRepository

    /// Shared favorite state so hearts stay in sync across every screen.
    let favorites: FavoritesStore

    init(environment: AppEnvironment = .current) {
        self.environment = environment
        tokenManager = TokenManager(keychain: KeychainManager())
        apiClient = APIClient(baseURL: environment.apiBaseURL, tokenManager: tokenManager)
        localStorage = LocalStorageManager()
        socialAuth = SocialAuthenticationManager()

        if environment.usesMockData {
            let mock = MockBackend()
            authRepository = mock
            vehicles = mock
            favoritesRepository = mock
            bookings = mock
            payments = mock
            provider = mock
            notifications = mock
            support = mock
            profile = mock
        } else {
            // Media paths like `/media/...` are served from the server root, not `/api/v1`.
            let mediaBaseURL = environment.apiBaseURL.deletingLastPathComponent().deletingLastPathComponent()
            authRepository = AuthRepositoryImpl(apiClient: apiClient, tokenManager: tokenManager, mediaBaseURL: mediaBaseURL)
            let vehicleRepository = RemoteVehicleRepository(api: apiClient, mediaBaseURL: mediaBaseURL)
            let bookingRepository = RemoteBookingRepository(api: apiClient, serverBaseURL: mediaBaseURL)
            let accountRepository = RemoteAccountRepository(api: apiClient)
            vehicles = vehicleRepository
            favoritesRepository = vehicleRepository
            bookings = bookingRepository
            payments = bookingRepository
            provider = RemoteProviderRepository(api: apiClient, serverBaseURL: mediaBaseURL)
            notifications = accountRepository
            support = accountRepository
            profile = accountRepository
        }

        favorites = FavoritesStore(repository: favoritesRepository)
    }

    /// Dependencies backed by the in-memory demo backend, for SwiftUI previews.
    static func preview() -> AppDependencies {
        AppDependencies(environment: .mock)
    }

    // MARK: - Auth use cases

    var login: LoginUseCase { LoginUseCase(repository: authRepository) }
    var register: RegisterUseCase { RegisterUseCase(repository: authRepository) }
    var verifyEmail: VerifyEmailUseCase { VerifyEmailUseCase(repository: authRepository) }
    var socialLogin: SocialLoginUseCase { SocialLoginUseCase(repository: authRepository) }
    var passwordReset: PasswordResetUseCase { PasswordResetUseCase(repository: authRepository) }
    var restoreSession: RestoreSessionUseCase { RestoreSessionUseCase(repository: authRepository) }
    var logout: LogoutUseCase { LogoutUseCase(repository: authRepository) }
}
