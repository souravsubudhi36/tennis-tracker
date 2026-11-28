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
            // Side by side normally; stacked when large text sizes wouldn't fit.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { tiles }
                VStack(spacing: 8) { tiles }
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

    @ViewBuilder
    private var tiles: some View {
        ForEach([StrokeKind.forehand, .backhand, .serve]) { kind in
            CountTile(kind: kind, count: counts[kind], total: counts.total)
        }
    }

    /// One stacked segment: `kind`'s strokes in the bucket starting at `minute`, drawn from `low` to `high`.
    private struct Bucket: Identifiable {
        let minute: Int
        let kind: StrokeKind
        let low: Int
        let high: Int
        /// Left and right edges of the bar, in minutes, with a gap between neighbouring bars.
        let start: Double
        let end: Double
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
        // Stack in a fixed order so each kind sits at the same level in every bar.
        return counts.keys.sorted().flatMap { minute -> [Bucket] in
            var stacked = 0
            return StrokeKind.allCases.compactMap { kind in
                guard let n = counts[minute]?[kind], n > 0 else { return nil }
                defer { stacked += n }
                let width = Double(bucketMinutes)
                return Bucket(minute: minute, kind: kind, low: stacked, high: stacked + n,
                              start: Double(minute) + 0.1 * width, end: Double(minute) + 0.9 * width)
            }
        }
    }

    /// Explicit edges on both axes: on a numeric axis a relative bar width has nothing to be
    /// relative to, and an x range alone draws a thin marker instead of a bar from zero.
    private func bar(_ bucket: Bucket) -> some ChartContent {
        let x0: PlottableValue<Double> = .value("Minute", bucket.start)
        let x1: PlottableValue<Double> = .value("Minute", bucket.end)
        let y0: PlottableValue<Int> = .value("Strokes", bucket.low)
        let y1: PlottableValue<Int> = .value("Strokes", bucket.high)
        return RectangleMark(xStart: x0, xEnd: x1, yStart: y0, yEnd: y1)
            .foregroundStyle(by: .value("Stroke", bucket.kind.label))
    }

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Shots over time")
                .font(.subheadline.weight(.semibold))
            Chart(buckets) { bar($0) }
            .chartForegroundStyleScale(
                domain: StrokeKind.allCases.map(\.label),
                range: StrokeKind.allCases.map(\.color)
            )
            .chartXAxisLabel("minutes into the session")
            .chartYAxisLabel("per \(bucketMinutes) min")
            .chartLegend(position: .bottom)
            .frame(height: 180)
        }
    }
}

private struct CountTile: View {
    let kind: StrokeKind
    let count: Int
    let total: Int

    private var share: Int {
        total > 0 ? Int((Double(count) / Double(total) * 100).rounded()) : 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            // The colour goes in a bar, not the number, so the number keeps full text contrast.
            Capsule()
                .fill(kind.color)
                .frame(width: 22, height: 5)
                .padding(.bottom, 4)
            Text("\(count)")
                .font(Theme.number(.largeTitle))
            Text(kind.pluralLabel.uppercased())
                .font(Theme.caption())
                .tracking(0.5)
            Text("\(share)% of shots")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count) \(kind.pluralLabel.lowercased()), \(share) percent of shots")
    }
}

extension StrokeKind {
    var color: Color { Theme.color(for: self) }
}
