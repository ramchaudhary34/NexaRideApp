//
//  ProviderDashboardView.swift
//  NexaRideApp
//
//  All statistics come from the backend (PRD §14.2).
//

import SwiftUI

@Observable
final class ProviderDashboardViewModel {
    private(set) var dashboard: Loadable<ProviderDashboard> = .loading
    private(set) var profile: ProviderProfile?

    @ObservationIgnored private let repository: ProviderRepository

    init(repository: ProviderRepository) {
        self.repository = repository
    }

    func load() async {
        async let profile = try? repository.providerProfile()
        async let dashboard = Loadable.from { try await repository.dashboard() }
        self.profile = await profile ?? nil
        self.dashboard = await dashboard
    }
}

struct ProviderDashboardView: View {
    @State private var viewModel: ProviderDashboardViewModel
    @State private var hasAppeared = false
    @Environment(\.navigate) private var navigate

    init(dependencies: AppDependencies) {
        self.viewModel = ProviderDashboardViewModel(repository: dependencies.provider)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                VStack(alignment: .leading, spacing: 22) {
                    if let profile = viewModel.profile, profile.verificationStatus != .approved {
                        verificationBanner(profile).staggeredAppear(hasAppeared, index: 0)
                    }
                    switch viewModel.dashboard {
                    case .loading:
                        content(MockData.dashboard).skeleton(true)
                    case .failed(let message):
                        ErrorStateView(message: message) { await viewModel.load() }
                    case .loaded(let dashboard):
                        content(dashboard)
                    }
                }
                .padding(.horizontal, 20)
            }
            .padding(.bottom, 24)
        }
        .screenBackground()
        .toolbarVisibility(.hidden, for: .navigationBar)
        .refreshable { await viewModel.load() }
        .task {
            hasAppeared = true
            await viewModel.load()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Provider Dashboard")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NexaColor.textSecondary)
                Text(viewModel.profile?.businessName ?? "Your business")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(NexaColor.secondary)
            }

            if case .loaded(let dashboard) = viewModel.dashboard {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Earned this month")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.75))
                    Text(dashboard.earningsThisMonth.formatted)
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
                .background(NexaColor.primary, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .staggeredAppear(hasAppeared, index: 0)
    }

    private func verificationBanner(_ profile: ProviderProfile) -> some View {
        HStack(spacing: 12) {
            Image(systemName: profile.verificationStatus == .rejected ? "exclamationmark.triangle.fill" : "hourglass")
                .font(.title2)
                .foregroundStyle(profile.verificationStatus.tone.color)
                .symbolEffect(.pulse)
            VStack(alignment: .leading, spacing: 2) {
                Text("Verification: \(profile.verificationStatus.title)").font(.headline)
                Text(profile.rejectionReason ?? "Some features unlock once our team approves your documents.")
                    .font(.caption)
                    .foregroundStyle(NexaColor.textSecondary)
            }
        }
        .foregroundStyle(NexaColor.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    @ViewBuilder
    private func content(_ dashboard: ProviderDashboard) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
            StatTile(title: "Pending requests", value: dashboard.pendingRequests, symbol: "tray.and.arrow.down.fill", color: NexaColor.warning)
            StatTile(title: "Accepted bookings", value: dashboard.acceptedBookings, symbol: "checkmark.circle.fill", color: NexaColor.success)
            StatTile(title: "Active listings", value: dashboard.activeListings, symbol: "car.2.fill", color: NexaColor.primary)
            StatTile(title: "Completed rentals", value: dashboard.completedRentals, symbol: "flag.checkered", color: NexaColor.indigo)
        }
        .staggeredAppear(hasAppeared, index: 1)

        HStack(spacing: 12) {
            PrimaryButton(title: "Add Vehicle", systemImage: "plus") { navigate(.addVehicle) }
        }
        .staggeredAppear(hasAppeared, index: 2)

        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Recent activity")
            ForEach(dashboard.recentActivity) { item in
                HStack(spacing: 14) {
                    Image(systemName: item.symbol)
                        .foregroundStyle(NexaColor.primary)
                        .frame(width: 40, height: 40)
                        .background(NexaColor.primarySoft, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title).font(.subheadline.weight(.semibold)).foregroundStyle(NexaColor.secondary)
                        Text(item.subtitle).font(.caption).foregroundStyle(NexaColor.textSecondary)
                    }
                    Spacer()
                    Text(item.date.relative).font(.caption2).foregroundStyle(NexaColor.textSecondary)
                }
                .cardStyle(padding: 12)
            }
        }
        .staggeredAppear(hasAppeared, index: 3)
    }
}

/// Numeric metric card that counts up when it appears.
struct StatTile: View {
    let title: LocalizedStringKey
    let value: Int
    let symbol: String
    let color: Color

    @State private var displayed = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(color)
                .frame(width: 40, height: 40)
                .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Text("\(displayed)")
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .foregroundStyle(NexaColor.secondary)
                .contentTransition(.numericText(value: Double(displayed)))
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(NexaColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue("\(value)")
        .onAppear {
            withAnimation(.spring(response: 0.9, dampingFraction: 0.8).delay(0.2)) { displayed = value }
        }
        .onChange(of: value) { _, newValue in
            withAnimation(.spring) { displayed = newValue }
        }
    }
}

#Preview {
    let dependencies = AppDependencies.preview()
    NavigationStack {
        ProviderDashboardView(dependencies: dependencies)
            .appRouteDestinations(dependencies)
    }
}
