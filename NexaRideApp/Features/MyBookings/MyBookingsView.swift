//
//  MyBookingsView.swift
//  NexaRideApp
//

import SwiftUI

@Observable
final class MyBookingsViewModel {
    private(set) var bookings: Loadable<[Booking]> = .loading
    var filter: BookingFilter = .upcoming

    @ObservationIgnored private let repository: BookingRepository

    init(repository: BookingRepository) {
        self.repository = repository
    }

    var filtered: [Booking] {
        (bookings.value ?? []).filter { $0.status.filter == filter }
    }

    func count(for filter: BookingFilter) -> Int {
        (bookings.value ?? []).filter { $0.status.filter == filter }.count
    }

    func load() async {
        bookings = await Loadable.from { try await repository.bookings() }
    }
}

struct MyBookingsView: View {
    @State private var viewModel: MyBookingsViewModel
    @Namespace private var filterNamespace

    init(dependencies: AppDependencies) {
        self.viewModel = MyBookingsViewModel(repository: dependencies.bookings)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                filterBar
                content
            }
            .padding(.vertical, 8)
        }
        .screenBackground()
        .navigationTitle("My Bookings")
        .refreshable { await viewModel.load() }
        // Reload whenever the tab appears so status changes (e.g. payments) are reflected.
        .task { await viewModel.load() }
    }

    private var filterBar: some View {
        HStack(spacing: 4) {
            ForEach(BookingFilter.allCases) { filter in
                let isSelected = viewModel.filter == filter
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { viewModel.filter = filter }
                } label: {
                    VStack(spacing: 2) {
                        Text(filter.title)
                            .font(.subheadline.weight(.semibold))
                        if viewModel.count(for: filter) > 0 {
                            Text("\(viewModel.count(for: filter))")
                                .font(.caption2.weight(.bold))
                                .opacity(0.8)
                        }
                    }
                    .foregroundStyle(isSelected ? .white : NexaColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(NexaColor.primary)
                                .matchedGeometryEffect(id: "filter", in: filterNamespace)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(NexaColor.surface, in: Capsule())
        .shadow(color: .black.opacity(0.05), radius: 8, y: 3)
        .padding(.horizontal, 20)
        .sensoryFeedback(.selection, trigger: viewModel.filter)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.bookings {
        case .loading:
            LazyVStack(spacing: 14) {
                ForEach(MockData.bookings.prefix(3)) { BookingCard(booking: $0) }
            }
            .padding(.horizontal, 20)
            .skeleton(true)
        case .failed(let message):
            ErrorStateView(message: message) { await viewModel.load() }
        case .loaded:
            if viewModel.filtered.isEmpty {
                EmptyStateView(
                    symbol: "calendar.badge.clock",
                    title: "No \(viewModel.filter.title.lowercased()) bookings",
                    message: "When you book a vehicle, it will show up here."
                )
            } else {
                LazyVStack(spacing: 14) {
                    ForEach(Array(viewModel.filtered.enumerated()), id: \.element.id) { index, booking in
                        NavigationLink(value: AppRoute.bookingDetails(booking)) {
                            BookingCard(booking: booking)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
                    }
                }
                .padding(.horizontal, 20)
                .animation(.spring(response: 0.45, dampingFraction: 0.85), value: viewModel.filter)
            }
        }
    }
}

struct BookingCard: View {
    let booking: Booking

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                VehicleImageView(vehicle: booking.vehicle, cornerRadius: 16, symbolSize: 28)
                    .frame(width: 80, height: 70)
                VStack(alignment: .leading, spacing: 4) {
                    Text(booking.vehicle.name)
                        .font(.headline)
                        .foregroundStyle(NexaColor.secondary)
                        .lineLimit(1)
                    Text(booking.reference)
                        .font(.caption.monospaced())
                        .foregroundStyle(NexaColor.textSecondary)
                    StatusBadge(title: booking.status.title, tone: booking.status.tone, symbol: booking.status.symbol)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(NexaColor.textSecondary)
            }

            Divider()

            HStack {
                Label(DateRangeText.short(booking.startDate, booking.endDate), systemImage: "calendar")
                Spacer()
                Text(booking.total.formatted)
                    .fontWeight(.bold)
                    .foregroundStyle(NexaColor.primary)
            }
            .font(.subheadline)
            .foregroundStyle(NexaColor.secondary)

            if let customer = booking.customerName {
                Label(customer, systemImage: "person.fill")
                    .font(.subheadline)
                    .foregroundStyle(NexaColor.textSecondary)
            } else {
                HStack {
                    Text("Payment")
                    Spacer()
                    StatusBadge(title: booking.paymentStatus.title, tone: booking.paymentStatus.tone)
                }
                .font(.subheadline)
                .foregroundStyle(NexaColor.textSecondary)
            }
        }
        .cardStyle()
    }
}

#Preview {
    let dependencies = AppDependencies.preview()
    NavigationStack {
        MyBookingsView(dependencies: dependencies)
            .appRouteDestinations(dependencies)
    }
    .environment(dependencies.favorites)
}
