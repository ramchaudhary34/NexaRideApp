//
//  Vehicle.swift
//  NexaRideApp
//

import Foundation

nonisolated enum VehicleType: String, Codable, CaseIterable, Identifiable, Hashable {
    case car, motorcycle, scooter, suv, van, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .car: "Cars"
        case .motorcycle: "Bikes"
        case .scooter: "Scooters"
        case .suv: "SUVs"
        case .van: "Vans"
        case .other: "Other"
        }
    }

    var symbol: String {
        switch self {
        case .car: "car.side.fill"
        case .motorcycle: "motorcycle"
        case .scooter: "scooter"
        case .suv: "suv.side.fill"
        case .van: "bus.fill"
        case .other: "car.2.fill"
        }
    }
}

nonisolated enum Transmission: String, Codable, CaseIterable, Hashable {
    case manual, automatic
    var title: String { rawValue.capitalized }
}

nonisolated enum FuelType: String, Codable, CaseIterable, Hashable {
    case petrol, diesel, electric, hybrid
    var title: String { rawValue.capitalized }
    var symbol: String { self == .electric ? "bolt.fill" : "fuelpump.fill" }
}

nonisolated enum PricingUnit: String, Codable, CaseIterable, Hashable {
    case hour, day, week
    var title: String { rawValue }
}

nonisolated enum ListingStatus: String, Codable, Hashable {
    case pending, approved, rejected, inactive

    var title: String {
        switch self {
        case .pending: "Pending review"
        case .approved: "Live"
        case .rejected: "Rejected"
        case .inactive: "Paused"
        }
    }
}

nonisolated struct VehicleCategory: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let type: VehicleType
    let vehicleCount: Int
}

nonisolated struct PickupLocation: Hashable, Codable {
    let name: String
    let city: String
    let latitude: Double
    let longitude: Double
}

nonisolated struct ProviderSummary: Hashable, Codable {
    let id: UUID
    let name: String
    let rating: Double
    let totalRentals: Int
    let isVerified: Bool
    let memberSince: Date
}

nonisolated struct Vehicle: Identifiable, Hashable, Codable {
    let id: UUID
    var brand: String
    var model: String
    var year: Int
    var type: VehicleType
    var description: String
    var price: Money
    var pricingUnit: PricingUnit
    var transmission: Transmission
    var fuelType: FuelType
    var seats: Int
    var location: PickupLocation
    var rating: Double
    var reviewCount: Int
    var imageURLs: [URL]
    var isAvailable: Bool
    var provider: ProviderSummary
    var rules: [String]
    var requiredDocuments: [String]
    var cancellationPolicy: String
    var deposit: Money?
    var listingStatus: ListingStatus?
    var registrationNumber: String?

    var name: String { "\(brand) \(model)" }
}

nonisolated struct Review: Identifiable, Hashable, Codable {
    let id: UUID
    let authorName: String
    let rating: Int
    let comment: String
    let createdAt: Date
}

nonisolated enum VehicleSortOption: String, CaseIterable, Hashable, Identifiable {
    case recommended, priceLowToHigh = "price_asc", priceHighToLow = "price_desc", rating

    var id: String { rawValue }

    var title: String {
        switch self {
        case .recommended: "Recommended"
        case .priceLowToHigh: "Price: Low to High"
        case .priceHighToLow: "Price: High to Low"
        case .rating: "Top Rated"
        }
    }
}

/// Search + filter criteria. Converted to query items for `GET /vehicles`.
nonisolated struct VehicleSearchQuery: Hashable {
    var text = ""
    var city = ""
    var type: VehicleType?
    var startDate: Date?
    var endDate: Date?
    var maxPricePerDay: Int?
    var transmission: Transmission?
    var fuelType: FuelType?
    var minSeats: Int?
    var minRating: Double?
    var availableOnly = true
    var sort: VehicleSortOption = .recommended

    /// Number of filters applied beyond text/location, shown as a badge on the filter button.
    var activeFilterCount: Int {
        [type != nil, maxPricePerDay != nil, transmission != nil, fuelType != nil,
         minSeats != nil, minRating != nil, !availableOnly].filter { $0 }.count
    }

    /// Query for `GET /vehicles` (internal/vehicles/dto.go `SearchQuery`). Prices are whole rupees.
    func queryItems(page: Int, pageSize: Int = 20) -> [URLQueryItem] {
        var items = [URLQueryItem(name: "page", value: String(page)), URLQueryItem(name: "page_size", value: String(pageSize))]
        func add(_ name: String, _ value: String?) {
            if let value, !value.isEmpty { items.append(URLQueryItem(name: name, value: value)) }
        }
        add("q", text.trimmingCharacters(in: .whitespaces))
        add("city", city.trimmingCharacters(in: .whitespaces))
        add("category", type.flatMap(CategorySlug.slug(for:)))
        add("pickup_at", startDate?.ISO8601Format())
        add("return_at", endDate?.ISO8601Format())
        add("max_price", maxPricePerDay.map(String.init))
        add("transmission", transmission?.rawValue)
        add("fuel_type", fuelType?.rawValue)
        add("seats", minSeats.map(String.init))
        add("min_rating", minRating.map { String($0) })
        // "Recommended" uses the backend's default ordering.
        add("sort", sort == .recommended ? nil : sort.rawValue)
        return items
    }
}

nonisolated struct Page<Item: Decodable & Hashable>: Decodable, Hashable {
    let items: [Item]
    let page: Int
    let hasMore: Bool
}
