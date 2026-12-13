//
//  Theme.swift
//  NexaRideApp
//
//  Design tokens from the PRD color system, with light and dark variants.
//

import SwiftUI
import UIKit

enum NexaColor {
    static let primary = Color(light: 0x2563EB, dark: 0x3B82F6)
    static let secondary = Color(light: 0x0F172A, dark: 0xF1F5F9)
    static let background = Color(light: 0xF8FAFC, dark: 0x0B1120)
    static let surface = Color(light: 0xFFFFFF, dark: 0x111827)
    static let success = Color(light: 0x16A34A, dark: 0x22C55E)
    static let warning = Color(light: 0xF59E0B, dark: 0xFBBF24)
    static let error = Color(light: 0xDC2626, dark: 0xF87171)
    static let textSecondary = Color(light: 0x64748B, dark: 0x94A3B8)

    /// Hairline borders and dividers on surfaces.
    static let border = Color(light: 0xE2E8F0, dark: 0x1F2937)
    /// Tinted fill behind brand icons, selected rows, and badges.
    static let primarySoft = Color(light: 0xEFF4FF, dark: 0x172554)
    /// Neutral fill for inputs, placeholders, and secondary surfaces.
    static let muted = Color(light: 0xF1F5F9, dark: 0x1E293B)

    /// Solid accents for icon tiles (settings rows, stats).
    static let cyan = Color(light: 0x0891B2, dark: 0x22D3EE)
    static let indigo = Color(light: 0x4F46E5, dark: 0x818CF8)
}

nonisolated extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

    /// A color that resolves differently in light and dark appearance.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}
