//
//  MockData.swift
//  NexaRideApp
//
//  Realistic sample data for previews and demo mode. Not used by the production backend path.
//

import Foundation

enum MockData {
    static let day: TimeInterval = 86_400

    static let provider = ProviderSummary(
        id: UUID(), name: "Himalayan Wheels", rating: 4.8, totalRentals: 312, isVerified: true,
        memberSince: Date(timeIntervalSinceNow: -400 * day)
    )

    static let thamel = PickupLocation(name: "Thamel Chowk", city: "Kathmandu", latitude: 27.7154, longitude: 85.3123)
    static let lakeside = PickupLocation(name: "Lakeside Road", city: "Pokhara", latitude: 28.2096, longitude: 83.9586)
    static let jawalakhel = PickupLocation(name: "Jawalakhel", city: "Lalitpur", latitude: 27.6727, longitude: 85.3144)

    static let rules = [
        "Valid driving license required at pickup",
        "No smoking inside the vehicle",
        "Return with the same fuel level",
        "Maximum 250 km per day"
    ]

    static let documents = ["Citizenship or passport", "Valid driving license"]
    static let cancellation = "Free cancellation up to 24 hours before pickup. 50% refund within 24 hours."

    private static func vehicle(
        _ brand: String, _ model: String, _ type: VehicleType, price: Int, unit: PricingUnit = .day,
        transmission: Transmission = .manual, fuel: FuelType = .petrol, seats: Int,
        location: PickupLocation = thamel, rating: Double, reviews: Int, available: Bool = true,
        status: ListingStatus? = nil, deposit: Int? = 5_000
    ) -> Vehicle {
        Vehicle(
            id: UUID(), brand: brand, model: model, year: 2023, type: type,
            description: "Well-maintained \(brand) \(model), serviced regularly and perfect for city rides and weekend trips across Nepal.",
            price: .npr(price), pricingUnit: unit, transmission: transmission, fuelType: fuel, seats: seats,
            location: location, rating: rating, reviewCount: reviews, imageURLs: [], isAvailable: available,
            provider: provider, rules: rules, requiredDocuments: documents, cancellationPolicy: cancellation,
            deposit: deposit.map(Money.npr), listingStatus: status, registrationNumber: "BA 2 PA 4521"
        )
    }

    static let vehicles: [Vehicle] = [
        vehicle("Hyundai", "Creta", .suv, price: 7_500, transmission: .automatic, fuel: .diesel, seats: 5, rating: 4.9, reviews: 128, status: .approved),
        vehicle("Suzuki", "Swift", .car, price: 4_500, seats: 5, rating: 4.7, reviews: 96, status: .approved),
        vehicle("Royal Enfield", "Classic 350", .motorcycle, price: 2_500, seats: 2, location: lakeside, rating: 4.8, reviews: 210, status: .approved, deposit: 3_000),
        vehicle("Honda", "Dio", .scooter, price: 1_200, seats: 2, location: jawalakhel, rating: 4.6, reviews: 54, status: .pending, deposit: nil),
        vehicle("Mahindra", "Scorpio", .suv, price: 9_000, fuel: .diesel, seats: 7, location: lakeside, rating: 4.7, reviews: 77),
        vehicle("BYD", "Atto 3", .car, price: 8_500, transmission: .automatic, fuel: .electric, seats: 5, rating: 4.9, reviews: 41),
        vehicle("Toyota", "Hiace", .van, price: 12_000, fuel: .diesel, seats: 14, rating: 4.5, reviews: 33, available: false),
        vehicle("Yamaha", "FZ V3", .motorcycle, price: 1_800, seats: 2, rating: 4.4, reviews: 65),
        vehicle("TVS", "Ntorq", .scooter, price: 300, unit: .hour, seats: 2, location: jawalakhel, rating: 4.5, reviews: 18, deposit: nil)
    ]

    static let categories: [VehicleCategory] = VehicleType.allCases.filter { $0 != .other }.map { type in
        VehicleCategory(id: type.rawValue, name: type.title, type: type, vehicleCount: vehicles.filter { $0.type == type }.count * 12)
    }

