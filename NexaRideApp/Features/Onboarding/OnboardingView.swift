//
//  OnboardingView.swift
//  NexaRideApp
//

import SwiftUI

struct OnboardingView: View {
    let onFinish: () -> Void

    @State private var currentPage = 0

    private let pages = OnboardingPage.all
    private var isLastPage: Bool { currentPage == pages.count - 1 }

    var body: some View {
        ZStack {
            NexaColor.background.ignoresSafeArea()

            VStack(spacing: 24) {
                HStack {
                    Spacer()
                    if !isLastPage {
                        Button("Skip", action: onFinish)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(NexaColor.textSecondary)
                            .transition(.opacity.combined(with: .scale(scale: 0.8)))
                    }
                }
                .frame(height: 44)
                .padding(.horizontal, 24)

                TabView(selection: $currentPage) {
                    ForEach(pages) { page in
                        OnboardingPageView(page: page, isActive: currentPage == page.id)
                            .tag(page.id)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                PageIndicator(count: pages.count, current: currentPage)

                PrimaryButton(
                    title: isLastPage ? "Get Started" : "Next",
                    systemImage: isLastPage ? "car.side.fill" : "arrow.right"
                ) {
                    if isLastPage {
                        onFinish()
                    } else {
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                            currentPage += 1
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: currentPage)
        .sensoryFeedback(.selection, trigger: currentPage)
    }
}

private struct OnboardingPage: Identifiable {
    let id: Int
    let symbol: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey

    static let all: [OnboardingPage] = [
        OnboardingPage(
            id: 0,
            symbol: "mappin.and.ellipse",
            title: "Discover Vehicles",
            message: "Find cars, bikes, and scooters near you — anywhere in Nepal."
        ),
        OnboardingPage(
            id: 1,
            symbol: "calendar.badge.checkmark",
            title: "Book Easily",
            message: "Check real-time availability, pick your dates, and book in a few taps."
        ),
        OnboardingPage(
            id: 2,
            symbol: "steeringwheel",
            title: "Enjoy Your Journey",
            message: "Transparent pricing, verified providers, and secure payments with eSewa and Khalti."
        )
    ]
}

private struct OnboardingPageView: View {
    let page: OnboardingPage
    let isActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 36) {
            Spacer(minLength: 0)

            ZStack {
                Circle()
                    .fill(NexaColor.primarySoft)
                    .frame(width: 220, height: 220)

                Circle()
                    .fill(NexaColor.surface)
                    .frame(width: 140, height: 140)
                    .overlay { Circle().strokeBorder(NexaColor.border, lineWidth: 1) }
                    .shadow(color: .black.opacity(0.05), radius: 12, y: 4)

                Image(systemName: page.symbol)
                    .font(.system(size: 56, weight: .medium))
                    .foregroundStyle(NexaColor.primary)
                    .symbolEffect(.bounce, value: isActive)
                    .symbolEffect(.breathe, isActive: isActive && !reduceMotion)
            }
            .frame(height: 300)
            .scaleEffect(isActive ? 1 : 0.85)
            .opacity(isActive ? 1 : 0.5)
            .animation(.spring(response: 0.6, dampingFraction: 0.7), value: isActive)
            .accessibilityHidden(true)

            VStack(spacing: 14) {
                Text(page.title)
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(NexaColor.secondary)
                    .staggeredAppear(isActive, index: 0)
                Text(page.message)
                    .font(.body)
                    .foregroundStyle(NexaColor.textSecondary)
                    .staggeredAppear(isActive, index: 1)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 32)

            Spacer(minLength: 0)
        }
    }
}

/// Dots that stretch into a capsule for the current page.
private struct PageIndicator: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? NexaColor.primary : NexaColor.border)
                    .frame(width: index == current ? 28 : 8, height: 8)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: current)
        .accessibilityElement()
        .accessibilityLabel("Page \(current + 1) of \(count)")
    }
}

#Preview {
    OnboardingView(onFinish: {})
}
