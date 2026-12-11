import SwiftData
import SwiftUI

struct ReportsView: View {
    @EnvironmentObject private var settings: AppSettings
    @Query(sort: \Drive.startDate, order: .reverse) private var drives: [Drive]

    @State private var preset: RangePreset?
    @State private var from: Date
    @State private var to: Date
    @State private var showExport = false

    init() {
        let range = RangePreset.week.range(today: Date(), earliest: nil)
        _preset = State(initialValue: .week)
        _from = State(initialValue: range.0)
        _to = State(initialValue: range.1)
    }

    private var report: Report {
        Report.build(drives: drives, from: from, to: to, rateCents: settings.rateCents)
    }

    private var backwards: Bool {
        Calendar.current.startOfDay(for: from) > Calendar.current.startOfDay(for: to)
    }

    var body: some View {
        let report = self.report
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Business drives \u{00B7} \(Fmt.rangeLabel(from: from, to: to))")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                    filterCard
                    summary(report)
                    if report.isEmpty {
                        VStack(spacing: 6) {
                            Text("No business drives in this range").font(.subheadline.weight(.semibold))
                            Text("Try a wider range or tap All time.").font(.footnote).foregroundStyle(Theme.muted)
                        }
                        .frame(maxWidth: .infinity)
                        .card(padding: 24)
                    } else {
                        tripList(report)
                    }
                    Text("Amount = miles \u{00D7} \(settings.rateCents)\u{00A2} per mile.")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
                .padding(20)
            }
            .background(Theme.paper)
            .navigationTitle("Reports")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Export") { showExport = true }
                        .disabled(report.isEmpty)
                }
            }
            .sheet(isPresented: $showExport) {
                ExportSheet(report: report, from: from, to: to)
                    .presentationDetents([.medium, .large])
            }
        }
    }

    // MARK: - Pieces

    private var filterCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(RangePreset.allCases) { option in
                        let selected = preset == option
                        Button(option.rawValue) { apply(option) }
                            .font(.footnote.weight(.semibold))
                            .padding(.horizontal, 12)
                            .frame(height: 34)
                            .foregroundStyle(selected ? Color.white : Theme.ink)
                            .background(Capsule().fill(selected ? Theme.ink : Color.white))
                            .overlay(Capsule().stroke(selected ? Color.clear : Color.black.opacity(0.15), lineWidth: 1))
                    }
                }
            }
            HStack {
                DatePicker(
                    "From",
                    selection: Binding(get: { from }, set: { from = $0; preset = nil }),
                    displayedComponents: .date
                )
                DatePicker(
                    "To",
                    selection: Binding(get: { to }, set: { to = $0; preset = nil }),
                    displayedComponents: .date
                )
            }
            .font(.footnote)
            if backwards {
                Text("The start date is after the end date.")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.alert)
            }
        }
        .card()
    }

    private func summary(_ report: Report) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Total miles").font(.caption).opacity(0.7)
                Text("\(Fmt.miles(report.totalMiles)) mi").font(.title2.weight(.semibold)).monospacedDigit()
                Text("\(report.rows.count) \(report.rows.count == 1 ? "trip" : "trips")").font(.caption).opacity(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .foregroundStyle(.white)
            .background(Theme.ink, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text("Reimbursement").font(.caption).foregroundStyle(Theme.muted)
                Text(Fmt.money(cents: report.totalCents)).font(.title2.weight(.semibold)).monospacedDigit()
                Text("at \(settings.rateCents)\u{00A2} per mile").font(.caption).foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
    }

    private func tripList(_ report: Report) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text("Trip (start \u{2192} finish)")
                Spacer()
                Text("Miles").frame(width: 48, alignment: .trailing)
                Text("Amount").frame(width: 72, alignment: .trailing)
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(Theme.muted)
            .padding(.vertical, 8)

            ForEach(report.rows) { row in
                Divider()
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(Fmt.day(row.date)) \u{00B7} \(row.purpose)")
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                        Text("\(row.start) \u{2192} \(row.end)")
                            .font(.footnote.weight(.medium))
                    }
                    Spacer(minLength: 4)
                    Text(Fmt.miles(row.miles))
                        .frame(width: 48, alignment: .trailing)
                    Text(Fmt.money(cents: row.cents))
                        .frame(width: 72, alignment: .trailing)
                }
                .font(.footnote.weight(.semibold))
                .monospacedDigit()
                .padding(.vertical, 10)
            }

            Rectangle().fill(Theme.ink).frame(height: 1.5)
            HStack {
                Text("Total").font(.footnote.weight(.semibold))
                Spacer()
                Text(Fmt.miles(report.totalMiles)).frame(width: 48, alignment: .trailing)
                Text(Fmt.money(cents: report.totalCents)).frame(width: 72, alignment: .trailing)
            }
            .font(.footnote.weight(.bold))
            .monospacedDigit()
            .padding(.vertical, 12)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 2)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
    }

    private func apply(_ option: RangePreset) {
        let range = option.range(today: Date(), earliest: drives.last?.startDate)
        from = range.0
        to = range.1
        preset = option
    }
}

