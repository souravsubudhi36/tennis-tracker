import SwiftUI
import XCTest
@testable import TennisTracker

@MainActor
final class ShareCardTests: XCTestCase {
    private func sampleData(withStrokes: Bool = true) -> SessionCardData {
        let start = Date(timeIntervalSince1970: 1_790_000_000)
        let duration: TimeInterval = 75 * 60
        var metadata = SessionMetadata(
            id: UUID(), startDate: start, endDate: start.addingTimeInterval(duration), indoor: false,
            profile: PlayerProfile(playingHand: .right, backhand: .twoHanded),
            placement: WatchPlacement(wrist: .right, crown: .left),
            sensorSource: .motionManager, accelerometerHz: nil, deviceMotionHz: 100,
            accelerometerSamples: 0, deviceMotionSamples: 0,
            averageHeartRate: 138, maxHeartRate: 176, activeEnergyKcal: 612,
            watchModel: "Watch6,11", watchOSVersion: "11.6.2", files: []
        )
        metadata.pressurePoints = [20, 41, 63].map {
            PressurePoint(kind: $0 == 63 ? .matchPoint : .breakPoint, date: start.addingTimeInterval($0 * 60))
        }
        let heartRate = HeartRateSeries(samples: stride(from: 0.0, to: duration, by: 5).map { t in
            let minute = t / 60
            let warmup = min(1, minute / 8)
            let bpm = 95 + 40 * warmup + 12 * sin(minute / 3) + (abs(minute - 41) < 2 ? 18 : 0)
            return .init(date: start.addingTimeInterval(t), bpm: bpm)
        })
        let kinds: [(StrokeKind, Int)] = [(.forehand, 142), (.backhand, 97), (.serve, 58), (.other, 11)]
        let strokes = kinds.flatMap { kind, n in
            (0..<n).map { i in
                Stroke(time: start.timeIntervalSince1970 + Double(i) * 10, kind: kind,
                       peakRotation: 15, yawFraction: 0.5, armElevation: 0)
            }
        }
        let analysis = StrokeAnalysis(detectorVersion: StrokeDetector.version, profile: metadata.profile,
                                      placement: metadata.placement, strokes: strokes)
        return SessionCardData(metadata: metadata, strokes: withStrokes ? analysis : nil, heartRate: heartRate)
    }

    func testCardsRenderAtStorySize() throws {
        // Set TEST_RUNNER_CARD_OUTPUT=/some/folder to save the images for a look.
        let output = ProcessInfo.processInfo.environment["CARD_OUTPUT"].map { URL(fileURLWithPath: $0) }
        for style in ShareCardStyle.allCases {
            for withStrokes in [true, false] {
                let renderer = ImageRenderer(content: ShareCardView(data: sampleData(withStrokes: withStrokes), style: style))
                renderer.scale = 3
                renderer.isOpaque = style.background != nil
                let image = try XCTUnwrap(renderer.uiImage, "\(style)")
                XCTAssertEqual(image.size.width * image.scale, 1080, "\(style)")
                XCTAssertEqual(image.size.height * image.scale, 1920, "\(style)")
                if let output, let png = image.pngData() {
                    try png.write(to: output.appendingPathComponent("\(style.rawValue)\(withStrokes ? "" : "-nostrokes").png"))
                }
            }
        }
    }

    func testCardDataFromEmptySession() {
        let start = Date()
        let metadata = SessionMetadata(
            id: UUID(), startDate: start, endDate: start.addingTimeInterval(60), indoor: true,
            profile: nil, placement: WatchPlacement(wrist: .left, crown: .right),
            sensorSource: .batched, accelerometerHz: 800, deviceMotionHz: 200,
            accelerometerSamples: 0, deviceMotionSamples: 0, averageHeartRate: nil, activeEnergyKcal: nil,
            watchModel: "", watchOSVersion: "", files: []
        )
        let data = SessionCardData(metadata: metadata, strokes: nil, heartRate: nil)
        XCTAssertTrue(data.heartRate.isEmpty)
        XCTAssertTrue(data.bigPoints.isEmpty)
        XCTAssertNotNil(ImageRenderer(content: ShareCardView(data: data, style: .night)).uiImage)
    }
}
