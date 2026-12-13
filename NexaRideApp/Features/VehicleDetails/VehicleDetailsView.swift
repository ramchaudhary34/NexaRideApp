//
//  VehicleDetailsView.swift
//  NexaRideApp
//

import MapKit
import SwiftUI

@Observable
final class VehicleDetailsViewModel {
    private(set) var vehicle: Vehicle
    private(set) var reviews: Loadable<[Review]> = .loading

    @ObservationIgnored private let repository: VehicleRepository

    init(vehicle: Vehicle, repository: VehicleRepository) {
        self.vehicle = vehicle
        self.repository = repository
    }

    func load() async {
        // Refresh with the latest availability/pricing from the backend.
        if let latest = try? await repository.vehicle(id: vehicle.id) {
            vehicle = latest
        }
        reviews = await Loadable.from { try await repository.reviews(vehicleId: vehicle.id) }
    }
}

struct VehicleDetailsView: View {
    let dependencies: AppDependencies
    @State private var viewModel: VehicleDetailsViewModel
    @State private var isBooking = false
    @State private var isDescriptionExpanded = false
    @State private var hasAppeared = false

    init(vehicle: Vehicle, dependencies: AppDependencies) {
        self.dependencies = dependencies
        self.viewModel = VehicleDetailsViewModel(vehicle: vehicle, repository: dependencies.vehicles)
    }

