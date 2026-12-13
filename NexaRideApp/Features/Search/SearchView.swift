//
//  SearchView.swift
//  NexaRideApp
//

import SwiftUI

@Observable
final class SearchViewModel {
    var query: VehicleSearchQuery
    private(set) var results: Loadable<[Vehicle]> = .loading
    private(set) var hasMore = false
    private(set) var isLoadingMore = false

    @ObservationIgnored private var page = 1
    @ObservationIgnored private let repository: VehicleRepository

    init(query: VehicleSearchQuery, repository: VehicleRepository) {
        self.query = query
        self.repository = repository
    }

    func search() async {
        page = 1
        do {
            let result = try await repository.searchVehicles(query, page: page)
            results = .loaded(result.items)
            hasMore = result.hasMore
        } catch is CancellationError {
            // A newer search superseded this one.
        } catch {
            results = .failed(error.localizedDescription)
        }
    }

    func loadMoreIfNeeded(current vehicle: Vehicle) async {
        guard hasMore, !isLoadingMore, let items = results.value, items.last?.id == vehicle.id else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        do {
            let next = try await repository.searchVehicles(query, page: page + 1)
            page += 1
            results = .loaded(items + next.items)
            hasMore = next.hasMore
        } catch {
            hasMore = false
        }
    }
}

struct SearchView: View {
    @State private var viewModel: SearchViewModel
    @State private var isShowingFilters = false
    @State private var usesGrid = false

    init(dependencies: AppDependencies, initialQuery: VehicleSearchQuery) {
        self.viewModel = SearchViewModel(query: initialQuery, repository: dependencies.vehicles)
    }

    private let gridColumns = [GridItem(.adaptive(minimum: 160), spacing: 14)]

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                typeChips
                toolbarRow
                results
            }
            .padding(.vertical, 8)
        }
        .screenBackground()
        .navigationTitle("Explore")
        .searchable(text: $viewModel.query.text, prompt: "Search brand or model")
        .refreshable { await viewModel.search() }
        // Debounced search whenever any criteria change.
        .task(id: viewModel.query) {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            await viewModel.search()
        }
        .sheet(isPresented: $isShowingFilters) {
            FilterSheet(query: $viewModel.query)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private var typeChips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ChipButton(title: "All", isSelected: viewModel.query.type == nil) {
                    viewModel.query.type = nil
                }
                ForEach(VehicleType.allCases.filter { $0 != .other }) { type in
                    ChipButton(title: type.title, symbol: type.symbol, isSelected: viewModel.query.type == type) {
                        viewModel.query.type = viewModel.query.type == type ? nil : type
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 4)
        }
        .scrollIndicators(.hidden)
    }

    private var toolbarRow: some View {
        HStack(spacing: 10) {
            if !viewModel.query.city.isEmpty {
                Label(viewModel.query.city, systemImage: "mappin.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NexaColor.primary)
            }
            if let count = viewModel.results.value?.count {
                Text("\(count) vehicles")
                    .font(.subheadline)
                    .foregroundStyle(NexaColor.textSecondary)
                    .contentTransition(.numericText())
            }
            Spacer()

            Menu {
                Picker("Sort", selection: $viewModel.query.sort) {
                    ForEach(VehicleSortOption.allCases) { Text($0.title).tag($0) }
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .frame(width: 40, height: 40)
            }
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel("Sort")

            Button {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { usesGrid.toggle() }
            } label: {
                Image(systemName: usesGrid ? "list.bullet" : "square.grid.2x2")
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 40, height: 40)
            }
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel(usesGrid ? "Show as list" : "Show as grid")

            Button {
                isShowingFilters = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .frame(width: 40, height: 40)
                    .overlay(alignment: .topTrailing) {
                        if viewModel.query.activeFilterCount > 0 {
                            Text("\(viewModel.query.activeFilterCount)")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 16, height: 16)
                                .background(NexaColor.primary, in: Circle())
                                .transition(.scale)
                        }
                    }
            }
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel("Filters, \(viewModel.query.activeFilterCount) active")
        }
        .foregroundStyle(NexaColor.secondary)
        .padding(.horizontal, 20)
    }

    @ViewBuilder
    private var results: some View {
        switch viewModel.results {
        case .loading:
            resultList(Array(MockData.vehicles.prefix(4)))
                .skeleton(true)
        case .failed(let message):
            ErrorStateView(message: message) { await viewModel.search() }
        case .loaded(let vehicles) where vehicles.isEmpty:
            EmptyStateView(
                symbol: "car.side.and.exclamationmark",
                title: "No vehicles found",
                message: "Try a different location, dates, or fewer filters.",
                actionTitle: "Clear filters"
            ) {
                let text = viewModel.query.text
                viewModel.query = VehicleSearchQuery()
                viewModel.query.text = text
            }
        case .loaded(let vehicles):
            resultList(vehicles)
            if viewModel.isLoadingMore {
                ProgressView().frame(maxWidth: .infinity).padding()
            }
        }
    }

    @ViewBuilder
    private func resultList(_ vehicles: [Vehicle]) -> some View {
        Group {
            if usesGrid {
                LazyVGrid(columns: gridColumns, spacing: 14) {
                    ForEach(Array(vehicles.enumerated()), id: \.element.id) { index, vehicle in
                        link(for: vehicle, index: index) { VehicleCard(vehicle: vehicle, width: nil) }
                    }
                }
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(Array(vehicles.enumerated()), id: \.element.id) { index, vehicle in
                        link(for: vehicle, index: index) { VehicleRow(vehicle: vehicle) }
                    }
                }
            }
        }
        .padding(.horizontal, 20)
    }

    private func link<Content: View>(for vehicle: Vehicle, index: Int, @ViewBuilder content: () -> Content) -> some View {
        let transitionID = "search-\(vehicle.id)"
        return NavigationLink(value: AppRoute.vehicle(vehicle, transitionID: transitionID)) {
            content().zoomSource(id: transitionID)
        }
        .buttonStyle(PressableButtonStyle())
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
        .task { await viewModel.loadMoreIfNeeded(current: vehicle) }
    }
}

