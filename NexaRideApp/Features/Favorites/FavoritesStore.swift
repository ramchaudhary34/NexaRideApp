//
//  FavoritesStore.swift
//  NexaRideApp
//

import Foundation
import Observation

/// App-wide favorite state with optimistic updates that roll back if the backend rejects them.
@Observable
final class FavoritesStore {
    private(set) var ids: Set<UUID> = []
    private(set) var lastError: String?

    @ObservationIgnored private let repository: FavoritesRepository
    @ObservationIgnored private var hasLoaded = false

    init(repository: FavoritesRepository) {
        self.repository = repository
    }

    func contains(_ vehicle: Vehicle) -> Bool {
        ids.contains(vehicle.id)
    }

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await reload()
    }

    @discardableResult
    func reload() async -> [Vehicle] {
        do {
            let vehicles = try await repository.favorites()
            ids = Set(vehicles.map(\.id))
            hasLoaded = true
            return vehicles
        } catch {
            lastError = error.localizedDescription
            return []
        }
    }

    func toggle(_ vehicle: Vehicle) async {
        let wasFavorite = ids.contains(vehicle.id)
        if wasFavorite { ids.remove(vehicle.id) } else { ids.insert(vehicle.id) }

        do {
            if wasFavorite {
                try await repository.removeFavorite(vehicleId: vehicle.id)
            } else {
                try await repository.addFavorite(vehicleId: vehicle.id)
            }
        } catch {
            // Roll back the optimistic change.
            if wasFavorite { ids.insert(vehicle.id) } else { ids.remove(vehicle.id) }
            lastError = error.localizedDescription
        }
    }
}
