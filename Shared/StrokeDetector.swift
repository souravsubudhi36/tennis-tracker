import Foundation

/// One device-motion reading, in the watch's own frame.
struct MotionSample: Sendable {
    /// Unix time in seconds.
    var t: Double
    /// Rotation rate in rad/s.
    var rotation: SIMD3<Double>
    /// Gravity in g, pointing toward the ground.
    var gravity: SIMD3<Double>
}

enum StrokeKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case forehand, backhand, serve
    /// A swing that was fast enough to count but couldn't be told apart.
    case other

    var id: String { rawValue }

    var label: String {
        switch self {
        case .forehand: "Forehand"
        case .backhand: "Backhand"
        case .serve: "Serve"
        case .other: "Other"
        }
    }

    var pluralLabel: String {
        switch self {
        case .forehand: "Forehands"
        case .backhand: "Backhands"
        case .serve: "Serves"
        case .other: "Other swings"
        }
    }

    var shortLabel: String {
        switch self {
        case .forehand: "FH"
        case .backhand: "BH"
        case .serve: "S"
        case .other: "?"
        }
    }
}

struct Stroke: Codable, Hashable, Sendable {
    /// Unix time of the fastest moment of the swing.
    var time: Double
    var kind: StrokeKind
    /// Fastest wrist rotation in the swing, rad/s. A rough measure of how hard it was hit.
    var peakRotation: Double
    /// From -1 to 1: how much of the swing turned around the vertical axis, signed so that
    /// positive is the forehand direction for this player. Kept for tuning.
    var yawFraction: Double
    /// From -1 to 1: how far the hand was raised above the elbow before the swing (1 = straight up).
    var armElevation: Double
}

/// Finds swings in a stream of motion samples and classifies them.
///
/// Rule-based, built so it doesn't depend on which wrist or which way round the watch is worn:
/// - A swing is a peak in rotation speed above `swingThreshold`.
/// - Forehand vs backhand is the direction the swing turns around the vertical, seen from above.
///   Gravity gives "up" in the watch's frame, so that is independent of how the watch sits on the
///   wrist. For a right-hander a forehand turns counterclockwise, a backhand clockwise; mirrored
///   for left-handers.
/// - A serve (or overhead) is a swing where the hand was well above the elbow just before it.
///   The watch's x axis runs along the forearm, toward the hand or the elbow depending on the
///   crown side.
///
/// Feed samples in time order with `add(_:)`, then call `finish()` at the end.
struct StrokeDetector {
    struct Parameters {
        /// Minimum peak rotation speed for a swing, rad/s. Walking and ball bouncing stay well below.
        var swingThreshold = 8.0
        /// Minimum time between two strokes, s.
        var refractory = 0.6
        /// How long after a peak with no higher value before the swing is counted, s.
        var peakConfirmation = 0.15
        /// Window around the peak used for the turning direction, s.
        var directionWindowBefore = 0.25
        var directionWindowAfter = 0.1
        /// Below this the direction is too unclear to call forehand or backhand.
        var minYawFraction = 0.25
        /// How far before the peak to look for a raised arm, s.
        var serveLookback = 0.5
        /// sin(30°): hand at least 30° above the elbow.
        var serveElevation = 0.5
    }

    /// Bump when detection changes, so saved analyses are redone.
    static let version = 1

    let parameters: Parameters
    /// +1 for a right-handed player, -1 for a left-handed one.
    private let handSign: Double
    /// +1 if the watch's x axis points toward the hand, -1 if it points toward the elbow.
    private let handAxisSign: Double

    private var buffer: [MotionSample] = []
    private var candidate: (sample: MotionSample, speed: Double)?
    private var lastStrokeTime = -Double.infinity

