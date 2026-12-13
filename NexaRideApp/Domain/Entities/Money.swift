//
//  Money.swift
//  NexaRideApp
//

import Foundation

/// NPR amount stored in integer minor units (paisa) to avoid floating-point arithmetic.
/// The backend is the source of truth for every amount; the app only displays it.
nonisolated struct Money: Hashable, Comparable, Codable {
    let minorUnits: Int

    init(minorUnits: Int) {
        self.minorUnits = minorUnits
    }

    static func npr(_ rupees: Int) -> Money {
        Money(minorUnits: rupees * 100)
    }

    static let zero = Money(minorUnits: 0)

    var isZero: Bool { minorUnits == 0 }

    /// e.g. "NPR 2,500" or "NPR 1,25,000.50" (South Asian digit grouping).
    var formatted: String {
        let rupees = minorUnits / 100
        let paisa = abs(minorUnits % 100)
        let whole = rupees.formatted(.number.locale(Locale(identifier: "en_NP")))
        return paisa == 0 ? "NPR \(whole)" : "NPR \(whole).\(String(format: "%02d", paisa))"
    }

    static func < (lhs: Money, rhs: Money) -> Bool { lhs.minorUnits < rhs.minorUnits }

    // The wire format is a bare integer of minor units.
    init(from decoder: Decoder) throws {
        minorUnits = try decoder.singleValueContainer().decode(Int.self)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(minorUnits)
    }
}