/// Filter options for vehicle search.
struct FilterSheet: View {
    @Binding var query: VehicleSearchQuery
    @State private var draft = VehicleSearchQuery()
    @Environment(\.dismiss) private var dismiss

    private let ratingOptions: [Double?] = [nil, 4.0, 4.5]

    var body: some View {
        NavigationStack {
            Form {
                Section("Vehicle type") {
                    ScrollView(.horizontal) {
                        HStack {
                            ChipButton(title: "Any", isSelected: draft.type == nil) { draft.type = nil }
                            ForEach(VehicleType.allCases.filter { $0 != .other }) { type in
                                ChipButton(title: type.title, symbol: type.symbol, isSelected: draft.type == type) { draft.type = type }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .scrollIndicators(.hidden)
                }

                Section {
                    let maxPrice = Binding(
                        get: { Double(draft.maxPricePerDay ?? 15_000) },
                        set: { draft.maxPricePerDay = $0 >= 15_000 ? nil : Int($0) }
                    )
                    Slider(value: maxPrice, in: 500...15_000, step: 500)
                        .tint(NexaColor.primary)
                } header: {
                    HStack {
                        Text("Max price per day")
                        Spacer()
                        Text(draft.maxPricePerDay.map { Money.npr($0).formatted } ?? "Any")
                            .foregroundStyle(NexaColor.primary)
                            .contentTransition(.numericText())
                    }
                }

                Section("Transmission") {
                    Picker("Transmission", selection: $draft.transmission) {
                        Text("Any").tag(Transmission?.none)
                        ForEach(Transmission.allCases, id: \.self) { Text($0.title).tag(Optional($0)) }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Fuel type") {
                    Picker("Fuel", selection: $draft.fuelType) {
                        Text("Any").tag(FuelType?.none)
                        ForEach(FuelType.allCases, id: \.self) { Text($0.title).tag(Optional($0)) }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Capacity & rating") {
                    Stepper(value: Binding(get: { draft.minSeats ?? 1 }, set: { draft.minSeats = $0 <= 1 ? nil : $0 }), in: 1...14) {
                        Text(draft.minSeats.map { "At least \($0) seats" } ?? "Any seats")
                    }
                    Picker("Minimum rating", selection: $draft.minRating) {
                        ForEach(ratingOptions, id: \.self) { rating in
                            Text(rating.map { "\($0, specifier: "%.1f")+ ★" } ?? "Any").tag(rating)
                        }
                    }
                    Toggle("Available only", isOn: $draft.availableOnly)
                        .tint(NexaColor.primary)
                }
            }
            .animation(.default, value: draft)
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Reset") {
                        var reset = VehicleSearchQuery()
                        reset.text = draft.text
                        reset.city = draft.city
                        reset.startDate = draft.startDate
                        reset.endDate = draft.endDate
                        draft = reset
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        query = draft
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
            .onAppear { draft = query }
        }
    }
}

#Preview {
    let dependencies = AppDependencies.preview()
    NavigationStack {
        SearchView(dependencies: dependencies, initialQuery: VehicleSearchQuery())
            .appRouteDestinations(dependencies)
    }
    .environment(dependencies.favorites)
}
