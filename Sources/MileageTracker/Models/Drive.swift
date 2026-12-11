import Foundation
import SwiftData

enum Purposes {
    static let personal = "Personal"
    static let defaultPresets = ["Property Visit", "Client Visit", "Other Business"]
}

/// One recorded (or manually added) drive. `purpose == nil` means "needs review".
@Model
final class Drive {
    var id: UUID
    var startDate: Date
    var endDate: Date
    var startName: String
    var endName: String
    var startLat: Double
    var startLon: Double
    var endLat: Double
    var endLon: Double
    var meters: Double
    var purpose: String?
    var note: String
    var reimbursedAt: Date?
    var isManual: Bool

    init(
        id: UUID = UUID(),
        startDate: Date,
        endDate: Date,
        startName: String,
        endName: String,
        startLat: Double = 0,
        startLon: Double = 0,
        endLat: Double = 0,
        endLon: Double = 0,
        miles: Double,
        purpose: String? = nil,
        note: String = "",
        reimbursedAt: Date? = nil,
        isManual: Bool = false
    ) {
        self.id = id
        self.startDate = startDate
        self.endDate = endDate
        self.startName = startName
        self.endName = endName
        self.startLat = startLat
        self.startLon = startLon
        self.endLat = endLat
        self.endLon = endLon
        self.meters = miles * Drive.metersPerMile
        self.purpose = purpose
        self.note = note
        self.reimbursedAt = reimbursedAt
        self.isManual = isManual
    }

    static let metersPerMile = 1609.344

    var miles: Double { meters / Drive.metersPerMile }
    var isReviewed: Bool { purpose != nil }
    var isBusiness: Bool {
        guard let purpose else { return false }
        return purpose != Purposes.personal
    }

    /// Place we compare against past drives to guess a purpose: the far end of the trip,
    /// unless the trip ends at Home, in which case the place we came from.
    var keyLatitude: Double { endName == "Home" ? startLat : endLat }
    var keyLongitude: Double { endName == "Home" ? startLon : endLon }
}