    init(profile: PlayerProfile?, placement: WatchPlacement, parameters: Parameters = Parameters()) {
        self.parameters = parameters
        handSign = (profile?.playingHand ?? .right) == .right ? 1 : -1
        // Looking at the watch, the hand is to the right on the left wrist and to the left on the
        // right wrist. The crown is on the hardware's +x side, so it points to the hand when it's
        // on the hand's side.
        handAxisSign = placement.wrist != placement.crown ? 1 : -1
    }

    /// Adds the next sample. Returns a stroke once its swing is complete, a little after its peak.
    mutating func add(_ sample: MotionSample) -> Stroke? {
        buffer.append(sample)
        let keep = parameters.serveLookback + parameters.peakConfirmation + parameters.directionWindowAfter + 0.2
        if let first = buffer.first, sample.t - first.t > keep {
            let cutoff = sample.t - keep
            buffer.removeFirst(buffer.firstIndex { $0.t >= cutoff } ?? 0)
        }

        let speed = length(sample.rotation)
        if speed >= parameters.swingThreshold, sample.t - lastStrokeTime >= parameters.refractory {
            if candidate == nil || speed > candidate!.speed {
                candidate = (sample, speed)
            }
        }

        if let candidate, sample.t - candidate.sample.t >= parameters.peakConfirmation {
            return emit(candidate)
        }
        return nil
    }

    /// Returns a swing still waiting for confirmation when the recording ends.
    mutating func finish() -> Stroke? {
        candidate.map { emit($0) }
    }

    /// Runs the detector over a whole recording.
    static func detect(_ samples: [MotionSample], profile: PlayerProfile?, placement: WatchPlacement,
                       parameters: Parameters = Parameters()) -> [Stroke] {
        var detector = StrokeDetector(profile: profile, placement: placement, parameters: parameters)
        var strokes = samples.compactMap { detector.add($0) }
        if let last = detector.finish() { strokes.append(last) }
        return strokes
    }

    private mutating func emit(_ peak: (sample: MotionSample, speed: Double)) -> Stroke {
        candidate = nil
        lastStrokeTime = peak.sample.t
        return classify(peak.sample, speed: peak.speed)
    }

    private func classify(_ peak: MotionSample, speed: Double) -> Stroke {
        var yaw = 0.0
        var total = 0.0
        var elevation = -1.0
        for sample in buffer {
            guard let up = Self.up(sample) else { continue }
            let dt = sample.t - peak.t
            if dt >= -parameters.directionWindowBefore, dt <= parameters.directionWindowAfter {
                yaw += dot(sample.rotation, up)
                total += length(sample.rotation)
            }
            if dt >= -parameters.serveLookback, dt <= 0 {
                elevation = max(elevation, handAxisSign * up.x)
            }
        }
        let yawFraction = total > 0 ? handSign * yaw / total : 0

        let kind: StrokeKind
        if elevation >= parameters.serveElevation {
            kind = .serve
        } else if yawFraction >= parameters.minYawFraction {
            kind = .forehand
        } else if yawFraction <= -parameters.minYawFraction {
            kind = .backhand
        } else {
            kind = .other
        }
        return Stroke(time: peak.t, kind: kind, peakRotation: speed, yawFraction: yawFraction, armElevation: elevation)
    }

    /// Unit vector pointing up, in the watch's frame.
    private static func up(_ sample: MotionSample) -> SIMD3<Double>? {
        let g = length(sample.gravity)
        return g > 0.1 ? -sample.gravity / g : nil
    }
}

private func dot(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double { (a * b).sum() }
private func length(_ v: SIMD3<Double>) -> Double { dot(v, v).squareRoot() }

/// Stroke totals for a session.
struct StrokeCounts: Equatable {
    private(set) var counts: [StrokeKind: Int] = [:]

    init(_ strokes: [Stroke] = []) {
        strokes.forEach { add($0.kind) }
    }

    subscript(kind: StrokeKind) -> Int { counts[kind] ?? 0 }
    var total: Int { counts.values.reduce(0, +) }

    mutating func add(_ kind: StrokeKind) {
        counts[kind, default: 0] += 1
    }
}
