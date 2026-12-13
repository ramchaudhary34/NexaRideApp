//
//  SupportView.swift
//  NexaRideApp
//

import SwiftUI

@Observable
final class SupportViewModel {
    private(set) var faqs: Loadable<[FAQItem]> = .loading
    private(set) var tickets: Loadable<[SupportTicket]> = .loading

    @ObservationIgnored let repository: SupportRepository

    init(repository: SupportRepository) {
        self.repository = repository
    }

    func load() async {
        async let faqs = Loadable.from { try await repository.faqs() }
        async let tickets = Loadable.from { try await repository.tickets() }
        self.faqs = await faqs
        self.tickets = await tickets
    }

    func didCreate(_ ticket: SupportTicket) {
        tickets = .loaded([ticket] + (tickets.value ?? []))
    }
}

struct SupportView: View {
    enum Section: String, CaseIterable, Identifiable {
        case faq = "FAQ", tickets = "My Tickets"
        var id: String { rawValue }
    }

    @State private var viewModel: SupportViewModel
    @State private var section: Section = .faq
    @State private var expandedFAQ: UUID?
    @State private var isCreatingTicket = false

    init(dependencies: AppDependencies) {
        self.viewModel = SupportViewModel(repository: dependencies.support)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                quickActions
                Picker("Section", selection: $section) {
                    ForEach(Section.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                Group {
                    switch section {
                    case .faq: faqList
                    case .tickets: ticketList
                    }
                }
                .transition(.opacity.combined(with: .move(edge: section == .faq ? .leading : .trailing)))
            }
            .padding(20)
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: section)
        }
        .screenBackground()
        .navigationTitle("Help & Support")
        .refreshable { await viewModel.load() }
        .task { await viewModel.load() }
        .sheet(isPresented: $isCreatingTicket) {
            NewTicketView(repository: viewModel.repository) { ticket in
                viewModel.didCreate(ticket)
                section = .tickets
            }
        }
    }

    private var quickActions: some View {
        HStack(spacing: 12) {
            quickAction("New ticket", symbol: "plus.bubble.fill") { isCreatingTicket = true }
            quickAction("Report problem", symbol: "exclamationmark.bubble.fill") { isCreatingTicket = true }
            quickAction("Email us", symbol: "envelope.fill") {
                if let url = URL(string: "mailto:support@nexaride.example.com") { UIApplication.shared.open(url) }
            }
        }
    }

    private func quickAction(_ title: LocalizedStringKey, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(NexaColor.primary)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(NexaColor.secondary)
            }
            .frame(maxWidth: .infinity)
            .cardStyle(padding: 14, cornerRadius: 20)
        }
        .buttonStyle(PressableButtonStyle())
    }

    @ViewBuilder
    private var faqList: some View {
        switch viewModel.faqs {
        case .loading:
            ProgressView().padding(40)
        case .failed(let message):
            ErrorStateView(message: message) { await viewModel.load() }
        case .loaded(let faqs):
            VStack(spacing: 10) {
                ForEach(faqs) { faq in
                    let isExpanded = expandedFAQ == faq.id
                    VStack(alignment: .leading, spacing: 10) {
                        Button {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                                expandedFAQ = isExpanded ? nil : faq.id
                            }
                        } label: {
                            HStack {
                                Text(faq.question)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(NexaColor.secondary)
                                    .multilineTextAlignment(.leading)
                                Spacer()
                                Image(systemName: "chevron.down")
                                    .font(.footnote.weight(.bold))
                                    .foregroundStyle(NexaColor.primary)
                                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(isExpanded ? "Collapse answer" : "Expand answer")

                        if isExpanded {
                            Text(faq.answer)
                                .font(.subheadline)
                                .foregroundStyle(NexaColor.textSecondary)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .cardStyle()
                }
            }
        }
    }

    @ViewBuilder
    private var ticketList: some View {
        switch viewModel.tickets {
        case .loading:
            ProgressView().padding(40)
        case .failed(let message):
            ErrorStateView(message: message) { await viewModel.load() }
        case .loaded(let tickets) where tickets.isEmpty:
            EmptyStateView(symbol: "bubble.left.and.bubble.right.fill", title: "No tickets yet", message: "Need help? Create a ticket and we'll get back to you.",
                           actionTitle: "New ticket") { isCreatingTicket = true }
        case .loaded(let tickets):
            VStack(spacing: 10) {
                ForEach(tickets) { ticket in
                    NavigationLink(value: AppRoute.ticket(ticket)) {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(ticket.subject).font(.subheadline.weight(.semibold)).foregroundStyle(NexaColor.secondary)
                                Text("\(ticket.category) · \(ticket.createdAt.relative)").font(.caption).foregroundStyle(NexaColor.textSecondary)
                            }
                            Spacer()
                            StatusBadge(title: ticket.status.rawValue.capitalized, tone: ticket.status.tone)
                        }
                        .cardStyle()
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
        }
    }
}

struct NewTicketView: View {
    let repository: SupportRepository
    let onCreated: (SupportTicket) -> Void

    private let categories = ["Booking", "Payments", "Vehicle issue", "Provider", "Account", "Other"]

    @State private var subject = ""
    @State private var category = "Booking"
    @State private var message = ""
    @State private var submission = AuthSubmission()
    @Environment(\.dismiss) private var dismiss

    private var isValid: Bool {
        subject.trimmingCharacters(in: .whitespaces).count >= 3 && message.trimmingCharacters(in: .whitespaces).count >= 10
    }

    var body: some View {
        NavigationStack {
            Form {
                if let error = submission.bannerMessage {
                    Text(error).foregroundStyle(NexaColor.error)
                }
                Section("Topic") {
                    Picker("Category", selection: $category) {
                        ForEach(categories, id: \.self) { Text($0) }
                    }
                    TextField("Subject", text: $subject)
                }
                Section {
                    TextField("Describe the issue", text: $message, axis: .vertical)
                        .lineLimit(5...10)
                } header: {
                    Text("Details")
                } footer: {
                    Text("Include your booking reference if it's about a specific trip.")
                }
            }
            .navigationTitle("New Ticket")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if submission.isLoading {
                        ProgressView()
                    } else {
                        Button("Send") {
                            Task {
                                if let ticket = await submission.run({
                                    try await repository.createTicket(subject: subject, category: category, message: message)
                                }) {
                                    onCreated(ticket)
                                    dismiss()
                                }
                            }
                        }
                        .fontWeight(.bold)
                        .disabled(!isValid)
                    }
                }
            }
        }
    }
}

struct TicketDetailView: View {
    @State private var ticket: SupportTicket
    @State private var hasAppeared = false
    private let repository: SupportRepository

    init(ticket: SupportTicket, dependencies: AppDependencies) {
        self.repository = dependencies.support
        self.ticket = ticket
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                HStack {
                    Text(ticket.category).font(.caption.weight(.semibold)).foregroundStyle(NexaColor.textSecondary)
                    Spacer()
                    StatusBadge(title: ticket.status.rawValue.capitalized, tone: ticket.status.tone)
                }
                ForEach(Array(ticket.messages.enumerated()), id: \.element.id) { index, message in
                    HStack {
                        if !message.isFromSupport { Spacer(minLength: 40) }
                        VStack(alignment: message.isFromSupport ? .leading : .trailing, spacing: 4) {
                            Text(message.author).font(.caption.weight(.semibold)).foregroundStyle(NexaColor.textSecondary)
                            Text(message.body)
                                .font(.subheadline)
                                .foregroundStyle(message.isFromSupport ? NexaColor.secondary : .white)
                                .padding(12)
                                .background(
                                    message.isFromSupport ? AnyShapeStyle(NexaColor.surface) : AnyShapeStyle(NexaColor.primary),
                                    in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                                )
                            Text(message.createdAt.relative).font(.caption2).foregroundStyle(NexaColor.textSecondary)
                        }
                        if message.isFromSupport { Spacer(minLength: 40) }
                    }
                    .staggeredAppear(hasAppeared, index: index)
                }
            }
            .padding(20)
        }
        .screenBackground()
        .navigationTitle(ticket.subject)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { hasAppeared = true }
        // Ticket lists omit messages; load the full conversation.
        .task { if let full = try? await repository.ticket(id: ticket.id) { ticket = full } }
        .refreshable { if let full = try? await repository.ticket(id: ticket.id) { ticket = full } }
        .animation(.default, value: ticket.messages.count)
    }
}

#Preview {
    let dependencies = AppDependencies.preview()
    NavigationStack {
        SupportView(dependencies: dependencies)
            .appRouteDestinations(dependencies)
    }
}
