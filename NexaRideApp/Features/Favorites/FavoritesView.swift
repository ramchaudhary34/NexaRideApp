//
//  FavoritesView.swift
//  NexaRideApp
//

import SwiftUI

struct FavoritesView: View {
    @State private var vehicles: Loadable<[Vehicle]> = .loading
    @Environment(FavoritesStore.self) private var favorites
    @Environment(\.navigate) private var navigate

    init(dependencies: AppDependencies) {}

    /// Hides vehicles un-hearted on this screen immediately.
    private var visibleVehicles: [Vehicle] {
        (vehicles.value ?? []).filter { favorites.contains($0) }
    }

    var body: some View {
        ScrollView {
            switch vehicles {
            case .loading:
                LazyVStack(spacing: 12) {
                    ForEach(MockData.vehicles.prefix(3)) { VehicleRow(vehicle: $0) }
                }
                .padding(20)
                .skeleton(true)
            case .failed(let message):
                ErrorStateView(message: message) { await load() }
            case .loaded:
                if visibleVehicles.isEmpty {
                    EmptyStateView(
                        symbol: "heart.circle.fill",
                        title: "No favorites yet",
                        message: "Tap the heart on any vehicle to save it for later.",
                        actionTitle: "Explore vehicles"
                    ) {
                        navigate(.search(VehicleSearchQuery()))
                    }
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(visibleVehicles) { vehicle in
                            let transitionID = "favorite-\(vehicle.id)"
                            NavigationLink(value: AppRoute.vehicle(vehicle, transitionID: transitionID)) {
                                VStack(alignment: .leading, spacing: 6) {
                                    VehicleRow(vehicle: vehicle)
                                    if !vehicle.isAvailable {
                                        Label("Currently unavailable — we'll keep it saved for you.", systemImage: "clock.badge.exclamationmark")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(NexaColor.warning)
                                            .padding(.leading, 8)
                                    }
                                }
                                .zoomSource(id: transitionID)
                            }
                            .buttonStyle(PressableButtonStyle())
                            .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .trailing).combined(with: .opacity)))
                        }
                    }
                    .padding(20)
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: visibleVehicles)
                }
            }
        }
        .screenBackground()
        .navigationTitle("Favorites")
        .refreshable { await load() }
        .task { await load() }
    }

    private func load() async {
        let result = await favorites.reload()
        if let error = favorites.lastError, result.isEmpty, vehicles.value == nil {
            vehicles = .failed(error)
        } else {
            vehicles = .loaded(result)
        }
    }
}

#Preview {
    let dependencies = AppDependencies.preview()
    NavigationStack {
        FavoritesView(dependencies: dependencies)
            .appRouteDestinations(dependencies)
    }
    .environment(dependencies.favorites)
}
