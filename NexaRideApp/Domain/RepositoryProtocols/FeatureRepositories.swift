//
//  FeatureRepositories.swift
//  NexaRideApp
//
//  Data-access contracts for every feature. Implemented by `Remote*Repository`
//  (Go backend) and `MockBackend` (previews / demo mode).
//

import Foundation

@MainActor
protocol VehicleRepository: AnyObject, Sendable {
    func categories() async throws -> [VehicleCategory]
    func featuredVehicles() async throws -> [Vehicle]
    func popularVehicles() async throws -> [Vehicle]
    func searchVehicles(_ query: VehicleSearchQuery, page: Int) async throws -> Page<Vehicle>
    func vehicle(id: UUID) async throws -> Vehicle
    func reviews(vehicleId: UUID) async throws -> [Review]
}

@MainActor
protocol FavoritesRepository: AnyObject, Sendable {
    func favorites() async throws -> [Vehicle]
    func addFavorite(vehicleId: UUID) async throws
    func removeFavorite(vehicleId: UUID) async throws
}

@MainActor
protocol BookingRepository: AnyObject, Sendable {
    func quote(vehicleId: UUID, start: Date, end: Date) async throws -> BookingQuote
    func createBooking(_ draft: BookingDraft, idempotencyKey: UUID) async throws -> Booking
    func bookings() async throws -> [Booking]
    func booking(id: UUID) async throws -> Booking
    func cancelBooking(id: UUID) async throws -> Booking
    func submitReview(bookingId: UUID, rating: Int, comment: String) async throws
}

@MainActor
protocol PaymentRepository: AnyObject, Sendable {
    func initiatePayment(bookingId: UUID, method: PaymentMethod, idempotencyKey: UUID) async throws -> PaymentInitiation
    func verifyPayment(id: UUID) async throws -> PaymentTransaction
    func paymentHistory() async throws -> [PaymentTransaction]
}

@MainActor
protocol ProviderRepository: AnyObject, Sendable {
    func providerProfile() async throws -> ProviderProfile?
    func register(_ registration: ProviderRegistration) async throws -> ProviderProfile
    func dashboard() async throws -> ProviderDashboard
    func vehicles() async throws -> [Vehicle]
    func addVehicle(_ draft: VehicleDraft) async throws -> Vehicle
    func setListingActive(vehicleId: UUID, isActive: Bool) async throws -> Vehicle
    func deleteVehicle(id: UUID) async throws
    func bookingRequests() async throws -> [Booking]
    func acceptBooking(id: UUID) async throws -> Booking
    func rejectBooking(id: UUID, reason: String) async throws -> Booking
    func earnings() async throws -> EarningsSummary
    func blockedDates(vehicleId: UUID) async throws -> Set<DateComponents>
    func updateBlockedDates(vehicleId: UUID, dates: Set<DateComponents>) async throws
}

@MainActor
protocol NotificationRepository: AnyObject, Sendable {
    func notifications() async throws -> [AppNotification]
    func markRead(id: UUID) async throws
    func markAllRead() async throws
}

@MainActor
protocol SupportRepository: AnyObject, Sendable {
    func faqs() async throws -> [FAQItem]
    func tickets() async throws -> [SupportTicket]
    /// A ticket including its conversation.
    func ticket(id: UUID) async throws -> SupportTicket
    func createTicket(subject: String, category: String, message: String) async throws -> SupportTicket
}

@MainActor
protocol ProfileRepository: AnyObject, Sendable {
    func updateProfile(fullName: String, phone: String) async throws -> User
    func changePassword(current: String, new: String) async throws
    func deleteAccount(password: String) async throws
}
