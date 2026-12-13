//
//  FeatureAPITests.swift
//  NexaRideAppTests
//
//  Verifies the feature repositories against payloads shaped like the Go backend's responses
//  (internal/vehicles, bookings, payments, providers, notifications, support).
//

import Foundation
import Testing
@testable import NexaRideApp

private enum FeatureFixtures {
    static let vehicleID = "8a1d6a0e-3c1f-4c4e-9a0b-1f2e3d4c5b6a"
    static let bookingID = "b7f2e3d4-1a2b-4c3d-8e9f-0a1b2c3d4e5f"
    static let paymentID = "c1d2e3f4-a5b6-4c7d-8e9f-0a1b2c3d4e5f"

    static let vehicle = """
    {"id":"\(vehicleID)","name":"Toyota Yaris 2023","brand":"Toyota","model":"Yaris","manufacturing_year":2022,\
    "category":{"id":"11111111-1111-4111-8111-111111111111","name":"Cars","slug":"cars"},\
    "provider":{"id":"22222222-2222-4222-8222-222222222222","business_name":"Hari Rentals"},\
    "fuel_type":"petrol","transmission":"automatic","seating_capacity":5,"price_per_day":6500,"currency":"NPR",\
    "description":"Clean city car","location":"Thamel Marg","city":"Kathmandu","latitude":27.71,"longitude":85.31,\
    "main_image_url":"/media/vehicles/main.jpg","images":[{"id":"i2","url":"/media/vehicles/2.jpg","is_primary":false,"sort_order":2},\
    {"id":"i1","url":"/media/vehicles/main.jpg","is_primary":true,"sort_order":1}],"rating_avg":4.5,"rating_count":12,\
    "available_from":null,"available_until":null,"created_at":"2026-12-01T10:00:00.123456+05:45"}
    """

