import XCTest
@testable import TennisTracker

final class StrokeDetectorTests: XCTestCase {
    private let rightHander = PlayerProfile(playingHand: .right, backhand: .twoHanded)
    private let leftHander = PlayerProfile(playingHand: .left, backhand: .oneHanded)
    /// Left wrist, crown toward the hand: the watch's +x axis points to the hand.
    private let leftWrist = WatchPlacement(wrist: .left, crown: .right)
    private let rate = 100.0

    // MARK: Synthetic motion

    /// Rest with the forearm level and the screen facing up.
    private let level = SIMD3<Double>(0, 0, -1)

    private func still(from start: Double, seconds: Double, gravity: SIMD3<Double>? = nil) -> [MotionSample] {
        (0..<Int(seconds * rate)).map { i in
            MotionSample(t: start + Double(i) / rate, rotation: .zero, gravity: gravity ?? level)
        }
    }

    /// A 0.3 s swing whose rotation speed rises to `peak` rad/s around `axis`.
    private func swing(at start: Double, axis: SIMD3<Double>, peak: Double = 15,
                       gravity: SIMD3<Double>? = nil) -> [MotionSample] {
        let n = Int(0.3 * rate)
        return (0..<n).map { i in
            let shape = sin(Double.pi * Double(i) / Double(n - 1))
            return MotionSample(t: start + Double(i) / rate, rotation: axis * (peak * shape), gravity: gravity ?? level)
        }
    }

    /// Pause, swing, pause, starting at t = 0.
    private func session(_ swings: [(axis: SIMD3<Double>, gravity: SIMD3<Double>?)]) -> [MotionSample] {
        var samples = still(from: 0, seconds: 1)
        for s in swings {
            let t = samples.last!.t + 1 / rate
            samples += swing(at: t, axis: s.axis, gravity: s.gravity)
            // Back to a level arm between strokes.
            samples += still(from: samples.last!.t + 1 / rate, seconds: 1.5)
        }
        return samples
    }

    // With the screen up, "up" is +z, so rotation about +z turns counterclockwise from above.
    private let counterclockwise = SIMD3<Double>(0, 0, 1)
    private let clockwise = SIMD3<Double>(0, 0, -1)

    // MARK: Tests

    func testRightHanderForehandAndBackhand() {
        let strokes = StrokeDetector.detect(
            session([(counterclockwise, nil), (clockwise, nil), (counterclockwise, nil)]),
            profile: rightHander, placement: leftWrist)
        XCTAssertEqual(strokes.map(\.kind), [.forehand, .backhand, .forehand])
        XCTAssertEqual(strokes[0].peakRotation, 15, accuracy: 0.5)
    }

    func testLeftHanderIsMirrored() {
        let strokes = StrokeDetector.detect(
            session([(counterclockwise, nil), (clockwise, nil)]),
            profile: leftHander, placement: leftWrist)
        XCTAssertEqual(strokes.map(\.kind), [.backhand, .forehand])
    }

    func testDirectionDoesNotDependOnHowTheWatchIsWorn() {
        // Screen facing down instead of up: "up" is now -z, so the same physical turn has the opposite sign.
        let screenDown = SIMD3<Double>(0, 0, 1)
        for wrist in Hand.allCases {
            for crown in Hand.allCases {
                let strokes = StrokeDetector.detect(
                    session([(clockwise, screenDown), (counterclockwise, screenDown)]),
                    profile: rightHander, placement: WatchPlacement(wrist: wrist, crown: crown))
                XCTAssertEqual(strokes.map(\.kind), [.forehand, .backhand], "wrist \(wrist), crown \(crown)")
            }
        }
    }

    func testServeNeedsTheHandAboveTheElbow() {
        // Forearm pointing up. Gravity is along -x when +x (toward the hand) points up.
        let handUp = SIMD3<Double>(-1, 0, 0)
        let overhead = SIMD3<Double>(0, 1, 0)
        let strokes = StrokeDetector.detect(
            session([(overhead, handUp), (counterclockwise, nil)]),
            profile: rightHander, placement: leftWrist)
        XCTAssertEqual(strokes.map(\.kind), [.serve, .forehand])
        XCTAssertGreaterThan(strokes[0].armElevation, 0.9)
    }

