import Foundation
import SwiftData

/// Fake drives for trying the app in the simulator (which can't detect real drives).
enum SampleData {
    private struct Place {
        let name: String
        let lat: Double
        let lon: Double
    }

    private static let home = Place(name: "Home", lat: 38.9000, lon: -77.2000)
    private static let kessler = Place(name: "Kessler Dental, Fairfax", lat: 38.8462, lon: -77.3064)
    private static let dulles = Place(name: "Dulles Corner Blvd", lat: 38.9576, lon: -77.4260)
    private static let northpoint = Place(name: "Northpoint Office Park", lat: 38.9693, lon: -77.3861)

    static func insert(into context: ModelContext, now: Date = Date(), calendar: Calendar = .current) {
        for offset in 1...28 {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: now) else { continue }
            let weekday = calendar.component(.weekday, from: day) // 1 = Sunday
            let plan: (Place, Double, Double, String)
            switch weekday {
            case 2, 4: plan = (dulles, 22.9, 21.6, "Client Visit")
            case 3, 5: plan = (kessler, 18.4, 18.1, "Property Visit")
            case 6: plan = (northpoint, 14.2, 14.0, "Client Visit")
            default: continue
            }
            let (place, out, back, purpose) = plan
            let reviewed = offset > 3
            let paid = offset > 14 ? now.addingTimeInterval(-10 * 86_400) : nil
            let morning = calendar.date(bySettingHour: 8, minute: 12, second: 0, of: day) ?? day
            let evening = calendar.date(bySettingHour: 17, minute: 40, second: 0, of: day) ?? day

            context.insert(Drive(
                startDate: morning,
                endDate: morning.addingTimeInterval(35 * 60),
                startName: home.name, endName: place.name,
                startLat: home.lat, startLon: home.lon, endLat: place.lat, endLon: place.lon,
                miles: out,
                purpose: reviewed ? purpose : nil,
                reimbursedAt: reviewed ? paid : nil
            ))
            context.insert(Drive(
                startDate: evening,
                endDate: evening.addingTimeInterval(35 * 60),
                startName: place.name, endName: home.name,
                startLat: place.lat, startLon: place.lon, endLat: home.lat, endLon: home.lon,
                miles: back,
                purpose: reviewed ? purpose : nil,
                reimbursedAt: reviewed ? paid : nil
            ))
        }
        try? context.save()
    }
}
