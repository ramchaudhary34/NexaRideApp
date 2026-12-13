//
//  ProviderVehiclesView.swift
//  NexaRideApp
//

import SwiftUI

@Observable
final class ProviderVehiclesViewModel {
    private(set) var vehicles: Loadable<[Vehicle]> = .loading
    private(set) var updatingIDs: Set<UUID> = []
    var errorMessage: String?

    @ObservationIgnored private let repository: ProviderRepository

    init(repository: ProviderRepository) {
        self.repository = repository
    }

    func load() async {
        vehicles = await Loadable.from { try await repository.vehicles() }
    }

    func setActive(_ vehicle: Vehicle, isActive: Bool) async {
        updatingIDs.insert(vehicle.id)
        defer { updatingIDs.remove(vehicle.id) }
        do {
            let updated = try await repository.setListingActive(vehicleId: vehicle.id, isActive: isActive)
            replace(updated)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func delete(_ vehicle: Vehicle) async {
        do {
            try await repository.deleteVehicle(id: vehicle.id)
            vehicles = .loaded((vehicles.value ?? []).filter { $0.id != vehicle.id })
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func replace(_ vehicle: Vehicle) {
        guard var items = vehicles.value, let index = items.firstIndex(where: { $0.id == vehicle.id }) else { return }
        items[index] = vehicle
        vehicles = .loaded(items)
    }
}

struct ProviderVehiclesView: View {
    @State private var viewModel: ProviderVehiclesViewModel
    @State private var vehiclePendingDeletion: Vehicle?
    @Environment(\.navigate) private var navigate

    init(dependencies: AppDependencies) {
        self.viewModel = ProviderVehiclesViewModel(repository: dependencies.provider)
    }

    var body: some View {
        ScrollView {
            switch viewModel.vehicles {
            case .loading:
                LazyVStack(spacing: 14) {
                    ForEach(MockData.vehicles.prefix(3)) { card(for: $0) }
                }
                .padding(20)
                .skeleton(true)
            case .failed(let message):
                ErrorStateView(message: message) { await viewModel.load() }
            case .loaded(let vehicles) where vehicles.isEmpty:
                EmptyStateView(symbol: "car.badge.gearshape.fill", title: "No vehicles listed", message: "Add your first vehicle to start receiving bookings.",
                               actionTitle: "Add vehicle") { navigate(.addVehicle) }
            case .loaded(let vehicles):
                LazyVStack(spacing: 14) {
                    ForEach(vehicles) { vehicle in
                        card(for: vehicle)
                            .transition(.asymmetric(insertion: .opacity, removal: .scale(scale: 0.8).combined(with: .opacity)))
                    }
                }
                .padding(20)
                .animation(.spring(response: 0.45, dampingFraction: 0.8), value: vehicles)
            }
        }
        .screenBackground()
        .navigationTitle("My Vehicles")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add vehicle", systemImage: "plus") { navigate(.addVehicle) }
            }
        }
        .refreshable { await viewModel.load() }
        .task { await viewModel.load() }
        .confirmationDialog(
            "Remove \(vehiclePendingDeletion?.name ?? "vehicle")?",
            isPresented: Binding(get: { vehiclePendingDeletion != nil }, set: { if !$0 { vehiclePendingDeletion = nil } }),
            titleVisibility: .visible
        ) {
            Button("Remove Listing", role: .destructive) {
                if let vehicle = vehiclePendingDeletion {
                    Task { await viewModel.delete(vehicle) }
                }
            }
        } message: {
            Text("Customers will no longer see this vehicle. Existing confirmed bookings are not affected.")
        }
        .alert("Couldn't update listing", isPresented: Binding(get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    private func card(for vehicle: Vehicle) -> some View {
        let status = vehicle.listingStatus ?? .pending
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                VehicleImageView(vehicle: vehicle, cornerRadius: 16, symbolSize: 28)
                    .frame(width: 90, height: 76)
                VStack(alignment: .leading, spacing: 4) {
                    Text(vehicle.name).font(.headline).foregroundStyle(NexaColor.secondary)
                    if let registration = vehicle.registrationNumber {
                        Text(registration).font(.caption.monospaced()).foregroundStyle(NexaColor.textSecondary)
                    }
                    PriceView(price: vehicle.price, unit: vehicle.pricingUnit, font: .subheadline)
                }
                Spacer(minLength: 0)
                Menu {
                    Button("Manage availability", systemImage: "calendar") { navigate(.availability(vehicle)) }
                    Button("Remove listing", systemImage: "trash", role: .destructive) { vehiclePendingDeletion = vehicle }
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: 36, height: 36)
                        .foregroundStyle(NexaColor.secondary)
                }
                .accessibilityLabel("More actions for \(vehicle.name)")
            }
            Divider()
            HStack {
                StatusBadge(title: status.title, tone: tone(for: status))
                Spacer()
                if status == .approved || status == .inactive {
                    if viewModel.updatingIDs.contains(vehicle.id) {
                        ProgressView()
                    } else {
                        Toggle("Listed", isOn: Binding(
                            get: { status == .approved },
                            set: { isOn in Task { await viewModel.setActive(vehicle, isActive: isOn) } }
                        ))
                        .labelsHidden()
                        .tint(NexaColor.success)
                        .accessibilityLabel("Listing active")
                    }
                }
            }
        }
        .cardStyle()
    }

    private func tone(for status: ListingStatus) -> StatusTone {
        switch status {
        case .approved: .success
        case .pending: .warning
        case .rejected: .error
        case .inactive: .neutral
        }
    }
}

#Preview {
    let dependencies = AppDependencies.preview()
    NavigationStack {
        ProviderVehiclesView(dependencies: dependencies)
            .appRouteDestinations(dependencies)
    }
}
