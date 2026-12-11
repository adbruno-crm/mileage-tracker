import SwiftData
import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var tracker: TripTracker
    @EnvironmentObject private var google: GoogleAuth
    @Environment(\.modelContext) private var context

    @State private var newPreset = ""
    @State private var googleError: String?

    private var trimmedPreset: String {
        newPreset.trimmingCharacters(in: .whitespaces)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Reimbursement") {
                    Stepper(
                        "Rate: \(settings.rateCents)\u{00A2} per mile",
                        value: $settings.rateCents,
                        in: 1...200
                    )
                }

                Section("Business purposes") {
                    ForEach(settings.presets, id: \.self) { Text($0) }
                        .onDelete { settings.presets.remove(atOffsets: $0) }
                    HStack {
                        TextField("Add a purpose", text: $newPreset)
                            .submitLabel(.done)
                            .onSubmit(addPreset)
                        Button("Add", action: addPreset)
                            .disabled(trimmedPreset.isEmpty)
                    }
                }

                Section {
                    Button("Use my current location as Home") {
                        settings.setHome(tracker.latestLocation)
                    }
                    if settings.homeLocation != nil {
                        Button("Clear Home", role: .destructive) { settings.setHome(nil) }
                    }
                } header: {
                    Text("Home")
                } footer: {
                    Text(settings.homeLocation == nil
                         ? "Not set. Drives starting or ending here will be labelled Home."
                         : "Drives starting or ending within about 150 m are labelled Home.")
                }

                Section("Tracking") {
                    LabeledContent(tracker.health.title) {
                        Image(systemName: tracker.health.isHealthy ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(tracker.health.isHealthy ? Theme.green : Theme.alert)
                    }
                    Text(tracker.health.detail).font(.footnote).foregroundStyle(Theme.muted)
                    if !tracker.health.isHealthy {
                        Button("Open iOS Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                    }
                }

                Section {
                    if !google.isConfigured {
                        Text("Add your Google client ID to enable Send to Google Sheets. See the README.")
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                    } else if google.isSignedIn {
                        Button("Sign out of Google", role: .destructive) { google.signOut() }
                    } else {
                        Button("Sign in to Google") {
                            Task {
                                do { try await google.signIn() } catch { googleError = error.localizedDescription }
                            }
                        }
                    }
                    if let googleError {
                        Text(googleError).font(.footnote).foregroundStyle(Theme.alert)
                    }
                } header: {
                    Text("Google Sheets")
                } footer: {
                    Text("Only spreadsheets this app creates are accessible; nothing else in your Drive.")
                }

                #if DEBUG
                Section("Developer") {
                    Button("Load sample data") {
                        SampleData.insert(into: context)
                    }
                    Button("Delete all drives", role: .destructive) {
                        try? context.delete(model: Drive.self)
                    }
                }
                #endif
            }
            .navigationTitle("Settings")
        }
    }

    private func addPreset() {
        let name = trimmedPreset
        guard !name.isEmpty, name != Purposes.personal, !settings.presets.contains(name) else { return }
        settings.presets.append(name)
        newPreset = ""
    }
}
