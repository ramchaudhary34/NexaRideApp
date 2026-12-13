//
//  PaymentView.swift
//  NexaRideApp
//
//  Payment is only shown as successful after the backend verifies it (PRD §13.3).
//

import AuthenticationServices
import SwiftUI

@Observable
final class PaymentViewModel {
    enum Phase: Equatable {
        case selecting
        case processing(String)
        case succeeded(PaymentTransaction)
        case failed(String)
    }

    let booking: Booking
    var method: PaymentMethod = .esewa
    private(set) var phase: Phase = .selecting

    /// Stable per attempt so retries after a timeout don't double-charge.
    @ObservationIgnored private var idempotencyKey = UUID()
    @ObservationIgnored private let repository: PaymentRepository

    init(booking: Booking, repository: PaymentRepository) {
        self.booking = booking
        self.repository = repository
    }

    /// - Parameter openCheckout: Presents the provider's hosted checkout and returns when the user comes back.
    func pay(openCheckout: (URL) async throws -> Void) async {
        phase = .processing("Contacting \(method.title)…")
        do {
            let initiation = try await repository.initiatePayment(bookingId: booking.id, method: method, idempotencyKey: idempotencyKey)
            if let checkoutURL = initiation.checkoutUrl {
                try await openCheckout(checkoutURL)
            }
            // Never trust the redirect alone — ask the backend to verify with the provider.
            phase = .processing("Verifying payment…")
            let transaction = try await repository.verifyPayment(id: initiation.paymentId)
            if transaction.status == .paid {
                phase = .succeeded(transaction)
            } else {
                phase = .failed("Payment wasn't completed. You haven't been charged.")
                idempotencyKey = UUID()
            }
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            phase = .failed("Payment was cancelled.")
            idempotencyKey = UUID()
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    func retry() {
        phase = .selecting
    }
}

struct PaymentView: View {
    @State private var viewModel: PaymentViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession

    init(booking: Booking, dependencies: AppDependencies) {
        self.viewModel = PaymentViewModel(booking: booking, repository: dependencies.payments)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                switch viewModel.phase {
                case .selecting:
                    selection.transition(.opacity)
                case .processing(let message):
                    processing(message).transition(.opacity.combined(with: .scale(scale: 0.95)))
                case .succeeded(let transaction):
                    success(transaction).transition(.opacity.combined(with: .scale(scale: 0.9)))
                case .failed(let message):
                    failure(message).transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .screenBackground()
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: viewModel.phase)
            .navigationTitle("Payment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                        .disabled(isProcessing)
                }
            }
            .sensoryFeedback(.success, trigger: isSuccess)
        }
        .interactiveDismissDisabled(isProcessing)
    }

    private var isProcessing: Bool {
        if case .processing = viewModel.phase { return true }
        return false
    }

    private var isSuccess: Bool {
        if case .succeeded = viewModel.phase { return true }
        return false
    }

    private var selection: some View {
        @Bindable var viewModel = viewModel
        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(spacing: 6) {
                    Text("Amount due").font(.subheadline).foregroundStyle(NexaColor.textSecondary)
                    Text(viewModel.booking.total.formatted)
                        .font(.system(size: 40, weight: .heavy, design: .rounded))
                        .foregroundStyle(NexaColor.primary)
                    Text("\(viewModel.booking.vehicle.name) · \(viewModel.booking.reference)")
                        .font(.footnote)
                        .foregroundStyle(NexaColor.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .cardStyle(padding: 22)

                Text("Choose payment method").font(.headline).foregroundStyle(NexaColor.secondary)

                ForEach(PaymentMethod.allCases) { method in
                    let isSelected = viewModel.method == method
                    Button {
                        viewModel.method = method
                    } label: {
                        HStack(spacing: 14) {
                            Text(String(method.title.prefix(1)))
                                .font(.title2.weight(.heavy))
                                .foregroundStyle(.white)
                                .frame(width: 52, height: 52)
                                .background(Color(hex: method.brandHex), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(method.title).font(.headline).foregroundStyle(NexaColor.secondary)
                                Text(method.subtitle).font(.caption).foregroundStyle(NexaColor.textSecondary)
                            }
                            Spacer()
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.title2)
                                .foregroundStyle(isSelected ? NexaColor.primary : NexaColor.textSecondary.opacity(0.4))
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .cardStyle()
                        .overlay {
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .strokeBorder(isSelected ? NexaColor.primary : .clear, lineWidth: 2)
                        }
                        .scaleEffect(isSelected ? 1.02 : 1)
                    }
                    .buttonStyle(.plain)
                    .disabled(!method.isAvailable)
                    .opacity(method.isAvailable ? 1 : 0.5)
                    .animation(.spring(response: 0.35, dampingFraction: 0.7), value: isSelected)
                    .sensoryFeedback(.selection, trigger: isSelected)
                }

                Label("You'll be redirected to \(viewModel.method.title) to complete payment securely. NexaRide never sees your wallet credentials.", systemImage: "lock.shield.fill")
                    .font(.footnote)
                    .foregroundStyle(NexaColor.textSecondary)

                PrimaryButton(title: "Pay with \(viewModel.method.title)", systemImage: "arrow.right") {
                    Task {
                        await viewModel.pay { url in
                            _ = try await webAuthenticationSession.authenticate(
                                using: url,
                                callback: .customScheme("nexaride"),
                                preferredBrowserSession: .ephemeral,
                                additionalHeaderFields: [:]
                            )
                        }
                    }
                }
            }
            .padding(20)
        }
    }

