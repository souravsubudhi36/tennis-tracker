import SwiftUI

struct SessionDetailView: View {
    let entry: SessionStore.Entry
    @EnvironmentObject private var profileStore: ProfileStore
    @EnvironmentObject private var sessionStore: SessionStore
    @State private var heartRate: HeartRateSeries?
    @State private var strokes: StrokeState = .loading
    @State private var sharing = false

    private enum StrokeState {
        case loading
        case done(StrokeAnalysis)
        case waitingForMotion
        case failed(String)
    }

    /// How long after tapping "Big point" counts as that point, for its peak heart rate.
    private static let pointWindow: TimeInterval = 60

    private var metadata: SessionMetadata { entry.metadata }

    var body: some View {
        List {
            summarySection

            strokeSection

            heartRateSection

            Section {
                if let profile = metadata.profile {
                    LabeledContent("Player", value: "\(profile.playingHand.label)-handed · \(profile.backhand.label) backhand")
                    QualityBadge(quality: profile.expectedQuality(with: metadata.placement))
                } else {
                    Text("No profile was set when this was recorded.")
                        .foregroundStyle(.secondary)
                }
                NavigationLink {
                    RecordingDetailsView(entry: entry)
                } label: {
                    Label("Recording details and files", systemImage: "waveform.path.ecg")
                }
            } header: {
                Text("Setup")
            } footer: {
                Text("Watch on the \(metadata.placement.wrist.label.lowercased()) wrist. Recording details include the raw sensor files and the start time for lining up video.")
            }
        }
        .task(id: entry.receivedFiles) {
            let url = entry.directory.appendingPathComponent(SessionFiles.heartRate)
            heartRate = await Task.detached { HeartRateSeries(contentsOf: url) }.value
        }
        .task(id: entry.receivedFiles) {
            await analyzeStrokes()
        }
        .toolbar {
            Button {
                sharing = true
            } label: {
                Label("Share card", systemImage: "square.and.arrow.up")
            }
        }
        .sheet(isPresented: $sharing) {
            ShareCardSheet(data: SessionCardData(metadata: metadata, strokes: strokeAnalysis, heartRate: heartRate))
        }
        .navigationTitle("Session")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var summarySection: some View {
        Section {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(metadata.startDate.formatted(.dateTime.weekday(.wide)).uppercased())
                        .font(Theme.caption(.subheadline))
                        .tracking(1)
                        .foregroundStyle(Theme.tint)
                    Text(metadata.startDate.formatted(.dateTime.day().month(.wide)))
                        .font(.system(.largeTitle, weight: .heavy).width(.condensed))
                    Text("\(metadata.indoor ? "Indoor" : "Outdoor") court · \(metadata.startDate.formatted(date: .omitted, time: .shortened))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                    StatTile(title: "Time", value: formatCompactDuration(metadata.duration),
                             systemImage: "stopwatch.fill", color: Theme.tint)
                    StatTile(title: "Shots", value: strokeAnalysis.map { "\($0.counts.total)" } ?? "–",
                             systemImage: "tennisball.fill", color: Theme.tint)
                    StatTile(title: "Avg heart rate", value: metadata.averageHeartRate.map { "\(Int($0))" } ?? "–",
                             unit: "bpm", detail: peakHeartRate.map { "max \(Int($0))" },
                             systemImage: "heart.fill", color: Theme.heartRate)
                    StatTile(title: "Calories", value: metadata.activeEnergyKcal.map { "\(Int($0))" } ?? "–",
                             unit: "kcal", systemImage: "flame.fill", color: Theme.energy)
                }

                Button {
                    sharing = true
                } label: {
                    Label("Share session card", systemImage: "square.and.arrow.up")
                        .font(.headline)
                        .foregroundStyle(Theme.onTint)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding(.vertical, 8)
        }
    }

    private var peakHeartRate: Double? { metadata.maxHeartRate ?? heartRate?.peak }


    @ViewBuilder
    private var strokeSection: some View {
        Section {
            switch strokes {
            case .loading:
                HStack {
                    ProgressView()
                    Text("Counting strokes…").foregroundStyle(.secondary)
                }
            case .done(let analysis):
                StrokeSummaryView(analysis: analysis, startDate: metadata.startDate, duration: metadata.duration)
            case .waitingForMotion:
                Text("Waiting for the motion recording from the watch…").foregroundStyle(.secondary)
            case .failed(let message):
                Text(message).foregroundStyle(.secondary)
            }
        } header: {
            Text("Strokes")
        } footer: {
            Text(strokeFooter)
        }
    }

    private var strokeAnalysis: StrokeAnalysis? {
        if case .done(let analysis) = strokes { return analysis }
        return nil
    }

    private var strokeFooter: String {
        var text = "Early estimate from your wrist movement. Volleys and gentle shots may not be counted."
        let profile = metadata.profile ?? profileStore.profile
        if let profile, profile.expectedQuality(with: metadata.placement) != .high {
            text += " " + profile.expectedQuality(with: metadata.placement).explanation
        }
        return text
    }

    private func analyzeStrokes() async {
        // Not until the whole recording has arrived, or the counts would be cut short.
        guard !entry.missingFiles.contains(SessionFiles.deviceMotion) else {
            strokes = .waitingForMotion
            return
        }
        let directory = entry.directory
        let metadata = metadata
        let fallbackProfile = profileStore.profile
        let result = await Task.detached(priority: .userInitiated) {
            Result { try StrokeAnalysis.load(directory: directory, metadata: metadata, fallbackProfile: fallbackProfile) }
        }.value
        switch result {
        case .success(let analysis):
            strokes = .done(analysis)
            // So the session list picks up the new shot total.
            sessionStore.reload()
        case .failure(StrokeAnalysis.Failure.noMotionData):
            strokes = .waitingForMotion
        case .failure(let error):
            strokes = .failed("Couldn't read the motion recording: \(error.localizedDescription)")
        }
    }

    @ViewBuilder
    private var heartRateSection: some View {
        let points = (metadata.pressurePoints ?? []).sorted { $0.date < $1.date }
        if let heartRate, !heartRate.samples.isEmpty {
            Section {
                HeartRateChartView(series: heartRate, startDate: metadata.startDate, pressurePoints: points)
                    .padding(.vertical, 8)
                ForEach(points, id: \.self) { point in
                    PressurePointRow(
                        point: point,
                        elapsed: point.date.timeIntervalSince(metadata.startDate),
                        bpm: heartRate.bpm(at: point.date),
                        peak: heartRate.peak(after: point.date, within: Self.pointWindow),
                        average: metadata.averageHeartRate ?? heartRate.average
                    )
                }
            } header: {
                Text("Heart rate")
            } footer: {
                Text(points.isEmpty
                     ? "Tap the flag on the watch before a break, set or match point to see your heart rate on those points."
                     : "Each big point shows your heart rate when you tapped the flag and the highest it got in the next minute, compared with your session average.")
            }
        } else if entry.missingFiles.contains(SessionFiles.heartRate) {
            Section("Heart rate") {
                Text("Waiting for watch…").foregroundStyle(.secondary)
            }
        }
    }

}


private struct PressurePointRow: View {
    let point: PressurePoint
    let elapsed: TimeInterval
    let bpm: Double?
    let peak: Double?
    let average: Double?

    var body: some View {
        HStack {
            Image(systemName: "flag.fill")
                .foregroundStyle(point.kind.color)
            VStack(alignment: .leading, spacing: 2) {
                Text(point.kind.label)
                Text(formatDuration(elapsed))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(bpm.map { "\(Int($0)) bpm" } ?? "– bpm")
                    .monospacedDigit()
                if let detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        }
    }

    private var detail: String? {
        var parts: [String] = []
        if let bpm, let average {
            let delta = Int((bpm - average).rounded())
            parts.append("\(delta >= 0 ? "+" : "")\(delta) vs avg")
        }
        if let peak { parts.append("peak \(Int(peak))") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
