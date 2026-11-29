# TennisTracker

Strava for tennis: start a session on your Apple Watch, and we count your forehands, backhands and serves from your wrist movement.

[![TennisTracker in 35 seconds: filming your session vs. knowing your numbers](docs/media/tennistracker.gif)](docs/media/tennistracker.mp4)

*35-second overview ([MP4](docs/media/tennistracker.mp4)). The numbers shown come from a synthetic sample session.*

**Phase 1: record and collect data.** The watch records motion at high rate during a tennis workout and sends it to the iPhone, where you can export it.

**Phase 2 (in progress): count strokes.** The watch shows a live forehand / backhand / serve count during play, and the iPhone counts the strokes in each session from the full recording. Detection is rule-based for now and needs tuning against real sessions with video.

## What's here

| Folder | What it does |
|---|---|
| `Shared/` | Player profile, session metadata and sync keys, compiled into both apps |
| `WatchApp/` | Tennis workout (HealthKit), sensor recording to CSV, sends sessions to the phone |
| `iOSApp/` | Sign-up questions, session list and details with a heart rate chart, file export |
| `tools/plot_session.py` | Plots a recorded session so you can see the swings |
| `video/` | Source of the overview video above, a [HyperFrames](https://hyperframes.heygen.com) project (`SPEC.md` is the brief) |

### How it works

1. **Sign-up (iPhone).** The player chooses which hand they play with and whether their backhand is one- or two-handed. The watch reports which wrist it's on and which side the crown is on, read from the watch settings. From this the app shows the expected detection quality.
2. **Session (watch).** Pick indoor or outdoor court to start an `HKWorkoutSession` with activity type `.tennis`. The workout keeps the app alive with the wrist down, records heart rate and calories, and saves to Apple Health.
3. **Recording.** On Series 8 and later and Ultra, `CMBatchedSensorManager` records the accelerometer at 800 Hz and device motion at 200 Hz. Older watches fall back to 100 Hz device motion.
4. **Heart rate and big points.** Every heart rate reading is saved with its time. Before a break point, set point or match point, tap the yellow flag on the watch and pick which one. The iPhone then shows heart rate across the session with those points marked, your bpm on each one, and the peak in the minute after, so you can see how you respond under pressure.
5. **Stroke counting.** `Shared/StrokeDetector.swift` finds swings as peaks in wrist rotation speed above 8 rad/s, then classifies each one:
   - **Forehand or backhand:** the direction the swing turns around the vertical, seen from above. "Up" comes from the gravity vector in the watch's own frame, so this works on either wrist and with the crown either way. For a right-hander a forehand turns counterclockwise, mirrored for left-handers.
   - **Serve (or overhead):** the hand was at least 30° above the elbow in the half second before the swing. The watch's x axis runs along the forearm, and the crown side tells which end is the hand.
   - **Other:** fast enough to count, but the direction was unclear.

   The same detector runs live on the watch and on the iPhone after the session. The iPhone's count is the one that's kept, and it's redone whenever the detector changes.
6. **Share card.** The share button on a session makes a 1080 × 1920 Story image with the shot totals, a heart rate line with big points, time and calories. Styles: Hard court, Clay, Grass, Night, and a transparent Sticker to put over your own photo in Instagram Stories.
7. **Sync.** When the session ends, the watch sends its files to the phone with `transferFile`. This works in the background and retries until delivered, after which the watch deletes its copy.

## Setup

1. Install **Xcode 15 or later** from the App Store, then run `sudo xcode-select -s /Applications/Xcode.app`.
2. Install XcodeGen with `brew install xcodegen`, then run `xcodegen generate` in this folder. Run it again whenever you add files or change `project.yml`.
3. In `project.yml`, set `DEVELOPMENT_TEAM` to your Apple Developer Team ID, and optionally change the `com.souravsubudhi` prefix in the bundle IDs. Then regenerate.
4. Open `TennisTracker.xcodeproj`, choose the **TennisTracker** scheme and your iPhone, and run. The watch app installs with it. You can also run the **TennisTrackerWatch** scheme directly on the watch.

You need real devices. The simulator has no motion sensors.

## Data format

Each session is a folder named by its UUID:

- **`meta.json`:** profile, watch placement, sensor rates, sample counts, heart rate, watch model. Dates are in Unix seconds.
- **`motion.csv`:** device motion, 200 Hz (100 Hz on the fallback path).
  - `t`: Unix time in seconds.
  - `user_a*`: user acceleration in g, with gravity removed.
  - `grav_*`: the gravity vector in g.
  - `rot_*`: rotation rate in rad/s.
  - `q_*`: attitude quaternion.
- **`accel.csv`:** raw accelerometer at 800 Hz in g, including gravity. Batched sensors only.
- **`heart_rate.csv`:** `t` (Unix seconds) and `bpm`, one row per reading from the watch, usually every few seconds.

- **`strokes.json`:** written by the iPhone the first time it opens a session: each stroke's `time` (Unix seconds), `kind` (`forehand`, `backhand`, `serve`, `other`), `peakRotation` (rad/s), and the two features it was classified by, `yawFraction` and `armElevation`. Exported with the other files.

`meta.json` (schema 2) also has `maxHeartRate` and `pressurePoints`: a list of `{kind, date}` where `kind` is `breakPoint`, `setPoint` or `matchPoint` and `date` is when the flag was tapped.

All values are in the watch's own frame. The axes are not mirrored for left- or right-wrist wear yet: Phase 2 does that, using `profile` and `placement` from `meta.json`.

Recordings are large, roughly 200 MB per hour with the 800 Hz stream. That's fine for data collection; Phase 2 will detect strokes on the watch and only keep the results.

## Testing

Run the unit tests with ⌘U in Xcode, or:

```
xcodebuild test -project TennisTracker.xcodeproj -scheme TennisTracker -destination 'platform=iOS Simulator,name=iPhone 17'
```

They cover the stroke detector with synthetic swings (both hands, every way of wearing the watch) and the motion CSV reader. `ShareCardTests` renders every card style at 1080 × 1920; set `TEST_RUNNER_CARD_OUTPUT=/some/folder` to save the images.

`ScreenshotTests` (UI test) opens the session list, a session and the share sheet, and saves screenshots when `TEST_RUNNER_SCREENSHOT_OUTPUT` is set. It needs at least one session in the simulator and skips otherwise. Add `TEST_RUNNER_SCREENSHOT_STYLE=dark` for dark mode.

Colours and number styles live in `Shared/Theme.swift`; screens use those names rather than their own colour values.

## Collecting labeled data (to tune stroke detection)

1. Prop a phone on the fence and record video of the whole session.
2. Start the session on the watch. Then **tap the racket frame sharply against your free palm 3 times** in view of the camera. This creates a sync spike that shows in both the video and `accel.csv`.
3. Play normally: rallies, serves, and some non-strokes like bouncing the ball, picking it up, and walking.
4. Export the session from the iPhone (Session › Export all files) and AirDrop it to your Mac.
5. Run `python tools/plot_session.py <session-folder>` and check that the swings are visible.

Aim for sessions from several players, with both hands, both backhand styles, and the watch on both wrists.

## Roadmap

1. ~~Watch recording plus export~~
2. Rule-based stroke detection with a live counter on the watch and session totals on the iPhone (in progress: tune thresholds against filmed sessions)
3. iPhone session stats and a share card (share card done)
4. Labeling tool and a Core ML stroke classifier (adds serve and volley)
5. Backend, social feed, Wear OS
