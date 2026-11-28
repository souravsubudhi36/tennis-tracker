import SwiftUI
import WatchKit

struct SessionView: View {
    @EnvironmentObject private var workout: WorkoutManager
    @State private var confirmingEnd = false
    /// Set when "Big point" is tapped; the point is saved with this time, not when a kind is picked.
    @State private var pressureTapDate: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(elapsed(at: context.date))
                    .font(.system(.title, weight: .heavy).width(.condensed).monospacedDigit())
                    .foregroundStyle(Theme.ball)
            }

            HStack(spacing: 10) {
                Label(workout.heartRate.map { "\(Int($0))" } ?? "--", systemImage: "heart.fill")
                    .foregroundStyle(Theme.heartRate)
                    .accessibilityLabel(workout.heartRate.map { "Heart rate \(Int($0))" } ?? "Heart rate not yet measured")
                Label(workout.activeEnergy.map { "\(Int($0))" } ?? "--", systemImage: "flame.fill")
                    .foregroundStyle(Theme.energy)
                    .accessibilityLabel(workout.activeEnergy.map { "\(Int($0)) calories" } ?? "Calories not yet measured")
            }
            .font(.system(.body, weight: .semibold).monospacedDigit())

            HStack(spacing: 4) {
                ForEach([StrokeKind.forehand, .backhand, .serve]) { kind in
                    VStack(spacing: 0) {
                        Text("\(workout.strokeCounts[kind])")
                            .font(.system(.title3, weight: .heavy).width(.condensed).monospacedDigit())
                        Text(kind.shortLabel)
                            .font(.system(.caption2, weight: .bold).width(.condensed))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 3)
                    .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(workout.strokeCounts[kind]) \(kind.pluralLabel.lowercased())")
                }
            }

            Label(statusText, systemImage: "waveform")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Spacer(minLength: 0)

            HStack {
                Button {
                    pressureTapDate = Date()
                } label: {
                    Label("Big point", systemImage: "flag.fill")
                        .labelStyle(.iconOnly)
                        .frame(maxWidth: .infinity)
                }
                .tint(Theme.ball)
                .accessibilityLabel("Mark a big point")

                Button(role: .destructive) {
                    confirmingEnd = true
                } label: {
                    Text(workout.state == .ending ? "Saving…" : "End")
                        .frame(maxWidth: .infinity)
                }
            }
            .disabled(workout.state != .running)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .confirmationDialog("End this session?", isPresented: $confirmingEnd) {
            Button("End session", role: .destructive) { workout.end() }
        }
        .confirmationDialog("Which big point?", isPresented: pickingPressurePoint, presenting: pressureTapDate) { tapDate in
            ForEach(PressurePoint.Kind.allCases, id: \.self) { kind in
                Button(kind.label) {
                    workout.markPressurePoint(kind, at: tapDate)
                    WKInterfaceDevice.current().play(.success)
                }
            }
        }
    }

    private var pickingPressurePoint: Binding<Bool> {
        Binding(
            get: { pressureTapDate != nil },
            set: { if !$0 { pressureTapDate = nil } }
        )
    }

    private var statusText: String {
        switch workout.state {
        case .starting: "Starting…"
        case .ending: "Saving recording…"
        default:
            workout.pressurePoints.isEmpty
                ? "Recording motion"
                : "\(workout.pressurePoints.count) big point\(workout.pressurePoints.count == 1 ? "" : "s") marked"
        }
    }

    private func elapsed(at date: Date) -> String {
        let seconds = workout.startDate.map { max(0, date.timeIntervalSince($0)) } ?? 0
        return Duration.seconds(seconds).formatted(.time(pattern: .hourMinuteSecond))
    }
}
