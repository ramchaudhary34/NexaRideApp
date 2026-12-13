//
//  RemoteRepositories.swift
//  NexaRideApp
//
//  Go backend implementations of the feature repositories. Routes follow PRD §19;
//  confirm paths and payloads against the final OpenAPI contract.
//

import Foundation

final class RemoteVehicleRepository: VehicleRepository, FavoritesRepository {
    private let api: APIClientProtocol
    private let mediaBaseURL: URL?

    init(api: APIClientProtocol, mediaBaseURL: URL?) {
        self.api = api
        self.mediaBaseURL = mediaBaseURL
    }

    func categories() async throws -> [VehicleCategory] {
        try await api.request(APIEndpoint(path: "/categories", requiresAuthentication: false), as: [CategoryDTO].self)
            .map { $0.toDomain() }
    }

    /// The backend has no "featured" list; top-rated listings fill that slot.
    func featuredVehicles() async throws -> [Vehicle] {
        var query = VehicleSearchQuery()
        query.sort = .rating
        return try await searchVehicles(query, page: 1, pageSize: 10).items
    }

    func popularVehicles() async throws -> [Vehicle] {
        try await api.request(
            APIEndpoint(path: "/vehicles", queryItems: [URLQueryItem(name: "sort", value: "popular"), URLQueryItem(name: "page_size", value: "10")], requiresAuthentication: false),
            as: PageDTO<VehicleDTO>.self
        ).items.map { $0.toDomain(mediaBaseURL: mediaBaseURL) }
    }

    func searchVehicles(_ query: VehicleSearchQuery, page: Int) async throws -> Page<Vehicle> {
        try await searchVehicles(query, page: page, pageSize: 20)
    }

    private func searchVehicles(_ query: VehicleSearchQuery, page: Int, pageSize: Int) async throws -> Page<Vehicle> {
        let result = try await api.request(
            APIEndpoint(path: "/vehicles", queryItems: query.queryItems(page: page, pageSize: pageSize), requiresAuthentication: false),
            as: PageDTO<VehicleDTO>.self
        )
        return Page(items: result.items.map { $0.toDomain(mediaBaseURL: mediaBaseURL) }, page: result.pagination.page, hasMore: result.hasMore)
    }

    func vehicle(id: UUID) async throws -> Vehicle {
        try await api.request(APIEndpoint(path: "/vehicles/\(id.apiValue)", requiresAuthentication: false), as: VehicleDTO.self)
            .toDomain(mediaBaseURL: mediaBaseURL)
    }

    func reviews(vehicleId: UUID) async throws -> [Review] {
        try await api.request(APIEndpoint(path: "/vehicles/\(vehicleId.apiValue)/reviews", requiresAuthentication: false), as: VehicleReviewsDTO.self)
            .reviews.items.map { $0.toDomain() }
    }

    func favorites() async throws -> [Vehicle] {
        try await api.request(
            APIEndpoint(path: "/favorites", queryItems: [URLQueryItem(name: "page_size", value: "50")]),
            as: PageDTO<FavoriteDTO>.self
        ).items.map { $0.toDomain(mediaBaseURL: mediaBaseURL) }
    }

    func addFavorite(vehicleId: UUID) async throws {
        try await api.send(APIEndpoint(path: "/favorites/\(vehicleId.apiValue)", method: .post))
    }

    func removeFavorite(vehicleId: UUID) async throws {
        try await api.send(APIEndpoint(path: "/favorites/\(vehicleId.apiValue)", method: .delete))
    }
}

final class RemoteBookingRepository: BookingRepository, PaymentRepository {
    private let api: APIClientProtocol
    /// Server root, used for relative media and checkout URLs.
    private let serverBaseURL: URL?

    init(api: APIClientProtocol, serverBaseURL: URL?) {
        self.api = api
        self.serverBaseURL = serverBaseURL
    }

