//
//  MockBackend.swift
//  NexaRideApp
//
//  In-memory stand-in for the Go backend so every screen works in previews and demo mode.
//  It mimics server behavior (pricing, status changes) but is never the production source of truth.
//

import Foundation

final class MockBackend {
    private var vehicles = MockData.vehicles
    private var favoriteIDs: Set<UUID> = [MockData.vehicles[0].id, MockData.vehicles[2].id]
    private var bookingList = MockData.bookings
    private var requestList = MockData.requests
    private var notificationList = MockData.notifications
    private var ticketList = MockData.tickets
    private var providerVehicles = Array(MockData.vehicles.prefix(4))
    private var providerProfileValue: ProviderProfile? = ProviderProfile(
        id: UUID(), businessName: "Himalayan Wheels", verificationStatus: .approved, rejectionReason: nil
    )
    private var blocked: [UUID: Set<DateComponents>] = [:]
    private var pendingPayments: [UUID: (bookingId: UUID, method: PaymentMethod, amount: Money)] = [:]
    private var transactions: [PaymentTransaction] = []
    private var currentUser = MockData.user
    private var isSignedIn = false

    /// Simulated network latency so loading states are visible.
    private func latency(_ seconds: Double = 0.6) async {
        try? await Task.sleep(for: .seconds(seconds))
    }
}

// MARK: - Auth

extension MockBackend: AuthRepository {
    var hasStoredSession: Bool { isSignedIn }

    func login(email: String, password: String) async throws -> User {
        await latency(1)
        isSignedIn = true
        return currentUser
    }

    func register(_ details: RegistrationDetails) async throws -> PendingVerification {
        await latency(1)
        currentUser = User(id: UUID(), fullName: details.fullName, email: details.email, phone: details.phone,
                           avatarURL: nil, isVerified: false, roles: [.customer])
        return PendingVerification(email: details.email, codeExpiresIn: 600, devCode: "123456", phone: details.phone)
    }

    func verifyEmail(_ pending: PendingVerification, code: String) async throws -> User {
        await latency(0.8)
        guard code == "123456" else {
            throw APIError.validationFailed(message: "Invalid or expired verification code", fieldErrors: [:], code: APIErrorCode.invalidOTP)
        }
        currentUser.isVerified = true
        isSignedIn = true
        return currentUser
    }

    func resendVerification(email: String) async throws { await latency() }

    func signInWithApple(_ credential: AppleCredential) async throws -> User {
        await latency()
        isSignedIn = true
        return currentUser
    }

    func signInWithGoogle(idToken: String) async throws -> User {
        await latency()
        isSignedIn = true
        return currentUser
    }

    func requestPasswordReset(email: String) async throws { await latency() }
    func resetPassword(token: String, newPassword: String) async throws { await latency() }
    func fetchCurrentUser() async throws -> User { currentUser }
    func logout() async { isSignedIn = false }
}

// MARK: - Vehicles & favorites

extension MockBackend: VehicleRepository, FavoritesRepository {
    func categories() async throws -> [VehicleCategory] {
        await latency(0.4)
        return MockData.categories
    }

    func featuredVehicles() async throws -> [Vehicle] {
        await latency()
        return vehicles.filter { $0.rating >= 4.7 }
    }

    func popularVehicles() async throws -> [Vehicle] {
        await latency()
        return vehicles.sorted { $0.reviewCount > $1.reviewCount }
    }

    func searchVehicles(_ query: VehicleSearchQuery, page: Int) async throws -> Page<Vehicle> {
        await latency(0.7)
        var results = vehicles.filter { vehicle in
            (query.text.isEmpty || vehicle.name.localizedCaseInsensitiveContains(query.text))
                && (query.city.isEmpty || vehicle.location.city.localizedCaseInsensitiveContains(query.city))
                && (query.type == nil || vehicle.type == query.type)
                && (query.transmission == nil || vehicle.transmission == query.transmission)
                && (query.fuelType == nil || vehicle.fuelType == query.fuelType)
                && (query.minSeats.map { vehicle.seats >= $0 } ?? true)
                && (query.minRating.map { vehicle.rating >= $0 } ?? true)
                && (query.maxPricePerDay.map { vehicle.price <= .npr($0) } ?? true)
                && (!query.availableOnly || vehicle.isAvailable)
        }
        switch query.sort {
        case .recommended: break
        case .priceLowToHigh: results.sort { $0.price < $1.price }
        case .priceHighToLow: results.sort { $0.price > $1.price }
        case .rating: results.sort { $0.rating > $1.rating }
        }
        return Page(items: page == 1 ? results : [], page: page, hasMore: false)
    }

    func vehicle(id: UUID) async throws -> Vehicle {
        await latency(0.3)
        guard let vehicle = (vehicles + providerVehicles).first(where: { $0.id == id }) else { throw APIError.notFound() }
        return vehicle
    }

    func reviews(vehicleId: UUID) async throws -> [Review] {
        await latency(0.5)
        return MockData.reviews
    }

