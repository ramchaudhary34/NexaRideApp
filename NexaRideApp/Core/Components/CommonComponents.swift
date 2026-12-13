//
//  CommonComponents.swift
//  NexaRideApp
//

import SwiftUI

extension View {
    /// Standard elevated card surface.
    func cardStyle(padding: CGFloat = 16, cornerRadius: CGFloat = 24) -> some View {
        self
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(NexaColor.surface)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(NexaColor.border, lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.04), radius: 8, y: 2)
            }
    }

    /// Standard screen background.
    func screenBackground() -> some View {
        background(NexaColor.background.ignoresSafeArea())
    }
}

struct SectionHeader: View {
    let title: LocalizedStringKey
    var actionTitle: LocalizedStringKey?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(NexaColor.secondary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NexaColor.primary)
            }
        }
    }
}

extension StatusTone {
    var color: Color {
        switch self {
        case .success: NexaColor.success
        case .warning: NexaColor.warning
        case .error: NexaColor.error
        case .info: NexaColor.primary
        case .neutral: NexaColor.textSecondary
        }
    }
}

struct StatusBadge: View {
    let title: String
    let tone: StatusTone
    var symbol: String?

    var body: some View {
        HStack(spacing: 4) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.caption2.weight(.bold))
            }
            Text(title)
                .font(.caption.weight(.bold))
        }
        .foregroundStyle(tone.color)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(tone.color.opacity(0.14), in: Capsule())
        .contentTransition(.interpolate)
    }
}

struct RatingView: View {
    let rating: Double
    var count: Int?

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "star.fill")
                .foregroundStyle(NexaColor.warning)
            Text(rating, format: .number.precision(.fractionLength(1)))
                .fontWeight(.semibold)
                .foregroundStyle(NexaColor.secondary)
            if let count {
                Text("(\(count))")
                    .foregroundStyle(NexaColor.textSecondary)
            }
        }
        .font(.caption)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(count.map { "Rated \(rating, specifier: "%.1f") from \($0) reviews" } ?? "Rated \(rating, specifier: "%.1f")")
    }
}

struct PriceView: View {
    let price: Money
    let unit: PricingUnit
    var font: Font = .headline

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(price.formatted)
                .font(font.weight(.bold))
                .foregroundStyle(NexaColor.primary)
            Text("/\(unit.title)")
                .font(.caption)
                .foregroundStyle(NexaColor.textSecondary)
        }
    }
}

/// Selectable capsule chip used for categories and filters.
struct ChipButton: View {
    let title: String
    var symbol: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol {
                    Image(systemName: symbol)
                }
                Text(title)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(isSelected ? .white : NexaColor.secondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background {
                Capsule()
                    .fill(isSelected ? NexaColor.primary : NexaColor.surface)
                    .overlay {
                        Capsule().strokeBorder(isSelected ? .clear : NexaColor.border, lineWidth: 1)
                    }
            }
        }
        .buttonStyle(PressableButtonStyle())
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Bordered secondary action.
struct SecondaryButton: View {
    let title: LocalizedStringKey
    var systemImage: String?
    var tint: Color = NexaColor.primary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage { Image(systemName: systemImage) }
                Text(title)
            }
            .font(.headline)
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(NexaColor.surface)
                    .strokeBorder(NexaColor.border, lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle())
    }
}

/// Round avatar with initials fallback.
struct AvatarView: View {
    let name: String
    var url: URL?
    var size: CGFloat = 48

    private var initials: String {
        name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
    }

    var body: some View {
        ZStack {
            Circle().fill(NexaColor.primarySoft)
            if let url {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Text(initials)
                }
                .clipShape(Circle())
            } else {
                Text(initials)
                    .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
                    .foregroundStyle(NexaColor.primary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Label + value row used in summaries.
struct InfoRow: View {
    let title: String
    let value: String
    var emphasized = false
    var valueColor: Color = NexaColor.secondary

    var body: some View {
        HStack {
            Text(title)
                .foregroundStyle(emphasized ? NexaColor.secondary : NexaColor.textSecondary)
            Spacer()
            Text(value)
                .foregroundStyle(valueColor)
                .contentTransition(.numericText())
        }
        .font(emphasized ? .headline : .subheadline)
        .fontWeight(emphasized ? .bold : .regular)
    }
}