    private func map(_ dto: BookingDTO) -> Booking {
        dto.toDomain(mediaBaseURL: serverBaseURL, asProvider: false)
    }

    func quote(vehicleId: UUID, start: Date, end: Date) async throws -> BookingQuote {
        try await api.request(
            APIEndpoint(
                path: "/bookings/quote",
                method: .post,
                body: QuoteRequestDTO(vehicleId: vehicleId, pickupAt: start, returnAt: end),
                requiresAuthentication: false
            ),
            as: QuoteResponseDTO.self
        ).toDomain()
    }

    func createBooking(_ draft: BookingDraft, idempotencyKey: UUID) async throws -> Booking {
        try await map(api.request(
            APIEndpoint(
                path: "/bookings",
                method: .post,
                body: CreateBookingRequestDTO(draft),
                headers: ["Idempotency-Key": idempotencyKey.uuidString]
            ),
            as: BookingDTO.self
        ))
    }

    func bookings() async throws -> [Booking] {
        try await api.request(
            APIEndpoint(path: "/bookings", queryItems: [URLQueryItem(name: "page_size", value: "50")]),
            as: PageDTO<BookingDTO>.self
        ).items.map(map)
    }

    func booking(id: UUID) async throws -> Booking {
        try await map(api.request(APIEndpoint(path: "/bookings/\(id.apiValue)"), as: BookingDTO.self))
    }

    func cancelBooking(id: UUID) async throws -> Booking {
        try await map(api.request(
            APIEndpoint(path: "/bookings/\(id.apiValue)/cancel", method: .post, body: ReasonRequestDTO(reason: "Cancelled from the iOS app")),
            as: BookingDTO.self
        ))
    }

    func submitReview(bookingId: UUID, rating: Int, comment: String) async throws {
        try await api.send(APIEndpoint(
            path: "/reviews",
            method: .post,
            body: CreateReviewRequestDTO(bookingId: bookingId.apiValue, rating: rating, comment: comment)
        ))
    }

    func initiatePayment(bookingId: UUID, method: PaymentMethod, idempotencyKey: UUID) async throws -> PaymentInitiation {
        // Starting again for the same booking resumes the existing payment on the backend.
        try await api.request(
            APIEndpoint(
                path: "/payments/initiate",
                method: .post,
                body: InitiatePaymentRequestDTO(bookingId: bookingId.apiValue, provider: method.rawValue),
                headers: ["Idempotency-Key": idempotencyKey.uuidString]
            ),
            as: PaymentDTO.self
        ).toInitiation(serverBaseURL: serverBaseURL)
    }

    func verifyPayment(id: UUID) async throws -> PaymentTransaction {
        try await api.request(
            APIEndpoint(path: "/payments/verify", method: .post, body: VerifyPaymentRequestDTO(paymentId: id.apiValue)),
            as: PaymentDTO.self
        ).toTransaction()
    }

    func paymentHistory() async throws -> [PaymentTransaction] {
        try await api.request(
            APIEndpoint(path: "/payments/history", queryItems: [URLQueryItem(name: "page_size", value: "50")]),
            as: PageDTO<PaymentDTO>.self
        ).items.map { $0.toTransaction() }
    }
}

final class RemoteProviderRepository: ProviderRepository {
    private let api: APIClientProtocol
    private let serverBaseURL: URL?
    /// Day → block ID from the last availability fetch, so removed days can be unblocked.
    private var blockIDs: [UUID: [DateComponents: String]] = [:]

    init(api: APIClientProtocol, serverBaseURL: URL?) {
        self.api = api
        self.serverBaseURL = serverBaseURL
    }

    private func vehicle(_ dto: VehicleDTO) -> Vehicle { dto.toDomain(mediaBaseURL: serverBaseURL) }

    func providerProfile() async throws -> ProviderProfile? {
        do {
            return try await api.request(APIEndpoint(path: "/providers/me"), as: ProviderProfileDTO.self).toDomain()
        } catch APIError.notFound {
            return nil // hasn't applied yet
        }
    }