    func favorites() async throws -> [Vehicle] {
        await latency()
        return vehicles.filter { favoriteIDs.contains($0.id) }
    }

    func addFavorite(vehicleId: UUID) async throws {
        await latency(0.2)
        favoriteIDs.insert(vehicleId)
    }

    func removeFavorite(vehicleId: UUID) async throws {
        await latency(0.2)
        favoriteIDs.remove(vehicleId)
    }
}

// MARK: - Bookings & payments

extension MockBackend: BookingRepository, PaymentRepository {
    func quote(vehicleId: UUID, start: Date, end: Date) async throws -> BookingQuote {
        await latency(0.8)
        let vehicle = try await vehicle(id: vehicleId)
        let days = max(1, Int(ceil(end.timeIntervalSince(start) / MockData.day)))
        let units = vehicle.pricingUnit == .hour ? days * 8 : days
        let base = Money(minorUnits: vehicle.price.minorUnits * units)
        let fees = Money.npr(500)
        let taxes = Money(minorUnits: base.minorUnits * 13 / 100)
        let discount = days >= 3 ? Money(minorUnits: base.minorUnits / 10) : .zero
        let deposit = vehicle.deposit ?? .zero
        return BookingQuote(
            vehicleId: vehicleId, startDate: start, endDate: end, isAvailable: vehicle.isAvailable,
            durationDescription: days == 1 ? "1 day" : "\(days) days",
            basePrice: base, fees: fees, taxes: taxes, deposit: deposit, discount: discount,
            total: Money(minorUnits: base.minorUnits + fees.minorUnits + taxes.minorUnits + deposit.minorUnits - discount.minorUnits),
            cancellationTerms: vehicle.cancellationPolicy
        )
    }

    func createBooking(_ draft: BookingDraft, idempotencyKey: UUID) async throws -> Booking {
        let quote = try await quote(vehicleId: draft.vehicleId, start: draft.startDate, end: draft.endDate)
        let vehicle = try await vehicle(id: draft.vehicleId)
        let booking = Booking(
            id: UUID(), reference: "NR-\(Int.random(in: 10_000...99_999))", vehicle: vehicle,
            startDate: draft.startDate, endDate: draft.endDate, pickupLocation: vehicle.location,
            status: .pending, paymentStatus: .unpaid, total: quote.total, notes: draft.notes, createdAt: .now,
            hasReview: false, refundAmount: nil, customerName: nil, customerPhone: nil
        )
        bookingList.insert(booking, at: 0)
        return booking
    }

    func bookings() async throws -> [Booking] {
        await latency()
        return bookingList
    }

    func booking(id: UUID) async throws -> Booking {
        await latency(0.3)
        guard let booking = bookingList.first(where: { $0.id == id }) else { throw APIError.notFound() }
        return booking
    }

    func cancelBooking(id: UUID) async throws -> Booking {
        await latency()
        guard let index = bookingList.firstIndex(where: { $0.id == id }) else { throw APIError.notFound() }
        let wasPaid = bookingList[index].paymentStatus == .paid
        bookingList[index].status = wasPaid ? .refundPending : .cancelled
        bookingList[index].refundAmount = wasPaid ? bookingList[index].total : nil
        return bookingList[index]
    }

    func submitReview(bookingId: UUID, rating: Int, comment: String) async throws {
        await latency()
        if let index = bookingList.firstIndex(where: { $0.id == bookingId }) {
            bookingList[index].hasReview = true
        }
    }

    func initiatePayment(bookingId: UUID, method: PaymentMethod, idempotencyKey: UUID) async throws -> PaymentInitiation {
        await latency()
        guard let booking = bookingList.first(where: { $0.id == bookingId }) else { throw APIError.notFound() }
        let paymentId = UUID()
        pendingPayments[paymentId] = (bookingId, method, booking.total)
        return PaymentInitiation(paymentId: paymentId, amount: booking.total, checkoutUrl: nil)
    }

    func verifyPayment(id: UUID) async throws -> PaymentTransaction {
        await latency(1.2)
        guard let pending = pendingPayments[id],
              let index = bookingList.firstIndex(where: { $0.id == pending.bookingId }) else { throw APIError.notFound() }
        bookingList[index].status = .confirmed
        bookingList[index].paymentStatus = .paid
        let transaction = PaymentTransaction(
            id: id, bookingReference: bookingList[index].reference, method: pending.method,
            amount: pending.amount, status: .paid, createdAt: .now
        )
        transactions.insert(transaction, at: 0)
        return transaction
    }

    func paymentHistory() async throws -> [PaymentTransaction] {
        await latency()
        let history = bookingList.filter { $0.paymentStatus == .paid || $0.paymentStatus == .refunded }.map {
            PaymentTransaction(id: UUID(), bookingReference: $0.reference, method: .khalti, amount: $0.total,
                               status: $0.paymentStatus, createdAt: $0.createdAt)
        }
        return transactions + history
    }
}

// MARK: - Provider

