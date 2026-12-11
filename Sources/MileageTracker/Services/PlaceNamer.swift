import CoreLocation
import Foundation

/// Turns coordinates into a short readable place name ("Home", "4120 Chain Bridge Rd, Fairfax").
struct PlaceNamer {
    let home: CLLocation?

    func name(for location: CLLocation) async -> String {
        if let home, home.distance(from: location) < 150 { return "Home" }
        do {
            let marks = try await CLGeocoder().reverseGeocodeLocation(location)
            if let mark = marks.first {
                let street = [mark.subThoroughfare, mark.thoroughfare]
                    .compactMap { $0 }
                    .joined(separator: " ")
                let base = mark.areasOfInterest?.first ?? (street.isEmpty ? mark.name : street)
                let parts = [base, mark.locality].compactMap { $0 }.filter { !$0.isEmpty }
                if !parts.isEmpty { return parts.joined(separator: ", ") }
            }
        } catch {
            // Offline or rate-limited: fall through to coordinates.
        }
        return String(format: "%.4f, %.4f", location.coordinate.latitude, location.coordinate.longitude)
    }
}
