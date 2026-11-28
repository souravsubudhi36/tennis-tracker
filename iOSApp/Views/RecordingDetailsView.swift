import SwiftUI

/// The technical side of a session: sensors, video sync and the raw files.
/// Kept off the main session screen, which is about how you played.
struct RecordingDetailsView: View {
    let entry: SessionStore.Entry

    private var metadata: SessionMetadata { entry.metadata }

    var body: some View {
        List {
            Section("Watch") {
                LabeledContent("Model", value: "\(metadata.watchModel) · watchOS \(metadata.watchOSVersion)")
                LabeledContent("Wrist", value: metadata.placement.wrist.label)
                LabeledContent("Digital Crown", value: metadata.placement.crown.label)
            }

            Section("Sensors") {
                LabeledContent("Mode", value: metadata.sensorSource == .batched ? "High-rate (batched)" : "Standard")
                LabeledContent("Device motion", value: "\(metadata.deviceMotionSamples.formatted()) samples at \(Int(metadata.deviceMotionHz)) Hz")
                if let hz = metadata.accelerometerHz {
                    LabeledContent("Accelerometer", value: "\(metadata.accelerometerSamples.formatted()) samples at \(Int(hz)) Hz")
                }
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
        .navigationTitle("Recording details")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func fileSize(_ url: URL) -> String {
        let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }
}
