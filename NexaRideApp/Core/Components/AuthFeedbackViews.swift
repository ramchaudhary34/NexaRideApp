//
//  AuthFeedbackViews.swift
//  NexaRideApp
//

import SwiftUI

/// Dismissible banner for request-level errors (network, server, invalid credentials).
struct ErrorBanner: View {
    let message: String
    var onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(NexaColor.error)
                .symbolEffect(.wiggle, value: message)
            Text(message)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(NexaColor.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(NexaColor.textSecondary)
                    .frame(width: 32, height: 32)
            }
            .accessibilityLabel("Dismiss error")
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(NexaColor.error.opacity(0.12))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(NexaColor.error.opacity(0.35), lineWidth: 1)
                }
        }
        .transition(.asymmetric(
            insertion: .move(edge: .top).combined(with: .opacity).combined(with: .scale(scale: 0.95)),
            removal: .opacity
        ))
    }
}

/// Four segments that fill and recolor as the password gets stronger.
struct PasswordStrengthMeter: View {
    let strength: AuthValidator.PasswordStrength

    private var color: Color {
        switch strength {
        case .empty, .weak: NexaColor.error
        case .fair: NexaColor.warning
        case .good: NexaColor.primary
        case .strong: NexaColor.success
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                ForEach(1...4, id: \.self) { level in
                    Capsule()
                        .fill(level <= strength.rawValue ? color : NexaColor.textSecondary.opacity(0.2))
                        .frame(height: 5)
                        .scaleEffect(y: level == strength.rawValue ? 1.4 : 1)
                }
            }
            Text(strength.label)
                .font(.caption.weight(.bold))
                .foregroundStyle(color)
                .frame(width: 52, alignment: .trailing)
                .contentTransition(.numericText())
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: strength)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Password strength: \(strength.label)")
    }
}

/// "or continue with" divider.
struct LabeledDivider: View {
    let title: LocalizedStringKey

    var body: some View {
        HStack(spacing: 12) {
            line
            Text(title)
                .font(.footnote.weight(.medium))
                .foregroundStyle(NexaColor.textSecondary)
                .fixedSize()
            line
        }
    }

    private var line: some View {
        Rectangle()
            .fill(NexaColor.textSecondary.opacity(0.25))
            .frame(height: 1)
    }
}
