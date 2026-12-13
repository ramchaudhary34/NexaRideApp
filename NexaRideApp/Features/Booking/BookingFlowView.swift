//
//  BookingFlowView.swift
//  NexaRideApp
//
//  Dates → details → backend quote → confirmation. Availability and price always come from the backend.
//

import SwiftUI

@Observable
final class BookingFlowViewModel {
    enum Step: Int, CaseIterable {
        case dates, details, summary, done

        var title: String {
            switch self {
            case .dates: "Choose dates"
            case .details: "Pickup details"
            case .summary: "Review & confirm"
            case .done: "Request sent"
            }
        }
    }

    let vehicle: Vehicle
    private(set) var step: Step = .dates
    private(set) var isMovingForward = true

    var startDate: Date
    var endDate: Date
    var notes = ""

    private(set) var quote: Loadable<BookingQuote>?
    private(set) var booking: Booking?
    private(set) var isSubmitting = false
    var errorMessage: String?

    /// Reused across retries so a timed-out request can't create a duplicate booking.
    @ObservationIgnored private var idempotencyKey = UUID()
    @ObservationIgnored private let repository: BookingRepository

    init(vehicle: Vehicle, repository: BookingRepository) {
        self.vehicle = vehicle
        self.repository = repository
        let calendar = Calendar.nepal
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: .now) ?? .now
        let start = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: tomorrow) ?? tomorrow
        startDate = start
        endDate = start.addingTimeInterval(vehicle.pricingUnit == .hour ? 4 * 3_600 : 2 * 86_400)
    }

    var datesAreValid: Bool { endDate > startDate && startDate > .now }

    func next() async {
        switch step {
        case .dates:
            guard datesAreValid else {
                errorMessage = "Return time must be after pickup time."
                return
            }
            move(to: .details)
        case .details:
            move(to: .summary)
            await fetchQuote()
        case .summary:
            await confirm()
        case .done:
            break
        }
    }

    func back() {
        guard let previous = Step(rawValue: step.rawValue - 1), step != .done else { return }
        move(to: previous)
    }

    func fetchQuote() async {
        quote = .loading
        quote = await Loadable.from { try await repository.quote(vehicleId: vehicle.id, start: startDate, end: endDate) }
    }

    private func confirm() async {
        guard let quote = quote?.value, quote.isAvailable, !isSubmitting else { return }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        let draft = BookingDraft(
            vehicleId: vehicle.id,
            startDate: startDate,
            endDate: endDate,
            pickupLocation: vehicle.location.name,
            notes: notes.isEmpty ? nil : notes
        )
        do {
            booking = try await repository.createBooking(draft, idempotencyKey: idempotencyKey)
            idempotencyKey = UUID()
            move(to: .done)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func move(to newStep: Step) {
        isMovingForward = newStep.rawValue > step.rawValue
        errorMessage = nil
        step = newStep
    }
}

struct BookingFlowView: View {
    @State private var viewModel: BookingFlowViewModel
    @Environment(\.dismiss) private var dismiss

    init(vehicle: Vehicle, dependencies: AppDependencies) {
        self.viewModel = BookingFlowViewModel(vehicle: vehicle, repository: dependencies.bookings)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if viewModel.step != .done {
                    progress.padding(.horizontal, 20).padding(.top, 8)
                }

                ScrollView {
                    ZStack {
                        stepContent
                            .id(viewModel.step)
                            .transition(.asymmetric(
                                insertion: .move(edge: viewModel.isMovingForward ? .trailing : .leading).combined(with: .opacity),
                                removal: .move(edge: viewModel.isMovingForward ? .leading : .trailing).combined(with: .opacity)
                            ))
                    }
                    .padding(20)
                }

                if viewModel.step != .done { footer }
            }
            .screenBackground()
            .animation(.spring(response: 0.5, dampingFraction: 0.85), value: viewModel.step)
            .animation(.default, value: viewModel.errorMessage)
            .navigationTitle(viewModel.step.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if viewModel.step == .dates || viewModel.step == .done {
                        Button("Close", systemImage: "xmark") { dismiss() }
                    } else {
                        Button("Back", systemImage: "chevron.left") { viewModel.back() }
                    }
                }
            }
            .sensoryFeedback(.success, trigger: viewModel.step == .done)
        }
        .interactiveDismissDisabled(viewModel.isSubmitting)
    }

    private var progress: some View {
        HStack(spacing: 6) {
            ForEach([BookingFlowViewModel.Step.dates, .details, .summary], id: \.self) { step in
                Capsule()
                    .fill(step.rawValue <= viewModel.step.rawValue ? AnyShapeStyle(NexaColor.primary) : AnyShapeStyle(NexaColor.textSecondary.opacity(0.2)))
                    .frame(height: 5)
            }
        }
    }

    @ViewBuilder
    private var stepContent: some View {
        @Bindable var viewModel = viewModel

        switch viewModel.step {
        case .dates:
            VStack(alignment: .leading, spacing: 16) {
                vehicleHeader
                VStack(spacing: 0) {
                    DatePicker("Pickup", selection: $viewModel.startDate, in: Date.now...)
                        .padding(.vertical, 10)
                    Divider()
                    DatePicker("Return", selection: $viewModel.endDate, in: viewModel.startDate.addingTimeInterval(3_600)...)
                        .padding(.vertical, 10)
                }
                .tint(NexaColor.primary)
                .cardStyle()

                Label("Prices and availability are confirmed by NexaRide before you book.", systemImage: "info.circle.fill")
                    .font(.footnote)
                    .foregroundStyle(NexaColor.textSecondary)
            }

        case .details:
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Pickup & return", systemImage: "mappin.and.ellipse")
                        .font(.headline)
                    Text("\(viewModel.vehicle.location.name), \(viewModel.vehicle.location.city)")
                        .foregroundStyle(NexaColor.textSecondary)
                    Text(DateRangeText.short(viewModel.startDate, viewModel.endDate))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(NexaColor.primary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()

                VStack(alignment: .leading, spacing: 10) {
                    Label("Documents to bring", systemImage: "doc.text.fill")
                        .font(.headline)
                    ForEach(viewModel.vehicle.requiredDocuments, id: \.self) { document in
                        Label(document, systemImage: "checkmark.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(NexaColor.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Notes for the provider (optional)").font(.headline)
                    TextField("e.g. I'll arrive around 10 AM", text: $viewModel.notes, axis: .vertical)
                        .lineLimit(3...5)
                        .padding(12)
                        .background(NexaColor.background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .cardStyle()
            }
            .foregroundStyle(NexaColor.secondary)

        case .summary:
            summary

        case .done:
            doneView
        }
    }

    private var vehicleHeader: some View {
        HStack(spacing: 14) {
            VehicleImageView(vehicle: viewModel.vehicle, cornerRadius: 16, symbolSize: 28)
                .frame(width: 84, height: 70)
            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.vehicle.name).font(.headline).foregroundStyle(NexaColor.secondary)
                PriceView(price: viewModel.vehicle.price, unit: viewModel.vehicle.pricingUnit, font: .subheadline)
            }
            Spacer()
        }
        .cardStyle(padding: 10)
    }

    @ViewBuilder
    private var summary: some View {
        switch viewModel.quote {
        case .none, .loading:
            VStack(spacing: 16) {
                ProgressView().controlSize(.large)
                Text("Checking availability & price…")
                    .foregroundStyle(NexaColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 300)
        case .failed(let message):
            ErrorStateView(message: message) { await viewModel.fetchQuote() }
        case .loaded(let quote):
            VStack(alignment: .leading, spacing: 16) {
                vehicleHeader
                if !quote.isAvailable {
                    Label("This vehicle isn't available for these dates. Go back and choose different dates.", systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(NexaColor.error)
                        .padding(14)
                        .background(NexaColor.error.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
                }
                VStack(spacing: 12) {
                    InfoRow(title: "Dates", value: DateRangeText.short(quote.startDate, quote.endDate))
                    InfoRow(title: "Duration", value: quote.durationDescription)
                    Divider()
                    InfoRow(title: "Base rental", value: quote.basePrice.formatted)
                    if !quote.fees.isZero { InfoRow(title: "Service fee", value: quote.fees.formatted) }
                    if !quote.taxes.isZero { InfoRow(title: "Taxes (VAT)", value: quote.taxes.formatted) }
                    if !quote.deposit.isZero { InfoRow(title: "Refundable deposit", value: quote.deposit.formatted) }
                    if !quote.discount.isZero {
                        InfoRow(title: "Discount", value: "− \(quote.discount.formatted)", valueColor: NexaColor.success)
                    }
                    Divider()
                    InfoRow(title: "Total", value: quote.total.formatted, emphasized: true, valueColor: NexaColor.primary)
                }
                .cardStyle()

                Label(quote.cancellationTerms, systemImage: "arrow.uturn.backward.circle")
                    .font(.footnote)
                    .foregroundStyle(NexaColor.textSecondary)

                Label("You'll pay after the provider accepts your request.", systemImage: "creditcard")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(NexaColor.primary)
            }
        }
    }

    private var doneView: some View {
        VStack(spacing: 20) {
            ZStack {
                ForEach(0..<3, id: \.self) { ring in
                    Circle()
                        .stroke(NexaColor.success.opacity(0.4), lineWidth: 2)
                        .phaseAnimator([false, true]) { content, expanded in
                            content.scaleEffect(expanded ? 2 : 0.9).opacity(expanded ? 0 : 0.8)
                        } animation: { _ in .easeOut(duration: 1.8).delay(Double(ring) * 0.4) }
                }
                Circle().fill(NexaColor.success)
                Image(systemName: "checkmark")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(.white)
                    .symbolEffect(.bounce, value: viewModel.step)
            }
            .frame(width: 100, height: 100)
            .padding(.vertical, 30)

            Text("Booking requested!")
                .font(.title.weight(.bold))
                .foregroundStyle(NexaColor.secondary)
            if let booking = viewModel.booking {
                Text("Reference \(booking.reference)")
                    .font(.headline.monospaced())
                    .foregroundStyle(NexaColor.primary)
            }
            Text("\(viewModel.vehicle.provider.name) will review your request. We'll notify you when it's accepted so you can pay and confirm.")
                .font(.body)
                .foregroundStyle(NexaColor.textSecondary)
                .multilineTextAlignment(.center)

            PrimaryButton(title: "Done", systemImage: "checkmark") { dismiss() }
                .padding(.top, 12)
        }
        .frame(maxWidth: .infinity)
    }

    private var footer: some View {
        VStack(spacing: 10) {
            if let message = viewModel.errorMessage {
                Text(message)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(NexaColor.error)
                    .transition(.opacity)
            }
            PrimaryButton(
                title: viewModel.step == .summary ? "Confirm Booking" : "Continue",
                systemImage: viewModel.step == .summary ? "checkmark.shield.fill" : "arrow.right",
                isLoading: viewModel.isSubmitting
            ) {
                Task { await viewModel.next() }
            }
            .disabled(viewModel.step == .summary && viewModel.quote?.value?.isAvailable != true)
            .opacity(viewModel.step == .summary && viewModel.quote?.value?.isAvailable != true ? 0.5 : 1)
        }
        .padding(20)
        .background(.bar)
    }
}

#Preview {
    BookingFlowView(vehicle: MockData.vehicles[0], dependencies: .preview())
}
