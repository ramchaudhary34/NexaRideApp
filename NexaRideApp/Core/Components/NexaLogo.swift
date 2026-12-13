//
//  NexaLogo.swift
//  NexaRideApp
//

import SwiftUI

/// Brand mark: a solid rounded tile with a car glyph.
struct NexaLogo: View {
    var size: CGFloat = 88
    var isAnimating = true

    @State private var bounce = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
            .fill(NexaColor.primary)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: "car.side.fill")
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(.white)
                    .symbolEffect(.bounce.up, value: bounce)
            }
            .accessibilityElement()
            .accessibilityLabel("NexaRide")
            .task {
                guard isAnimating, !reduceMotion else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(3))
                    bounce += 1
                }
            }
    }
}

#Preview {
    NexaLogo()
        .padding(60)
}
