import CoreLocation
import Foundation
import SwiftData

/// Whether automatic tracking can actually work right now. Shown as a banner on the Ledger.
enum TrackingHealth: Equatable {
    case notDetermined
    case ok
    case whileUsingOnly
    case denied

    var isHealthy: Bool { self == .ok }

    var title: String {
        switch self {
        case .ok: return "Tracking on"
        case .notDetermined: return "Tracking needs location access"
        case .whileUsingOnly: return "Tracking stops when the app is closed"
        case .denied: return "Tracking is off"
        }
    }

    var detail: String {
        switch self {
        case .ok: return "Drives are recorded automatically."
        case .notDetermined: return "Allow location access to record drives."
        case .whileUsingOnly: return "Location is set to \u{201C}While Using\u{201D}. Switch it to Always."
        case .denied: return "Location access is denied. Turn it on in Settings."
        }
    }
}

/// Owns the CLLocationManager, feeds samples to `TripEngine`, and saves finished drives.
final class TripTracker: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var health: TrackingHealth = .notDetermined
    @Published private(set) var lastUpdate: Date?
    @Published private(set) var isRecording = false

    private static let engineKey = "tripEngineState"

    private let manager = CLLocationManager()
    private let defaults = UserDefaults.standard
    private var context: ModelContext?
    private var settings: AppSettings?
    private var engine = TripEngine()

    var latestLocation: CLLocation? { manager.location }

    func start(context: ModelContext, settings: AppSettings) {
        self.context = context
        self.settings = settings

        if let data = defaults.data(forKey: Self.engineKey),
           let saved = try? JSONDecoder().decode(TripEngine.self, from: data) {
            engine = saved
        }
        isRecording = engine.active != nil

        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.distanceFilter = 50
        manager.activityType = .automotiveNavigation
        manager.pausesLocationUpdatesAutomatically = true

        refreshAuthorization()
        flushStaleTrip()
    }

    /// Call when the app comes to the foreground: closes a drive that ended while we were suspended.
    func flushStaleTrip() {
        if let finished = engine.flush(now: Date()) { save(finished) }
        persist()
    }

    func requestAlwaysAccess() {
        manager.requestAlwaysAuthorization()
    }

    // MARK: - CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        for location in locations {
            let sample = Sample(
                date: location.timestamp,
                lat: location.coordinate.latitude,
                lon: location.coordinate.longitude,
                speed: location.speed,
                accuracy: location.horizontalAccuracy
            )
            if let finished = engine.ingest(sample) { save(finished) }
        }
        lastUpdate = Date()
        isRecording = engine.active != nil
        persist()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        refreshAuthorization()
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Transient errors (no GPS fix) are expected; nothing to do.
    }

    // MARK: - Private

    private func refreshAuthorization() {
        switch manager.authorizationStatus {
        case .notDetermined:
            health = .notDetermined
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse:
            health = .whileUsingOnly
            beginUpdates()
            manager.requestAlwaysAuthorization()
        case .authorizedAlways:
            health = .ok
            beginUpdates()
        default:
            health = .denied
        }
    }

    private func beginUpdates() {
        manager.allowsBackgroundLocationUpdates = true
        manager.startMonitoringSignificantLocationChanges()
        manager.startUpdatingLocation()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(engine) {
            defaults.set(data, forKey: Self.engineKey)
        }
    }

    private func save(_ trip: FinishedTrip) {
        let namer = PlaceNamer(home: settings?.homeLocation)
        let start = CLLocation(latitude: trip.startLat, longitude: trip.startLon)
        let end = CLLocation(latitude: trip.endLat, longitude: trip.endLon)
        Task { @MainActor [weak self] in
            let startName = await namer.name(for: start)
            let endName = await namer.name(for: end)
            guard let context = self?.context else { return }
            let drive = Drive(
                startDate: trip.startDate,
                endDate: trip.endDate,
                startName: startName,
                endName: endName,
                startLat: trip.startLat,
                startLon: trip.startLon,
                endLat: trip.endLat,
                endLon: trip.endLon,
                miles: trip.meters / Drive.metersPerMile
            )
            context.insert(drive)
            try? context.save()
        }
    }
}
