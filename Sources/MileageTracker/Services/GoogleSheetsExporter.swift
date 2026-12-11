import Foundation

/// Creates a new Google Sheet in the user's Drive containing a report.
enum GoogleSheetsExporter {
    /// Cell values: numbers stay numbers and ISO dates are parsed as dates (USER_ENTERED).
    static func values(for report: Report, calendar: Calendar = .current) -> [[Any]] {
        var rows: [[Any]] = [CSVExporter.header]
        for row in report.rows {
            rows.append([
                CSVExporter.isoDay(row.date, calendar: calendar),
                row.start,
                row.end,
                row.purpose,
                row.miles,
                Double(report.rateCents) / 100,
                Double(row.cents) / 100,
            ])
        }
        rows.append(["Total", "", "", "", report.totalMiles, "", Double(report.totalCents) / 100])
        return rows
    }

    @MainActor
    static func export(report: Report, title: String, auth: GoogleAuth) async throws -> URL {
        let token = try await auth.validAccessToken()

        // 1. Create the spreadsheet.
        let created = try await send(
            url: "https://sheets.googleapis.com/v4/spreadsheets",
            method: "POST",
            token: token,
            body: ["properties": ["title": title]]
        )
        guard let id = created["spreadsheetId"] as? String,
              let link = created["spreadsheetUrl"] as? String,
              let url = URL(string: link) else {
            throw GoogleError.badResponse("missing spreadsheet id")
        }

        // 2. Fill it in.
        _ = try await send(
            url: "https://sheets.googleapis.com/v4/spreadsheets/\(id)/values/A1?valueInputOption=USER_ENTERED",
            method: "PUT",
            token: token,
            body: ["range": "A1", "majorDimension": "ROWS", "values": values(for: report)]
        )
        return url
    }

    private static func send(
        url: String,
        method: String,
        token: String,
        body: [String: Any]
    ) async throws -> [String: Any] {
        guard let endpoint = URL(string: url) else { throw GoogleError.badResponse("bad url") }
        var request = URLRequest(url: endpoint)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw GoogleError.badResponse(String(data: data, encoding: .utf8) ?? "request failed")
        }
        return (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
    }
}