    func testServeWithCrownTowardTheElbow() {
        // Left wrist, crown on the left: +x points to the elbow, so a raised hand puts gravity along +x.
        let strokes = StrokeDetector.detect(
            session([(SIMD3(0, 1, 0), SIMD3(1, 0, 0))]),
            profile: rightHander, placement: WatchPlacement(wrist: .left, crown: .left))
        XCTAssertEqual(strokes.map(\.kind), [.serve])
    }

    func testHangingArmIsNotAServe() {
        let handDown = SIMD3<Double>(1, 0, 0)
        let strokes = StrokeDetector.detect(
            session([(SIMD3(0, 1, 0), handDown)]),
            profile: rightHander, placement: leftWrist)
        XCTAssertEqual(strokes.map(\.kind), [.other])
    }

    func testSlowMovementIsIgnored() {
        var samples = still(from: 0, seconds: 1)
        // Walking arm swing, about 4 rad/s, every second.
        for i in 0..<10 {
            samples += swing(at: 1 + Double(i), axis: SIMD3(0, 1, 0), peak: 4)
            samples += still(from: samples.last!.t + 1 / rate, seconds: 0.69)
        }
        XCTAssertTrue(StrokeDetector.detect(samples, profile: rightHander, placement: leftWrist).isEmpty)
    }

    func testOneSwingIsCountedOnce() {
        // Two bumps 0.2 s apart in the same swing.
        var samples = still(from: 0, seconds: 1)
        samples += swing(at: 1, axis: counterclockwise, peak: 12)
        samples += swing(at: samples.last!.t + 0.01, axis: counterclockwise, peak: 14)
        samples += still(from: samples.last!.t + 0.01, seconds: 1)
        XCTAssertEqual(StrokeDetector.detect(samples, profile: rightHander, placement: leftWrist).count, 1)
    }

    func testSwingAtTheVeryEndIsCounted() {
        var samples = still(from: 0, seconds: 1)
        samples += swing(at: 1, axis: counterclockwise)
        XCTAssertEqual(StrokeDetector.detect(samples, profile: rightHander, placement: leftWrist).map(\.kind), [.forehand])
    }

    func testStreamingMatchesBatch() {
        let samples = session([(counterclockwise, nil), (clockwise, nil)])
        var detector = StrokeDetector(profile: rightHander, placement: leftWrist)
        var live = samples.compactMap { detector.add($0) }
        if let last = detector.finish() { live.append(last) }
        XCTAssertEqual(live, StrokeDetector.detect(samples, profile: rightHander, placement: leftWrist))
    }

    // MARK: CSV

    func testMotionCSVParsing() throws {
        let csv = """
        \(SessionFiles.deviceMotionHeader)
        1000.000000,0.1,0.2,0.3,0.00000,0.00000,-1.00000,1.5,-2.5,3.5,1,0,0,0
        1000.010000,0.1,0.2,0.3,0.10000,0.20000,-0.90000,0,0,0,1,0,0,0
        broken,row
        1000.020000,0.1,0.2,0.3,0,0,-1,4,5,6,1,0,0,0
        """
        let samples = try MotionCSV.parse(Data(csv.utf8))
        XCTAssertEqual(samples.count, 3)
        XCTAssertEqual(samples[0].t, 1000, accuracy: 1e-9)
        XCTAssertEqual(samples[0].rotation, SIMD3(1.5, -2.5, 3.5))
        XCTAssertEqual(samples[0].gravity, SIMD3(0, 0, -1))
        XCTAssertEqual(samples[1].gravity, SIMD3(0.1, 0.2, -0.9))
        XCTAssertEqual(samples[2].rotation, SIMD3(4, 5, 6))
    }

    func testMotionCSVRejectsWrongHeader() {
        XCTAssertThrowsError(try MotionCSV.parse(Data("a,b,c\n1,2,3\n".utf8)))
    }
}
