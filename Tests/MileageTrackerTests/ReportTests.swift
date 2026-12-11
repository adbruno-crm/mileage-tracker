import XCTest
@testable import MileageTracker

final class ReportTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 9) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func drive(_ d: Date, _ from: String, _ to: String, _ miles: Double, _ purpose: String?) -> Drive {
        Drive(startDate: d, endDate: d.addingTimeInterval(1800), startName: from, endName: to, miles: miles, purpose: purpose)
    }

    /// The same five trips as the "Reports" screen in the design: 84.7 mi, $64.37.
    private func designDrives() -> [Drive] {
        [
            drive(date(2026, 12, 9, 8), "Home", "Kessler Dental, Fairfax", 18.4, "Property Visit"),
            drive(date(2026, 12, 9, 11), "Kessler Dental", "Northpoint Office Park", 9.7, "Client Visit"),
            drive(date(2026, 12, 8, 14), "Home Depot, Reston", "Home", 12.1, "Other Business"),
            drive(date(2026, 12, 7, 7), "Home", "Dulles Corner Blvd", 22.9, "Client Visit"),
            drive(date(2026, 12, 7, 17), "Dulles Corner Blvd", "Home", 21.6, "Client Visit"),
        ]
    }

    func testWeekTotalsMatchDesign() {
        let report = Report.build(
            drives: designDrives(), from: date(2026, 12, 7), to: date(2026, 12, 9), rateCents: 76, calendar: cal
        )
        XCTAssertEqual(report.rows.count, 5)
        XCTAssertEqual(report.totalMiles, 84.7, accuracy: 0.0001)
        XCTAssertEqual(report.totalCents, 6437)
        XCTAssertEqual(report.rows.first?.cents, 1398)
    }

    func testFilterExcludesOutsideRangePersonalAndUnreviewed() {
        var drives = designDrives()
        drives.append(drive(date(2026, 12, 8, 9), "Home", "Trader Joe's", 3.2, "Personal"))
        drives.append(drive(date(2026, 12, 8, 10), "Home", "Somewhere", 5.0, nil))
        drives.append(drive(date(2026, 12, 1, 9), "Home", "Northpoint Office Park", 14.2, "Client Visit"))

        let oneDay = Report.build(
            drives: drives, from: date(2026, 12, 9), to: date(2026, 12, 9), rateCents: 76, calendar: cal
        )
        XCTAssertEqual(oneDay.rows.count, 2)

        let backwards = Report.build(
            drives: drives, from: date(2026, 12, 9), to: date(2026, 12, 7), rateCents: 76, calendar: cal
        )
        XCTAssertTrue(backwards.isEmpty)
    }

    func testRangePresets() {
        let today = date(2026, 12, 9)
        let week = RangePreset.week.range(today: today, earliest: nil, calendar: cal)
        XCTAssertEqual(CSVExporter.isoDay(week.0, calendar: cal), "2026-12-07")
        XCTAssertEqual(CSVExporter.isoDay(week.1, calendar: cal), "2026-12-09")

        let month = RangePreset.month.range(today: today, earliest: nil, calendar: cal)
        XCTAssertEqual(CSVExporter.isoDay(month.0, calendar: cal), "2026-12-01")

        let last = RangePreset.lastMonth.range(today: today, earliest: nil, calendar: cal)
        XCTAssertEqual(CSVExporter.isoDay(last.0, calendar: cal), "2026-11-01")
        XCTAssertEqual(CSVExporter.isoDay(last.1, calendar: cal), "2026-11-30")
    }

    func testCSVOutput() {
        var drives = designDrives()
        drives.append(drive(date(2026, 12, 9, 15), "Home", "Joe's \"Diner\", Reston", 10.0, "Other Business"))
        let report = Report.build(
            drives: drives, from: date(2026, 12, 9), to: date(2026, 12, 9), rateCents: 76, calendar: cal
        )
        let csv = CSVExporter.csv(for: report, calendar: cal)
        let lines = csv.split(separator: "\n").map(String.init)

        XCTAssertEqual(lines.first, "Date,Start,Finish,Purpose,Miles,Rate ($/mi),Reimbursement ($)")
        XCTAssertTrue(lines.contains("2026-12-09,Home,\"Joe's \"\"Diner\"\", Reston\",Other Business,10.0,0.76,7.60"))
        XCTAssertEqual(lines.last, "Total,,,,38.1,,28.95")
    }

    func testFileName() {
        XCTAssertEqual(
            CSVExporter.fileName(from: date(2026, 12, 7), to: date(2026, 12, 9), calendar: cal),
            "mileage_2026-12-07_to_2026-12-09.csv"
        )
    }
}
