import XCTest
@testable import MileageTracker

final class LogicTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 9) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func drive(
        _ d: Date, to: String = "Kessler Dental", miles: Double = 10,
        purpose: String? = nil, lat: Double = 38.8462, lon: Double = -77.3064
    ) -> Drive {
        Drive(
            startDate: d, endDate: d.addingTimeInterval(1800),
            startName: "Home", endName: to,
            startLat: 38.9, startLon: -77.2, endLat: lat, endLon: lon,
            miles: miles, purpose: purpose
        )
    }

    // MARK: Ledger gaps

    func testUsualDrivingDayWithNoDrivesIsAGap() {
        let today = date(2026, 12, 9) // Wednesday
        // Thursdays Nov 12, 19, 26 had drives; Thursday Dec 3 has none.
        var drives = [date(2026, 11, 12), date(2026, 11, 19), date(2026, 11, 26)].map { drive($0) }
        drives.append(drive(date(2026, 12, 8)))

        let days = LedgerBuilder.days(drives: drives, today: today, dismissed: [], calendar: cal)
        let gap = days.first { $0.isGap }
        XCTAssertNotNil(gap)
        XCTAssertEqual(CSVExporter.isoDay(gap!.date, calendar: cal), "2026-12-03")

        let dismissed = LedgerBuilder.days(drives: drives, today: today, dismissed: ["2026-12-03"], calendar: cal)
        XCTAssertFalse(dismissed.contains { $0.isGap })
    }

    // MARK: Purpose guess

    func testGuessUsesMostCommonPastPurposeAtSamePlace() {
        let history = [
            drive(date(2026, 11, 3), purpose: "Property Visit"),
            drive(date(2026, 11, 10), purpose: "Property Visit"),
            drive(date(2026, 11, 17), purpose: "Property Visit"),
            drive(date(2026, 11, 24), to: "Elsewhere", purpose: "Personal", lat: 39.5, lon: -77.9),
        ]
        let new = drive(date(2026, 12, 8))
        let guess = PurposeGuesser.guess(for: new, among: history + [new])
        XCTAssertEqual(guess?.purpose, "Property Visit")
        XCTAssertEqual(guess?.reason, "All 3 past drives here were Property Visit.")
    }

    func testNoGuessForNewPlace() {
        let history = [drive(date(2026, 11, 3), purpose: "Property Visit")]
        let new = drive(date(2026, 12, 8), to: "Far away", lat: 40.0, lon: -75.0)
        XCTAssertNil(PurposeGuesser.guess(for: new, among: history + [new]))
    }

    // MARK: Trip detection

    private func sample(_ t0: Date, _ seconds: Double, lat: Double, speed: Double) -> Sample {
        Sample(date: t0.addingTimeInterval(seconds), lat: lat, lon: -77.2, speed: speed, accuracy: 10)
    }

    func testTripStartsMovesStopsAndEnds() {
        var engine = TripEngine()
        let t0 = date(2026, 12, 9, 8)
        let startLat = 38.90

        XCTAssertNil(engine.ingest(sample(t0, 0, lat: startLat, speed: 0)))
        // Ten minutes of driving, about 1.1 km per minute.
        for i in 1...10 {
            XCTAssertNil(engine.ingest(sample(t0, Double(i) * 60, lat: startLat + Double(i) * 0.01, speed: 18)))
        }
        XCTAssertNotNil(engine.active)

        let endLat = startLat + 0.10
        XCTAssertNil(engine.ingest(sample(t0, 660, lat: endLat, speed: 0)))      // parks
        let finished = engine.ingest(sample(t0, 960, lat: endLat, speed: 0))      // 5 min later

        XCTAssertNotNil(finished)
        XCTAssertGreaterThan(finished?.meters ?? 0, 10_000)
        XCTAssertEqual(finished?.endLat ?? 0, endLat, accuracy: 0.0001)
        XCTAssertEqual(finished?.startLat ?? 0, startLat, accuracy: 0.0001)
        XCTAssertEqual(finished?.endDate, t0.addingTimeInterval(660))
        XCTAssertNil(engine.active)
    }

    func testVeryShortTripIsDiscarded() {
        var engine = TripEngine()
        let t0 = date(2026, 12, 9, 8)
        _ = engine.ingest(sample(t0, 0, lat: 38.90, speed: 0))
        _ = engine.ingest(sample(t0, 20, lat: 38.9015, speed: 6)) // ~170 m
        _ = engine.ingest(sample(t0, 40, lat: 38.9015, speed: 0))
        XCTAssertNil(engine.ingest(sample(t0, 400, lat: 38.9015, speed: 0)))
    }

    func testTripWithNoUpdatesForTenMinutesEndsOnFlush() {
        var engine = TripEngine()
        let t0 = date(2026, 12, 9, 8)
        _ = engine.ingest(sample(t0, 0, lat: 38.90, speed: 0))
        for i in 1...5 {
            _ = engine.ingest(sample(t0, Double(i) * 60, lat: 38.90 + Double(i) * 0.01, speed: 18))
        }
        XCTAssertNil(engine.flush(now: t0.addingTimeInterval(400)))
        XCTAssertNotNil(engine.flush(now: t0.addingTimeInterval(1200)))
    }
}
