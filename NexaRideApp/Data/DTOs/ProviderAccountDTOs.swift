//
//  ProviderAccountDTOs.swift
//  NexaRideApp
//
//  Wire models for providers, availability, notifications, and support, matching the Go backend
//  (internal/providers, internal/availability, internal/bookings/lists.go, internal/notifications,
//  internal/support). Amounts are whole NPR.
//

import Foundation

// MARK: - Provider

nonisolated struct ProviderApplyRequestDTO: Encodable {
    let businessName: String
    let contactPhone: String
    let contactEmail: String?
    let address: String
    let city: String
    let businessRegistrationNumber: String?
}

nonisolated struct ProviderProfileDTO: Decodable {
    let userId: UUID
    let businessName: String
    let status: String
    let statusReason: String?

    func toDomain() -> ProviderProfile {
        let verification: VerificationStatus = switch status {
        case "approved": .approved
        case "rejected", "suspended": .rejected
        default: .pending // pending, under_review
        }
        return ProviderProfile(id: userId, businessName: businessName, verificationStatus: verification, rejectionReason: statusReason)
    }
}

nonisolated struct ProviderDashboardDTO: Decodable {
    nonisolated struct Activity: Decodable {
        let bookingId: UUID
        let code: String
        let vehicleName: String
        let toStatus: String
        let createdAt: Date
    }

    let totalVehicles: Int
    let activeListings: Int
    let pendingBookingRequests: Int
    let awaitingPayment: Int
    let confirmedBookings: Int
    let activeRentals: Int
    let completedRentals: Int
    /// Completed rentals with a verified payment.
    let totalEarnings: Int
    /// Paid but not yet completed.
    let upcomingEarnings: Int
    let recentActivity: [Activity]

    func toDomain() -> ProviderDashboard {
        ProviderDashboard(
            totalVehicles: totalVehicles,
            activeListings: activeListings,
            pendingRequests: pendingBookingRequests,
            acceptedBookings: awaitingPayment + confirmedBookings + activeRentals,
            completedRentals: completedRentals,
            earningsThisMonth: .npr(totalEarnings),
            recentActivity: recentActivity.map { activity in
                let status = BookingStatus(rawValue: activity.toStatus)
                return ActivityItem(
                    id: UUID(),
                    title: "Booking \(status?.title.lowercased() ?? activity.toStatus)",
                    subtitle: "\(activity.code) · \(activity.vehicleName)",
                    symbol: status?.symbol ?? "calendar",
                    date: activity.createdAt
                )
            }
        )
    }
}

nonisolated struct CreateVehicleRequestDTO: Encodable {
    let categoryId: String
    let name: String
    let brand: String
    let model: String
    let manufacturingYear: Int
    let registrationNumber: String
    let fuelType: String
    let transmission: String
    let seatingCapacity: Int
    let pricePerDay: Int
    let description: String
    let location: String
    let city: String
    let latitude: Double
    let longitude: Double
}

/// `GET /vehicles/:id/availability` (owner view includes block IDs).
nonisolated struct AvailabilityDTO: Decodable {
    nonisolated struct Period: Decodable {
        let id: String?
        let type: String
        let startAt: Date
        let endAt: Date
    }

    let unavailablePeriods: [Period]
}

nonisolated struct BlockDatesRequestDTO: Encodable {
    let startAt: String
    let endAt: String
    let reason: String?
}

// MARK: - Notifications

nonisolated struct NotificationDTO: Decodable {
    let id: UUID
    let type: String
    let title: String
    let body: String
    let isRead: Bool
    let createdAt: Date

    func toDomain() -> AppNotification {
        let kind: NotificationKind = switch type {
        case let value where value.hasPrefix("payment") || value.hasPrefix("refund"): .payment
        case let value where value.hasPrefix("provider") || value.hasPrefix("vehicle"): .provider
        case "rental_reminder": .reminder
        case let value where value.hasPrefix("announcement") || value.hasPrefix("promo"): .promotion
        default: .booking
        }
        return AppNotification(id: id, kind: kind, title: title, body: body, createdAt: createdAt, isRead: isRead)
    }
}

/// `GET /notifications`: a page plus the unread count.
nonisolated struct NotificationListDTO: Decodable {
    let items: [NotificationDTO]
    let unreadCount: Int
}

// MARK: - Support

nonisolated struct CreateTicketRequestDTO: Encodable {
    /// One of: booking, payment, vehicle, account, provider, other.
    let category: String
    let subject: String
    let message: String
}

nonisolated struct SupportTicketDTO: Decodable {
    nonisolated struct Message: Decodable {
        let id: UUID
        let senderName: String
        let senderRole: String
        let body: String
        let createdAt: Date
    }

    let id: UUID
    let category: String
    let subject: String
    let status: String
    let lastMessagePreview: String?
    let messages: [Message]?
    let createdAt: Date

    func toDomain() -> SupportTicket {
        let ticketStatus: TicketStatus = switch status {
        case "resolved", "closed": .closed
        case "in_progress", "waiting_for_customer": .answered
        default: .open
        }
        return SupportTicket(
            id: id,
            subject: subject,
            category: category.capitalized,
            status: ticketStatus,
            createdAt: createdAt,
            messages: (messages ?? []).map {
                TicketMessage(id: $0.id, author: $0.senderName, body: $0.body, isFromSupport: $0.senderRole == "support", createdAt: $0.createdAt)
            }
        )
    }

    /// Maps the app's category labels to backend values.
    static func category(for label: String) -> String {
        let value = label.lowercased()
        for category in ["booking", "payment", "vehicle", "account", "provider"] where value.hasPrefix(category) {
            return category
        }
        return "other"
    }
}

/// Approximate coordinates for supported cities; the create-vehicle API requires a location.
nonisolated enum CityCoordinates {
    static func of(_ city: String) -> (latitude: Double, longitude: Double) {
        switch city.lowercased() {
        case "pokhara": (28.2096, 83.9856)
        case "lalitpur": (27.6766, 85.3166)
        case "bhaktapur": (27.6710, 85.4298)
        case "chitwan": (27.5291, 84.3542)
        default: (27.7172, 85.3240) // Kathmandu
        }
    }
}