    private var vehicle: Vehicle { viewModel.vehicle }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                gallery
                VStack(alignment: .leading, spacing: 24) {
                    titleBlock.staggeredAppear(hasAppeared, index: 0)
                    specsGrid.staggeredAppear(hasAppeared, index: 1)
                    descriptionBlock.staggeredAppear(hasAppeared, index: 2)
                    locationBlock.staggeredAppear(hasAppeared, index: 3)
                    providerCard.staggeredAppear(hasAppeared, index: 4)
                    policiesBlock.staggeredAppear(hasAppeared, index: 5)
                    reviewsBlock.staggeredAppear(hasAppeared, index: 6)
                }
                .padding(.horizontal, 20)
            }
            .padding(.bottom, 24)
        }
        .ignoresSafeArea(edges: .top)
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: "Check out the \(vehicle.name) on NexaRide!") {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
        .safeAreaInset(edge: .bottom) { bookingBar }
        .sheet(isPresented: $isBooking) {
            BookingFlowView(vehicle: vehicle, dependencies: dependencies)
        }
        .task {
            hasAppeared = true
            await viewModel.load()
        }
    }

    // MARK: - Sections

    private var gallery: some View {
        TabView {
            if vehicle.imageURLs.isEmpty {
                VehicleImageView(vehicle: vehicle, cornerRadius: 0, symbolSize: 96)
            } else {
                ForEach(vehicle.imageURLs, id: \.self) { url in
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        VehicleImageView(vehicle: vehicle, cornerRadius: 0, symbolSize: 96)
                    }
                }
            }
        }
        .tabViewStyle(.page)
        .frame(height: 320)
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 32, bottomTrailingRadius: 32, style: .continuous))
        .overlay(alignment: .bottomTrailing) {
            FavoriteButton(vehicle: vehicle).padding(20)
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                StatusBadge(
                    title: vehicle.isAvailable ? "Available" : "Unavailable",
                    tone: vehicle.isAvailable ? .success : .error,
                    symbol: vehicle.isAvailable ? "checkmark.circle.fill" : "xmark.circle.fill"
                )
                Spacer()
                RatingView(rating: vehicle.rating, count: vehicle.reviewCount)
            }
            Text(vehicle.name)
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(NexaColor.secondary)
            Text("\(String(vehicle.year)) · \(vehicle.type.title.dropLast(vehicle.type == .other ? 0 : 1))")
                .font(.subheadline)
                .foregroundStyle(NexaColor.textSecondary)
        }
    }

    private var specsGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
            spec("person.2.fill", "\(vehicle.seats)", "Seats")
            spec("gearshape.2.fill", vehicle.transmission.title, "Gearbox")
            spec(vehicle.fuelType.symbol, vehicle.fuelType.title, "Fuel")
            spec(vehicle.type.symbol, vehicle.pricingUnit == .hour ? "Hourly" : "Daily", "Rental")
        }
    }

    private func spec(_ symbol: String, _ value: String, _ label: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(NexaColor.primary)
            Text(value)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(NexaColor.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.caption2)
                .foregroundStyle(NexaColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .cardStyle(padding: 12, cornerRadius: 18)
        .accessibilityElement(children: .combine)
    }

    private var descriptionBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "About this vehicle")
            Text(vehicle.description)
                .font(.body)
                .foregroundStyle(NexaColor.textSecondary)
                .lineLimit(isDescriptionExpanded ? nil : 3)
            Button(isDescriptionExpanded ? "Show less" : "Read more") {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { isDescriptionExpanded.toggle() }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(NexaColor.primary)
        }
    }

    private var locationBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Pickup location")
            let coordinate = CLLocationCoordinate2D(latitude: vehicle.location.latitude, longitude: vehicle.location.longitude)
            Map(initialPosition: .region(MKCoordinateRegion(center: coordinate, latitudinalMeters: 1_500, longitudinalMeters: 1_500))) {
                Marker(vehicle.location.name, systemImage: vehicle.type.symbol, coordinate: coordinate)
                    .tint(NexaColor.primary)
            }
            .frame(height: 170)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .allowsHitTesting(false)
            Label("\(vehicle.location.name), \(vehicle.location.city)", systemImage: "mappin.circle.fill")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(NexaColor.secondary)
        }
    }

    private var providerCard: some View {
        HStack(spacing: 14) {
            AvatarView(name: vehicle.provider.name, size: 52)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(vehicle.provider.name)
                        .font(.headline)
                        .foregroundStyle(NexaColor.secondary)
                    if vehicle.provider.isVerified {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(NexaColor.primary)
                            .accessibilityLabel("Verified provider")
                    }
                }
                HStack(spacing: 8) {
                    RatingView(rating: vehicle.provider.rating)
                    Text("· \(vehicle.provider.totalRentals) rentals")
                        .font(.caption)
                        .foregroundStyle(NexaColor.textSecondary)
                }
            }
            Spacer()
        }
        .cardStyle()
    }

    private var policiesBlock: some View {
        VStack(alignment: .leading, spacing: 16) {
            policySection("Rental rules", symbol: "list.bullet.clipboard.fill", items: vehicle.rules)
            policySection("Required documents", symbol: "doc.text.fill", items: vehicle.requiredDocuments)
            VStack(alignment: .leading, spacing: 8) {
                Label("Cancellation policy", systemImage: "arrow.uturn.backward.circle.fill")
                    .font(.headline)
                    .foregroundStyle(NexaColor.secondary)
                Text(vehicle.cancellationPolicy)
                    .font(.subheadline)
                    .foregroundStyle(NexaColor.textSecondary)
            }
            if let deposit = vehicle.deposit {
                InfoRow(title: "Refundable security deposit", value: deposit.formatted, valueColor: NexaColor.primary)
            }
        }
        .cardStyle()
    }

    private func policySection(_ title: LocalizedStringKey, symbol: String, items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.headline)
                .foregroundStyle(NexaColor.secondary)
            ForEach(items, id: \.self) { item in
                Label(item, systemImage: "checkmark")
                    .font(.subheadline)
                    .foregroundStyle(NexaColor.textSecondary)
                    .labelStyle(BulletLabelStyle())
            }
        }
    }

    private var reviewsBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Reviews")
            switch viewModel.reviews {
            case .loading:
                reviewCard(MockData.reviews[0]).skeleton(true)
            case .failed(let message):
                Text(message).font(.subheadline).foregroundStyle(NexaColor.textSecondary)
            case .loaded(let reviews) where reviews.isEmpty:
                Text("No reviews yet — be the first to ride!")
                    .font(.subheadline)
                    .foregroundStyle(NexaColor.textSecondary)
            case .loaded(let reviews):
                ForEach(reviews) { reviewCard($0) }
            }
        }
    }

    private func reviewCard(_ review: Review) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                AvatarView(name: review.authorName, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(review.authorName).font(.subheadline.weight(.semibold))
                    Text(review.createdAt.relative).font(.caption).foregroundStyle(NexaColor.textSecondary)
                }
                Spacer()
                HStack(spacing: 2) {
                    ForEach(1...5, id: \.self) { star in
                        Image(systemName: star <= review.rating ? "star.fill" : "star")
                            .font(.caption2)
                            .foregroundStyle(NexaColor.warning)
                    }
                }
                .accessibilityLabel("\(review.rating) out of 5 stars")
            }
            Text(review.comment)
                .font(.subheadline)
                .foregroundStyle(NexaColor.textSecondary)
        }
        .foregroundStyle(NexaColor.secondary)
        .cardStyle()
    }

    private var bookingBar: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Price").font(.caption).foregroundStyle(NexaColor.textSecondary)
                PriceView(price: vehicle.price, unit: vehicle.pricingUnit, font: .title3)
            }
            PrimaryButton(
                title: vehicle.isAvailable ? "Book Now" : "Unavailable",
                systemImage: vehicle.isAvailable ? "calendar.badge.plus" : nil
            ) {
                isBooking = true
            }
            .disabled(!vehicle.isAvailable)
            .opacity(vehicle.isAvailable ? 1 : 0.5)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }
}

private struct BulletLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            configuration.icon
                .font(.caption.weight(.bold))
                .foregroundStyle(NexaColor.success)
            configuration.title
        }
    }
}

#Preview {
    let dependencies = AppDependencies.preview()
    NavigationStack {
        VehicleDetailsView(vehicle: MockData.vehicles[0], dependencies: dependencies)
    }
    .environment(dependencies.favorites)
}