    private func processing(_ message: String) -> some View {
        VStack(spacing: 24) {
            ZStack {
                Circle()
                    .stroke(NexaColor.primary.opacity(0.15), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: 0.3)
                    .stroke(NexaColor.primary, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .phaseAnimator([0.0, 360.0]) { content, angle in
                        content.rotationEffect(.degrees(angle))
                    } animation: { _ in .linear(duration: 1) }
                Image(systemName: "lock.fill")
                    .font(.title)
                    .foregroundStyle(NexaColor.primary)
                    .symbolEffect(.pulse)
            }
            .frame(width: 96, height: 96)
            Text(message)
                .font(.headline)
                .foregroundStyle(NexaColor.secondary)
                .contentTransition(.opacity)
            Text("Please don't close this screen.")
                .font(.subheadline)
                .foregroundStyle(NexaColor.textSecondary)
        }
    }

    private func success(_ transaction: PaymentTransaction) -> some View {
        VStack(spacing: 18) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 88))
                .foregroundStyle(NexaColor.success)
                .symbolEffect(.bounce, options: .repeat(2))
            Text("Payment successful")
                .font(.title.weight(.bold))
                .foregroundStyle(NexaColor.secondary)
            VStack(spacing: 10) {
                InfoRow(title: "Amount", value: transaction.amount.formatted, emphasized: true, valueColor: NexaColor.primary)
                InfoRow(title: "Method", value: transaction.method.title)
                InfoRow(title: "Booking", value: transaction.bookingReference)
                InfoRow(title: "Date", value: transaction.createdAt.dayAndTime)
            }
            .cardStyle()
            Text("Your booking is confirmed. Have a great ride!")
                .foregroundStyle(NexaColor.textSecondary)
            PrimaryButton(title: "Done", systemImage: "checkmark") { dismiss() }
        }
        .padding(24)
    }

    private func failure(_ message: String) -> some View {
        VStack(spacing: 18) {
            Image(systemName: "xmark.octagon.fill")
                .font(.system(size: 80))
                .foregroundStyle(NexaColor.error)
                .symbolEffect(.wiggle, options: .nonRepeating)
            Text("Payment not completed")
                .font(.title2.weight(.bold))
                .foregroundStyle(NexaColor.secondary)
            Text(message)
                .foregroundStyle(NexaColor.textSecondary)
                .multilineTextAlignment(.center)
            PrimaryButton(title: "Try Again", systemImage: "arrow.clockwise") { viewModel.retry() }
            SecondaryButton(title: "Pay Later") { dismiss() }
        }
        .padding(24)
    }
}

struct PaymentHistoryView: View {
    @State private var transactions: Loadable<[PaymentTransaction]> = .loading
    private let repository: PaymentRepository

    init(dependencies: AppDependencies) {
        repository = dependencies.payments
    }

    var body: some View {
        List {
            switch transactions {
            case .loading:
                ProgressView().frame(maxWidth: .infinity)
            case .failed(let message):
                ErrorStateView(message: message) { await load() }
            case .loaded(let items) where items.isEmpty:
                EmptyStateView(symbol: "creditcard", title: "No transactions", message: "Your payments and refunds will appear here.")
            case .loaded(let items):
                ForEach(items) { transaction in
                    HStack(spacing: 12) {
                        Text(String(transaction.method.title.prefix(1)))
                            .font(.headline.weight(.heavy))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(Color(hex: transaction.method.brandHex), in: RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(transaction.bookingReference).font(.subheadline.weight(.semibold))
                            Text(transaction.createdAt.mediumDate).font(.caption).foregroundStyle(NexaColor.textSecondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text(transaction.amount.formatted).font(.subheadline.weight(.bold))
                            StatusBadge(title: transaction.status.title, tone: transaction.status.tone)
                        }
                    }
                }
            }
        }
        .navigationTitle("Payment History")
        .refreshable { await load() }
        .task { await load() }
    }

    private func load() async {
        transactions = await Loadable.from { try await repository.paymentHistory() }
    }
}

#Preview {
    PaymentView(booking: MockData.bookings[0], dependencies: .preview())
}
