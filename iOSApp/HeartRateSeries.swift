import Foundation

/// The heart rate readings of one session, from heart_rate.csv.
struct HeartRateSeries {
    struct Sample: Identifiable {
        let date: Date
        let bpm: Double
        var id: Date { date }
    }

    let samples: [Sample]

    /// How far a reading may be from a moment and still count as the heart rate at that moment.
    /// The watch measures roughly every few seconds during a workout.
    static let matchWindow: TimeInterval = 15

    init(samples: [Sample]) {
        self.samples = samples.sorted { $0.date < $1.date }
    }

    /// Parses heart_rate.csv. Returns nil if the file is missing or unreadable.
    init?(contentsOf url: URL) {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let samples = text.split(whereSeparator: \.isNewline).dropFirst().compactMap { line -> Sample? in
            let columns = line.split(separator: ",")
            guard columns.count >= 2,
                  let t = Double(columns[0]),
                  let bpm = Double(columns[1])
            else { return nil }
            return Sample(date: Date(timeIntervalSince1970: t), bpm: bpm)
        }
        self.init(samples: samples)
    }

    var average: Double? {
        samples.isEmpty ? nil : samples.map(\.bpm).reduce(0, +) / Double(samples.count)
    }

    var peak: Double? { samples.map(\.bpm).max() }

    /// The reading closest to `date`, if one is within `matchWindow`.
    func bpm(at date: Date) -> Double? {
        let closest = samples.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
        guard let closest, abs(closest.date.timeIntervalSince(date)) <= Self.matchWindow else { return nil }
        return closest.bpm
    }

    /// The highest reading from `date` to `seconds` later, which covers the point being played.
    func peak(after date: Date, within seconds: TimeInterval) -> Double? {
        samples
            .filter { $0.date >= date && $0.date.timeIntervalSince(date) <= seconds }
            .map(\.bpm)
            .max()
    }
}