    func register(_ registration: ProviderRegistration) async throws -> ProviderProfile {
        let body = ProviderApplyRequestDTO(
            businessName: registration.businessName,
            contactPhone: registration.phone.filter { !$0.isWhitespace && $0 != "-" },
            contactEmail: registration.email.isEmpty ? nil : registration.email,
            address: registration.address,
            city: registration.city,
            businessRegistrationNumber: registration.panNumber
        )
        return try await api.request(APIEndpoint(path: "/providers/apply", method: .post, body: body), as: ProviderProfileDTO.self).toDomain()
    }

    func dashboard() async throws -> ProviderDashboard {
        try await api.request(APIEndpoint(path: "/providers/me/dashboard"), as: ProviderDashboardDTO.self).toDomain()
    }

    func vehicles() async throws -> [Vehicle] {
        try await api.request(
            APIEndpoint(path: "/providers/me/vehicles", queryItems: [URLQueryItem(name: "page_size", value: "50")]),
            as: PageDTO<VehicleDTO>.self
        ).items.map(vehicle)
    }

    /// Create the draft → upload photos and the registration document → submit for approval.
    func addVehicle(_ draft: VehicleDraft) async throws -> Vehicle {
        let categories = try await api.request(APIEndpoint(path: "/categories", requiresAuthentication: false), as: [CategoryDTO].self)
        guard let category = categories.first(where: { CategorySlug.type(for: $0.slug) == draft.type }) ?? categories.first else {
            throw APIError.validationFailed(message: "No vehicle categories are available yet.", fieldErrors: [:])
        }

        let coordinates = CityCoordinates.of(draft.city)
        let body = CreateVehicleRequestDTO(
            categoryId: category.id,
            name: "\(draft.brand) \(draft.model) \(draft.year)",
            brand: draft.brand,
            model: draft.model,
            manufacturingYear: draft.year,
            registrationNumber: draft.registrationNumber,
            fuelType: draft.fuelType.rawValue,
            transmission: draft.transmission.rawValue,
            seatingCapacity: draft.seats,
            pricePerDay: Int(draft.priceRupees) ?? 0,
            description: draft.description,
            location: draft.pickupLocation,
            city: draft.city,
            latitude: coordinates.latitude,
            longitude: coordinates.longitude
        )
        let created = try await api.request(APIEndpoint(path: "/vehicles", method: .post, body: body), as: VehicleDTO.self)

        if !draft.images.isEmpty {
            var form = MultipartFormData()
            for (index, image) in draft.images.enumerated() {
                form.addFile("images", fileName: "photo\(index).jpg", mimeType: "image/jpeg", data: image)
            }
            try await api.send(APIEndpoint(path: "/vehicles/\(created.id.apiValue)/images", method: .post, rawBody: form.finalized(), headers: ["Content-Type": form.contentType]))
        }
        for (index, document) in draft.documents.enumerated() {
            var form = MultipartFormData()
            // The first upload is the bluebook (registration); extras are treated as insurance.
            form.addField("document_type", value: index == 0 ? "registration" : "insurance")
            form.addFile("file", fileName: "document\(index).jpg", mimeType: "image/jpeg", data: document)
            try await api.send(APIEndpoint(path: "/vehicles/\(created.id.apiValue)/documents", method: .post, rawBody: form.finalized(), headers: ["Content-Type": form.contentType]))
        }

        return vehicle(try await api.request(APIEndpoint(path: "/vehicles/\(created.id.apiValue)/submit", method: .post), as: VehicleDTO.self))
    }

    func setListingActive(vehicleId: UUID, isActive: Bool) async throws -> Vehicle {
        let action = isActive ? "reactivate" : "deactivate"
        return vehicle(try await api.request(APIEndpoint(path: "/vehicles/\(vehicleId.apiValue)/\(action)", method: .post), as: VehicleDTO.self))
    }