    static func envelope(_ data: String) -> String { #"{"success":true,"message":"ok","data":"# + data + "}" }
    static func page(_ items: String, page: Int = 1, totalPages: Int = 1) -> String {
        envelope(#"{"items":["# + items + #"],"pagination":{"page":\#(page),"page_size":20,"total":1,"total_pages":\#(totalPages)}}"#)
    }

    static let booking = """
    {"id":"\(bookingID)","code":"NR-7Q2K","status":"awaiting_payment","payment_status":"unpaid",\
    "vehicle":{"id":"\(vehicleID)","name":"Toyota Yaris 2023","brand":"Toyota","model":"Yaris","registration_number":"BA 1 PA 1234",\
    "location":"Thamel Marg","city":"Kathmandu","image_url":"/media/vehicles/main.jpg"},\
    "customer":{"id":"c","full_name":"Sita Sharma","phone":"+9779841000001"},\
    "provider":{"id":"22222222-2222-4222-8222-222222222222","business_name":"Hari Rentals"},\
    "pickup_at":"2026-12-20T10:00:00+05:45","return_at":"2026-12-22T10:00:00+05:45","pickup_location":"Thamel Chowk, Kathmandu",\
    "return_location":"Thamel Chowk, Kathmandu","note":"Need a child seat","rental_days":2,"price_per_day":6500,"base_amount":13000,\
    "extra_fees":0,"discount_amount":0,"service_fee":650,"tax_amount":1690,"total_amount":15340,"provider_payout":13000,"currency":"NPR",\
    "status_reason":null,"response_due_at":"2026-12-11T10:00:00+05:45","payment_due_at":"2026-12-12T10:00:00+05:45",\
    "reviewed":false,"actions":["pay","cancel"],"created_at":"2026-12-10T10:00:00+05:45"}
    """
}

@MainActor
@Suite(.serialized)
struct FeatureAPITests {
    let client: APIClient
    let tokenManager = TokenManager(keychain: InMemoryKeychain())
    let stub = StubServer(host: "feature.stub")
    /// Media base used to resolve relative image / checkout paths.
    let server = URL(string: "http://localhost:8080/")!

    init() throws {
        client = APIClient(baseURL: stub.baseURL, tokenManager: tokenManager, session: stub.makeSession())
        try tokenManager.save(AuthTokens(accessToken: "at", refreshToken: "rt", accessTokenExpiresAt: nil))
    }

    private func reply(_ body: String, status: Int = 200) {
        stub.handler = { _, _ in .init(status: status, body: body) }
    }

    private var lastQuery: [String: String] {
        let items = stub.requests.last.flatMap { URLComponents(url: $0.request.url!, resolvingAgainstBaseURL: false)?.queryItems } ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }

    private func body(_ index: Int = 0) -> [String: Any] {
        (stub.requests[index].body.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]) ?? [:]
    }

    @Test func searchMapsQueryAndVehiclePayload() async throws {
        reply(FeatureFixtures.page(FeatureFixtures.vehicle, totalPages: 3))
        let repository = RemoteVehicleRepository(api: client, mediaBaseURL: server)
        var query = VehicleSearchQuery()
        query.city = "Kathmandu"
        query.type = .car
        query.maxPricePerDay = 7000
        query.fuelType = .petrol
        query.sort = .priceLowToHigh

        let page = try await repository.searchVehicles(query, page: 1)

        #expect(lastQuery["category"] == "cars")
        #expect(lastQuery["max_price"] == "7000", "prices are whole rupees")
        #expect(lastQuery["fuel_type"] == "petrol")
        #expect(lastQuery["sort"] == "price_asc")
        #expect(page.hasMore)
        let vehicle = try #require(page.items.first)
        #expect(vehicle.name == "Toyota Yaris")
        #expect(vehicle.type == .car)
        #expect(vehicle.price == .npr(6500))
        #expect(vehicle.price.formatted == "NPR 6,500")
        #expect(vehicle.transmission == .automatic)
        #expect(vehicle.rating == 4.5)
        #expect(vehicle.provider.name == "Hari Rentals")
        #expect(vehicle.imageURLs.first?.absoluteString == "http://localhost:8080/media/vehicles/main.jpg", "primary image first, resolved against server root")
    }

    @Test func recommendedSortUsesBackendDefault() async throws {
        reply(FeatureFixtures.page(FeatureFixtures.vehicle))
        _ = try await RemoteVehicleRepository(api: client, mediaBaseURL: server).searchVehicles(VehicleSearchQuery(), page: 1)
        #expect(lastQuery["sort"] == nil)
    }

    @Test func quoteAndCreateBookingUseBackendContract() async throws {
        let quote = """
        {"vehicle_id":"\(FeatureFixtures.vehicleID)","vehicle_name":"Toyota Yaris 2023","pickup_at":"2026-12-20T10:00:00+05:45",\
        "return_at":"2026-12-22T10:00:00+05:45","available":true,"rental_days":2,"price_per_day":6500,"base_amount":13000,\
        "extra_fees":0,"discount_amount":-500,"service_fee":650,"tax_amount":1690,"total_amount":14840,"currency":"NPR","line_items":[],\
        "cancellation_policy":{"free_cancellation_hours":24,"late_cancel_refund_percent":50}}
        """
        stub.handler = { request, _ in
            request.url?.path == "/api/v1/bookings/quote"
                ? .init(status: 200, body: FeatureFixtures.envelope(quote))
                : .init(status: 201, body: FeatureFixtures.envelope(FeatureFixtures.booking))
        }
        let repository = RemoteBookingRepository(api: client, serverBaseURL: server)
        let start = Date(timeIntervalSince1970: 1_800_000_000)

        let result = try await repository.quote(vehicleId: UUID(uuidString: FeatureFixtures.vehicleID)!, start: start, end: start.addingTimeInterval(172_800))
        #expect(result.total == .npr(14840))
        #expect(result.discount == .npr(500))
        #expect(result.fees == .npr(650))
        #expect(result.durationDescription == "2 days")
        #expect(result.cancellationTerms.contains("24 hours"))
        #expect(body(0)["vehicle_id"] as? String == FeatureFixtures.vehicleID, "backend uuid validators expect lowercase")
        #expect(body(0)["pickup_at"] is String)

        let booking = try await repository.createBooking(
            BookingDraft(vehicleId: UUID(uuidString: FeatureFixtures.vehicleID)!, startDate: start, endDate: start.addingTimeInterval(172_800), pickupLocation: "Thamel Chowk", notes: "Need a child seat"),
            idempotencyKey: UUID()
        )
        #expect(stub.requests[1].request.url?.path == "/api/v1/bookings")
        #expect(body(1)["note"] as? String == "Need a child seat")
        #expect(body(1)["pickup_location"] as? String == "Thamel Chowk")
        #expect(booking.reference == "NR-7Q2K")
        #expect(booking.status == .awaitingPayment)
        #expect(booking.total == .npr(15340))
        #expect(booking.canPay)
        #expect(booking.canCancel)
        #expect(!booking.canReview)
        #expect(booking.customerName == nil, "customers don't see their own name on cards")
    }

    @Test func paymentInitiateAndVerify() async throws {
        let initiated = """
        {"id":"\(FeatureFixtures.paymentID)","booking_id":"\(FeatureFixtures.bookingID)","booking_code":"NR-7Q2K","provider":"esewa",\
        "reference":"ref","amount":15340,"currency":"NPR","status":"initiated","gateway_transaction_id":null,"failure_reason":null,\
        "refunded_amount":0,"checkout":{"method":"redirect","payment_url":"/api/v1/payments/checkout/ref","expires_at":"2026-12-10T11:00:00+05:45"},\
        "verified_at":null,"expires_at":"2026-12-10T11:00:00+05:45","created_at":"2026-12-10T10:30:00+05:45","updated_at":"2026-12-10T10:30:00+05:45"}
        """
        stub.handler = { request, _ in
            request.url?.path == "/api/v1/payments/initiate"
                ? .init(status: 201, body: FeatureFixtures.envelope(initiated))
                : .init(status: 200, body: FeatureFixtures.envelope(initiated.replacingOccurrences(of: #""status":"initiated""#, with: #""status":"successful""#)))
        }
        let repository = RemoteBookingRepository(api: client, serverBaseURL: server)

        let initiation = try await repository.initiatePayment(bookingId: UUID(uuidString: FeatureFixtures.bookingID)!, method: .esewa, idempotencyKey: UUID())
        #expect(body(0)["provider"] as? String == "esewa")
        #expect(body(0)["booking_id"] as? String == FeatureFixtures.bookingID)
        #expect(initiation.amount == .npr(15340))
        #expect(initiation.checkoutUrl?.absoluteString == "http://localhost:8080/api/v1/payments/checkout/ref")

        let transaction = try await repository.verifyPayment(id: initiation.paymentId)
        #expect(stub.requests[1].request.url?.path == "/api/v1/payments/verify")
        #expect(body(1)["payment_id"] as? String == FeatureFixtures.paymentID)
        #expect(transaction.status == .paid)
        #expect(transaction.bookingReference == "NR-7Q2K")
    }

    @Test func providerRequestsDashboardAndActions() async throws {
        let dashboard = """
        {"total_vehicles":3,"active_listings":2,"pending_booking_requests":1,"awaiting_payment":1,"confirmed_bookings":2,\
        "active_rentals":0,"completed_rentals":7,"cancelled_bookings":1,"total_earnings":52000,"upcoming_earnings":13000,"currency":"NPR",\
        "recent_activity":[{"booking_id":"\(FeatureFixtures.bookingID)","code":"NR-7Q2K","vehicle_name":"Toyota Yaris 2023",\
        "from_status":"pending","to_status":"accepted","actor_role":"provider","created_at":"2026-12-10T10:00:00+05:45"}]}
        """
        let pending = FeatureFixtures.booking
            .replacingOccurrences(of: #""status":"awaiting_payment""#, with: #""status":"pending""#)
            .replacingOccurrences(of: #""actions":["pay","cancel"]"#, with: #""actions":["accept","reject","cancel"]"#)
        stub.handler = { request, _ in
            switch request.url?.path {
            case "/api/v1/providers/me/dashboard": .init(status: 200, body: FeatureFixtures.envelope(dashboard))
            case "/api/v1/providers/me/bookings": .init(status: 200, body: FeatureFixtures.page(pending))
            default: .init(status: 200, body: FeatureFixtures.envelope(FeatureFixtures.booking))
            }
        }
        let repository = RemoteProviderRepository(api: client, serverBaseURL: server)

        let summary = try await repository.dashboard()
        #expect(summary.pendingRequests == 1)
        #expect(summary.acceptedBookings == 3)
        #expect(summary.earningsThisMonth == .npr(52000))
        #expect(summary.recentActivity.first?.subtitle == "NR-7Q2K · Toyota Yaris 2023")

        let requests = try await repository.bookingRequests()
        let request = try #require(requests.first)
        #expect(request.canAccept)
        #expect(request.customerName == "Sita Sharma")

        _ = try await repository.rejectBooking(id: request.id, reason: "Vehicle in service")
        let rejectCall = try #require(stub.requests.last)
        #expect(rejectCall.request.url?.path == "/api/v1/bookings/\(FeatureFixtures.bookingID)/reject")
        #expect((try? JSONSerialization.jsonObject(with: rejectCall.body ?? Data()) as? [String: Any])?["reason"] as? String == "Vehicle in service")
    }

    @Test func notificationsAndSupportMapping() async throws {
        let notifications = """
        {"items":[{"id":"\(FeatureFixtures.paymentID)","type":"payment_successful","title":"Payment successful","body":"NPR 15,340 paid",\
        "entity_type":"booking","entity_id":null,"deep_link":"nexaride://bookings/x","is_read":false,"read_at":null,\
        "created_at":"2026-12-10T10:00:00+05:45"}],"pagination":{"page":1,"page_size":50,"total":1,"total_pages":1},"unread_count":1}
        """
        stub.handler = { request, _ in
            switch (request.httpMethod, request.url?.path) {
            case ("GET", "/api/v1/notifications"): .init(status: 200, body: FeatureFixtures.envelope(notifications))
            case ("POST", "/api/v1/support/tickets"):
                .init(status: 201, body: FeatureFixtures.envelope("""
                {"id":"\(FeatureFixtures.paymentID)","user_id":"u","user_name":"Sita","category":"payment","subject":"Refund status",\
                "status":"waiting_for_customer","booking_id":null,"message_count":1,"last_message_preview":"Hi",\
                "messages":[{"id":"\(FeatureFixtures.bookingID)","sender_id":"s","sender_name":"NexaRide Support","sender_role":"support",\
                "body":"Refunds reach eSewa within 3 working days.","attachments":[],"created_at":"2026-12-10T10:00:00+05:45"}],\
                "closed_at":null,"created_at":"2026-12-10T10:00:00+05:45","updated_at":"2026-12-10T10:00:00+05:45"}
                """))
            default: .init(status: 200, body: FeatureFixtures.envelope("{}"))
            }
        }
        let repository = RemoteAccountRepository(api: client)

        let items = try await repository.notifications()
        #expect(items.first?.kind == .payment)
        #expect(items.first?.isRead == false)

        try await repository.markAllRead()
        #expect(stub.requests.last?.request.httpMethod == "POST")
        #expect(stub.requests.last?.request.url?.path == "/api/v1/notifications/read-all")

        let ticket = try await repository.createTicket(subject: "Refund status", category: "Payments", message: "When will my refund arrive?")
        let sent = (try? JSONSerialization.jsonObject(with: stub.requests.last?.body ?? Data()) as? [String: Any]) ?? [:]
        #expect(sent["category"] as? String == "payment")
        #expect(ticket.status == .answered)
        #expect(ticket.messages.first?.isFromSupport == true)
    }
}
