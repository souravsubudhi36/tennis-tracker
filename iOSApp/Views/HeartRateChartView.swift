import Charts
import SwiftUI

/// Heart rate across the session, with the big points the player flagged on the watch.
struct HeartRateChartView: View {
    let series: HeartRateSeries
    let startDate: Date
    let pressurePoints: [PressurePoint]

    var body: some View {
        Chart {
            ForEach(series.samples) { sample in
                LineMark(
                    x: .value("Minutes", minutes(sample.date)),
                    y: .value("Heart rate", sample.bpm)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(.red)
            }

            if let average = series.average {
                RuleMark(y: .value("Average", average))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(.secondary)
                    .annotation(position: .top, alignment: .leading) {
                        Text("avg \(Int(average.rounded()))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
            }

            ForEach(pressurePoints, id: \.self) { point in
                RuleMark(x: .value("Minutes", minutes(point.date)))
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
                    .foregroundStyle(point.kind.color.opacity(0.8))
                    .annotation(position: .top, spacing: 2) {
                        Text(point.kind.shortLabel)
                            .font(.caption2.bold())
                            .foregroundStyle(point.kind.color)
                    }
            }
        }
        .chartXAxisLabel("minutes")
        .chartYAxisLabel("bpm")
        .chartYScale(domain: yDomain)
        .frame(height: 220)
        .accessibilityLabel("Heart rate over the session")
    }

    private func minutes(_ date: Date) -> Double {
        date.timeIntervalSince(startDate) / 60
    }

    private var yDomain: ClosedRange<Double> {
        let values = series.samples.map(\.bpm)
        let low = (values.min() ?? 60) - 10
        let high = (values.max() ?? 180) + 10
        return max(0, low)...high
    }
}

extension PressurePoint.Kind {
    var shortLabel: String {
        switch self {
        case .breakPoint: "BP"
        case .setPoint: "SP"
        case .matchPoint: "MP"
        }
    }

    var color: Color {
        switch self {
        case .breakPoint: .orange
        case .setPoint: .purple
        case .matchPoint: .blue
        }
    }
}
