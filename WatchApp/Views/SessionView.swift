import SwiftUI
import WatchKit

struct SessionView: View {
    @EnvironmentObject private var workout: WorkoutManager
    @State private var confirmingEnd = false
    /// Set when "Big point" is tapped; the point is saved with this time, not when a kind is picked.
    @State private var pressureTapDate: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(elapsed(at: context.date))
                    .font(.system(.title, design: .rounded).monospacedDigit())
                    .foregroundStyle(.yellow)
            }

            HStack {
                Label(workout.heartRate.map { "\(Int($0))" } ?? "--", systemImage: "heart.fill")
                    .foregroundStyle(.red)
                Label(workout.activeEnergy.map { "\(Int($0))" } ?? "--", systemImage: "flame.fill")
                    .foregroundStyle(.orange)
            }
            .monospacedDigit()

            HStack(spacing: 8) {
                ForEach([StrokeKind.forehand, .backhand, .serve]) { kind in
                    Text("\(kind.shortLabel) \(workout.strokeCounts[kind])")
                }
            }
            .font(.system(.body, design: .rounded).bold().monospacedDigit())
            .foregroundStyle(.green)
            .accessibilityElement(children: .combine)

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
                .tint(.yellow)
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
