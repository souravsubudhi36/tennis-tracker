import SwiftUI

/// What goes on a session's share card.
struct SessionCardData {
    struct HeartRatePoint {
        /// 0 at the start of the session, 1 at the end.
        var x: Double
        var bpm: Double
    }

    struct BigPoint {
        var x: Double
        var kind: PressurePoint.Kind
    }

    var date: Date
    var indoor: Bool
    var duration: TimeInterval
    var strokes: StrokeCounts?
    var averageHeartRate: Double?
    var peakHeartRate: Double?
    var activeEnergy: Double?
    var heartRate: [HeartRatePoint]
    var bigPoints: [BigPoint]

    init(metadata: SessionMetadata, strokes: StrokeAnalysis?, heartRate: HeartRateSeries?) {
        date = metadata.startDate
        indoor = metadata.indoor
        duration = metadata.duration
        self.strokes = strokes?.counts
        averageHeartRate = metadata.averageHeartRate ?? heartRate?.average
        peakHeartRate = metadata.maxHeartRate ?? heartRate?.peak
        activeEnergy = metadata.activeEnergyKcal

        let start = metadata.startDate
        let length = max(metadata.duration, 1)
        func position(_ date: Date) -> Double { min(1, max(0, date.timeIntervalSince(start) / length)) }

        // Average into at most 90 points: enough for a smooth line at card size.
        let samples = heartRate?.samples ?? []
        let bucketCount = min(90, samples.count)
        var sums = [Double](repeating: 0, count: bucketCount)
        var counts = [Int](repeating: 0, count: bucketCount)
        for sample in samples {
            let i = min(bucketCount - 1, Int(position(sample.date) * Double(bucketCount)))
            sums[i] += sample.bpm
            counts[i] += 1
        }
        self.heartRate = (0..<bucketCount).compactMap { i in
            counts[i] > 0 ? HeartRatePoint(x: (Double(i) + 0.5) / Double(bucketCount), bpm: sums[i] / Double(counts[i])) : nil
        }
        bigPoints = (metadata.pressurePoints ?? []).map { BigPoint(x: position($0.date), kind: $0.kind) }
    }
}


enum ShareCardStyle: String, CaseIterable, Identifiable {
    case hardCourt, clay, grass, night, sticker

    var id: String { rawValue }

    var label: String {
        switch self {
        case .hardCourt: "Hard court"
        case .clay: "Clay"
        case .grass: "Grass"
        case .night: "Night"
        case .sticker: "Sticker"
        }
    }

    /// nil for the sticker, which has a transparent background to put over a photo.
    /// Every gradient keeps white text at 6:1 or better and 80% white at 4.4:1 or better, top to bottom.
    var background: LinearGradient? {
        func gradient(_ top: UInt32, _ bottom: UInt32) -> LinearGradient {
            LinearGradient(colors: [Color(hex: top), Color(hex: bottom)], startPoint: .top, endPoint: .bottom)
        }
        switch self {
        case .hardCourt: return gradient(0x1D4F8F, 0x0A2240)
        case .clay: return gradient(0x9C3B24, 0x521C10)
        case .grass: return gradient(0x245E2F, 0x0C2C16)
        case .night: return gradient(0x1C1F26, 0x050607)
        case .sticker: return nil
        }
    }
}

/// A 9:16 summary card, laid out at 360 × 640 points and rendered at 3× for a 1080 × 1920 image.
/// Sizes are fixed on purpose: this is an image, so it must look the same on every phone.
struct ShareCardView: View {
    static let size = CGSize(width: 360, height: 640)

    let data: SessionCardData
    let style: ShareCardStyle

