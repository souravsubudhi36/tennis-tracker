import Foundation

/// Runs the stroke detector on the live sensor stream during a session.
///
/// `add(_:)` must be called from one task or serial queue at a time, which is how
/// SensorRecorder delivers samples. Strokes are reported on the main actor.
final class LiveStrokeCounter: @unchecked Sendable {
    private var detector: StrokeDetector
    private let onStroke: @MainActor @Sendable (Stroke) -> Void

    init(profile: PlayerProfile?, placement: WatchPlacement,
         onStroke: @escaping @MainActor @Sendable (Stroke) -> Void) {
        detector = StrokeDetector(profile: profile, placement: placement)
        self.onStroke = onStroke
    }

    func add(_ sample: MotionSample) {
        guard let stroke = detector.add(sample) else { return }
        let onStroke = onStroke
        Task { @MainActor in onStroke(stroke) }
    }
}
