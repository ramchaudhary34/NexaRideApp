//
//  EarningsView.swift
//  NexaRideApp
//
//  Shows backend-reported figures only — payouts are never calculated on device (PRD §14.7).
//

import SwiftUI

struct EarningsView: View {
    private let repository: ProviderRepository
    @State private var earnings: Loadable<EarningsSummary> = .loading
    @State private var hasAppeared = false

    init(dependencies: AppDependencies) {
        repository = dependencies.provider
    }

    var body: some View {
        ScrollView {
            switch earnings {
            case .loading:
                content(MockData.earnings).skeleton(true)
            case .failed(let message):
                ErrorStateView(message: message) { await load() }
            case .loaded(let summary):
                content(summary)
            }
        }
        .screenBackground()
        .navigationTitle("Earnings")
        .refreshable { await load() }
        .task {
            hasAppeared = true
            await load()
        }
    }

    private func load() async {
        earnings = await Loadable.from { try await repository.earnings() }
    }

    private func content(_ summary: EarningsSummary) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Net payout")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.75))
                Text(summary.netPayout.formatted)
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
                HStack(spacing: 16) {
                    Label("Pending \(summary.pendingSettlement.formatted)", systemImage: "clock")
                    Label("Settled \(summary.completedSettlement.formatted)", systemImage: "checkmark.circle")
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.85))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(NexaColor.primary, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .staggeredAppear(hasAppeared, index: 0)

            VStack(spacing: 12) {
                InfoRow(title: "Gross rental value", value: summary.gross.formatted)
                InfoRow(title: "Platform fees", value: "− \(summary.platformFees.formatted)", valueColor: NexaColor.textSecondary)
                InfoRow(title: "Refunds", value: "− \(summary.refunds.formatted)", valueColor: NexaColor.error)
                Divider()
                InfoRow(title: "Your payout", value: summary.netPayout.formatted, emphasized: true, valueColor: NexaColor.success)
            }
            .cardStyle()
            .staggeredAppear(hasAppeared, index: 1)

            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Booking earnings")
                ForEach(summary.transactions) { transaction in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(transaction.vehicleName).font(.subheadline.weight(.semibold))
                                Text("\(transaction.bookingReference) · \(transaction.date.mediumDate)")
                                    .font(.caption)
                                    .foregroundStyle(NexaColor.textSecondary)
                            }
                            Spacer()
                            StatusBadge(title: transaction.isSettled ? "Settled" : "Pending", tone: transaction.isSettled ? .success : .warning)
                        }
                        HStack {
                            Text("Gross \(transaction.gross.formatted)")
                            Text("· Fee \(transaction.platformFee.formatted)")
                            Spacer()
                            Text(transaction.payout.formatted).fontWeight(.bold).foregroundStyle(NexaColor.primary)
                        }
                        .font(.caption)
                        .foregroundStyle(NexaColor.textSecondary)
                    }
                    .foregroundStyle(NexaColor.secondary)
                    .cardStyle(padding: 14)
                }
            }
            .staggeredAppear(hasAppeared, index: 2)
        }
        .padding(20)
    }
}

#Preview {
    NavigationStack {
        EarningsView(dependencies: .preview())
    }
}