    private let accent = Theme.ball
    /// Secondary text. Never below 80% white, to stay readable on every background.
    private let secondary = Color.white.opacity(0.82)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Spacer(minLength: 12)
            hero
            Spacer(minLength: 12)
            if data.heartRate.count >= 2 {
                heartRateBlock
                Spacer(minLength: 12)
            }
            footer
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 30)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .foregroundStyle(.white)
        .background {
            if let background = style.background {
                ZStack {
                    background
                    CourtLines().stroke(.white.opacity(0.06), lineWidth: 1.5)
                }
            }
        }
        // On a photo, a soft shadow keeps white text readable whatever is behind it.
        .shadow(color: style == .sticker ? .black.opacity(0.6) : .clear, radius: 4, y: 1)
        .environment(\.colorScheme, .dark)
        .dynamicTypeSize(.large)
    }

    // MARK: Sections

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text(data.date.formatted(.dateTime.weekday(.wide)).uppercased())
                    .font(.system(size: 13, weight: .heavy).width(.condensed))
                    .tracking(2)
                    .foregroundStyle(accent)
                Text(data.date.formatted(.dateTime.day().month(.wide)))
                    .font(.system(size: 30, weight: .heavy).width(.condensed))
                Text("\(data.indoor ? "Indoor" : "Outdoor") court · \(data.date.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(secondary)
            }
            Spacer()
            BrandMark(accent: accent)
        }
    }

    @ViewBuilder
    private var hero: some View {
        if let strokes = data.strokes, strokes.total > 0 {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .lastTextBaseline, spacing: 8) {
                    Text("\(strokes.total)")
                        .font(.system(size: 132, weight: .black).width(.compressed))
                        .monospacedDigit()
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Text("SHOTS")
                        .font(.system(size: 22, weight: .heavy).width(.condensed))
                        .tracking(2)
                        .foregroundStyle(accent)
                }
                .padding(.bottom, -14)

                breakdownBar(strokes)

                HStack(spacing: 8) {
                    shotBlock(.forehand, strokes)
                    shotBlock(.backhand, strokes)
                    shotBlock(.serve, strokes)
                }
            }
        } else {
            HStack(alignment: .lastTextBaseline, spacing: 8) {
                Text(compactDuration(data.duration))
                    .font(.system(size: 104, weight: .black).width(.compressed))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text("ON COURT")
                    .font(.system(size: 20, weight: .heavy).width(.condensed))
                    .tracking(2)
                    .foregroundStyle(accent)
            }
        }
    }

    private func shotColor(_ kind: StrokeKind) -> Color {
        switch kind {
        case .forehand: accent
        case .backhand: .white
        case .serve: .white.opacity(0.55)
        case .other: .white.opacity(0.25)
        }
    }

    private func breakdownBar(_ strokes: StrokeCounts) -> some View {
        let kinds = [StrokeKind.forehand, .backhand, .serve, .other].filter { strokes[$0] > 0 }
        return GeometryReader { geometry in
            let gaps = CGFloat(max(0, kinds.count - 1)) * 3
            HStack(spacing: 3) {
                ForEach(kinds) { kind in
                    Capsule()
                        .fill(shotColor(kind))
                        .frame(width: max(6, (geometry.size.width - gaps) * CGFloat(strokes[kind]) / CGFloat(strokes.total)))
                }
            }
        }
        .frame(height: 10)
    }

    /// One block per shot type: count, name and share of all shots, so nothing relies on colour.
    private func shotBlock(_ kind: StrokeKind, _ strokes: StrokeCounts) -> some View {
        let share = strokes.total > 0 ? Int((Double(strokes[kind]) / Double(strokes.total) * 100).rounded()) : 0
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Capsule().fill(shotColor(kind)).frame(width: 12, height: 4)
                Text("\(share)%")
                    .font(.system(size: 12, weight: .bold).width(.condensed))
                    .foregroundStyle(secondary)
            }
            Text("\(strokes[kind])")
                .font(.system(size: 34, weight: .heavy).width(.condensed))
                .monospacedDigit()
            Text(kind.pluralLabel.uppercased())
                .font(.system(size: 11, weight: .bold).width(.condensed))
                .tracking(1)
                .foregroundStyle(secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
    }

    private var heartRateBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("HEART RATE")
                    .font(.system(size: 13, weight: .heavy).width(.condensed))
                    .tracking(1.5)
                Spacer()
                if let average = data.averageHeartRate {
                    metric("AVG", "\(Int(average))")
                }
                if let peak = data.peakHeartRate {
                    metric("MAX", "\(Int(peak))")
                        .padding(.leading, 10)
                }
            }

            HeartRateSparkline(points: data.heartRate, bigPoints: data.bigPoints, accent: accent)
                .frame(height: 92)
        }
    }

    private func metric(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(label)
                .font(.system(size: 11, weight: .bold).width(.condensed))
                .foregroundStyle(secondary)
            Text(value)
                .font(.system(size: 18, weight: .heavy).width(.condensed))
                .monospacedDigit()
            Text("bpm")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(secondary)
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            footerStat("TIME", compactDuration(data.duration))
            footerStat("CALORIES", data.activeEnergy.map { "\(Int($0))" } ?? "–")
            if data.bigPoints.isEmpty {
                footerStat("AVG BPM", data.averageHeartRate.map { "\(Int($0))" } ?? "–")
            } else {
                footerStat("BIG POINTS", "\(data.bigPoints.count)")
            }
        }
    }

    private func footerStat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 11, weight: .bold).width(.condensed))
                .tracking(1)
                .foregroundStyle(secondary)
            Text(value)
                .font(.system(size: 24, weight: .heavy).width(.condensed))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 10)
        .overlay(alignment: .top) {
            Rectangle().fill(accent).frame(height: 3)
        }
    }

    private func compactDuration(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60)
        return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m"
    }
}

