import SwiftData
import SwiftUI

struct ReviewView: View {
    @EnvironmentObject private var settings: AppSettings
    @Query(sort: \Drive.startDate, order: .reverse) private var drives: [Drive]

    private var pending: [Drive] {
        drives.filter { !$0.isReviewed }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    if pending.isEmpty {
                        Text("All caught up.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity)
                            .card(padding: 24)
                    }
                    ForEach(pending, id: \.id) { drive in
                        ReviewCard(
                            drive: drive,
                            guess: PurposeGuesser.guess(for: drive, among: drives),
                            options: [Purposes.personal] + settings.presets
                        )
                    }
                }
                .padding(20)
            }
            .background(Theme.paper)
            .navigationTitle("Review")
        }
    }
}

private struct ReviewCard: View {
    let drive: Drive
    let guess: PurposeGuess?
    let options: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(Fmt.weekdayDay(drive.startDate) + " \u{00B7} " + Fmt.time(drive.startDate))
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                Spacer()
                Text("\(Fmt.miles(drive.miles)) mi")
                    .font(.callout.weight(.semibold))
                    .monospacedDigit()
            }
            Text("\(drive.startName) \u{2192} \(drive.endName)")
                .font(.body.weight(.medium))
            if let guess {
                Text(guess.reason)
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                ForEach(options, id: \.self) { option in
                    let suggested = guess?.purpose == option
                    Button {
                        withAnimation { drive.purpose = option }
                    } label: {
                        Text(option)
                            .font(.footnote.weight(.semibold))
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .foregroundStyle(suggested ? Color.white : Theme.ink)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(suggested ? Theme.green : Color.white)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(suggested ? Color.clear : Color.black.opacity(0.15), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .card()
    }
}