struct ExportSheet: View {
    let report: Report
    let from: Date
    let to: Date

    @EnvironmentObject private var google: GoogleAuth
    @Environment(\.dismiss) private var dismiss

    @State private var csvURL: URL?
    @State private var csvError: String?
    @State private var sheetState: SheetState = .idle

    enum SheetState: Equatable {
        case idle
        case working
        case done(URL)
        case failed(String)
    }

    private var countText: String {
        "\(report.rows.count) \(report.rows.count == 1 ? "trip" : "trips")"
    }

    private var sheetTitle: String {
        "Mileage \(Fmt.rangeLabel(from: from, to: to))"
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("\(Fmt.rangeLabel(from: from, to: to)) \u{00B7} \(Fmt.miles(report.totalMiles)) mi \u{00B7} \(Fmt.money(cents: report.totalCents))")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)

                if let csvURL {
                    ShareLink(item: csvURL) {
                        optionLabel(title: "Download CSV", detail: csvURL.lastPathComponent, dark: false)
                    }
                } else if let csvError {
                    Text(csvError).font(.footnote).foregroundStyle(Theme.alert)
                }

                Button {
                    Task { await sendToSheets() }
                } label: {
                    optionLabel(
                        title: "Send to Google Sheets",
                        detail: "Creates \u{201C}\(sheetTitle)\u{201D} in your Google Drive",
                        dark: true
                    )
                }
                .disabled(sheetState == .working || !google.isConfigured)
                .opacity(google.isConfigured ? 1 : 0.4)

                status

                Text("Columns: Date, Start, Finish, Purpose, Miles, Rate, Reimbursement. A totals row is added at the bottom.")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                Spacer()
            }
            .padding(20)
            .navigationTitle("Export \(countText)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                do {
                    csvURL = try CSVExporter.writeTempFile(report: report, from: from, to: to)
                } catch {
                    csvError = "Couldn't create the CSV file."
                }
            }
        }
    }

    @ViewBuilder
    private var status: some View {
        switch sheetState {
        case .idle:
            if !google.isConfigured {
                Text("Google Sheets export needs a Google client ID. See the README.")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
        case .working:
            HStack(spacing: 8) {
                ProgressView()
                Text("Creating your sheet\u{2026}").font(.footnote)
            }
        case .done(let url):
            Link("Open in Google Sheets", destination: url)
                .font(.subheadline.weight(.semibold))
        case .failed(let message):
            Text(message).font(.footnote).foregroundStyle(Theme.alert)
        }
    }

    private func optionLabel(title: String, detail: String, dark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.body.weight(.semibold))
            Text(detail)
                .font(.caption)
                .opacity(0.7)
                .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .foregroundStyle(dark ? Color.white : Theme.ink)
        .background(RoundedRectangle(cornerRadius: 14).fill(dark ? Theme.ink : Color.white))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(dark ? Color.clear : Color.black.opacity(0.1), lineWidth: 1))
    }

    private func sendToSheets() async {
        sheetState = .working
        do {
            if !google.isSignedIn { try await google.signIn() }
            let url = try await GoogleSheetsExporter.export(report: report, title: sheetTitle, auth: google)
            sheetState = .done(url)
        } catch {
            sheetState = .failed(error.localizedDescription)
        }
    }
}
