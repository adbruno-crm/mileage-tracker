import Foundation

struct LedgerDay: Identifiable {
    let date: Date
    let drives: [Drive]
    /// True for a day you usually drive on, with no drives recorded.
    let isGap: Bool

    var id: Date { date }
    var totalMiles: Double { drives.reduce(0) { $0 + $1.miles } }
}

enum LedgerBuilder {
    /// Days to show on the Ledger: every day with drives, plus "expected but empty" gap days.
    /// A day is a gap if, in the previous 8 weeks, at least 2 of the same weekday had drives.
    static func days(
        drives: [Drive],
        today: Date,
        dismissed: [String],
        lookbackDays: Int = 14,
        calendar: Calendar = .current
    ) -> [LedgerDay] {
        let todayStart = calendar.startOfDay(for: today)
        var byDay: [Date: [Drive]] = [:]
        for drive in drives {
            byDay[calendar.startOfDay(for: drive.startDate), default: []].append(drive)
        }

        var result: [LedgerDay] = []
        for offset in 0..<lookbackDays {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: todayStart) else { continue }
            if let list = byDay[day] {
                result.append(LedgerDay(
                    date: day,
                    drives: list.sorted { $0.startDate > $1.startDate },
                    isGap: false
                ))
            } else if offset > 0,
                      !dismissed.contains(CSVExporter.isoDay(day, calendar: calendar)),
                      isUsualDrivingDay(day, byDay: byDay, calendar: calendar) {
                result.append(LedgerDay(date: day, drives: [], isGap: true))
            }
        }
        return result
    }

    private static func isUsualDrivingDay(
        _ day: Date,
        byDay: [Date: [Drive]],
        calendar: Calendar
    ) -> Bool {
        let weekday = calendar.component(.weekday, from: day)
        var hits = 0
        for week in 1...8 {
            guard let past = calendar.date(byAdding: .day, value: -7 * week, to: day) else { continue }
            if calendar.component(.weekday, from: past) == weekday, byDay[past] != nil { hits += 1 }
        }
        return hits >= 2
    }
}