    func deleteVehicle(id: UUID) async throws {
        try await api.send(APIEndpoint(path: "/vehicles/\(id.apiValue)", method: .delete))
    }

    func bookingRequests() async throws -> [Booking] {
        try await api.request(
            APIEndpoint(path: "/providers/me/bookings", queryItems: [URLQueryItem(name: "page_size", value: "50")]),
            as: PageDTO<BookingDTO>.self
        ).items.map { $0.toDomain(mediaBaseURL: serverBaseURL, asProvider: true) }
    }

    func acceptBooking(id: UUID) async throws -> Booking {
        try await api.request(APIEndpoint(path: "/bookings/\(id.apiValue)/accept", method: .post), as: BookingDTO.self)
            .toDomain(mediaBaseURL: serverBaseURL, asProvider: true)
    }

    func rejectBooking(id: UUID, reason: String) async throws -> Booking {
        try await api.request(
            APIEndpoint(path: "/bookings/\(id.apiValue)/reject", method: .post, body: ReasonRequestDTO(reason: reason)),
            as: BookingDTO.self
        ).toDomain(mediaBaseURL: serverBaseURL, asProvider: true)
    }

    /// There's no earnings endpoint: totals come from the dashboard, line items from completed bookings.
    func earnings() async throws -> EarningsSummary {
        async let dashboard = api.request(APIEndpoint(path: "/providers/me/dashboard"), as: ProviderDashboardDTO.self)
        async let completed = api.request(
            APIEndpoint(path: "/providers/me/bookings", queryItems: [URLQueryItem(name: "status", value: "completed"), URLQueryItem(name: "page_size", value: "50")]),
            as: PageDTO<BookingDTO>.self
        )
        let totals = try await dashboard
        let bookings = try await completed.items

        return EarningsSummary(
            gross: .zero,
            platformFees: .zero,
            refunds: .zero,
            netPayout: .npr(totals.totalEarnings),
            pendingSettlement: .npr(totals.upcomingEarnings),
            completedSettlement: .npr(totals.totalEarnings),
            transactions: bookings.map { booking in
                EarningTransaction(
                    id: booking.id,
                    bookingReference: booking.code,
                    vehicleName: booking.vehicle.name,
                    gross: .npr(booking.totalAmount),
                    platformFee: .zero,
                    payout: .npr(booking.providerPayout ?? 0),
                    isSettled: true,
                    date: booking.returnAt
                )
            }
        )
    }

    func blockedDates(vehicleId: UUID) async throws -> Set<DateComponents> {
        let availability = try await api.request(APIEndpoint(path: "/vehicles/\(vehicleId.apiValue)/availability"), as: AvailabilityDTO.self)
        var days: [DateComponents: String] = [:]
        for period in availability.unavailablePeriods where period.type == "blocked" {
            guard let id = period.id else { continue }
            for day in Self.days(from: period.startAt, to: period.endAt) { days[day] = id }
        }
        blockIDs[vehicleId] = days
        return Set(days.keys)
    }

    func updateBlockedDates(vehicleId: UUID, dates: Set<DateComponents>) async throws {
        let wanted = Set(dates.map(Self.normalized))
        let existing = blockIDs[vehicleId] ?? [:]

        // Removing any day of a block deletes the whole block, so re-add the days that should stay.
        let blocksToDelete = Set(existing.filter { !wanted.contains($0.key) }.values)
        let daysToAdd = wanted.filter { existing[$0] == nil || blocksToDelete.contains(existing[$0]!) }

        for blockID in blocksToDelete {
            try await api.send(APIEndpoint(path: "/vehicles/\(vehicleId.apiValue)/blocked-dates/\(blockID)", method: .delete))
        }
        for day in daysToAdd.sorted(by: { (DayFormatter.string(from: $0) ?? "") < (DayFormatter.string(from: $1) ?? "") }) {
            guard let value = DayFormatter.string(from: day) else { continue }
            try await api.send(APIEndpoint(
                path: "/vehicles/\(vehicleId.apiValue)/blocked-dates",
                method: .post,
                body: BlockDatesRequestDTO(startAt: value, endAt: value, reason: "Blocked from the iOS app")
            ))
        }
        _ = try await blockedDates(vehicleId: vehicleId)
    }

