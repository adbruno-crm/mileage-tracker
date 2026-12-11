import SwiftData
import SwiftUI

struct RootView: View {
    @Query private var drives: [Drive]

    private var pendingCount: Int {
        drives.filter { !$0.isReviewed }.count
    }

    var body: some View {
        TabView {
            LedgerView()
                .tabItem { Label("Ledger", systemImage: "list.bullet.rectangle") }
            ReviewView()
                .tabItem { Label("Review", systemImage: "checkmark.circle") }
                .badge(pendingCount)
            ReportsView()
                .tabItem { Label("Reports", systemImage: "doc.text") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .tint(Theme.ink)
    }
}
