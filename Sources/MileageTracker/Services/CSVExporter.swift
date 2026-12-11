import Foundation

enum CSVExporter {
    static let header = ["Date", "Start", "Finish", "Purpose", "Miles", "Rate ($/mi)", "Reimbursement ($)"]

    static func isoDay(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Rows in the same order the Reports tab shows them, plus a totals row.
    static func table(for report: Report, calendar: Calendar = .current) -> [[String]] {
        let rate = String(format: "%.2f", Double(report.rateCents) / 100)
        var table: [[String]] = [header]
        for row in report.rows {
            table.append([
                isoDay(row.date, calendar: calendar),
                row.start,
                row.end,
                row.purpose,
                String(format: "%.1f", row.miles),
                rate,
                String(format: "%.2f", Double(row.cents) / 100),
            ])
        }
        table.append([
            "Total", "", "", "",
            String(format: "%.1f", report.totalMiles),
            "",
            String(format: "%.2f", Double(report.totalCents) / 100),
        ])
        return table
    }

    static func csv(for report: Report, calendar: Calendar = .current) -> String {
        table(for: report, calendar: calendar)
            .map { $0.map(escape).joined(separator: ",") }
            .joined(separator: "\n") + "\n"
    }

    static func escape(_ field: String) -> String {
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else {
            return field
        }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    static func fileName(from: Date, to: Date, calendar: Calendar = .current) -> String {
        "mileage_\(isoDay(from, calendar: calendar))_to_\(isoDay(to, calendar: calendar)).csv"
    }

    /// Writes the CSV (UTF-8 with BOM so Excel reads accents correctly) to a temp file for sharing.
    static func writeTempFile(report: Report, from: Date, to: Date) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(fileName(from: from, to: to))
        var data = Data([0xEF, 0xBB, 0xBF])
        data.append(Data(csv(for: report).utf8))
        try data.write(to: url, options: .atomic)
        return url
    }
}
