import Foundation

/// The strokes found in one session, saved as strokes.json in its folder.
struct StrokeAnalysis: Codable {
    var detectorVersion: Int
    /// The profile the strokes were classified with. Forehand and backhand swap for left-handers.
    var profile: PlayerProfile?
    var placement: WatchPlacement
    var strokes: [Stroke]

    var counts: StrokeCounts { StrokeCounts(strokes) }

    static let fileName = "strokes.json"

    enum Failure: Error {
        case noMotionData
    }

    /// Returns the saved analysis if it's current, otherwise analyses motion.csv and saves the result.
    /// Slow for long sessions; call off the main actor.
    static func load(directory: URL, metadata: SessionMetadata, fallbackProfile: PlayerProfile?) throws -> StrokeAnalysis {
        let profile = metadata.profile ?? fallbackProfile
        let cacheURL = directory.appendingPathComponent(fileName)
        if let data = try? Data(contentsOf: cacheURL),
           let cached = try? JSONDecoder.tennis.decode(StrokeAnalysis.self, from: data),
           cached.detectorVersion == StrokeDetector.version,
           cached.profile == profile,
           cached.placement == metadata.placement {
            return cached
        }

        let motionURL = directory.appendingPathComponent(SessionFiles.deviceMotion)
        guard FileManager.default.fileExists(atPath: motionURL.path) else { throw Failure.noMotionData }
        let samples = try MotionCSV.read(motionURL)
        let analysis = StrokeAnalysis(
            detectorVersion: StrokeDetector.version,
            profile: profile,
            placement: metadata.placement,
            strokes: StrokeDetector.detect(samples, profile: profile, placement: metadata.placement)
        )
        // Saving is only a cache; the analysis is still good if it fails.
        try? JSONEncoder.tennis.encode(analysis).write(to: cacheURL)
        return analysis
    }
}

/// Reads motion.csv quickly. A one-hour session at 200 Hz is about 720,000 rows.
enum MotionCSV {
    enum Failure: Error {
        case badHeader
    }

    static func read(_ url: URL) throws -> [MotionSample] {
        let data = try Data(contentsOf: url, options: .alwaysMapped)
        return try parse(data)
    }

    static func parse(_ data: Data) throws -> [MotionSample] {
        // strtod needs a terminated buffer.
        var bytes = [CChar](repeating: 0, count: data.count + 1)
        bytes.withUnsafeMutableBytes { _ = data.copyBytes(to: $0) }

        return try bytes.withUnsafeBufferPointer { buffer -> [MotionSample] in
            guard let base = buffer.baseAddress else { return [] }
            let end = base + data.count

            // Header: find the columns we need.
            guard let newline = memchr(base, Int32(UInt8(ascii: "\n")), data.count) else { throw Failure.badHeader }
            let headerEnd = UnsafePointer(newline.assumingMemoryBound(to: CChar.self))
            let header = String(decoding: UnsafeRawBufferPointer(start: base, count: headerEnd - base), as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .split(separator: ",").map(String.init)
            let wanted = ["t", "grav_x", "grav_y", "grav_z", "rot_x", "rot_y", "rot_z"]
            let columns = wanted.compactMap { header.firstIndex(of: $0) }
            guard columns.count == wanted.count, let lastColumn = columns.max() else { throw Failure.badHeader }

            var samples: [MotionSample] = []
            samples.reserveCapacity(data.count / 120)
            var values = [Double](repeating: 0, count: lastColumn + 1)
            var cursor = UnsafeMutablePointer(mutating: headerEnd + 1)

            while cursor < end {
                var complete = true
                for column in 0...lastColumn {
                    var next: UnsafeMutablePointer<CChar>?
                    values[column] = strtod(cursor, &next)
                    guard let next, next != cursor else { complete = false; break }
                    cursor = next
                    if column < lastColumn {
                        guard cursor.pointee == CChar(UInt8(ascii: ",")) else { complete = false; break }
                        cursor += 1
                    }
                }
                if complete {
                    samples.append(MotionSample(
                        t: values[columns[0]],
                        rotation: SIMD3(values[columns[4]], values[columns[5]], values[columns[6]]),
                        gravity: SIMD3(values[columns[1]], values[columns[2]], values[columns[3]])
                    ))
                }
                // Skip the rest of the row, including columns we don't use.
                while cursor < end, cursor.pointee != CChar(UInt8(ascii: "\n")) { cursor += 1 }
                cursor += 1
            }
            return samples
        }
    }
}
