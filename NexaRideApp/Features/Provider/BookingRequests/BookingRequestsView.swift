//
//  BookingRequestsView.swift
//  NexaRideApp
//

import SwiftUI

@Observable
final class BookingRequestsViewModel {
    private(set) var requests: Loadable<[Booking]> = .loading
    private(set) var processingIDs: Set<UUID> = []
    var showsPendingOnly = true
    var errorMessage: String?

    @ObservationIgnored private let repository: ProviderRepository

    init(repository: ProviderRepository) {
        self.repository = repository
    }

    var visible: [Booking] {
        let all = requests.value ?? []
        return showsPendingOnly ? all.filter { $0.status == .pending } : all
    }

    var pendingCount: Int { (requests.value ?? []).filter { $0.status == .pending }.count }

    func load() async {
        requests = await Loadable.from { try await repository.bookingRequests() }
    }

    func accept(_ booking: Booking) async {
        await perform(booking) { try await repository.acceptBooking(id: booking.id) }
    }

    func reject(_ booking: Booking, reason: String) async {
        await perform(booking) { try await repository.rejectBooking(id: booking.id, reason: reason) }
    }

    private func perform(_ booking: Booking, _ operation: () async throws -> Booking) async {
        processingIDs.insert(booking.id)
        defer { processingIDs.remove(booking.id) }
        do {
            let updated = try await operation()
            guard var items = requests.value, let index = items.firstIndex(where: { $0.id == updated.id }) else { return }
            items[index] = updated
            requests = .loaded(items)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct BookingRequestsView: View {
    @State private var viewModel: BookingRequestsViewModel
    @State private var bookingToReject: Booking?
    @State private var lastDecision = 0

    init(dependencies: AppDependencies) {
        self.viewModel = BookingRequestsViewModel(repository: dependencies.provider)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: 16) {
                Picker("Show", selection: $viewModel.showsPendingOnly) {
                    Text("Pending (\(viewModel.pendingCount))").tag(true)
                    Text("All").tag(false)
                }
                .pickerStyle(.segmented)

                switch viewModel.requests {
                case .loading:
                    ForEach(MockData.requests.prefix(2)) { card(for: $0) }.skeleton(true)
                case .failed(let message):
                    ErrorStateView(message: message) { await viewModel.load() }
                case .loaded:
                    if viewModel.visible.isEmpty {
                        EmptyStateView(symbol: "tray.fill", title: "No pending requests", message: "New booking requests will appear here. We'll also send you a notification.")
                    } else {
                        ForEach(viewModel.visible) { booking in
                            card(for: booking)
                                .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .trailing).combined(with: .opacity)))
                        }
                    }
                }
            }
            .padding(20)
            .animation(.spring(response: 0.45, dampingFraction: 0.82), value: viewModel.visible)
        }
        .screenBackground()
        .navigationTitle("Booking Requests")
        .refreshable { await viewModel.load() }
        .task { await viewModel.load() }
        .sensoryFeedback(.success, trigger: lastDecision)
        .sheet(item: $bookingToReject) { booking in
            RejectSheet(booking: booking) { reason in
                Task {
                    await viewModel.reject(booking, reason: reason)
                    lastDecision += 1
                }
            }
            .presentationDetents([.medium])
        }
        .alert("Couldn't update request", isPresented: Binding(get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    private func card(for booking: Booking) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            BookingCard(booking: booking)
            if booking.canAccept {
                HStack(spacing: 12) {
                    if viewModel.processingIDs.contains(booking.id) {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 52)
                    } else {
                        SecondaryButton(title: "Reject", systemImage: "xmark", tint: NexaColor.error) {
                            bookingToReject = booking
                        }
                        Button {
                            Task {
                                await viewModel.accept(booking)
                                lastDecision += 1
                            }
                        } label: {
                            Label("Accept", systemImage: "checkmark")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(NexaColor.success, in: Capsule())
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
                .transition(.opacity)
            }
        }
    }
}

private struct RejectSheet: View {
    let booking: Booking
    let onReject: (String) -> Void

    private let reasons = ["Vehicle unavailable on these dates", "Vehicle under maintenance", "Customer documents insufficient", "Other"]
    @State private var reason = "Vehicle unavailable on these dates"
    @State private var details = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Reason") {
                    Picker("Reason", selection: $reason) {
                        ForEach(reasons, id: \.self) { Text($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                    if reason == "Other" {
                        TextField("Tell the customer why", text: $details, axis: .vertical)
                    }
                }
            }
            .navigationTitle("Reject \(booking.reference)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Reject", role: .destructive) {
                        onReject(reason == "Other" ? details : reason)
                        dismiss()
                    }
                    .disabled(reason == "Other" && details.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        BookingRequestsView(dependencies: .preview())
    }
}