extension MockBackend: ProviderRepository {
    func providerProfile() async throws -> ProviderProfile? {
        await latency(0.3)
        return currentUser.roles.contains(.provider) ? providerProfileValue : nil
    }

    func register(_ registration: ProviderRegistration) async throws -> ProviderProfile {
        await latency(1)
        let profile = ProviderProfile(id: UUID(), businessName: registration.businessName, verificationStatus: .pending, rejectionReason: nil)
        providerProfileValue = profile
        currentUser.roles.insert(.provider)
        return profile
    }

    func dashboard() async throws -> ProviderDashboard {
        await latency()
        return MockData.dashboard
    }

    func vehicles() async throws -> [Vehicle] {
        await latency()
        return providerVehicles
    }

    func addVehicle(_ draft: VehicleDraft) async throws -> Vehicle {
        await latency(1.2)
        let vehicle = Vehicle(
            id: UUID(), brand: draft.brand, model: draft.model, year: draft.year, type: draft.type,
            description: draft.description, price: .npr(Int(draft.priceRupees) ?? 0), pricingUnit: draft.pricingUnit,
            transmission: draft.transmission, fuelType: draft.fuelType, seats: draft.seats,
            location: PickupLocation(name: draft.pickupLocation, city: draft.city, latitude: 27.7, longitude: 85.3),
            rating: 0, reviewCount: 0, imageURLs: [], isAvailable: true, provider: MockData.provider,
            rules: MockData.rules, requiredDocuments: MockData.documents, cancellationPolicy: MockData.cancellation,
            deposit: nil, listingStatus: .pending, registrationNumber: draft.registrationNumber
        )
        providerVehicles.insert(vehicle, at: 0)
        return vehicle
    }

    func setListingActive(vehicleId: UUID, isActive: Bool) async throws -> Vehicle {
        await latency(0.4)
        guard let index = providerVehicles.firstIndex(where: { $0.id == vehicleId }) else { throw APIError.notFound() }
        providerVehicles[index].listingStatus = isActive ? .approved : .inactive
        return providerVehicles[index]
    }

    func deleteVehicle(id: UUID) async throws {
        await latency(0.4)
        providerVehicles.removeAll { $0.id == id }
    }

    func bookingRequests() async throws -> [Booking] {
        await latency()
        return requestList
    }

    func acceptBooking(id: UUID) async throws -> Booking {
        await latency(0.6)
        guard let index = requestList.firstIndex(where: { $0.id == id }) else { throw APIError.notFound() }
        requestList[index].status = .awaitingPayment
        return requestList[index]
    }

    func rejectBooking(id: UUID, reason: String) async throws -> Booking {
        await latency(0.6)
        guard let index = requestList.firstIndex(where: { $0.id == id }) else { throw APIError.notFound() }
        requestList[index].status = .rejected
        return requestList[index]
    }

    func earnings() async throws -> EarningsSummary {
        await latency()
        return MockData.earnings
    }

    func blockedDates(vehicleId: UUID) async throws -> Set<DateComponents> {
        await latency(0.4)
        return blocked[vehicleId] ?? []
    }

    func updateBlockedDates(vehicleId: UUID, dates: Set<DateComponents>) async throws {
        await latency(0.6)
        blocked[vehicleId] = dates
    }
}

// MARK: - Account

extension MockBackend: NotificationRepository, SupportRepository, ProfileRepository {
    func notifications() async throws -> [AppNotification] {
        await latency()
        return notificationList
    }

    func markRead(id: UUID) async throws {
        if let index = notificationList.firstIndex(where: { $0.id == id }) {
            notificationList[index].isRead = true
        }
    }

    func markAllRead() async throws {
        await latency(0.3)
        for index in notificationList.indices { notificationList[index].isRead = true }
    }

    func faqs() async throws -> [FAQItem] {
        await latency(0.4)
        return MockData.faqs
    }

    func tickets() async throws -> [SupportTicket] {
        await latency()
        return ticketList
    }

    func ticket(id: UUID) async throws -> SupportTicket {
        await latency(0.3)
        guard let ticket = ticketList.first(where: { $0.id == id }) else { throw APIError.notFound() }
        return ticket
    }

    func createTicket(subject: String, category: String, message: String) async throws -> SupportTicket {
        await latency(0.8)
        let ticket = SupportTicket(
            id: UUID(), subject: subject, category: category, status: .open, createdAt: .now,
            messages: [TicketMessage(id: UUID(), author: "You", body: message, isFromSupport: false, createdAt: .now)]
        )
        ticketList.insert(ticket, at: 0)
        return ticket
    }

    func updateProfile(fullName: String, phone: String) async throws -> User {
        await latency(0.8)
        currentUser.fullName = fullName
        currentUser.phone = phone
        return currentUser
    }

    func changePassword(current: String, new: String) async throws {
        await latency(0.8)
        if current == new {
            throw APIError.validationFailed(message: nil, fieldErrors: ["new_password": "Choose a password you haven't used before."])
        }
    }

    func deleteAccount(password: String) async throws {
        await latency(1)
        isSignedIn = false
    }
}
