import SwiftUI

struct SessionListView: View {
    @EnvironmentObject private var sessionStore: SessionStore
    @State private var showingProfile = false

    var body: some View {
        NavigationStack {
            Group {
                if sessionStore.sessions.isEmpty {
                    ContentUnavailableView {
                        Label("No sessions yet", systemImage: "tennisball")
                    } description: {
                        Text("Open TennisTracker on your Apple Watch and choose your court to start. When you end the session, your shots and heart rate appear here.")
                    }
                } else {
                    List {
                        ForEach(sessionStore.sessions) { entry in
                            NavigationLink(value: entry.id) {
                                SessionRow(entry: entry)
                            }
                        }
                        .onDelete { offsets in
                            offsets.map { sessionStore.sessions[$0] }.forEach(sessionStore.delete)
                        }
                    }
                    .refreshable { sessionStore.reload() }
                }
            }
            .navigationTitle("Sessions")
            .navigationDestination(for: UUID.self) { id in
                if let entry = sessionStore.sessions.first(where: { $0.id == id }) {
                    SessionDetailView(entry: entry)
                }
            }
            .toolbar {
                Button {
                    showingProfile = true
                } label: {
                    Image(systemName: "person.crop.circle")
                }
            }
            .sheet(isPresented: $showingProfile) {
                NavigationStack {
                    ProfileFormView(isOnboarding: false)
                }
            }
        }
    }
}

private struct SessionRow: View {
    let entry: SessionStore.Entry

    private var metadata: SessionMetadata { entry.metadata }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            // Date block, like a calendar tile.
            VStack(spacing: 0) {
                Text(metadata.startDate.formatted(.dateTime.month(.abbreviated)).uppercased())
                    .font(Theme.caption())
                    .foregroundStyle(Theme.tint)
                Text(metadata.startDate.formatted(.dateTime.day()))
                    .font(Theme.number(.title))
            }
            .frame(minWidth: 52)
            .padding(.vertical, 8)
            .background(Theme.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 6) {
                Text("\(metadata.startDate.formatted(.dateTime.weekday(.wide))) · \(metadata.indoor ? "Indoor" : "Outdoor")")
                    .font(.headline)

                stats
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)

                if !entry.missingFiles.isEmpty {
                    Label("Receiving \(entry.receivedFiles.count) of \(entry.metadata.files.count) files",
                          systemImage: "arrow.down.circle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    /// One line of text with inline icons, so at large text sizes it wraps between stats.
    /// Non-breaking spaces keep each icon with its value.
    private var stats: some View {
        var parts: [Text] = [Text("\(Image(systemName: "stopwatch"))\u{00A0}\(formatCompactDuration(metadata.duration))")]
        var spoken = [formatCompactDuration(metadata.duration)]
        if let counts = entry.strokeCounts {
            parts.append(Text("\(Image(systemName: "tennisball"))\u{00A0}\(counts.total)\u{00A0}shots"))
            spoken.append("\(counts.total) shots")
        }
        if let average = metadata.averageHeartRate {
            parts.append(Text("\(Image(systemName: "heart"))\u{00A0}\(Int(average))\u{00A0}bpm"))
            spoken.append("average heart rate \(Int(average))")
        }
        let line = parts.dropFirst().reduce(parts[0]) { $0 + Text("   ") + $1 }
        return line.accessibilityLabel(spoken.joined(separator: ", "))
    }
}

func formatDuration(_ seconds: TimeInterval) -> String {
    Duration.seconds(seconds).formatted(.time(pattern: .hourMinuteSecond))
}

/// "1h 15m" or "42m", for summaries.
func formatCompactDuration(_ seconds: TimeInterval) -> String {
    let minutes = Int(seconds / 60)
    return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m"
}
