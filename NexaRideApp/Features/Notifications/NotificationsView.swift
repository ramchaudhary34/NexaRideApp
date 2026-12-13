//
//  NotificationsView.swift
//  NexaRideApp
//

import SwiftUI

@Observable
final class NotificationsViewModel {
    private(set) var notifications: Loadable<[AppNotification]> = .loading

    @ObservationIgnored private let repository: NotificationRepository

    init(repository: NotificationRepository) {
        self.repository = repository
    }

    var hasUnread: Bool { notifications.value?.contains { !$0.isRead } ?? false }

    func load() async {
        notifications = await Loadable.from { try await repository.notifications() }
    }

    func markRead(_ notification: AppNotification) async {
        guard !notification.isRead, var items = notifications.value,
              let index = items.firstIndex(where: { $0.id == notification.id }) else { return }
        items[index].isRead = true
        notifications = .loaded(items)
        try? await repository.markRead(id: notification.id)
    }

    func markAllRead() async {
        guard var items = notifications.value else { return }
        for index in items.indices { items[index].isRead = true }
        notifications = .loaded(items)
        try? await repository.markAllRead()
    }
}

struct NotificationsView: View {
    @State private var viewModel: NotificationsViewModel

    init(dependencies: AppDependencies) {
        self.viewModel = NotificationsViewModel(repository: dependencies.notifications)
    }

    var body: some View {
        ScrollView {
            switch viewModel.notifications {
            case .loading:
                ProgressView().padding(60)
            case .failed(let message):
                ErrorStateView(message: message) { await viewModel.load() }
            case .loaded(let items) where items.isEmpty:
                EmptyStateView(symbol: "bell.slash.fill", title: "You're all caught up", message: "Booking and payment updates will appear here.")
            case .loaded(let items):
                LazyVStack(spacing: 10) {
                    ForEach(items) { notification in
                        row(notification)
                            .onTapGesture { Task { await viewModel.markRead(notification) } }
                    }
                }
                .padding(20)
            }
        }
        .screenBackground()
        .navigationTitle("Notifications")
        .toolbar {
            if viewModel.hasUnread {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Mark all read", systemImage: "checkmark.circle") {
                        Task { await viewModel.markAllRead() }
                    }
                }
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: viewModel.notifications.value)
        .refreshable { await viewModel.load() }
        .task { await viewModel.load() }
    }

    private func row(_ notification: AppNotification) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: notification.kind.symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(NexaColor.primary)
                .frame(width: 44, height: 44)
                .background(NexaColor.primarySoft, in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(notification.title)
                        .font(.subheadline.weight(notification.isRead ? .medium : .bold))
                        .foregroundStyle(NexaColor.secondary)
                    Spacer()
                    Text(notification.createdAt.relative)
                        .font(.caption2)
                        .foregroundStyle(NexaColor.textSecondary)
                }
                Text(notification.body)
                    .font(.footnote)
                    .foregroundStyle(NexaColor.textSecondary)
            }
            if !notification.isRead {
                Circle()
                    .fill(NexaColor.primary)
                    .frame(width: 9, height: 9)
                    .padding(.top, 6)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .cardStyle(padding: 14)
        .opacity(notification.isRead ? 0.8 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityHint(notification.isRead ? "" : "Unread. Tap to mark as read.")
    }
}

#Preview {
    NavigationStack {
        NotificationsView(dependencies: .preview())
    }
}
