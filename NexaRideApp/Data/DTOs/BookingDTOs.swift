//
//  BookingDTOs.swift
//  NexaRideApp
//
//  Wire models for bookings, quotes, payments, and reviews, matching the Go backend
//  (internal/bookings/bookings.go, internal/bookings/pricing.go, internal/payments/payments.go).
//  All amounts on the wire are whole NPR.
//

import Foundation

// MARK: - Requests

nonisolated struct QuoteRequestDTO: Encodable {
    let vehicleId: String
    /// RFC 3339; the backend interprets dates in Nepal time.
    let pickupAt: String
    let returnAt: String

    init(vehicleId: UUID, pickupAt: Date, returnAt: Date) {
        self.vehicleId = vehicleId.apiValue
        self.pickupAt = pickupAt.ISO8601Format()
        self.returnAt = returnAt.ISO8601Format()
    }
}

nonisolated struct CreateBookingRequestDTO: Encodable {
    let vehicleId: String
    let pickupAt: String
    let returnAt: String
    let pickupLocation: String?
    let note: String?

    init(_ draft: BookingDraft) {
        vehicleId = draft.vehicleId.apiValue
        pickupAt = draft.startDate.ISO8601Format()
        returnAt = draft.endDate.ISO8601Format()
        // The backend requires 3+ characters and defaults to the vehicle's location when omitted.
        pickupLocation = draft.pickupLocation.count >= 3 ? draft.pickupLocation : nil
        note = draft.notes
    }
}

nonisolated struct ReasonRequestDTO: Encodable {
    let reason: String?
}

nonisolated struct CreateReviewRequestDTO: Encodable {
    let bookingId: String
    let rating: Int
    let comment: String
}

nonisolated struct InitiatePaymentRequestDTO: Encodable {
    let bookingId: String
    let provider: String
}

nonisolated struct VerifyPaymentRequestDTO: Encodable {
    let paymentId: String
}

nonisolated extension UUID {
    /// Lowercase form expected by the backend's `uuid` validators (Swift's default is uppercase).
    var apiValue: String { uuidString.lowercased() }
}

// MARK: - Responses

nonisolated struct QuoteResponseDTO: Decodable {
    nonisolated struct Policy: Decodable {
        let freeCancellationHours: Int
        let lateCancelRefundPercent: Int
    }

    let vehicleId: UUID
    let pickupAt: Date
    let returnAt: Date
    let available: Bool
    let rentalDays: Int
    let baseAmount: Int
    let extraFees: Int
    let discountAmount: Int
    let serviceFee: Int
    let taxAmount: Int
    let totalAmount: Int
    let cancellationPolicy: Policy

    func toDomain() -> BookingQuote {
        BookingQuote(
            vehicleId: vehicleId,
            startDate: pickupAt,
            endDate: returnAt,
            isAvailable: available,
            durationDescription: rentalDays == 1 ? "1 day" : "\(rentalDays) days",
            basePrice: .npr(baseAmount),
            fees: .npr(serviceFee + extraFees),
            taxes: .npr(taxAmount),
            deposit: .zero,
            discount: .npr(abs(discountAmount)),
            total: .npr(totalAmount),
            cancellationTerms: "Free cancellation up to \(cancellationPolicy.freeCancellationHours) hours before pickup. "
                + "After that, \(cancellationPolicy.lateCancelRefundPercent)% of the rental is refunded."
        )
    }
}

nonisolated struct BookingDTO: Decodable {
    nonisolated struct VehicleRef: Decodable {
        let id: UUID
        let name: String
        let brand: String
        let model: String
        let registrationNumber: String?
        let location: String
        let city: String
        let imageUrl: String?
    }

    nonisolated struct CustomerRef: Decodable {
        let fullName: String
        let phone: String?
    }

    nonisolated struct ProviderRef: Decodable {
        let id: UUID
        let businessName: String
    }

    let id: UUID
    let code: String
    let status: String
    let paymentStatus: String
    let vehicle: VehicleRef
    let customer: CustomerRef?
    let provider: ProviderRef?
    let pickupAt: Date
    let returnAt: Date
    let pickupLocation: String
    let note: String?
    let pricePerDay: Int
    let totalAmount: Int
    /// Provider / admin views only: what the provider receives.
    let providerPayout: Int?
    let reviewed: Bool
    let actions: [String]?
    let createdAt: Date

    /// - Parameter asProvider: include the customer's details (provider views only).
    func toDomain(mediaBaseURL: URL?, asProvider: Bool) -> Booking {
        let location = PickupLocation(name: pickupLocation, city: vehicle.city, latitude: 0, longitude: 0)
        let summary = Vehicle(
            id: vehicle.id, brand: vehicle.brand, model: vehicle.model, year: 0,
            type: .car, description: "", price: .npr(pricePerDay), pricingUnit: .day,
            transmission: .manual, fuelType: .petrol, seats: 0, location: location,
            rating: 0, reviewCount: 0,
            imageURLs: [vehicle.imageUrl].compactMap { $0 }.compactMap { MediaURL.resolve($0, base: mediaBaseURL) },
            isAvailable: true,
            provider: ProviderSummary(
                id: provider?.id ?? UUID(), name: provider?.businessName ?? "", rating: 0,
                totalRentals: 0, isVerified: true, memberSince: createdAt
            ),
            rules: [], requiredDocuments: [], cancellationPolicy: "", deposit: nil, listingStatus: nil,
            registrationNumber: vehicle.registrationNumber
        )

        return Booking(
            id: id,
            reference: code,
            vehicle: summary,
            startDate: pickupAt,
            endDate: returnAt,
            pickupLocation: location,
            status: BookingStatus(rawValue: status) ?? .pending,
            paymentStatus: PaymentStatus(rawValue: paymentStatus) ?? .unpaid,
            total: .npr(totalAmount),
            notes: note,
            createdAt: createdAt,
            hasReview: reviewed,
            refundAmount: nil,
            customerName: asProvider ? customer?.fullName : nil,
            customerPhone: asProvider ? customer?.phone : nil,
            allowedActions: actions.map(Set.init)
        )
    }
}

nonisolated struct PaymentDTO: Decodable {
    nonisolated struct Checkout: Decodable {
        let method: String
        let paymentUrl: String?
    }

    let id: UUID
    let bookingCode: String
    let provider: String
    let amount: Int
    let status: String
    let failureReason: String?
    let checkout: Checkout?
    let createdAt: Date

    func toInitiation(serverBaseURL: URL?) -> PaymentInitiation {
        PaymentInitiation(
            paymentId: id,
            amount: .npr(amount),
            checkoutUrl: checkout?.paymentUrl.flatMap { MediaURL.resolve($0, base: serverBaseURL) }
        )
    }

    func toTransaction() -> PaymentTransaction {
        PaymentTransaction(
            id: id,
            bookingReference: bookingCode,
            method: PaymentMethod(rawValue: provider) ?? .esewa,
            amount: .npr(amount),
            status: Self.status(status),
            createdAt: createdAt
        )
    }

    /// Payment statuses: initiated, pending, successful, failed, cancelled, refunded, partially_refunded.
    private static func status(_ value: String) -> PaymentStatus {
        switch value {
        case "successful": .paid
        case "failed", "cancelled": .failed
        case "refunded": .refunded
        case "partially_refunded": .partiallyRefunded
        default: .pending
        }
    }
}
