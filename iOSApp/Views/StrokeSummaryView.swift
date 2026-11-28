import Charts
import SwiftUI

/// Stroke totals for a session and how they spread over time.
struct StrokeSummaryView: View {
    let analysis: StrokeAnalysis
    let startDate: Date
    let duration: TimeInterval

    private var counts: StrokeCounts { analysis.counts }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ForEach([StrokeKind.forehand, .backhand, .serve]) { kind in
                    CountTile(kind: kind, count: counts[kind])
                }
            }

            HStack {
                Text("\(counts.total) swings")
                if counts[.other] > 0 {
                    Text("· \(counts[.other]) unclassified")
                }
                Spacer()
                if duration > 60 {
                    Text("\(Int((Double(counts.total) / (duration / 60)).rounded())) per min")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            if !analysis.strokes.isEmpty {
                timeline
            }
        }
        .padding(.vertical, 8)
    }

    private struct Bucket: Identifiable {
        let minute: Int
        let kind: StrokeKind
        let count: Int
        var id: String { "\(minute)-\(kind.rawValue)" }
    }

    /// Five-minute buckets, or one-minute ones for short sessions.
    private var bucketMinutes: Int { duration > 20 * 60 ? 5 : 1 }

    private var buckets: [Bucket] {
        var counts: [Int: [StrokeKind: Int]] = [:]
        for stroke in analysis.strokes {
            let elapsed = max(0, stroke.time - startDate.timeIntervalSince1970)
            let minute = Int(elapsed / 60) / bucketMinutes * bucketMinutes
            counts[minute, default: [:]][stroke.kind, default: 0] += 1
        }
        return counts.flatMap { minute, kinds in
            kinds.map { Bucket(minute: minute, kind: $0.key, count: $0.value) }
        }
        .sorted { ($0.minute, $0.kind.rawValue) < ($1.minute, $1.kind.rawValue) }
    }

    private var timeline: some View {
        Chart(buckets) { bucket in
            BarMark(
                x: .value("Minute", bucket.minute),
                y: .value("Strokes", bucket.count),
                width: .ratio(0.8)
            )
            .foregroundStyle(by: .value("Stroke", bucket.kind.label))
        }
        .chartForegroundStyleScale(
            domain: StrokeKind.allCases.map(\.label),
            range: StrokeKind.allCases.map(\.color)
        )
        .chartXAxisLabel("minutes")
        .chartYAxisLabel("strokes per \(bucketMinutes) min")
        .chartLegend(position: .bottom)
        .frame(height: 180)
    }
}

private struct CountTile: View {
    let kind: StrokeKind
    let count: Int

    var body: some View {
        VStack(spacing: 4) {
            Text("\(count)")
                .font(.system(.title, design: .rounded).bold().monospacedDigit())
                .foregroundStyle(kind.color)
            Text(kind.pluralLabel)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(kind.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }
}

extension StrokeKind {
    var color: Color {
        switch self {
        case .forehand: .green
        case .backhand: .blue
        case .serve: .orange
        case .other: .gray
        }
    }
}
