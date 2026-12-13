//
//  BookingDetailsView.swift
//  NexaRideApp
//

import SwiftUI

@Observable
final class BookingDetailsViewModel {
    private(set) var booking: Booking
    private(set) var isCancelling = false
    var errorMessage: String?

    @ObservationIgnored private let repository: BookingRepository

    init(booking: Booking, repository: BookingRepository) {
        self.booking = booking
        self.repository = repository
    }

    func refresh() async {
        if let latest = try? await repository.booking(id: booking.id) {
            booking = latest
        }
    }

    func cancel() async {
        isCancelling = true
        defer { isCancelling = false }
        do {
            booking = try await repository.cancelBooking(id: booking.id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct BookingDetailsView: View {
    let dependencies: AppDependencies
    @State private var viewModel: BookingDetailsViewModel
    @State private var isPaying = false
    @State private var isReviewing = false
    @State private var isConfirmingCancel = false

    init(booking: Booking, dependencies: AppDependencies) {
        self.dependencies = dependencies
        self.viewModel = BookingDetailsViewModel(booking: booking, repository: dependencies.bookings)
    }

    private var booking: Booking { viewModel.booking }

    /// Progress milestones for the status timeline.
    private var milestones: [(title: String, reached: Bool)] {
        let order: [BookingStatus] = [.pending, .accepted, .confirmed, .active, .completed]
        let normalized: BookingStatus = booking.status == .awaitingPayment ? .accepted : booking.status
        let index = order.firstIndex(of: normalized) ?? -1
        return [("Requested", index >= 0), ("Accepted", index >= 1), ("Paid", index >= 2), ("On trip", index >= 3), ("Done", index >= 4)]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                if ![.cancelled, .rejected, .refunded, .refundPending].contains(booking.status) {
                    timeline
                }
                tripCard
                paymentCard
                if let refund = booking.refundAmount {
                    Label("Refund of \(refund.formatted) \(booking.status == .refunded ? "completed" : "is being processed").", systemImage: "arrow.uturn.backward.circle.fill")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(NexaColor.primary)
                        .cardStyle()
                }
                actions
            }
            .padding(20)
        }
        .screenBackground()
        .navigationTitle("Booking")
        .navigationBarTitleDisplayMode(.inline)
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: booking)
        .refreshable { await viewModel.refresh() }
        .sheet(isPresented: $isPaying, onDismiss: { Task { await viewModel.refresh() } }) {
            PaymentView(booking: booking, dependencies: dependencies)
        }
        .sheet(isPresented: $isReviewing, onDismiss: { Task { await viewModel.refresh() } }) {
            WriteReviewView(booking: booking, dependencies: dependencies)
                .presentationDetents([.medium, .large])
        }
        .confirmationDialog("Cancel this booking?", isPresented: $isConfirmingCancel, titleVisibility: .visible) {
            Button("Cancel Booking", role: .destructive) {
                Task { await viewModel.cancel() }
            }
            Button("Keep Booking", role: .cancel) {}
        } message: {
            Text(booking.vehicle.cancellationPolicy)
        }
        .alert("Couldn't complete action", isPresented: Binding(get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            VehicleImageView(vehicle: booking.vehicle, cornerRadius: 18, symbolSize: 32)
                .frame(width: 96, height: 84)
            VStack(alignment: .leading, spacing: 6) {
                Text(booking.vehicle.name)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(NexaColor.secondary)
                Text(booking.reference)
                    .font(.subheadline.monospaced())
                    .foregroundStyle(NexaColor.textSecondary)
                    .textSelection(.enabled)
                StatusBadge(title: booking.status.title, tone: booking.status.tone, symbol: booking.status.symbol)
            }
            Spacer(minLength: 0)
        }
        .cardStyle()
    }

    private var timeline: some View {
        HStack(spacing: 0) {
            ForEach(Array(milestones.enumerated()), id: \.offset) { index, milestone in
                VStack(spacing: 6) {
                    ZStack {
                        Circle()
                            .fill(milestone.reached ? AnyShapeStyle(NexaColor.primary) : AnyShapeStyle(NexaColor.textSecondary.opacity(0.2)))
                            .frame(width: 26, height: 26)
                        if milestone.reached {
                            Image(systemName: "checkmark")
                                .font(.caption2.weight(.heavy))
                                .foregroundStyle(.white)
                                .transition(.scale)
                        }
                    }
                    Text(milestone.title)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(milestone.reached ? NexaColor.secondary : NexaColor.textSecondary)
                        .fixedSize()
                }
                if index < milestones.count - 1 {
                    Rectangle()
                        .fill(milestones[index + 1].reached ? NexaColor.primary : NexaColor.textSecondary.opacity(0.2))
                        .frame(height: 3)
                        .padding(.bottom, 20)
                }
            }
        }
        .cardStyle()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Booking progress: \(booking.status.title)")
    }

    private var tripCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Trip details", systemImage: "car.side.fill").font(.headline)
            InfoRow(title: "Pickup", value: booking.startDate.dayAndTime)
            InfoRow(title: "Return", value: booking.endDate.dayAndTime)
            InfoRow(title: "Location", value: "\(booking.pickupLocation.name), \(booking.pickupLocation.city)")
            if let notes = booking.notes {
                InfoRow(title: "Notes", value: notes)
            }
        }
        .foregroundStyle(NexaColor.secondary)
        .cardStyle()
    }

    private var paymentCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Payment", systemImage: "creditcard.fill").font(.headline)
            HStack {
                Text("Status").foregroundStyle(NexaColor.textSecondary)
                Spacer()
                StatusBadge(title: booking.paymentStatus.title, tone: booking.paymentStatus.tone)
            }
            .font(.subheadline)
            InfoRow(title: "Total", value: booking.total.formatted, emphasized: true, valueColor: NexaColor.primary)
        }
        .foregroundStyle(NexaColor.secondary)
        .cardStyle()
    }

    @ViewBuilder
    private var actions: some View {
        VStack(spacing: 12) {
            if booking.canPay {
                PrimaryButton(title: "Pay \(booking.total.formatted)", systemImage: "lock.fill") { isPaying = true }
            }
            if booking.canReview {
                PrimaryButton(title: "Write a Review", systemImage: "star.fill") { isReviewing = true }
            }
            if [.confirmed, .active].contains(booking.status) {
                SecondaryButton(title: "Get Directions", systemImage: "map.fill") {
                    let location = booking.pickupLocation
                    if let url = URL(string: "maps://?daddr=\(location.latitude),\(location.longitude)") {
                        UIApplication.shared.open(url)
                    }
                }
            }
            if booking.canCancel {
                SecondaryButton(title: "Cancel Booking", systemImage: "xmark.circle", tint: NexaColor.error) {
                    isConfirmingCancel = true
                }
                .disabled(viewModel.isCancelling)
                .opacity(viewModel.isCancelling ? 0.5 : 1)
            }
        }
        .padding(.top, 4)
    }
}

#Preview {
    let dependencies = AppDependencies.preview()
    NavigationStack {
        BookingDetailsView(booking: MockData.bookings[0], dependencies: dependencies)
    }
}
