import CoreLocation
import Foundation

struct PurposeGuess: Equatable {
    let purpose: String
    let reason: String
}

enum PurposeGuesser {
    /// Looks at past reviewed drives to the same place and suggests the most common purpose.
    static func guess(
        for drive: Drive,
        among history: [Drive],
        radiusMeters: Double = 250
    ) -> PurposeGuess? {
        guard drive.keyLatitude != 0 || drive.keyLongitude != 0 else { return nil }
        let here = CLLocation(latitude: drive.keyLatitude, longitude: drive.keyLongitude)
        let similar = history.filter { other in
            guard other.id != drive.id, other.purpose != nil else { return false }
            let there = CLLocation(latitude: other.keyLatitude, longitude: other.keyLongitude)
            return here.distance(from: there) <= radiusMeters
        }
        guard !similar.isEmpty else { return nil }

        var counts: [String: Int] = [:]
        for other in similar {
            if let purpose = other.purpose { counts[purpose, default: 0] += 1 }
        }
        guard let best = counts.max(by: { $0.value < $1.value }) else { return nil }

        let reason: String
        if best.value == similar.count {
            reason = similar.count == 1
                ? "Your last drive here was \(best.key)."
                : "All \(similar.count) past drives here were \(best.key)."
        } else {
            reason = "\(best.value) of \(similar.count) past drives here were \(best.key)."
        }
        return PurposeGuess(purpose: best.key, reason: reason)
    }
}
