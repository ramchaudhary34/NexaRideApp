//
//  VehicleDTOs.swift
//  NexaRideApp
//
//  Wire models for categories, vehicles, reviews, and favorites, matching the Go backend
//  (internal/vehicles/dto.go, internal/reviews, internal/favorites, pkg/pagination).
//

import Foundation

/// `pkg/pagination.Page[T]`: `{ "items": [...], "pagination": { page, page_size, total, total_pages } }`.
nonisolated struct PageDTO<Item: Decodable>: Decodable {
    nonisolated struct Meta: Decodable {
        let page: Int
        let pageSize: Int
        let total: Int
        let totalPages: Int
    }

    let items: [Item]
    let pagination: Meta

    var hasMore: Bool { pagination.page < pagination.totalPages }
}

/// Category slugs seeded by the backend (migrations) mapped to the app's vehicle types.
nonisolated enum CategorySlug {
    static func type(for slug: String) -> VehicleType {
        switch slug.lowercased() {
        case "cars", "car": .car
        case "motorcycles", "motorcycle", "bikes": .motorcycle
        case "scooters", "scooter": .scooter
        case "suvs", "suv", "jeeps", "jeep": .suv
        case "vans", "van": .van
        default: .other
        }
    }

    static func slug(for type: VehicleType) -> String? {
        switch type {
        case .car: "cars"
        case .motorcycle: "motorcycles"
        case .scooter: "scooters"
        case .suv: "suvs"
        case .van: "vans"
        case .other: nil
        }
    }
}

nonisolated struct CategoryDTO: Decodable {
    let id: String
    let name: String
    let slug: String

    func toDomain() -> VehicleCategory {
        // `id` is the slug: search filters by slug and it's stable across environments.
        VehicleCategory(id: slug, name: name, type: CategorySlug.type(for: slug), vehicleCount: 0)
    }
}

nonisolated struct VehicleDTO: Decodable {
    nonisolated struct CategoryRef: Decodable {
        let id: String
        let name: String
        let slug: String
    }

    nonisolated struct ProviderRef: Decodable {
        let id: UUID
        let businessName: String
    }

    nonisolated struct Image: Decodable {
        let url: String
        let isPrimary: Bool
        let sortOrder: Int
    }

    let id: UUID
    let name: String
    let brand: String
    let model: String
    let manufacturingYear: Int
    let category: CategoryRef
    let provider: ProviderRef
    let fuelType: String
    let transmission: String
    let seatingCapacity: Int
    /// Whole rupees per day.
    let pricePerDay: Int
    let description: String
    let location: String
    let city: String
    let latitude: Double
    let longitude: Double
    let mainImageUrl: String?
    let images: [Image]?
    let ratingAvg: Double
    let ratingCount: Int
    let createdAt: Date?
    // Owner / admin views only.
    let registrationNumber: String?
    let status: String?

    func toDomain(mediaBaseURL: URL?) -> Vehicle {
        let imagePaths = (images ?? [])
            .sorted { ($0.isPrimary ? 0 : 1, $0.sortOrder) < ($1.isPrimary ? 0 : 1, $1.sortOrder) }
            .map(\.url)
        let urls = (imagePaths.isEmpty ? [mainImageUrl].compactMap { $0 } : imagePaths)
            .compactMap { MediaURL.resolve($0, base: mediaBaseURL) }

        return Vehicle(
            id: id,
            brand: brand,
            model: model,
            year: manufacturingYear,
            type: CategorySlug.type(for: category.slug),
            description: description,
            price: .npr(pricePerDay),
            pricingUnit: .day,
            transmission: Transmission(rawValue: transmission) ?? .manual,
            fuelType: FuelType(rawValue: fuelType) ?? .petrol,
            seats: seatingCapacity,
            location: PickupLocation(name: location, city: city, latitude: latitude, longitude: longitude),
            rating: ratingAvg,
            reviewCount: ratingCount,
            imageURLs: urls,
            // Public endpoints only return published listings; date availability is checked per quote.
            isAvailable: status.map { $0 == "approved" } ?? true,
            provider: ProviderSummary(
                id: provider.id,
                name: provider.businessName,
                rating: 0,
                totalRentals: 0,
                isVerified: true,
                memberSince: createdAt ?? .now
            ),
            // Not part of the listing API yet; shown when the backend adds them.
            rules: [],
            requiredDocuments: ["Valid driving license", "Citizenship or passport"],
            cancellationPolicy: "Cancellation terms are shown in the booking summary.",
            deposit: nil,
            listingStatus: status.map(Self.listingStatus),
            registrationNumber: registrationNumber
        )
    }

    private static func listingStatus(_ status: String) -> ListingStatus {
        switch status {
        case "approved": .approved
        case "rejected": .rejected
        case "inactive", "suspended": .inactive
        default: .pending // draft, pending_approval
        }
    }
}

nonisolated struct ReviewDTO: Decodable {
    let id: UUID
    let customerName: String
    let rating: Int
    let comment: String
    let createdAt: Date

    func toDomain() -> Review {
        Review(id: id, authorName: customerName, rating: rating, comment: comment, createdAt: createdAt)
    }
}

/// `GET /vehicles/:id/reviews`
nonisolated struct VehicleReviewsDTO: Decodable {
    let ratingAvg: Double
    let ratingCount: Int
    let reviews: PageDTO<ReviewDTO>
}

/// `GET /favorites` item — a compact vehicle summary.
nonisolated struct FavoriteDTO: Decodable {
    let vehicleId: UUID
    let name: String
    let brand: String
    let model: String
    let category: String
    let pricePerDay: Int
    let city: String
    let ratingAvg: Double
    let ratingCount: Int
    let imageUrl: String?
    let available: Bool

    func toDomain(mediaBaseURL: URL?) -> Vehicle {
        Vehicle(
            id: vehicleId, brand: brand, model: model, year: 0, type: CategorySlug.type(for: category),
            description: "", price: .npr(pricePerDay), pricingUnit: .day, transmission: .manual, fuelType: .petrol,
            seats: 0, location: PickupLocation(name: city, city: city, latitude: 0, longitude: 0),
            rating: ratingAvg, reviewCount: ratingCount,
            imageURLs: [imageUrl].compactMap { $0 }.compactMap { MediaURL.resolve($0, base: mediaBaseURL) },
            isAvailable: available,
            provider: ProviderSummary(id: UUID(), name: "", rating: 0, totalRentals: 0, isVerified: false, memberSince: .now),
            rules: [], requiredDocuments: [], cancellationPolicy: "", deposit: nil, listingStatus: nil, registrationNumber: nil
        )
    }
}

/// Resolves backend media paths (e.g. `/media/vehicles/…`) against the server root.
nonisolated enum MediaURL {
    static func resolve(_ path: String, base: URL?) -> URL? {
        URL(string: path, relativeTo: base)?.absoluteURL
    }
}