    static let reviews: [Review] = [
        Review(id: UUID(), authorName: "Aarav S.", rating: 5, comment: "Super clean car and the pickup was quick. Would rent again!", createdAt: Date(timeIntervalSinceNow: -3 * day)),
        Review(id: UUID(), authorName: "Pooja K.", rating: 4, comment: "Smooth ride to Nagarkot. Provider was very helpful.", createdAt: Date(timeIntervalSinceNow: -12 * day)),
        Review(id: UUID(), authorName: "Bikash T.", rating: 5, comment: "Great value for money. Fuel efficient and comfortable.", createdAt: Date(timeIntervalSinceNow: -30 * day))
    ]

    static let user = User(
        id: UUID(), fullName: "Ram Tharu", email: "ram@nexaride.com", phone: "9812345678",
        avatarURL: nil, isVerified: true, roles: [.customer, .provider]
    )

    static func booking(_ vehicle: Vehicle, status: BookingStatus, payment: PaymentStatus, startOffset: Double, days: Double, customer: String? = nil) -> Booking {
        let start = Date(timeIntervalSinceNow: startOffset * day)
        return Booking(
            id: UUID(), reference: "NR-\(Int.random(in: 10_000...99_999))", vehicle: vehicle,
            startDate: start, endDate: start.addingTimeInterval(days * day), pickupLocation: vehicle.location,
            status: status, payment: payment, total: Money(minorUnits: vehicle.price.minorUnits * Int(days) + 50_000),
            customerName: customer
        )
    }

    static let bookings: [Booking] = [
        booking(vehicles[0], status: .awaitingPayment, payment: .unpaid, startOffset: 3, days: 2),
        booking(vehicles[2], status: .confirmed, payment: .paid, startOffset: 8, days: 3),
        booking(vehicles[1], status: .active, payment: .paid, startOffset: -1, days: 3),
        booking(vehicles[5], status: .pending, payment: .unpaid, startOffset: 12, days: 1),
        booking(vehicles[3], status: .completed, payment: .paid, startOffset: -20, days: 2),
        booking(vehicles[4], status: .cancelled, payment: .refunded, startOffset: -6, days: 2)
    ]

    static let requests: [Booking] = [
        booking(vehicles[0], status: .pending, payment: .unpaid, startOffset: 4, days: 2, customer: "Sita Gurung"),
        booking(vehicles[1], status: .pending, payment: .unpaid, startOffset: 6, days: 1, customer: "Anil Shrestha"),
        booking(vehicles[2], status: .confirmed, payment: .paid, startOffset: 2, days: 3, customer: "Maya Rai"),
        booking(vehicles[3], status: .completed, payment: .paid, startOffset: -9, days: 2, customer: "Hari Thapa")
    ]

    static let notifications: [AppNotification] = [
        AppNotification(id: UUID(), kind: .booking, title: "Booking accepted", body: "Himalayan Wheels accepted your Hyundai Creta booking. Complete payment to confirm.", createdAt: Date(timeIntervalSinceNow: -1_800), isRead: false),
        AppNotification(id: UUID(), kind: .reminder, title: "Rental starts tomorrow", body: "Your Royal Enfield pickup is at Lakeside Road, 10:00 AM.", createdAt: Date(timeIntervalSinceNow: -7_200), isRead: false),
        AppNotification(id: UUID(), kind: .payment, title: "Payment successful", body: "NPR 9,500 paid via Khalti.", createdAt: Date(timeIntervalSinceNow: -2 * day), isRead: true),
        AppNotification(id: UUID(), kind: .promotion, title: "Dashain offer 🎉", body: "Get 15% off on SUVs this festive season.", createdAt: Date(timeIntervalSinceNow: -4 * day), isRead: true)
    ]

