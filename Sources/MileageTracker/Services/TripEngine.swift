import CoreLocation
import Foundation

struct Sample: Codable, Equatable {
    var date: Date
    var lat: Double
    var lon: Double
    /// Meters per second; negative when unknown.
    var speed: Double
    /// Horizontal accuracy in meters; negative when invalid.
    var accuracy: Double

    var location: CLLocation { CLLocation(latitude: lat, longitude: lon) }

    func distance(toLat otherLat: Double, lon otherLon: Double) -> Double {
        location.distance(from: CLLocation(latitude: otherLat, longitude: otherLon))
    }
}

struct ActiveTrip: Codable, Equatable {
    var startDate: Date
    var startLat: Double
    var startLon: Double
    var lastDate: Date
    var lastLat: Double
    var lastLon: Double
    var meters: Double
    var stoppedSince: Date?
    var stoppedLat: Double?
    var stoppedLon: Double?
}

struct FinishedTrip: Equatable {
    var startDate: Date
    var endDate: Date
    var startLat: Double
    var startLon: Double
    var endLat: Double
    var endLon: Double
    var meters: Double
}

/// Pure trip-detection logic: feed it location samples, it says when a drive has ended.
///
/// A drive starts when speed passes `startSpeed` (about 10 mph). It ends after the car has been
/// nearly still for `stopSeconds`, or when no updates arrive for `maxGapSeconds`. iOS may pause
/// updates while parked, so endings are also detected on the next sample or on `flush`.
struct TripEngine: Codable, Equatable {
    var active: ActiveTrip?
    var lastStill: Sample?

    var startSpeed: Double = 4.5
    var stopSpeed: Double = 1.5
    var stopSeconds: TimeInterval = 240
    var maxGapSeconds: TimeInterval = 600
    var minMeters: Double = 480

    mutating func ingest(_ s: Sample) -> FinishedTrip? {
        guard s.accuracy >= 0, s.accuracy <= 100 else { return nil }

        var finished: FinishedTrip?
        if let trip = active, shouldClose(trip, at: s.date) {
            finished = close(trip)
            lastStill = still(from: trip)
            active = nil
        }

        if var trip = active {
            let step = s.distance(toLat: trip.lastLat, lon: trip.lastLon)
            let stopped = s.speed >= 0 && s.speed < stopSpeed
            if stopped {
                if trip.stoppedSince == nil {
                    trip.stoppedSince = s.date
                    trip.stoppedLat = s.lat
                    trip.stoppedLon = s.lon
                }
            } else {
                let moving = s.speed >= stopSpeed || step >= 50
                if moving { trip.meters += step }
                trip.stoppedSince = nil
                trip.stoppedLat = nil
                trip.stoppedLon = nil
            }
            trip.lastDate = s.date
            trip.lastLat = s.lat
            trip.lastLon = s.lon
            active = trip
        } else if s.speed >= startSpeed {
            begin(at: s)
        } else if s.speed >= 0, s.speed < stopSpeed {
            lastStill = s
        }
        return finished
    }

    /// Closes a trip that has clearly ended even though no new sample arrived (app reopened, etc.).
    mutating func flush(now: Date) -> FinishedTrip? {
        guard let trip = active, shouldClose(trip, at: now) else { return nil }
        let finished = close(trip)
        lastStill = still(from: trip)
        active = nil
        return finished
    }

    private func shouldClose(_ trip: ActiveTrip, at now: Date) -> Bool {
        if let stopped = trip.stoppedSince {
            return now.timeIntervalSince(stopped) >= stopSeconds
        }
        return now.timeIntervalSince(trip.lastDate) >= maxGapSeconds
    }

    private func close(_ trip: ActiveTrip) -> FinishedTrip? {
        guard trip.meters >= minMeters else { return nil }
        let endLat = trip.stoppedLat ?? trip.lastLat
        let endLon = trip.stoppedLon ?? trip.lastLon
        let endDate = trip.stoppedSince ?? trip.lastDate
        return FinishedTrip(
            startDate: trip.startDate,
            endDate: endDate,
            startLat: trip.startLat,
            startLon: trip.startLon,
            endLat: endLat,
            endLon: endLon,
            meters: trip.meters
        )
    }

    private func still(from trip: ActiveTrip) -> Sample {
        Sample(
            date: trip.stoppedSince ?? trip.lastDate,
            lat: trip.stoppedLat ?? trip.lastLat,
            lon: trip.stoppedLon ?? trip.lastLon,
            speed: 0,
            accuracy: 10
        )
    }

    private mutating func begin(at s: Sample) {
        var startLat = s.lat
        var startLon = s.lon
        var startDate = s.date
        var meters = 0.0
        if let still = lastStill {
            let gap = s.distance(toLat: still.lat, lon: still.lon)
            if gap < 2000 {
                startLat = still.lat
                startLon = still.lon
                meters = gap
                startDate = s.date.addingTimeInterval(-min(gap / max(s.speed, 1), 300))
            }
        }
        active = ActiveTrip(
            startDate: startDate,
            startLat: startLat,
            startLon: startLon,
            lastDate: s.date,
            lastLat: s.lat,
            lastLon: s.lon,
            meters: meters,
            stoppedSince: nil,
            stoppedLat: nil,
            stoppedLon: nil
        )
    }
}
