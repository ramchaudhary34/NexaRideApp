//
//  VehicleCard.swift
//  NexaRideApp
//

import SwiftUI

/// Vehicle photo with a neutral placeholder when no image is available.
struct VehicleImageView: View {
    let vehicle: Vehicle
    var cornerRadius: CGFloat = 20
    var symbolSize: CGFloat = 44

    var body: some View {
        ZStack {
            NexaColor.muted
            Image(systemName: vehicle.type.symbol)
                .font(.system(size: symbolSize, weight: .regular))
                .foregroundStyle(NexaColor.textSecondary.opacity(0.6))

            if let url = vehicle.imageURLs.first {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill().transition(.opacity)
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityLabel("Photo of \(vehicle.name)")
    }
}

/// Heart toggle wired to the shared `FavoritesStore`.
struct FavoriteButton: View {
    let vehicle: Vehicle
    @Environment(FavoritesStore.self) private var favorites

    var body: some View {
        let isFavorite = favorites.contains(vehicle)
        Button {
            Task { await favorites.toggle(vehicle) }
        } label: {
            Image(systemName: isFavorite ? "heart.fill" : "heart")
                .font(.body.weight(.semibold))
                .foregroundStyle(isFavorite ? NexaColor.error : NexaColor.secondary)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: isFavorite)
                .frame(width: 40, height: 40)
        }
        .glassEffect(.regular.interactive(), in: .circle)
        .sensoryFeedback(.impact(weight: .light), trigger: isFavorite)
        .accessibilityLabel(isFavorite ? "Remove from favorites" : "Add to favorites")
    }
}

/// Tall card for horizontal carousels.
struct VehicleCard: View {
    let vehicle: Vehicle
    var width: CGFloat? = 250

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VehicleImageView(vehicle: vehicle)
                .frame(height: 150)
                .overlay(alignment: .topTrailing) {
                    FavoriteButton(vehicle: vehicle).padding(10)
                }
                .overlay(alignment: .bottomLeading) {
                    if !vehicle.isAvailable {
                        StatusBadge(title: "Unavailable", tone: .error)
                            .background(.ultraThinMaterial, in: Capsule())
                            .padding(10)
                    }
                }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(vehicle.name)
                        .font(.headline)
                        .foregroundStyle(NexaColor.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    RatingView(rating: vehicle.rating)
                }
                Label(vehicle.location.city, systemImage: "mappin.circle.fill")
                    .font(.caption)
                    .foregroundStyle(NexaColor.textSecondary)
                HStack {
                    PriceView(price: vehicle.price, unit: vehicle.pricingUnit)
                    Spacer()
                    Label("\(vehicle.seats)", systemImage: "person.2.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(NexaColor.textSecondary)
                }
            }
            .padding(.horizontal, 4)
        }
        .frame(width: width)
        .cardStyle(padding: 10)
    }
}

/// Compact horizontal row for lists.
struct VehicleRow: View {
    let vehicle: Vehicle

    var body: some View {
        HStack(spacing: 14) {
            VehicleImageView(vehicle: vehicle, cornerRadius: 16, symbolSize: 30)
                .frame(width: 110, height: 96)

            VStack(alignment: .leading, spacing: 5) {
                Text(vehicle.name)
                    .font(.headline)
                    .foregroundStyle(NexaColor.secondary)
                    .lineLimit(1)
                HStack(spacing: 8) {
                    RatingView(rating: vehicle.rating, count: vehicle.reviewCount)
                    Text("·").foregroundStyle(NexaColor.textSecondary)
                    Text(vehicle.transmission.title)
                        .font(.caption)
                        .foregroundStyle(NexaColor.textSecondary)
                }
                Label(vehicle.location.name, systemImage: "mappin.circle.fill")
                    .font(.caption)
                    .foregroundStyle(NexaColor.textSecondary)
                    .lineLimit(1)
                PriceView(price: vehicle.price, unit: vehicle.pricingUnit, font: .subheadline)
            }
            Spacer(minLength: 0)
            FavoriteButton(vehicle: vehicle)
        }
        .cardStyle(padding: 10)
        .opacity(vehicle.isAvailable ? 1 : 0.6)
    }
}