    static let faqs: [FAQItem] = [
        FAQItem(id: UUID(), question: "What documents do I need?", answer: "A valid driving license and citizenship or passport. Some providers may ask for additional documents."),
        FAQItem(id: UUID(), question: "When do I pay?", answer: "After the provider accepts your request, you'll be asked to pay via eSewa or Khalti to confirm the booking."),
        FAQItem(id: UUID(), question: "How do refunds work?", answer: "Refunds follow the vehicle's cancellation policy and are returned to your original payment method within 5–7 working days."),
        FAQItem(id: UUID(), question: "Is fuel included?", answer: "Fuel isn't included. Return the vehicle with the same fuel level as pickup.")
    ]

    static let tickets: [SupportTicket] = [
        SupportTicket(
            id: UUID(), subject: "Refund for cancelled booking", category: "Payments", status: .answered,
            createdAt: Date(timeIntervalSinceNow: -3 * day),
            messages: [
                TicketMessage(id: UUID(), author: "You", body: "I cancelled my Scorpio booking. When will I get my refund?", isFromSupport: false, createdAt: Date(timeIntervalSinceNow: -3 * day)),
                TicketMessage(id: UUID(), author: "NexaRide Support", body: "Hi Ram, your refund of NPR 18,500 has been initiated and should arrive within 5 working days.", isFromSupport: true, createdAt: Date(timeIntervalSinceNow: -2 * day))
            ]
        )
    ]

    static let dashboard = ProviderDashboard(
        totalVehicles: 4, activeListings: 3, pendingRequests: 2, acceptedBookings: 5, completedRentals: 48,
        earningsThisMonth: .npr(86_400),
        recentActivity: [
            ActivityItem(id: UUID(), title: "New booking request", subtitle: "Sita Gurung · Hyundai Creta", symbol: "tray.and.arrow.down.fill", date: Date(timeIntervalSinceNow: -3_600)),
            ActivityItem(id: UUID(), title: "Payment received", subtitle: "NPR 7,500 · Royal Enfield", symbol: "banknote.fill", date: Date(timeIntervalSinceNow: -5 * 3_600)),
            ActivityItem(id: UUID(), title: "Listing approved", subtitle: "Suzuki Swift is now live", symbol: "checkmark.seal.fill", date: Date(timeIntervalSinceNow: -day))
        ]
    )

    static let earnings = EarningsSummary(
        gross: .npr(152_000), platformFees: .npr(15_200), refunds: .npr(4_500), netPayout: .npr(132_300),
        pendingSettlement: .npr(24_800), completedSettlement: .npr(107_500),
        transactions: [
            EarningTransaction(id: UUID(), bookingReference: "NR-48213", vehicleName: "Hyundai Creta", gross: .npr(15_000), platformFee: .npr(1_500), payout: .npr(13_500), isSettled: false, date: Date(timeIntervalSinceNow: -2 * day)),
            EarningTransaction(id: UUID(), bookingReference: "NR-47120", vehicleName: "Royal Enfield Classic 350", gross: .npr(7_500), platformFee: .npr(750), payout: .npr(6_750), isSettled: true, date: Date(timeIntervalSinceNow: -6 * day)),
            EarningTransaction(id: UUID(), bookingReference: "NR-46002", vehicleName: "Suzuki Swift", gross: .npr(9_000), platformFee: .npr(900), payout: .npr(8_100), isSettled: true, date: Date(timeIntervalSinceNow: -11 * day))
        ]
    )
}

private extension Booking {
    init(id: UUID, reference: String, vehicle: Vehicle, startDate: Date, endDate: Date, pickupLocation: PickupLocation,
         status: BookingStatus, payment: PaymentStatus, total: Money, customerName: String?) {
        self.init(
            id: id, reference: reference, vehicle: vehicle, startDate: startDate, endDate: endDate,
            pickupLocation: pickupLocation, status: status, paymentStatus: payment, total: total, notes: nil,
            createdAt: startDate.addingTimeInterval(-5 * MockData.day), hasReview: false,
            refundAmount: status == .cancelled ? total : nil, customerName: customerName,
            customerPhone: customerName == nil ? nil : "98XXXXXX21"
        )
    }
}
