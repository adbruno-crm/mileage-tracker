import SwiftData
import SwiftUI

@main
struct MileageTrackerApp: App {
    private let container: ModelContainer
    @StateObject private var settings: AppSettings
    @StateObject private var tracker: TripTracker
    @StateObject private var google = GoogleAuth()

    init() {
        let container: ModelContainer
        do {
            container = try ModelContainer(for: Drive.self)
        } catch {
            fatalError("Could not open the trip database: \(error)")
        }
        let settings = AppSettings()
        let tracker = TripTracker()
        self.container = container
        _settings = StateObject(wrappedValue: settings)
        _tracker = StateObject(wrappedValue: tracker)
        // Started here (not in a view) so a background relaunch by iOS resumes tracking.
        tracker.start(context: container.mainContext, settings: settings)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                .environmentObject(tracker)
                .environmentObject(google)
                .preferredColorScheme(.light)
        }
        .modelContainer(container)
    }
}
