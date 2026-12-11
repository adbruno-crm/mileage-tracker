import Foundation

enum Fmt {
    static func miles(_ value: Double) -> String {
        String(format: "%.1f", value)
    }

    static func money(cents: Int) -> String {
        (Double(cents) / 100).formatted(.currency(code: "USD").locale(Locale(identifier: "en_US")))
    }

    /// "Dec 9"
    static func day(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).day())
    }

    /// "Wed Dec 9"
    static func weekdayDay(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    /// "8:12 AM"
    static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    static func rangeLabel(from: Date, to: Date, calendar: Calendar = .current) -> String {
        if calendar.isDate(from, inSameDayAs: to) { return day(from) }
        return "\(day(from)) \u{2013} \(day(to))"
    }
}
