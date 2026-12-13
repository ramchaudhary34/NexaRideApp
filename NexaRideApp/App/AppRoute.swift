//
//  AppRoute.swift
//  NexaRideApp
//

import SwiftUI

/// Push destinations shared by every tab's NavigationStack.
enum AppRoute: Hashable {
    case vehicle(Vehicle, transitionID: String)
    case search(VehicleSearchQuery)
    case bookingDetails(Booking)
    case notifications
    case editProfile
    case changePassword
    case notificationSettings
    case paymentHistory
    case deleteAccount
    case support
    case ticket(SupportTicket)
    case providerRegistration
    case addVehicle
    case availability(Vehicle)
}

/// Programmatic push into the current tab's NavigationStack.
struct NavigateAction {
    let action: (AppRoute) -> Void

    func callAsFunction(_ route: AppRoute) {
        action(route)
    }
}

extension EnvironmentValues {
    /// Namespace for zoom transitions from vehicle cards into vehicle details.
    @Entry var zoomNamespace: Namespace.ID?
    @Entry var navigate = NavigateAction { _ in }
}

/// NavigationStack with a typed path, shared destinations, and a `navigate` environment action.
struct RoutedNavigationStack<Root: View>: View {
    let dependencies: AppDependencies
    @ViewBuilder let root: Root
    @State private var path: [AppRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            root.appRouteDestinations(dependencies)
        }
        .environment(\.navigate, NavigateAction { path.append($0) })
    }
}

extension View {
    /// Registers every `AppRoute` destination. Apply once at the root of each NavigationStack.
    func appRouteDestinations(_ dependencies: AppDependencies) -> some View {
        modifier(AppRouteDestinations(dependencies: dependencies))
    }

    /// Marks a view as the zoom-transition source for a vehicle.
    @ViewBuilder
    func zoomSource(id: String) -> some View {
        modifier(ZoomSourceModifier(id: id))
    }
}

private struct ZoomSourceModifier: ViewModifier {
    let id: String
    @Environment(\.zoomNamespace) private var namespace

    func body(content: Content) -> some View {
        if let namespace {
            content.matchedTransitionSource(id: id, in: namespace)
        } else {
            content
        }
    }
}

private struct AppRouteDestinations: ViewModifier {
    let dependencies: AppDependencies
    @Namespace private var namespace

    func body(content: Content) -> some View {
        content
            .environment(\.zoomNamespace, namespace)
            .navigationDestination(for: AppRoute.self) { route in
                destination(for: route)
                    .environment(\.zoomNamespace, namespace)
            }
    }

    @ViewBuilder
    private func destination(for route: AppRoute) -> some View {
        switch route {
        case .vehicle(let vehicle, let transitionID):
            VehicleDetailsView(vehicle: vehicle, dependencies: dependencies)
                .navigationTransition(.zoom(sourceID: transitionID, in: namespace))
        case .search(let query):
            SearchView(dependencies: dependencies, initialQuery: query)
        case .bookingDetails(let booking):
            BookingDetailsView(booking: booking, dependencies: dependencies)
        case .notifications:
            NotificationsView(dependencies: dependencies)
        case .editProfile:
            EditProfileView(dependencies: dependencies)
        case .changePassword:
            ChangePasswordView(dependencies: dependencies)
        case .notificationSettings:
            NotificationSettingsView()
        case .paymentHistory:
            PaymentHistoryView(dependencies: dependencies)
        case .deleteAccount:
            DeleteAccountView(dependencies: dependencies)
        case .support:
            SupportView(dependencies: dependencies)
        case .ticket(let ticket):
            TicketDetailView(ticket: ticket, dependencies: dependencies)
        case .providerRegistration:
            ProviderRegistrationView(dependencies: dependencies)
        case .addVehicle:
            AddVehicleView(dependencies: dependencies)
        case .availability(let vehicle):
            AvailabilityView(vehicle: vehicle, dependencies: dependencies)
        }
    }
}
