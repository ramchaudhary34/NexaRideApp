//
//  AnimationModifiers.swift
//  NexaRideApp
//

import SwiftUI

/// Scales content down slightly while pressed, with a springy release.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .brightness(configuration.isPressed ? -0.03 : 0)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

extension View {
    /// Horizontally shakes the view each time `trigger` changes (e.g. after a failed submit).
    func shake(trigger: Int) -> some View {
        keyframeAnimator(initialValue: 0.0, trigger: trigger) { content, offset in
            content.offset(x: offset)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(-12, duration: 0.07)
                CubicKeyframe(10, duration: 0.07)
                CubicKeyframe(-8, duration: 0.07)
                CubicKeyframe(5, duration: 0.07)
                CubicKeyframe(-2, duration: 0.06)
                SpringKeyframe(0, duration: 0.2)
            }
        }
    }

    /// Fades and lifts the view into place; `index` staggers siblings.
    func staggeredAppear(_ isVisible: Bool, index: Int, distance: CGFloat = 24) -> some View {
        modifier(StaggeredAppearModifier(isVisible: isVisible, index: index, distance: distance))
    }
}

private struct StaggeredAppearModifier: ViewModifier {
    let isVisible: Bool
    let index: Int
    let distance: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(isVisible ? 1 : 0)
            .offset(y: isVisible || reduceMotion ? 0 : distance)
            .blur(radius: isVisible || reduceMotion ? 0 : 6)
            .animation(
                .spring(response: 0.6, dampingFraction: 0.82).delay(Double(index) * 0.07),
                value: isVisible
            )
    }
}
