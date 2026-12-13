//
//  Booking.swift
//  NexaRideApp
//

import Foundation

nonisolated enum BookingStatus: String, Codable, Hashable, CaseIterable {
    case pending
    case accepted
    case rejected
    case awaitingPayment = "awaiting_payment"
    case confirmed
    case active
    case completed
    case cancelled
    case refundPending = "refund_pending"
    case refunded
    /// The provider didn't respond, or payment wasn't made in time.
    case expired

    var title: String {
        switch self {
        case .expired: "Expired"
        case .pending: "Pending"
        case .accepted: "Accepted"
        case .rejected: "Rejected"
        case .awaitingPayment: "Awaiting Payment"
        case .confirmed: "Confirmed"
        case .active: "Active"
        case .completed: "Completed"
        case .cancelled: "Cancelled"
        case .refundPending: "Refund Pending"
        case .refunded: "Refunded"
        }
    }

    var symbol: String {
        switch self {
        case .pending: "hourglass"
        case .accepted, .confirmed: "checkmark.circle.fill"
        case .rejected, .cancelled: "xmark.circle.fill"
        case .expired: "clock.badge.xmark"
        case .awaitingPayment: "creditcard.fill"
        case .active: "car.side.fill"
        case .completed: "flag.checkered"
        case .refundPending, .refunded: "arrow.uturn.backward.circle.fill"
        }
    }

    var tone: StatusTone {
        switch self {
        case .pending, .awaitingPayment, .refundPending: .warning
        case .accepted, .confirmed, .completed, .refunded: .success
        case .active: .info
        case .rejected, .cancelled, .expired: .error
        }
    }

    var filter: BookingFilter {
        switch self {
        case .pending, .accepted, .awaitingPayment, .confirmed: .upcoming
        case .active: .active
        case .completed: .completed
        case .rejected, .cancelled, .refundPending, .refunded, .expired: .cancelled
        }
    }
}

/// Visual tone shared by status badges.
nonisolated enum StatusTone: Hashable {
    case success, warning, error, info, neutral
}

nonisolated enum BookingFilter: String, CaseIterable, Identifiable, Hashable {
    case upcoming, active, completed, cancelled
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

nonisolated enum PaymentStatus: String, Codable, Hashable {
    case unpaid, pending, paid, failed, refunded
    case refundPending = "refund_pending"
    case partiallyRefunded = "partially_refunded"

    var title: String {
        switch self {
        case .refundPending: "Refund Pending"
        case .partiallyRefunded: "Partially Refunded"
        default: rawValue.capitalized
        }
    }

    var tone: StatusTone {
        switch self {
        case .paid: .success
        case .pending, .unpaid, .refundPending: .warning
        case .failed: .error
        case .refunded, .partiallyRefunded: .info
        }
    }
}

/// Backend-calculated price breakdown. The app never computes totals itself.
nonisolated struct BookingQuote: Hashable, Codable {
    let vehicleId: UUID
    let startDate: Date
    let endDate: Date
    let isAvailable: Bool
    let durationDescription: String
    let basePrice: Money
    let fees: Money
    let taxes: Money
    let deposit: Money
    let discount: Money
    let total: Money
    let cancellationTerms: String
}

nonisolated struct Booking: Identifiable, Hashable, Codable {
    let id: UUID
    let reference: String
    let vehicle: Vehicle
    let startDate: Date
    let endDate: Date
    let pickupLocation: PickupLocation
    var status: BookingStatus
    var paymentStatus: PaymentStatus
    let total: Money
    let notes: String?
    let createdAt: Date
    var hasReview: Bool
    var refundAmount: Money?
    /// Populated for provider views, limited to what policy allows.
    let customerName: String?
    let customerPhone: String?
    /// Actions the backend allows for the caller right now (`pay`, `cancel`, `review`, `accept`, ...).
    /// When present it overrides the local status heuristics below.
    var allowedActions: Set<String>? = nil

    var canPay: Bool { allowedActions?.contains("pay") ?? (status == .accepted || status == .awaitingPayment) }
    var canCancel: Bool { allowedActions?.contains("cancel") ?? [.pending, .accepted, .awaitingPayment, .confirmed].contains(status) }
    var canReview: Bool { allowedActions?.contains("review") ?? (status == .completed && !hasReview) }
    var canAccept: Bool { allowedActions?.contains("accept") ?? (status == .pending) }
}

/// Details collected by the booking flow and sent to `POST /bookings`.
nonisolated struct BookingDraft: Hashable, Encodable {
    let vehicleId: UUID
    let startDate: Date
    let endDate: Date
    let pickupLocation: String
    let notes: String?
}
