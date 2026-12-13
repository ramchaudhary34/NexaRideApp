//
//  AvailabilityView.swift
//  NexaRideApp
//
//  The backend prevents overlaps with confirmed bookings; this screen only edits blocked days.
//

import SwiftUI

struct AvailabilityView: View {
    let vehicle: Vehicle
    private let repository: ProviderRepository

    @State private var blockedDates: Set<DateComponents> = []
    @State private var savedDates: Set<DateComponents> = []
    @State private var isLoading = true
    @State private var submission = AuthSubmission()
    @State private var didSave = false

    init(vehicle: Vehicle, dependencies: AppDependencies) {
        self.vehicle = vehicle
        repository = dependencies.provider
    }

    private var hasChanges: Bool { blockedDates != savedDates }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 14) {
                    VehicleImageView(vehicle: vehicle, cornerRadius: 14, symbolSize: 24)
                        .frame(width: 70, height: 58)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vehicle.name).font(.headline)
                        Text("\(blockedDates.count) day\(blockedDates.count == 1 ? "" : "s") blocked")
                            .font(.subheadline)
                            .foregroundStyle(NexaColor.textSecondary)
                            .contentTransition(.numericText())
                    }
                }
                .foregroundStyle(NexaColor.secondary)

                Label("Tap dates to block them. Customers can't request blocked days.", systemImage: "hand.tap.fill")
                    .font(.footnote)
                    .foregroundStyle(NexaColor.textSecondary)

                MultiDatePicker("Blocked dates", selection: $blockedDates, in: Date.now...)
                    .tint(NexaColor.error)
                    .cardStyle(padding: 8)
                    .skeleton(isLoading)
                    .environment(\.calendar, .nepal)

                if let message = submission.bannerMessage {
                    Text(message).font(.footnote).foregroundStyle(NexaColor.error)
                }

                PrimaryButton(title: didSave ? "Saved" : "Save Availability", systemImage: didSave ? "checkmark" : "calendar.badge.checkmark", isLoading: submission.isLoading) {
                    Task { await save() }
                }
                .disabled(!hasChanges)
                .opacity(hasChanges || didSave ? 1 : 0.5)
            }
            .padding(20)
        }
        .screenBackground()
        .navigationTitle("Availability")
        .animation(.default, value: blockedDates.count)
        .sensoryFeedback(.success, trigger: didSave)
        .task {
            let dates = (try? await repository.blockedDates(vehicleId: vehicle.id)) ?? []
            blockedDates = dates
            savedDates = dates
            isLoading = false
        }
        .onChange(of: blockedDates) { didSave = false }
    }

    private func save() async {
        let dates = blockedDates
        let done: Bool? = await submission.run {
            try await repository.updateBlockedDates(vehicleId: vehicle.id, dates: dates)
            return true
        }
        if done == true {
            savedDates = dates
            withAnimation { didSave = true }
        }
    }
}

#Preview {
    NavigationStack {
        AvailabilityView(vehicle: MockData.vehicles[0], dependencies: .preview())
    }
}
