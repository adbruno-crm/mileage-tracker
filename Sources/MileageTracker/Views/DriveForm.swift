import SwiftData
import SwiftUI

/// Add a drive by hand, or edit / delete an existing one.
struct DriveForm: View {
    let drive: Drive?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var settings: AppSettings

    @State private var date: Date
    @State private var from: String
    @State private var to: String
    @State private var milesText: String
    @State private var purpose: String
    @State private var note: String
    @State private var confirmDelete = false

    init(drive: Drive?, defaultDate: Date = Date()) {
        self.drive = drive
        _date = State(initialValue: drive?.startDate ?? defaultDate)
        _from = State(initialValue: drive?.startName ?? "Home")
        _to = State(initialValue: drive?.endName ?? "")
        _milesText = State(initialValue: drive.map { Fmt.miles($0.miles) } ?? "")
        _purpose = State(initialValue: drive?.purpose ?? "")
        _note = State(initialValue: drive?.note ?? "")
    }

    private var miles: Double {
        Double(milesText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private var canSave: Bool {
        miles > 0 && !to.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Purpose", selection: $purpose) {
                        Text("Needs review").tag("")
                        Text(Purposes.personal).tag(Purposes.personal)
                        ForEach(settings.presets, id: \.self) { Text($0).tag($0) }
                        if !purpose.isEmpty, purpose != Purposes.personal, !settings.presets.contains(purpose) {
                            Text(purpose).tag(purpose)
                        }
                    }
                    TextField("Note (optional)", text: $note, axis: .vertical)
                }
                Section("Trip") {
                    DatePicker("Date", selection: $date)
                    TextField("Start", text: $from)
                    TextField("Finish", text: $to)
                    HStack {
                        Text("Miles")
                        Spacer()
                        TextField("0.0", text: $milesText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 100)
                    }
                }
                if drive != nil {
                    Section {
                        Button("Delete drive", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(drive == nil ? "Add a drive" : "Edit drive")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(!canSave)
                }
            }
            .confirmationDialog("Delete this drive?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete drive", role: .destructive) {
                    if let drive { context.delete(drive) }
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private func save() {
        let chosen: String? = purpose.isEmpty ? nil : purpose
        if let drive {
            let duration = drive.endDate.timeIntervalSince(drive.startDate)
            drive.startDate = date
            drive.endDate = date.addingTimeInterval(duration)
            drive.startName = from
            drive.endName = to
            drive.meters = miles * Drive.metersPerMile
            drive.purpose = chosen
            drive.note = note
        } else {
            context.insert(Drive(
                startDate: date,
                endDate: date.addingTimeInterval(1800),
                startName: from,
                endName: to,
                miles: miles,
                purpose: chosen,
                note: note,
                isManual: true
            ))
        }
        dismiss()
    }
}
