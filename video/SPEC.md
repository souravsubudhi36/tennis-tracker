# TennisTracker: "Film it vs. know it"

GOAL:    A tennis player who films their sessions to check their form sees that TennisTracker gives
         them the numbers video can't: shots counted, heart rate on the big points, a card to share.
         They leave thinking "Strava for tennis".
OUTPUT:  HyperFrames, 1920 x 1080, 30 fps. MP4 for the repo, plus a short GIF for the README.
TIME:    34.5 s x 30 = 1035 frames. Music bed to be picked (aim 100-115 BPM); cuts re-timed to its
         beats once it is in.

LOOK:    Two worlds, one carrier (the tennis ball).
         - Old way: a phone filming from the fence. Ground #20372A (court-side green) with a chain-link
           fence: 2 px lines at 9% white on a 46 px diamond grid. The phone is graphite (#1b1d22 to
           #343740, 9 px bezel, 46 px radius, from the registry's device-frame material numbers) in
           landscape. Its viewfinder shows a drawn court (no real footage exists): clay #B5543A, white
           lines 4 px.
         - TennisTracker: a painted hard court. Ground #1D4F8F flat, court lines 6 px white at 22%.
           This is the app's own share-card material (Hard court style), so the blue is the brand's,
           not a default gradient.
         Ink: #FFFFFF. Secondary ink: 82% white (4.4:1 or better on the court blue, as on the card).
         Accent: tennis-ball yellow #DDF84A, only on the ball, the REC-dot flood, the one highlighted
         word per title and the end card. Never on body text.
         Display: Oswald 700, titles 92 px (8.5% of the height), tracking -1%; giant numbers League
         Gothic 300 px. Body: Inter 400/700 at 34 px. Every on-screen read is 34 px or larger.
         Medium: real product UI (simulator screenshots of the real app, real card renders) in a
         phone frame or lifted out as real crops at 1.6-1.9x. The watch screen is rebuilt to match
         the person's wrist photo exactly (same labels, layout, colours), because its numbers have to
         count. Shadows: 0 40px 90px rgba(5,12,25,0.45). No grain, no vignette.

OBJECTS: a phone on a fence filming (landscape phone, REC dot, timecode, scrubber with thumbnails);
         a tennis ball (#DDF84A, two white seam arcs, 3 px darker rim); an Apple Watch SE (graphite
         case, crown on the right, black screen, the real workout layout); an iPhone (portrait,
         graphite, real screenshots); the share card (real 1080x1920 renders).

MOTION:  enter expo.out (0.5-0.7 s), move power2.inOut (0.5 s), exit power3.in (0.3 s, 45% of enter),
         camera power2.inOut 0.6 s. Titles land per word (blur 6px -> 0, opacity 0 -> 1, 0.13 s,
         words 0.07 s apart) and hold dead still. Numbers count on linear time with stepped integers.
         Springs: none on UI.

SHOTS:
  1  0.0-7.0   OLD WAY. Phone on the fence films a clay court; scrubber playhead scrubs back and forth.
               Titles, one at a time: "You film your hitting session" (0.2-2.4), "Was that forehand
               better?" (2.6-4.6), "Looks better. But by how much?" (4.8-6.6, "how much" in yellow).
               Hand-off: the red REC dot grows past the frame (0.65 s, inOut) and turns ball-yellow.
  2  7.0-10.2  REVEAL. Yellow field contracts into the tennis ball (left third), the ground floods to
               court blue, court lines draw. "TennisTracker" per letter; "Strava for tennis" beneath.
               Hand-off: the ball rolls right off the wordmark and becomes the watch's position.
  3  10.2-14.8 PROOF 1, the watch. Watch at 78% frame height, right of centre; FH/BH/S count up to
               74/46/50, timer runs, heart rate 138-142. Title left: "Every shot, counted live" and
               "on your Apple Watch". Hand-off: whip left (0.25 s, 18 px blur) to the phone.
  4  14.8-20.0 PROOF 2, the numbers. Phone with the real session screen; at 16.2 the stroke tiles
               lift out of the phone at 1.7x to the right. Title: "Numbers, not guesses". Caption
               under phone: "Sample session" (34 px, 82% white). Hand-off: tiles slide up, the heart
               rate line starts drawing in their place.
  5  20.0-26.5 PRESSURE. Heart rate line (rebuilt from the session's heart_rate.csv shape) draws
               across 1500 px in 2.2 s; BP / SP / MP flags land as the line reaches them. Title:
               "Break point. How do you react?". At SP the callout "+26 bpm" (the app's own row value)
               lands; then the real big-point rows rise in under the chart.
               Hand-off: the line shrinks into the share card's sparkline (carry across, 0.6 s).
  6  26.5-30.5 PAYOFF. The real share card (Hard court) lands at 88% height; flips Clay, Grass, Night
               every 0.5 s (match cut on the card). Title: "Share it like a run".
  7  30.5-34.5 END CARD. The card's ball mark is carried to centre-left, wordmark wipes in beside it,
               then "Film your form. Track your numbers." and the repo URL. Holds 2.5 s.

BANNED:  the defaults in spec.md; plus: a feature list as three cards in a row (the stroke tiles are
         the app's real UI, shown once as one lifted crop); breathing or floating loops on the
         devices (the registry phone's idle float is off); any drawn UI claiming to be the app except
         the watch screen, which matches the photo; numbers that are not from the sample session.
QA:      0.0 (thumbnail: phone filming + first title), 6.8 (REC flood), 8.6 (wordmark), 13.5 (watch
         at 74/46/50), 17.5 (tiles lifted), 23.0 (line with SP callout), 28.0 (card), 33.5 (end card).
