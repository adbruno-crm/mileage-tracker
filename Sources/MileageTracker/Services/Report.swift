import Foundation

struct ReportRow: Identifiable, Equatable {
    let id: UUID
    let date: Date
    let start: String
    let end: String
    let purpose: String
    /// Miles rounded to one decimal, as shown to the user.
    let miles: Double
    let cents: Int
}

/// Business drives inside a date range, with reimbursement math.
/// Each trip is rounded to 0.1 mi and to whole cents, so the table always adds up to the total.
struct Report: Equatable {
    let rows: [ReportRow]
    let rateCents: Int

    var totalMiles: Double {
        Double(rows.reduce(0) { $0 + Int(($1.miles * 10).rounded()) }) / 10
    }

    var totalCents: Int { rows.reduce(0) { $0 + $1.cents } }
    var isEmpty: Bool { rows.isEmpty }

    static func roundedMiles(_ miles: Double) -> Double {
        (miles * 10).rounded() / 10
    }

    static func cents(miles: Double, rateCents: Int) -> Int {
        Int((roundedMiles(miles) * Double(rateCents)).rounded())
    }

    /// `from` and `to` are inclusive calendar days.
    static func build(
        drives: [Drive],
        from: Date,
        to: Date,
        rateCents: Int,
        calendar: Calendar = .current
    ) -> Report {
        let lower = calendar.startOfDay(for: from)
        guard let upper = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: to)),
              lower < upper else {
            return Report(rows: [], rateCents: rateCents)
        }
        let rows = drives
            .filter { $0.isBusiness && $0.startDate >= lower && $0.startDate < upper }
            .sorted { $0.startDate > $1.startDate }
            .map { drive in
                ReportRow(
                    id: drive.id,
                    date: drive.startDate,
                    start: drive.startName,
                    end: drive.endName,
                    purpose: drive.purpose ?? "",
                    miles: roundedMiles(drive.miles),
                    cents: cents(miles: drive.miles, rateCents: rateCents)
                )
            }
        return Report(rows: rows, rateCents: rateCents)
    }
}

/// Quick range chips on the Reports tab.
enum RangePreset: String, CaseIterable, Identifiable {
    case week = "This week"
    case month = "This month"
    case lastMonth = "Last month"
    case all = "All time"

    var id: String { rawValue }

    /// Returns inclusive (from, to) days. Weeks start on Monday.
    func range(today: Date, earliest: Date?, calendar: Calendar = .current) -> (Date, Date) {
        let day = calendar.startOfDay(for: today)
        switch self {
        case .week:
            var iso = Calendar(identifier: .iso8601)
            iso.timeZone = calendar.timeZone
            let start = iso.dateInterval(of: .weekOfYear, for: day)?.start ?? day
            return (start, day)
        case .month:
            let start = calendar.dateInterval(of: .month, for: day)?.start ?? day
            return (start, day)
        case .lastMonth:
            let thisMonth = calendar.dateInterval(of: .month, for: day)?.start ?? day
            let prev = calendar.date(byAdding: .month, value: -1, to: thisMonth) ?? thisMonth
            let last = calendar.date(byAdding: .day, value: -1, to: thisMonth) ?? thisMonth
            return (prev, last)
        case .all:
            let start = earliest.map { calendar.startOfDay(for: $0) }
                ?? calendar.dateInterval(of: .year, for: day)?.start ?? day
            return (start, day)
        }
    }
}
