//
//  Formatters.swift
//  NexaRideApp
//
//  Dates are transmitted as unambiguous ISO 8601 timestamps and displayed in Nepal time.
//

import Foundation

nonisolated extension TimeZone {
    static let nepal = TimeZone(identifier: "Asia/Kathmandu") ?? .current
}

nonisolated extension Calendar {
    static let nepal: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .nepal
        return calendar
    }()
}

nonisolated extension Date {
    /// "12 Dec"
    var shortDay: String {
        formatted(Date.FormatStyle(timeZone: .nepal).day().month(.abbreviated))
    }

    /// "Fri, 12 Dec, 10:00 AM"
    var dayAndTime: String {
        formatted(Date.FormatStyle(timeZone: .nepal).weekday(.abbreviated).day().month(.abbreviated).hour().minute())
    }

    /// "12 Dec 2026"
    var mediumDate: String {
        formatted(Date.FormatStyle(timeZone: .nepal).day().month(.abbreviated).year())
    }

    /// "2 hr. ago"
    var relative: String {
        formatted(.relative(presentation: .named, unitsStyle: .abbreviated))
    }
}

nonisolated enum DateRangeText {
    static func short(_ start: Date, _ end: Date) -> String {
        "\(start.shortDay) – \(end.shortDay)"
    }
}
