import SwiftData
import SwiftUI
import UIKit

struct LedgerView: View {
    @EnvironmentObject private var tracker: TripTracker
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \Drive.startDate, order: .reverse) private var drives: [Drive]

    @State private var editing: DriveRef?
    @State private var addDate: Date?
    @State private var confirmPaid = false

    private var unpaid: [Drive] {
        drives.filter { $0.isBusiness && $0.reimbursedAt == nil }
    }

    private var owedCents: Int {
        unpaid.reduce(0) { $0 + Report.cents(miles: $1.miles, rateCents: settings.rateCents) }
    }

    private var unpaidMiles: Double {
        Double(unpaid.reduce(0) { $0 + Int((Report.roundedMiles($1.miles) * 10).rounded()) }) / 10
    }

    private var lastPaid: Date? {
        drives.compactMap(\.reimbursedAt).max()
    }

    private var yearBusiness: [Drive] {
        let year = Calendar.current.component(.year, from: Date())
        return drives.filter { $0.isBusiness && Calendar.current.component(.year, from: $0.startDate) == year }
    }

    private var days: [LedgerDay] {
        LedgerBuilder.days(drives: drives, today: Date(), dismissed: settings.dismissedGapDays)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if !tracker.health.isHealthy {
                        TrackingBanner(health: tracker.health)
                    }
                    owedBlock
                    statsStrip
                    if days.isEmpty {
                        Text("No drives yet. They appear here automatically once you start driving.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)
                    }
                    ForEach(days) { day in
                        dayView(day)
                    }
                }
                .padding(20)
            }
            .background(Theme.paper)
            .navigationTitle("Ledger")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        addDate = Date()
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add a drive")
                }
            }
            .sheet(item: $editing) { ref in
                DriveForm(drive: ref.drive)
            }
            .sheet(item: Binding(
                get: { addDate.map { AddRequest(date: $0) } },
                set: { addDate = $0?.date }
            )) { request in
                DriveForm(drive: nil, defaultDate: request.date)
            }
            .confirmationDialog(
                "Mark \(Fmt.money(cents: owedCents)) as paid?",
                isPresented: $confirmPaid,
                titleVisibility: .visible
            ) {
                Button("Mark paid") {
                    let now = Date()
                    for drive in unpaid { drive.reimbursedAt = now }
                }
                Button("Cancel", role: .cancel) {}
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { tracker.flushStaleTrip() }
            }
        }
    }

    private struct AddRequest: Identifiable {
        let date: Date
        var id: Date { date }
    }

    // MARK: - Pieces

    private var owedBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Owed to you")
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.muted)
            Text(Fmt.money(cents: owedCents))
                .font(.system(size: 48, weight: .semibold))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            HStack {
                Text("\(Fmt.miles(unpaidMiles)) business mi" + (lastPaid.map { " since \(Fmt.day($0))" } ?? ""))
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                Spacer()
                Button("Mark paid") { confirmPaid = true }
                    .buttonStyle(.bordered)
                    .disabled(unpaid.isEmpty)
            }
        }
    }

    private var statsStrip: some View {
        let miles = yearBusiness.reduce(0) { $0 + Report.roundedMiles($1.miles) }
        let cents = yearBusiness.reduce(0) { $0 + Report.cents(miles: $1.miles, rateCents: settings.rateCents) }
        let unreviewed = drives.filter { !$0.isReviewed }.count
        return HStack(spacing: 0) {
            stat("Business YTD", "\(Int(miles.rounded())) mi", color: Theme.ink)
            Divider().frame(height: 36)
            stat("Deduction YTD", Fmt.money(cents: cents), color: Theme.ink).padding(.leading, 12)
            Divider().frame(height: 36)
            stat("Unreviewed", "\(unreviewed)", color: unreviewed > 0 ? Theme.alert : Theme.ink).padding(.leading, 12)
        }
        .padding(.vertical, 6)
        .overlay(alignment: .top) { Rectangle().fill(Theme.hairline).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }
    }

    private func stat(_ title: String, _ value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption).foregroundStyle(Theme.muted)
            Text(value).font(.callout.weight(.semibold)).monospacedDigit().foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func dayView(_ day: LedgerDay) -> some View {
        let isToday = Calendar.current.isDateInToday(day.date)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text((isToday ? "Today, " : "") + Fmt.weekdayDay(day.date).uppercased())
                Spacer()
                Text(day.isGap ? "\u{2014}" : "\(Fmt.miles(day.totalMiles)) mi").monospacedDigit()
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.muted)

            if day.isGap {
                gapCard(day)
            }
            ForEach(day.drives, id: \.id) { drive in
                Button {
                    editing = DriveRef(drive: drive)
                } label: {
                    DriveRow(drive: drive)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func gapCard(_ day: LedgerDay) -> some View {
        HStack(spacing: 10) {
            Text("No drives recorded. Expected?")
                .font(.footnote)
                .foregroundStyle(Theme.muted)
            Spacer()
            Button("Yes") {
                settings.dismissedGapDays.append(CSVExporter.isoDay(day.date))
            }
            .buttonStyle(.bordered)
            Button("Add") {
                let nine = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: day.date)
                addDate = nine ?? day.date
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.ink)
        }
        .controlSize(.small)
        .padding(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5]))
                .foregroundStyle(Color.black.opacity(0.2))
        )
    }
}

struct DriveRow: View {
    let drive: Drive

    private var tag: (text: String, color: Color) {
        guard let purpose = drive.purpose else { return ("Needs review", Theme.alert) }
        if purpose == Purposes.personal { return ("Personal", Theme.muted) }
        return (purpose + (drive.reimbursedAt == nil ? " \u{00B7} unreimbursed" : " \u{00B7} paid"), Theme.green)
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(Fmt.time(drive.startDate))
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(Theme.muted)
                .frame(width: 64, alignment: .leading)
            VStack(alignment: .leading, spacing: 3) {
                Text(drive.endName)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                Text(tag.text)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(tag.color)
            }
            Spacer(minLength: 8)
            Text(Fmt.miles(drive.miles))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}

struct TrackingBanner: View {
    let health: TrackingHealth

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(health.title).font(.subheadline.weight(.semibold))
                Text(health.detail).font(.footnote)
            }
            Spacer()
            Button("Fix") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(.white)
            .foregroundStyle(Theme.alert)
        }
        .foregroundStyle(.white)
        .padding(14)
        .background(Theme.alert, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
