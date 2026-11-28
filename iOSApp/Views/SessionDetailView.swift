import SwiftUI

struct SessionDetailView: View {
    let entry: SessionStore.Entry
    @EnvironmentObject private var profileStore: ProfileStore
    @State private var heartRate: HeartRateSeries?
    @State private var strokes: StrokeState = .loading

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
            Section("Session") {
                LabeledContent("Duration", value: formatDuration(metadata.duration))
                LabeledContent("Court", value: metadata.indoor ? "Indoor" : "Outdoor")
                LabeledContent("Avg heart rate", value: metadata.averageHeartRate.map { "\(Int($0)) bpm" } ?? "–")
                if let peak = metadata.maxHeartRate ?? heartRate?.peak {
                    LabeledContent("Peak heart rate", value: "\(Int(peak)) bpm")
                }
                LabeledContent("Active energy", value: metadata.activeEnergyKcal.map { "\(Int($0)) kcal" } ?? "–")
            }

            strokeSection

            heartRateSection

            Section("Player setup") {
                if let profile = metadata.profile {
                    LabeledContent("Plays with", value: "\(profile.playingHand.label) hand")
                    LabeledContent("Backhand", value: profile.backhand.label)
                    QualityBadge(quality: profile.expectedQuality(with: metadata.placement))
                } else {
                    Text("No profile was set when this was recorded.")
                        .foregroundStyle(.secondary)
                }
                LabeledContent("Watch wrist", value: metadata.placement.wrist.label)
                LabeledContent("Digital Crown", value: metadata.placement.crown.label)
            }

            Section {
                LabeledContent("Started at") {
                    Text(metadata.startDate.formatted(
                        .dateTime.hour().minute().second().secondFraction(.fractional(3))))
                        .monospacedDigit()
                }
                LabeledContent("Unix start time") {
                    Text(String(format: "%.3f", metadata.startDate.timeIntervalSince1970))
                        .monospacedDigit()
                        .textSelection(.enabled)
                }
            } header: {
                Text("Video sync")
            } footer: {
                Text("Every sample in the CSVs has a Unix timestamp (column t). Use the start time to line the recording up with a video of the session.")
            }

            Section("Recording") {
                LabeledContent("Watch", value: "\(metadata.watchModel) · watchOS \(metadata.watchOSVersion)")
                LabeledContent("Sensors", value: metadata.sensorSource == .batched ? "High-rate (batched)" : "Standard")
                LabeledContent("Device motion", value: "\(metadata.deviceMotionSamples.formatted()) samples @ \(Int(metadata.deviceMotionHz)) Hz")
                if let hz = metadata.accelerometerHz {
                    LabeledContent("Accelerometer", value: "\(metadata.accelerometerSamples.formatted()) samples @ \(Int(hz)) Hz")
                }
            }

            Section {
                ForEach(entry.fileURLs, id: \.self) { url in
                    ShareLink(item: url) {
                        LabeledContent(url.lastPathComponent, value: fileSize(url))
                    }
                }
                ForEach(entry.missingFiles, id: \.self) { name in
                    LabeledContent(name, value: "Waiting for watch…")
                        .foregroundStyle(.secondary)
                }
                if entry.fileURLs.count > 1 {
                    ShareLink(items: entry.fileURLs) {
                        Label("Export all files", systemImage: "square.and.arrow.up")
                    }
                }
            } header: {
                Text("Files")
            } footer: {
                Text("AirDrop these to your Mac to inspect or label them.")
            }
        }
        .task(id: entry.receivedFiles) {
            let url = entry.directory.appendingPathComponent(SessionFiles.heartRate)
            heartRate = await Task.detached { HeartRateSeries(contentsOf: url) }.value
        }
        .task(id: entry.receivedFiles) {
            await analyzeStrokes()
        }
        .navigationTitle(metadata.startDate.formatted(date: .abbreviated, time: .shortened))
        .navigationBarTitleDisplayMode(.inline)
    }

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

    private func fileSize(_ url: URL) -> String {
        let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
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
