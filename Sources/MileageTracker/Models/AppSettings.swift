import CoreLocation
import Foundation

/// Small user preferences, persisted in UserDefaults.
final class AppSettings: ObservableObject {
    private enum Keys {
        static let rate = "rateCents"
        static let presets = "businessPresets"
        static let homeLat = "homeLat"
        static let homeLon = "homeLon"
        static let dismissedGaps = "dismissedGapDays"
    }

    private let defaults: UserDefaults

    /// Reimbursement rate in cents per mile (IRS rate, Jul-Dec 2026: 76).
    @Published var rateCents: Int {
        didSet { defaults.set(rateCents, forKey: Keys.rate) }
    }

    /// Business purpose presets shown as buttons. "Personal" is always available.
    @Published var presets: [String] {
        didSet { defaults.set(presets, forKey: Keys.presets) }
    }

    @Published var homeLatitude: Double? {
        didSet { store(homeLatitude, key: Keys.homeLat) }
    }

    @Published var homeLongitude: Double? {
        didSet { store(homeLongitude, key: Keys.homeLon) }
    }

    /// Days (yyyy-MM-dd) the user marked "I didn't drive".
    @Published var dismissedGapDays: [String] {
        didSet { defaults.set(dismissedGapDays, forKey: Keys.dismissedGaps) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.rateCents = defaults.object(forKey: Keys.rate) as? Int ?? 76
        self.presets = defaults.stringArray(forKey: Keys.presets) ?? Purposes.defaultPresets
        self.homeLatitude = defaults.object(forKey: Keys.homeLat) as? Double
        self.homeLongitude = defaults.object(forKey: Keys.homeLon) as? Double
        self.dismissedGapDays = defaults.stringArray(forKey: Keys.dismissedGaps) ?? []
    }

    var homeLocation: CLLocation? {
        guard let lat = homeLatitude, let lon = homeLongitude else { return nil }
        return CLLocation(latitude: lat, longitude: lon)
    }

    func setHome(_ location: CLLocation?) {
        homeLatitude = location?.coordinate.latitude
        homeLongitude = location?.coordinate.longitude
    }

    private func store(_ value: Double?, key: String) {
        if let value {
            defaults.set(value, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }
}
