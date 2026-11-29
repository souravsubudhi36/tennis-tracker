# Review: "Film it vs. know it" (34.5 s, 1920x1080, 30 fps)

## Creative calls
- Story from the person's brief: filming a session gives a qualitative look; TennisTracker gives the
  numbers (shots, heart rate on big points) and a card to share, "Strava for tennis".
- Storylines offered and not built: "Break point" (one pressure moment carried through), "Count it"
  (numbers cut on the beat), "Where the card comes from" (endless zoom from the card back to the watch).
- Two worlds: court-side green with a fence (the old way), the app's own hard-court blue (TennisTracker).
  The REC dot floods to tennis-ball yellow and closes into the ball: the carrier through the film.
- Real UI: iPhone screens are simulator screenshots of the real app; the stroke tiles and big-point
  rows are crops of them; the cards are the app's own renders. The watch screen is rebuilt to match
  the person's wrist photo (kept locally as assets/screens/watch-photo.png, not committed) so its counters can count.
- All numbers come from one synthetic 12-minute sample session; the film labels it "Sample session".
  The cards show their own test data (308 shots), which differs from the sample session's 170.

## Measured
- `check`: passes. Kept on purpose: watch strap runs off the frame (it is a strap); chart container
  overflow info while it scales.
- Fixed from check: thumbnail had no title, set-point callout too short to read, chart labels under
  the 28 px floor when shrunk, watch clock overlapping the timer, repeated fromTo on the REC flood.
- Review sheets: beats, every seam, phone width. Fixed an empty frame at the pressure -> share seam.

## Not checked
- Sound: rendered silent at the person's request (the music catalog needs the HeyGen CLI, not
  installed). To add later: a bed plus effects on the counter ticks, the flag landings, the card
  flips and the mark, then re-render.
- Motion between snapshots was sampled, not watched at full speed.

## Weakest shot
- 14.8-20.0 (numbers): the phone is small and its screen detail is not readable at full frame; the
  lifted tiles carry the shot. With more time: push into the phone before the lift.
- The share card on the Hard court style sits on the same blue as the ground; its shadow separates it,
  but Clay first would separate better.
