//
//  HomeView.swift
//  NexaRideApp
//

import SwiftUI

@Observable
final class HomeViewModel {
    private(set) var categories: Loadable<[VehicleCategory]> = .loading
    private(set) var featured: Loadable<[Vehicle]> = .loading
    private(set) var popular: Loadable<[Vehicle]> = .loading
    private(set) var unreadNotifications = 0

    @ObservationIgnored private let dependencies: AppDependencies

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
    }

    func load() async {
        let vehicles = dependencies.vehicles
        async let categories = Loadable.from { try await vehicles.categories() }
        async let featured = Loadable.from { try await vehicles.featuredVehicles() }
        async let popular = Loadable.from { try await vehicles.popularVehicles() }
        async let notifications = try? dependencies.notifications.notifications()

        self.categories = await categories
        self.featured = await featured
        self.popular = await popular
        unreadNotifications = (await notifications)?.filter { !$0.isRead }.count ?? 0
    }
}

struct HomeView: View {
    @State private var viewModel: HomeViewModel
    @State private var query = VehicleSearchQuery(startDate: .now, endDate: .now.addingTimeInterval(2 * 86_400))
    @State private var hasAppeared = false
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.navigate) private var navigate

    private let cities = ["Kathmandu", "Pokhara", "Lalitpur", "Chitwan", "Bhaktapur"]

    init(dependencies: AppDependencies) {
        self.viewModel = HomeViewModel(dependencies: dependencies)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header
                searchCard
                    .padding(.horizontal, 20)
                    .staggeredAppear(hasAppeared, index: 1)

                categoriesSection.staggeredAppear(hasAppeared, index: 2)
                promoBanner.padding(.horizontal, 20).staggeredAppear(hasAppeared, index: 3)
                featuredSection.staggeredAppear(hasAppeared, index: 4)
                citiesSection.staggeredAppear(hasAppeared, index: 5)
                popularSection.padding(.horizontal, 20).staggeredAppear(hasAppeared, index: 6)
            }
            .padding(.bottom, 32)
        }
        .screenBackground()
        .toolbarVisibility(.hidden, for: .navigationBar)
        .refreshable { await viewModel.load() }
        .task {
            hasAppeared = true
            if viewModel.featured.value == nil { await viewModel.load() }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            AvatarView(name: coordinator.currentUser?.fullName ?? "Guest", url: coordinator.currentUser?.avatarURL, size: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text("Namaste, \(coordinator.currentUser?.firstName ?? "there")")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(NexaColor.secondary)
                Text("Where are you heading today?")
                    .font(.subheadline)
                    .foregroundStyle(NexaColor.textSecondary)
            }
            Spacer()
            Button {
                navigate(.notifications)
            } label: {
                Image(systemName: "bell")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(NexaColor.secondary)
                    .symbolEffect(.wiggle, value: viewModel.unreadNotifications)
                    .frame(width: 44, height: 44)
                    .background {
                        Circle()
                            .fill(NexaColor.surface)
                            .strokeBorder(NexaColor.border, lineWidth: 1)
                    }
                    .overlay(alignment: .topTrailing) {
                        if viewModel.unreadNotifications > 0 {
                            Text("\(viewModel.unreadNotifications)")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(minWidth: 18, minHeight: 18)
                                .background(NexaColor.error, in: Circle())
                                .offset(x: 4, y: -4)
                                .transition(.scale)
                        }
                    }
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel("Notifications, \(viewModel.unreadNotifications) unread")
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .staggeredAppear(hasAppeared, index: 0)
    }

    // MARK: - Search

    private var searchCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "mappin.and.ellipse")
                    .foregroundStyle(NexaColor.primary)
                    .frame(width: 22)
                TextField("Pickup location (e.g. Pokhara)", text: $query.city)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.search)
                    .onSubmit { navigate(.search(query)) }
            }
            .padding(14)
            .background(NexaColor.muted, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            HStack(spacing: 10) {
                dateField("Pickup", date: Binding(
                    get: { query.startDate ?? .now },
                    set: { newValue in
                        query.startDate = newValue
                        if let end = query.endDate, end <= newValue {
                            query.endDate = newValue.addingTimeInterval(86_400)
                        }
                    }
                ), range: Date.now...)
                dateField("Return", date: Binding(
                    get: { query.endDate ?? .now.addingTimeInterval(86_400) },
                    set: { query.endDate = $0 }
                ), range: (query.startDate ?? .now).addingTimeInterval(3_600)...)
            }

            PrimaryButton(title: "Search Vehicles", systemImage: "magnifyingglass") {
                navigate(.search(query))
            }
        }
        .cardStyle(padding: 16, cornerRadius: 24)
    }

    private func dateField(_ title: LocalizedStringKey, date: Binding<Date>, range: PartialRangeFrom<Date>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(NexaColor.textSecondary)
            DatePicker(title, selection: date, in: range, displayedComponents: [.date])
                .labelsHidden()
                .datePickerStyle(.compact)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(NexaColor.muted, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Sections

    private var categoriesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Categories").padding(.horizontal, 20)
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    let categories = viewModel.categories.value ?? MockData.categories
                    ForEach(categories) { category in
                        Button {
                            var search = query
                            search.type = category.type
                            navigate(.search(search))
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: category.type.symbol)
                                    .font(.title3)
                                    .foregroundStyle(NexaColor.primary)
                                    .frame(width: 60, height: 60)
                                    .background {
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .fill(NexaColor.surface)
                                            .strokeBorder(NexaColor.border, lineWidth: 1)
                                    }
                                Text(category.name)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(NexaColor.secondary)
                            }
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
                .padding(.horizontal, 20)
                .skeleton(viewModel.categories.isLoading)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var promoBanner: some View {
        Button {
            var search = VehicleSearchQuery()
            search.type = .suv
            navigate(.search(search))
        } label: {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("DASHAIN SPECIAL")
                        .font(.caption.weight(.bold))
                        .tracking(1.2)
                        .foregroundStyle(NexaColor.warning)
                    Text("15% off SUVs")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                    Text("Family trips made easy")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
                ZStack {
                    Circle().fill(.white.opacity(0.1))
                    Image(systemName: "suv.side.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 36)
                        .foregroundStyle(.white)
                }
                .frame(width: 64, height: 64)
                .accessibilityHidden(true)
            }
            .padding(20)
            .background(Color(hex: 0x0F172A), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(.white.opacity(0.08), lineWidth: 1)
            }
        }
        .buttonStyle(PressableButtonStyle())
    }

    private var featuredSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Featured", actionTitle: "See all") {
                var search = VehicleSearchQuery()
                search.sort = .rating
                navigate(.search(search))
            }
            .padding(.horizontal, 20)

            if case .failed(let message) = viewModel.featured {
                ErrorStateView(message: message) { await viewModel.load() }
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 16) {
                        let vehicles = viewModel.featured.value ?? Array(MockData.vehicles.prefix(3))
                        ForEach(vehicles) { vehicle in
                            let transitionID = "featured-\(vehicle.id)"
                            NavigationLink(value: AppRoute.vehicle(vehicle, transitionID: transitionID)) {
                                VehicleCard(vehicle: vehicle)
                                    .zoomSource(id: transitionID)
                            }
                            .buttonStyle(PressableButtonStyle())
                            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                content
                                    .scaleEffect(phase.isIdentity ? 1 : 0.92)
                                    .opacity(phase.isIdentity ? 1 : 0.7)
                            }
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.horizontal, 20)
                    .padding(.vertical, 6)
                    .skeleton(viewModel.featured.isLoading)
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
            }
        }
    }

    private var citiesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Popular locations").padding(.horizontal, 20)
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(cities, id: \.self) { city in
                        ChipButton(title: city, symbol: "mappin", isSelected: false) {
                            var search = query
                            search.city = city
                            navigate(.search(search))
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var popularSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Popular near you")
            let vehicles = viewModel.popular.value ?? Array(MockData.vehicles.prefix(3))
            LazyVStack(spacing: 12) {
                ForEach(vehicles.prefix(5)) { vehicle in
                    let transitionID = "popular-\(vehicle.id)"
                    NavigationLink(value: AppRoute.vehicle(vehicle, transitionID: transitionID)) {
                        VehicleRow(vehicle: vehicle)
                            .zoomSource(id: transitionID)
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
            .skeleton(viewModel.popular.isLoading)
        }
    }
}

#Preview {
    let dependencies = AppDependencies.preview()
    let coordinator = AppCoordinator(dependencies: dependencies)
    coordinator.didAuthenticate(MockData.user)
    return CustomerTabView(dependencies: dependencies)
        .environment(coordinator)
}
