//
//  MainTabViews.swift
//  NexaRideApp
//
//  Role-based tab configurations (PRD §4.2 / §4.3).
//

import SwiftUI

struct CustomerTabView: View {
    enum Destination: Hashable {
        case home, explore, bookings, favorites, profile
    }

    let dependencies: AppDependencies
    @State private var selection: Destination = .home

    var body: some View {
        TabView(selection: $selection) {
            Tab("Home", systemImage: "house.fill", value: .home) {
                RoutedNavigationStack(dependencies: dependencies) {
                    HomeView(dependencies: dependencies)
                }
            }
            Tab("Explore", systemImage: "safari.fill", value: .explore) {
                RoutedNavigationStack(dependencies: dependencies) {
                    SearchView(dependencies: dependencies, initialQuery: VehicleSearchQuery())
                }
            }
            Tab("Bookings", systemImage: "calendar", value: .bookings) {
                RoutedNavigationStack(dependencies: dependencies) {
                    MyBookingsView(dependencies: dependencies)
                }
            }
            Tab("Favorites", systemImage: "heart.fill", value: .favorites) {
                RoutedNavigationStack(dependencies: dependencies) {
                    FavoritesView(dependencies: dependencies)
                }
            }
            Tab("Profile", systemImage: "person.crop.circle.fill", value: .profile) {
                RoutedNavigationStack(dependencies: dependencies) {
                    ProfileView(dependencies: dependencies)
                }
            }
        }
        .tint(NexaColor.primary)
        .tabBarMinimizeBehavior(.onScrollDown)
        .environment(dependencies.favorites)
        .sensoryFeedback(.selection, trigger: selection)
        .task { await dependencies.favorites.loadIfNeeded() }
    }
}

struct ProviderTabView: View {
    enum Destination: Hashable {
        case dashboard, vehicles, bookings, earnings, profile
    }

    let dependencies: AppDependencies
    @State private var selection: Destination = .dashboard

    var body: some View {
        TabView(selection: $selection) {
            Tab("Dashboard", systemImage: "square.grid.2x2.fill", value: .dashboard) {
                RoutedNavigationStack(dependencies: dependencies) {
                    ProviderDashboardView(dependencies: dependencies)
                }
            }
            Tab("Vehicles", systemImage: "car.2.fill", value: .vehicles) {
                RoutedNavigationStack(dependencies: dependencies) {
                    ProviderVehiclesView(dependencies: dependencies)
                }
            }
            Tab("Requests", systemImage: "tray.full.fill", value: .bookings) {
                RoutedNavigationStack(dependencies: dependencies) {
                    BookingRequestsView(dependencies: dependencies)
                }
            }
            Tab("Earnings", systemImage: "banknote.fill", value: .earnings) {
                RoutedNavigationStack(dependencies: dependencies) {
                    EarningsView(dependencies: dependencies)
                }
            }
            Tab("Profile", systemImage: "person.crop.circle.fill", value: .profile) {
                RoutedNavigationStack(dependencies: dependencies) {
                    ProfileView(dependencies: dependencies)
                }
            }
        }
        .tint(NexaColor.primary)
        .tabBarMinimizeBehavior(.onScrollDown)
        .environment(dependencies.favorites)
        .sensoryFeedback(.selection, trigger: selection)
    }
}
