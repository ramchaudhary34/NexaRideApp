//
//  StateViews.swift
//  NexaRideApp
//
//  Loading, empty, and error states shared by every data-driven screen.
//

import SwiftUI

/// Remote data state exposed by view models.
enum Loadable<Value> {
    case loading
    case loaded(Value)
    case failed(String)

    var value: Value? {
        if case .loaded(let value) = self { return value }
        return nil
    }

    var isLoading: Bool {
        if case .loading = self { return true }
        return false
    }
}

extension Loadable {
    /// Runs `operation` and wraps the outcome.
    static func from(_ operation: () async throws -> Value) async -> Loadable<Value> {
        do {
            return .loaded(try await operation())
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    var actionTitle: LocalizedStringKey?
    var action: (() -> Void)?

    @State private var isVisible = false

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(NexaColor.primarySoft)
                    .frame(width: 96, height: 96)
                Image(systemName: symbol)
                    .font(.system(size: 38, weight: .medium))
                    .foregroundStyle(NexaColor.primary)
                    .symbolEffect(.bounce, value: isVisible)
            }
            .accessibilityHidden(true)

            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(NexaColor.secondary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(NexaColor.textSecondary)
                .multilineTextAlignment(.center)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.roundedRectangle(radius: 12))
                    .tint(NexaColor.primary)
                    .tint(NexaColor.primary)
                    .padding(.top, 4)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity)
        .staggeredAppear(isVisible, index: 0)
        .onAppear { isVisible = true }
    }
}

struct ErrorStateView: View {
    let message: String
    let retry: () async -> Void

    @State private var isRetrying = false

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.icloud.fill")
                .font(.system(size: 48, weight: .semibold))
                .foregroundStyle(NexaColor.error)
                .symbolEffect(.wiggle, value: isRetrying)
                .accessibilityHidden(true)
            Text("Something went wrong")
                .font(.title3.weight(.bold))
                .foregroundStyle(NexaColor.secondary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(NexaColor.textSecondary)
                .multilineTextAlignment(.center)
            Button {
                isRetrying = true
                Task {
                    await retry()
                    isRetrying = false
                }
            } label: {
                Label("Try Again", systemImage: "arrow.clockwise")
                    .opacity(isRetrying ? 0.4 : 1)
            }
            .buttonStyle(.glassProminent)
            .tint(NexaColor.primary)
            .disabled(isRetrying)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Skeletons

extension View {
    /// Animated highlight sweep for skeleton placeholders.
    func shimmering(active: Bool = true) -> some View {
        modifier(ShimmerModifier(isActive: active))
    }

    /// Renders the view as a redacted, shimmering skeleton.
    func skeleton(_ isLoading: Bool) -> some View {
        redacted(reason: isLoading ? .placeholder : [])
            .shimmering(active: isLoading)
            .allowsHitTesting(!isLoading)
    }
}

private struct ShimmerModifier: ViewModifier {
    let isActive: Bool
    @State private var phase: CGFloat = -1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if isActive && !reduceMotion {
            content
                .overlay {
                    GeometryReader { proxy in
                        LinearGradient(
                            colors: [.clear, .white.opacity(0.55), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: proxy.size.width * 0.6)
                        .offset(x: phase * proxy.size.width * 1.6)
                    }
                    .mask(content)
                    .allowsHitTesting(false)
                }
                .onAppear {
                    withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) {
                        phase = 1
                    }
                }
        } else {
            content
        }
    }
}