    private static func normalized(_ components: DateComponents) -> DateComponents {
        DateComponents(calendar: .nepal, year: components.year, month: components.month, day: components.day)
    }

    /// Calendar days (Nepal time) covered by `[start, end)`.
    private static func days(from start: Date, to end: Date) -> [DateComponents] {
        var result: [DateComponents] = []
        var day = Calendar.nepal.startOfDay(for: start)
        while day < end, result.count < 366 {
            result.append(normalized(Calendar.nepal.dateComponents([.year, .month, .day], from: day)))
            guard let next = Calendar.nepal.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return result
    }
}

final class RemoteAccountRepository: NotificationRepository, SupportRepository, ProfileRepository {
    private let api: APIClientProtocol

    init(api: APIClientProtocol) {
        self.api = api
    }

    func notifications() async throws -> [AppNotification] {
        try await api.request(
            APIEndpoint(path: "/notifications", queryItems: [URLQueryItem(name: "page_size", value: "50")]),
            as: NotificationListDTO.self
        ).items.map { $0.toDomain() }
    }

    func markRead(id: UUID) async throws {
        try await api.send(APIEndpoint(path: "/notifications/\(id.apiValue)/read", method: .patch))
    }

    func markAllRead() async throws {
        try await api.send(APIEndpoint(path: "/notifications/read-all", method: .post))
    }

    /// The backend doesn't serve FAQs; they ship with the app.
    func faqs() async throws -> [FAQItem] {
        MockData.faqs
    }

    func tickets() async throws -> [SupportTicket] {
        try await api.request(
            APIEndpoint(path: "/support/tickets", queryItems: [URLQueryItem(name: "page_size", value: "50")]),
            as: PageDTO<SupportTicketDTO>.self
        ).items.map { $0.toDomain() }
    }

    func ticket(id: UUID) async throws -> SupportTicket {
        try await api.request(APIEndpoint(path: "/support/tickets/\(id.apiValue)"), as: SupportTicketDTO.self).toDomain()
    }

    func createTicket(subject: String, category: String, message: String) async throws -> SupportTicket {
        try await api.request(
            APIEndpoint(
                path: "/support/tickets",
                method: .post,
                body: CreateTicketRequestDTO(category: SupportTicketDTO.category(for: category), subject: subject, message: message)
            ),
            as: SupportTicketDTO.self
        ).toDomain()
    }

    func updateProfile(fullName: String, phone: String) async throws -> User {
        let normalizedPhone = phone.filter { !$0.isWhitespace && $0 != "-" }
        return try await api.request(
            .updateProfile(UpdateProfileRequestDTO(fullName: fullName, phone: normalizedPhone)),
            as: UserDTO.self
        ).toDomain()
    }

    func changePassword(current: String, new: String) async throws {
        try await api.send(.changePassword(ChangePasswordRequestDTO(currentPassword: current, newPassword: new)))
    }

    func deleteAccount(password: String) async throws {
        try await api.send(.deleteAccount(DeleteAccountRequestDTO(password: password, reason: nil)))
    }
}

/// Converts calendar days to/from "yyyy-MM-dd" in Nepal time.
nonisolated enum DayFormatter {
    static func string(from components: DateComponents) -> String? {
        guard let year = components.year, let month = components.month, let day = components.day else { return nil }
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    static func components(from string: String) -> DateComponents? {
        let parts = string.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return DateComponents(calendar: .nepal, year: parts[0], month: parts[1], day: parts[2])
    }
}
