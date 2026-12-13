//
//  Commerce.swift
//  NexaRideApp
//
//  Payments, provider, notification, and support entities.
//

import Foundation

// MARK: - Payments

nonisolated enum PaymentMethod: String, Codable, CaseIterable, Identifiable, Hashable {
    case esewa, khalti

    var id: String { rawValue }
    var title: String { self == .esewa ? "eSewa" : "Khalti" }
    var subtitle: String { self == .esewa ? "Pay with your eSewa wallet" : "Coming soon" }
    /// Gateways the backend currently supports (`POST /payments/initiate` accepts `esewa` only).
    var isAvailable: Bool { self == .esewa }
    /// Brand colors (hex) used for the method tile.
    var brandHex: UInt32 { self == .esewa ? 0x60BB46 : 0x5C2D91 }
}

nonisolated struct PaymentInitiation: Hashable, Codable {
    let paymentId: UUID
    let amount: Money
    /// Hosted checkout for the payment provider. `nil` when the backend completes the flow itself.
    let checkoutUrl: URL?
}

nonisolated struct PaymentTransaction: Identifiable, Hashable, Codable {
    let id: UUID
    let bookingReference: String
    let method: PaymentMethod
    let amount: Money
    let status: PaymentStatus
    let createdAt: Date
}

// MARK: - Provider

nonisolated enum VerificationStatus: String, Codable, Hashable {
    case notSubmitted = "not_submitted", pending, approved, rejected

    var title: String {
        switch self {
        case .notSubmitted: "Not submitted"
        case .pending: "Under review"
        case .approved: "Verified"
        case .rejected: "Action needed"
        }
    }

    var tone: StatusTone {
        switch self {
        case .approved: .success
        case .pending: .warning
        case .rejected: .error
        case .notSubmitted: .neutral
        }
    }
}

nonisolated struct ProviderProfile: Hashable, Codable {
    let id: UUID
    let businessName: String
    let verificationStatus: VerificationStatus
    let rejectionReason: String?
}

nonisolated struct ProviderRegistration: Hashable, Encodable {
    let businessName: String
    let email: String
    let phone: String
    let address: String
    let city: String
    /// PAN / business registration number, for businesses.
    let panNumber: String?
}

nonisolated struct ActivityItem: Identifiable, Hashable, Codable {
    let id: UUID
    let title: String
    let subtitle: String
    let symbol: String
    let date: Date
}

nonisolated struct ProviderDashboard: Hashable, Codable {
    let totalVehicles: Int
    let activeListings: Int
    let pendingRequests: Int
    let acceptedBookings: Int
    let completedRentals: Int
    let earningsThisMonth: Money
    let recentActivity: [ActivityItem]
}

nonisolated struct EarningTransaction: Identifiable, Hashable, Codable {
    let id: UUID
    let bookingReference: String
    let vehicleName: String
    let gross: Money
    let platformFee: Money
    let payout: Money
    let isSettled: Bool
    let date: Date
}

nonisolated struct EarningsSummary: Hashable, Codable {
    let gross: Money
    let platformFees: Money
    let refunds: Money
    let netPayout: Money
    let pendingSettlement: Money
    let completedSettlement: Money
    let transactions: [EarningTransaction]
}

/// Data entered on the Add Vehicle screen. Images are uploaded as multipart parts.
nonisolated struct VehicleDraft: Hashable {
    var type: VehicleType = .car
    var brand = ""
    var model = ""
    var year = Calendar.current.component(.year, from: .now)
    var registrationNumber = ""
    var description = ""
    var transmission: Transmission = .manual
    var fuelType: FuelType = .petrol
    var seats = 4
    var priceRupees = ""
    var pricingUnit: PricingUnit = .day
    var pickupLocation = ""
    var city = "Kathmandu"
    var insuranceProvider = ""
    var images: [Data] = []
    var documents: [Data] = []
}

// MARK: - Notifications

nonisolated enum NotificationKind: String, Codable, Hashable {
    case booking, payment, provider, promotion, reminder

    var symbol: String {
        switch self {
        case .booking: "calendar.badge.checkmark"
        case .payment: "creditcard.fill"
        case .provider: "checkmark.seal.fill"
        case .promotion: "gift.fill"
        case .reminder: "bell.badge.fill"
        }
    }
}

nonisolated struct AppNotification: Identifiable, Hashable, Codable {
    let id: UUID
    let kind: NotificationKind
    let title: String
    let body: String
    let createdAt: Date
    var isRead: Bool
}

// MARK: - Support

nonisolated struct FAQItem: Identifiable, Hashable, Codable {
    let id: UUID
    let question: String
    let answer: String
}

nonisolated enum TicketStatus: String, Codable, Hashable {
    case open, answered, closed

    var tone: StatusTone {
        switch self {
        case .open: .warning
        case .answered: .info
        case .closed: .neutral
        }
    }
}

nonisolated struct TicketMessage: Identifiable, Hashable, Codable {
    let id: UUID
    let author: String
    let body: String
    let isFromSupport: Bool
    let createdAt: Date
}

nonisolated struct SupportTicket: Identifiable, Hashable, Codable {
    let id: UUID
    let subject: String
    let category: String
    var status: TicketStatus
    let createdAt: Date
    var messages: [TicketMessage]
}