/// App mark in the corner: a tennis ball and the name stacked in two lines.
private struct BrandMark: View {
    let accent: Color

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            Image(systemName: "tennisball.fill")
                .font(.system(size: 22))
                .foregroundStyle(accent)
            Text("TENNIS\nTRACKER")
                .font(.system(size: 10, weight: .black).width(.condensed))
                .tracking(1.5)
                .multilineTextAlignment(.trailing)
                .lineSpacing(-2)
        }
    }
}

/// Heart rate line with a soft fill, and a labelled marker on the line at each big point.
private struct HeartRateSparkline: View {
    let points: [SessionCardData.HeartRatePoint]
    let bigPoints: [SessionCardData.BigPoint]
    let accent: Color

    var body: some View {
        GeometryReader { geometry in
            // Leave room above the line for the big-point labels.
            let top: CGFloat = bigPoints.isEmpty ? 4 : 20
            let size = geometry.size
            let low = (points.map(\.bpm).min() ?? 0) - 4
            let high = (points.map(\.bpm).max() ?? 1) + 4
            let position = { (x: Double, bpm: Double) -> CGPoint in
                CGPoint(x: x * size.width,
                        y: top + (size.height - top) * (1 - (bpm - low) / max(high - low, 1)))
            }
            let line = Path { path in
                for (i, point) in points.enumerated() {
                    let p = position(point.x, point.bpm)
                    i == 0 ? path.move(to: p) : path.addLine(to: p)
                }
            }

            ZStack(alignment: .topLeading) {
                Path { path in
                    path.addPath(line)
                    path.addLine(to: CGPoint(x: position(points.last!.x, low).x, y: size.height))
                    path.addLine(to: CGPoint(x: position(points.first!.x, low).x, y: size.height))
                    path.closeSubpath()
                }
                .fill(LinearGradient(colors: [.white.opacity(0.28), .white.opacity(0)], startPoint: .top, endPoint: .bottom))

                line.stroke(.white, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

                ForEach(Array(bigPoints.enumerated()), id: \.offset) { _, point in
                    let p = position(point.x, bpm(at: point.x))
                    VStack(spacing: 2) {
                        Text(point.kind.shortLabel)
                            .font(.system(size: 9, weight: .black).width(.condensed))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(accent, in: Capsule())
                        Circle()
                            .fill(accent)
                            .overlay(Circle().stroke(.black.opacity(0.4), lineWidth: 1))
                            .frame(width: 9, height: 9)
                    }
                    // Anchor the dot, not the label, on the line.
                    .position(x: p.x, y: p.y - 8)
                }
            }
        }
    }

    /// The line's height at x, so big-point markers sit on it.
    private func bpm(at x: Double) -> Double {
        guard let after = points.firstIndex(where: { $0.x >= x }) else { return points.last!.bpm }
        guard after > 0 else { return points[0].bpm }
        let a = points[after - 1], b = points[after]
        let f = (x - a.x) / max(b.x - a.x, 1e-9)
        return a.bpm + (b.bpm - a.bpm) * f
    }
}

/// Faint court markings behind the card.
private struct CourtLines: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let court = rect.insetBy(dx: rect.width * 0.12, dy: rect.height * 0.08)
        path.addRect(court)
        let alley = court.width * 0.125
        path.move(to: CGPoint(x: court.minX + alley, y: court.minY))
        path.addLine(to: CGPoint(x: court.minX + alley, y: court.maxY))
        path.move(to: CGPoint(x: court.maxX - alley, y: court.minY))
        path.addLine(to: CGPoint(x: court.maxX - alley, y: court.maxY))
        // Net and service lines.
        path.move(to: CGPoint(x: court.minX - 10, y: court.midY))
        path.addLine(to: CGPoint(x: court.maxX + 10, y: court.midY))
        let service = court.height * 0.27
        for y in [court.midY - service, court.midY + service] {
            path.move(to: CGPoint(x: court.minX + alley, y: y))
            path.addLine(to: CGPoint(x: court.maxX - alley, y: y))
        }
        path.move(to: CGPoint(x: court.midX, y: court.midY - service))
        path.addLine(to: CGPoint(x: court.midX, y: court.midY + service))
        return path
    }
}
