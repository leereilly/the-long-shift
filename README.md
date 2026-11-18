<p align="center">
    <img src="assets/title/wordmark.svg" width="50%" alt="The Long Shift logo" />
</p>

# THE LONG SHIFT

*A SOAP (Space Opera and Parody)*

The opening screen and README share the same original, two-line vector wordmark.
Existing desktop progress is copied from the former SHIFT HAPPENS save directory
on first launch when no new save exists; the original save is left untouched.
The browser URL and save filename remain unchanged for continuity.

**Two keys. One rocket. Zero brakes.**

[**Play in your browser**](https://leereilly.net/shift-happens/) · Optimized for desktop; mobile is playable in landscape.

A single-player, amber-CRT vector momentum arcade game made in **Godot 4.7.2**.
Twenty-two handcrafted flights and a procedural expedition across five worlds,
a rocket-landing finale, plus seeded endless survival.
Gameplay graphics, particles, and arcade sounds are generated at runtime; the
title artwork and endless-mode soundtrack are bundled with the game.
No account, network, or backend is required to play.

The [marketing kit](marketing/README.md#action-packed-gameplay-gifs) includes four
seamlessly looping gameplay GIFs for itch.io: a vertical shaft climb, an
asteroid figure eight, the original moving-hazard gauntlet, and a twin-well
gravity circuit with real two-key physics. Every GIF is **under 3 MB**.
Regenerate them with `python3 tools/record_action_gifs.py`.
The [transparent field guide](marketing/README.md#transparent-animated-field-guide)
adds 22 matching-size animated ships, enemies, hazards, and pickups, plus
[image-left/text-right itch.io HTML](marketing/itch/field-guide.html).

## Festival build

A presentation and game-feel pass over the whole cabinet. **The flight simulation
is untouched**: physics constants, collision shapes, campaign times, ranked
`campaign-flow-v3` scores, ghosts, and Endless scoring are bit-for-bit the same.
Everything below is drawn, heard, or judged on top of the existing simulation.

### What you see

- **The rocket is now a roadster.** A top-down open-top sports car with a
  windshield, Starman's helmet (elbow on the door), four wheels, twin rocket
  boosters, distance-fading headlight beams, and a spoiler. The front wheels steer with your
  Shift key, the **turn signal blinks on the side you are turning toward**, and
  the tail lights flare when you counter-thrust to brake. The car is drawn about
  1.45x larger than its unchanged 11-unit collision circle, so contact is a
  little more forgiving than it looks.
- **Asteroids** have seeded, slowly tumbling silhouettes with facets, craters,
  cracks, and a hatched shadow limb, without an extra surrounding circle.
  Their lethal radii are unchanged.
- **Walls are girders**: cross-braced trusses with rivets instead of flat slabs.
- **Space has depth**: three parallax star bands with twinkling and glinting
  stars, a chart grid that slides with the camera, and an occasional shooting
  star. Boosting never stretches stars into lines, and decorative background
  planets are removed.
- **Brighter Solar Flare** is the default palette for new pilots. Existing
  saved theme choices remain unchanged; pre-theme saves retain Default Amber.
- **Less clutter in flight**: no painted course instructions or braking bars,
  launch circle around the car, ghost ring, or top-left medal target times.
  HUD coaching and essential exit, cargo, and hazard cues remain available.
- **Exhaust and sparks** are velocity-aligned streaks from both boosters.
  Ignition kicks the camera and spits sparks; stars and near misses throw sparks
  that inherit your momentum.
- **Crashes have personality**: a flash, a streaking fireball, smoke rings, body
  panels, and four wheels that leave in different directions. One wheel always
  keeps rolling for several seconds.
- **Tyre marks, in a vacuum.** Travelling sideways above 120 m/s lays faint,
  quickly fading skid marks from the rear wheels, without drift text or rings.
- **Crash sites stay on the map.** Every wreck on the current flight leaves a
  small numbered scorch mark until you leave that flight, so you can see exactly
  where it keeps going wrong.
- **Typography** is *Shift Happens Monoline*, an original stroke typeface built
  in code (`scripts/vector_font.gd`) and rasterized at startup; no font file is
  bundled. Lowercase renders as small capitals. Characters it does not define
  fall back to the engine font.
- Multi-line flight briefings now stack upward from the bottom of the screen
  instead of running off the glass.
- The title screen pairs TESLOP, SPACEFLEX, and STARLEAK logos in a muted
  bottom-right row, with cropped, aspect-preserving artwork that follows the
  selected palette and stays secondary to The Long Shift wordmark.

### Driving assessment (style)

A style tracker (`scripts/flight_style.gd`) watches each flight and calls out
non-drift feats next to the car. Drift awards are still recorded silently.
It only observes; **style never changes time
scores, medals, unlocks, or Endless points.** Results show a letter grade
(D, C, B, A, S); style totals and bests are saved without detailed result text.

| Callout | How |
| --- | --- |
| Drift / Long drift / Scenic drift | Travel 40-140 degrees off your nose above 120 m/s for 1.2 s or more |
| Powerslide | Hold thrust for 0.8 s or more during a drift |
| Drive-thru | Collect a star mid-drift |
| Close shave, closer shave, paint transfer, insurance fraud | Chain near misses within 5 s |
| Gravity assist | Let a well bend your path by about 70 degrees while mostly coasting |
| Donut | Spin a full turn in one direction without thrusting; keep counting |
| Reversing | Coast backwards above 150 m/s for 2.5 s |
| Cruise control | Coast for 8 s above 150 m/s |
| Terminal velocity | Reach the 440 m/s cap |
| Hot exit / Reverse parked | Finish above 300 m/s, or finish travelling backwards |

### TESLOP OS and other surprises

The roadster's onboard software (`scripts/teslop_os.gd`) has opinions. Spoilers:

- Sit on the launch pad without touching anything and the hazard lights come on;
  the computer starts commenting, then billing.
- Press **H** in flight.
- Long, calm coasts occasionally attract service announcements.
- Crashing repeatedly on one flight, and lifetime wreck milestones, are noticed.
- The thirteenth wreck of a session produces a driver fault.
- Leave the title screen alone for a few seconds and someone drives past.

### Smaller touches

- Repeated Shift taps never trigger an in-game Sticky Keys gag.
- Star pickups show a count (`2 / 3`) at the star and pop the HUD counter; the
  third announces **EXIT UNLOCKED** and pulses the exit, which then sweeps like
  a lighthouse.
- Results show the style grade beside time, score, and stars.
- New campaign and Endless personal bests get a prominent **NEW HIGH SCORE!**
  banner: a springy entrance, gentle flashing, sweeping light, and twin bursts
  of palette-matched confetti. The animation settles after 4.8 seconds and never
  delays retry or navigation. Reduced motion and high contrast keep a static
  banner; light effects follow the existing glow setting. Scoring is unchanged.
- Compact results omit mastery/target breakdowns, driving commentary, detailed
  fuel/thrust/near-miss telemetry, and the per-track Top 10 button. Leaderboards
  remain accessible from the flight deck; scoring and progression are unchanged.
- High scores omit the community-score disclaimer. A centered, bordered keycap
  hint shows Left Shift or Left Arrow and Right Arrow or Right Shift to browse
  maps, without displaying the unchanged automatic-advance timer. The hint is
  inset above the bottom edge so CRT overscan and rotation do not cut off keys.
- Crash quips now have alternatives (see [Crash messages](#crash-messages)).
- `tools/festival_capture.gd` renders 20+ review screenshots (title, flight,
  crash, gags, menus) with the real renderer:
  `godot --path . --script res://tools/festival_capture.gd -- /absolute/output/dir`
- `tests/festival.gd` (run by `bash tools/check.sh`) covers the style tracker,
  onboard computer, typeface, asteroid silhouettes, quip rotation, and proves
  that observing style leaves a flight bit-identical.

## Finale: the ride home

Finishing the final flight (**23. Uncharted shift**) no longer drops straight to
the results. The run is saved and submitted first, exactly as before, and then
the end sequence plays (`scripts/reentry.gd`):

1. **Docking.** The roadster eases alongside the **TESLOP STARSLIP** and is
   secured to the hull with one (1) bungee cord.
2. **One lap of honour.** A letterboxed cinematic: the rocket climbs over the
   Earth's limb into orbit, coasts, turns around, and lights its deorbit burn.
3. **The landing.** You now fly the rocket down to the catch tower. It takes
   about 38 seconds and always ends inside **45**.
4. **The verdict**, then the usual campaign results with the landing noted.

Type **ROCKETMAN** on the main title screen to jump straight into the full
story and playable landing. This cheat returns to the title afterward (or on
Esc), without changing progress, records, settings, or online scores.

| Physical keys | Landing |
| --- | --- |
| Left Shift | Lean left (counterclockwise) |
| Right Shift | Lean right (clockwise) |
| Both | Steady the spin without leaning |
| Neither | Let the wind have it |
| Esc | Skip the finale and go to the results |

The wind sweeps through **every direction** during one descent and gusts between
3 and 30 m/s. The dial at top right shows where it is pushing and how hard;
sideways wind shoves the rocket off the catch axis and tips it over, updrafts
and downdrafts stretch or shorten the fall slightly, and the tower's lee calms
things in the last 350 m. Leaning steers: the rocket slides toward the side it
leans to, so lean into the wind, then stand it back up before the arms close.
The rocket is top-heavy and will not stay upright on its own.

| Arrival | Result |
| --- | --- |
| Within 2 degrees of vertical and 12 m of the axis | **Caught. Dead straight.** |
| Within 12 degrees and 30 m | Caught, at a jaunty angle or by a fingertip |
| Leaning further, off to either side, or past 75 degrees in mid-air | Rapid unscheduled disassembly |

Every outcome completes the campaign; the landing never changes time scores,
medals, unlocks, or ranked submissions. TESLOP OS interrupts the descent with
self-dismissing dialogs (they never block the controls). Hold both Shift keys to
skip a cinematic scene; the landing pauses if the window loses focus and resumes
on the next Shift press. The final results screen adds **FLY THE LANDING AGAIN**.
On mobile, hold the left or right half to lean; **Skip** leaves the finale.
Reduced motion removes the shake and most particles.

The landing is a separate deterministic simulation (`scripts/reentry_descent.gd`)
with a fresh wind seed each time. `tests/reentry.gd` (run by `bash tools/check.sh`)
checks that a precise two-button pilot lands dead straight in every tested wind,
that letting go wrecks it, that every descent ends within 45 seconds, and that
the game enters and leaves the finale correctly. Review screenshots:
`godot --path . --script res://tools/finale_capture.gd -- /absolute/output/dir`

## Story

A one-way launch. An unsolicited upgrade. A very long drive home.

In 2018, **ANAL MUSK** sends a **TESLOP** roadster into space for a publicity
stunt. Nobody tells its sentient driver, **Starman**, that there is no return
trip. Years later, a **0FUX News** broadcast wakes him: TESLOP's new flying-car
stunt is all over social media. Rocket boosters. On a car. Finally, a way home.

Before Starman can ask, an automatic update turns his obsolete roadster into
a rocket. Two Shift keys. No brakes. Now help him get home, collecting space
debris and putting Starlunk satellites back into orbit along the way.
Return postage not included.

The opening follows the drifting car, viral news broadcast, Starman's awakening,
and a fake firmware installer that teaches rotation, thrust, coasting and
counter-thrust braking. The pilot screen contains only a username field
(**Enter to play**) and **PLAY AS GUEST**. Enter plays with the typed name,
or as Starman when left blank, without requiring a lookup. Esc returns to the
previous screen. A dismissible security notice explains that a GitHub username can
show an avatar on the high score table, with no actual login required.
The disclaimer and instruction paragraphs have been removed from the form.
The download is
fictional, not a real software update. Hold both Shift keys to skip one scene;
release them before skipping again, or press Esc to leave the story.
Username entry displays a fixed `@` to the left of the field and accepts only
ASCII letters, digits, and hyphens, up to 39 characters, including pasted names.
The same filtering applies to the mobile browser editor. Online scores retain
their separate 3-24-character eligibility limit.

This is an unofficial parody inspired by the real 2018 space-roadster launch.
The characters, flying-car broadcast and automatic upgrade are fictional, not
claims about real announcements or endorsements. The current story images are
placeholders pending replacement artwork.

## License

Copyright (c) 2026 Lee Reilly. All rights reserved.

The Long Shift is proprietary software, not open source. Its covered original
source code, artwork, and other original materials may not be copied, modified,
redistributed, or commercially reused without prior written permission, except
as permitted by the [license](LICENSE), [End User License Agreement](EULA.md),
or applicable law.

The EULA permits installing and playing authorized releases, personal backups,
and **monetized gameplay videos, screenshots, and streaming**. It does not
permit republishing the game, selling modified versions, or reusing extracted
original code or assets in another product.

Public repository access does not grant an open-source license. Viewing and
forking rights under the hosting platform's terms remain unaffected.
Third-party components retain their own licenses; see
[Third-party notices](THIRD_PARTY_NOTICES.md) and the music credit below.

For releases, make `LICENSE`, `EULA.md`, and `THIRD_PARTY_NOTICES.md` accessible
alongside the download or browser game, and include required notices for the
exact Godot build and bundled assets. The repository documents alone do not
automatically appear in exported builds.

## Music credit

Endless mode features **[Pondering the Cosmos](https://opengameart.org/content/pondering-the-cosmos)**
by **[Ruskerdax](https://opengameart.org/users/ruskerdax)**, released under
**[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)** on OpenGameArt.org.
The original MP3 is bundled unchanged and loops during endless runs. It respects
music volume, master mute, and pause ducking; returning to the title or launching
the campaign restores the generated cabinet music. Cabinet music pitch tuning
applies only to the generated loop, not this recording.

## Controls

### Blow your ship across the finish line

With no fuel left, get within **roughly three ship lengths (90 world units)**
of an unlocked campaign exit, with all required stars collected and cargo
delivered, for one last chance. Distance is measured center-to-center, not
from the edge of the exit ring. Eligibility is checked throughout the usual
five-second finishing coast, so running dry just outside the range does not
prevent an offer when you drift closer.
Choose **Enable Microphone** (Right Shift confirms, Left Shift selects Skip)
and stay quiet during the brief automatic ambient calibration. The full
**10-second countdown starts after calibration**, not during the permission
prompt. Blow steadily to push along the nose; turn with either Shift as usual.
The amber meter, exhaust, and encouragement react to sustained wind-like input.
Normal thrust stays disabled, including if optional salvage restores fuel.
Gravity, drift, collisions, and precision-exit landing limits still apply.

Reach the exit for **YOU BLEW IT!** and **And somehow, that's a good thing.**
Normal scoring, medals, ghosts, and progression remain; active blowing time
counts as flight time, but permission/calibration waits do not. Timeout,
skipping, microphone failure, or collisions use the usual death/retry path.
Far-away or locked exits retain the existing five-second finishing coast.
The offer appears once per attempt, never in unlimited-fuel practice or endless.

Capture is opt-in and local: no microphone audio is recorded, saved, or uploaded.
Short noises and tonal sounds are filtered using calibrated amplitude,
low-frequency energy, autocorrelation, sustained duration, and smoothing.
This is a playful wind detector, not speech recognition; noisy music and
unvoiced speech can still resemble blowing. Keep game audio out of the mic
with headphones where possible. Pause, navigation, death, victory, and scene
teardown release capture resources; active focus loss cancels the challenge.

Tune or disable the feature in `data/breath_rescue.tres`: activation distance,
maximum force, duration, calibration, ambient thresholds, sensitivity, sustained
input duration, and smoothing are editable resources. Native builds use a
muted Godot capture bus; web uses `getUserMedia` and Web Audio separately.
Web requires **HTTPS or localhost**, an explicit click/key gesture, and
microphone permission delegated by the host iframe. If itch.io blocks capture,
use a directly launched page that permits microphones; the game cannot override
the host's Permissions Policy. Unsupported/denied input fails gracefully.
For packaged macOS releases, set the export preset's microphone usage
description (`privacy/microphone_usage_description`) and, for sandboxed signed
apps, microphone entitlement (`codesign/entitlements/audio_input`). Linux and
Windows also require an available input device and OS permission.

Automated mechanics, synthetic browser capture, and rendered offer/meter/victory
checks cover the feature; screenshots are in `build/qa/breath-*.png`.
Real-device blowing, native OS permission dialogs, and the deployed itch.io
iframe still require manual release testing.

**Mobile web:** Turn your phone to landscape. Hold the **left 50% of the
screen** to rotate left and the **right 50%** to rotate right. Hold both halves
with two fingers to thrust; release both to coast. Tap menu buttons directly.
The touch toolbar provides Pause/Back and persistent control instructions.
On the pilot screen, tap the username field or **Enter name** to open a native
text field with the phone keyboard, then submit with **Play**, or choose
**PLAY AS GUEST**. No account or username is required.
**Fullscreen** is opt-in; **Exit full** returns to the embedded view. The whole
page enters fullscreen so touch controls remain available. Browsers or embeds
that do not allow fullscreen can still play in landscape, including iPhones
without page-fullscreen support. Fullscreen cannot be forced by the game:
the browser requires a user gesture and the host iframe must permit it.
Hold both halves to skip a story scene, then release before skipping again.
Portrait mode asks you to rotate and safely pauses an active flight; rotating
back does not automatically resume. Touch hints replace keyboard control names,
and the layout leaves room for phone safe areas. Desktop controls are unchanged.

For itch.io uploads, enable **Mobile Friendly** and choose **Embed in page**
with **Click to Play** for optional fullscreen on desktop. The bottom-right
host fullscreen button is optional. [itch.io always uses its fullscreen launch
layout on mobile](https://itch.io/docs/creators/html5#support-for-mobile-html5-games),
regardless of the desktop setting; this is separate from browser-native
fullscreen. For mobile play without that host layout, use the standalone
[browser version](https://leereilly.net/shift-happens/). Test the actual itch.io
embed: its permissions can differ from the standalone web page.

| Physical keys | In flight | In menus |
| --- | --- | --- |
| Left Shift | Rotate counterclockwise | Select next option |
| Right Shift | Rotate clockwise | Confirm selection |
| Both | Thrust forward | — |
| Neither | Coast | — |
| H | Horn (flight only; does nothing useful) | — |
| Esc | Open pause menu | Go back one menu level (resume from pause; prompt to exit on main menu) |

**Color themes:** The original yellow **Default Amber** is the default.
Alternate themes use a single foreground hue, with matching dark backgrounds
and brightness variations throughout ships, hazards, collectibles, particles,
guides, HUDs, menus, title artwork, logos, story images, and cached avatars.
Artwork keeps its shading and transparency rather than retaining baked-in
amber, and the CRT glow, glass, and highlights stay within the selected hue.
Default Amber bypasses the recoloring and retains its original artwork and
warm shades. Explicitly saved theme selections still persist between runs.

**Main menu:** The logo and space artwork accompany seven actions: Campaign,
Endless, Flight Log, Settings, High Scores, Credits, and Exit Game. High Scores
opens the existing per-flight top-ten carousel immediately; Left/Right Shift
or arrow keys browse flights, and Esc (or any other non-browsing key) returns
to the same menu selection. The carousel still opens after ten idle seconds.
All leaderboard headings and score rows are top-aligned, keeping each rank at
the same height across flights regardless of how many scores a table contains.
Credits has a Back to Flight Deck button and supports Esc to return. Headers,
slogans, story captions, online-loading status, and everything below Exit
(statistics, control hints, footer, and version label) are removed. CRT burn-in
does not reintroduce ghost text on this screen.

**Credits:** Created for GitHub Game Off 2026.
Vibing: @leereilly. Testing: @callumreilly.
Crafting: GitHub Copilot CLI, ChatGPT Sol 6.1.

All characters and companies in this game are fictional. Any resemblance to
actual persons, living or dead, to great, world-changing companies, or to actual
events is purely coincidental.

## Flight-by-flight: flow-1 map pass

The two-key movement, thrust, turn speed, cargo tether, and campaign speed cap
are unchanged. This pass emphasizes readable approaches, recovery space, and
different decisions in each flight. Brake stripes and directional chevrons are
guidance, not extra collision geometry. Orbiting stars show their orbital track
and a faint two-second intercept marker. Precision docks show live approach
speed; delivery bays show the crate's speed.

| Flight | Mechanics and challenge |
| --- | --- |
| 01. A little push | Coast through two stars on one burn, then curve up to the third. A one-burn coast and a three-burn finish earn clean-flight feedback. |
| 02. The long way round | Stars after the bends and heading-preparation markers reward anticipating the next arc instead of turning at the wall. |
| 03. Room to brake | An early asteroid crossing is separated from the quiet braking bay. Counter-thrust stripes and a successful-braking cue reinforce the lesson. |
| 04. Actually, some brakes | A gentler off-axis star returns to the docking line. The final funnel and live speed readout support a precise arrival; settling below 45 m/s earns a soft-dock mark. |
| 05. Thread the needle | Broad initial apertures progress into offset 400- and 340-unit gates. The middle star asks for a small correction rather than a deep side trip. |
| 06. Dogleg days | A climb develops into a previewed return gantry. Early braking and the marked return leg matter more than holding maximum thrust. |
| 07. Mind the gap | Sliding obstacles lead to a timed fast route or an always-open lower bypass. Both collect the same third star after rejoining. |
| 08. Turnstile | The initial rotors lead into closer, synchronized extension machinery with recovery space between commitments. |
| 09. Attractive nuisance | Learn gravitational steering before the patrol in the extended orbit. Visible star tracks encourage interception instead of chasing. |
| 10. Orbital etiquette | A shallower orbital star arc leads into a real shutter/bypass choice. The shared star is outside the shutter. |
| 11. Between two worlds | A reduced star excursion supports the opposing-well S-curve. The handoff has a marked recovery/coasting zone. |
| 12. Slingshot express | The inner orbital line leads to a quiet coast and optional timed cut. Racing the salvage rival restores 8% fuel once and earns mastery, never campaign bonus points. |
| 13. Precious cargo | A quiet first tow, a shallow star excursion, broad bends, and a roomy final bay teach attaching, trailing, and settling the crate without traffic pressure. |
| 14. Wide load | Offset initial apertures develop into a cargo chicane. The middle star favors a broad outside line with room for the crate to follow. |
| 15. Handle with flair | An interceptor in an open, bounded arena locks a real approach line before the cargo shutter choice. Its warning remains 1.2 seconds with no homing. |
| 16. Fragile, not timid | Tow past machinery, straighten along a quiet leg, then negotiate the final rotor. Extra staging distance keeps the whole tether clear during the turn. |
| 17. Rush hour | A marked asteroid/debris intersection tests reading two predictable crossing lanes, with open outer space for a wider approach. |
| 18. Heavy traffic | Three staged encounter types replace indiscriminate stacking: gravity and route choice, crossing traffic, then a locked interceptor charge. |
| 19. Signed, sealed, shifted | The delivery switchback is previewed before the turn, with braking guidance on the return and a clear settling approach to the bay. |
| 20. Shift happens | Orbital tow, machinery, recovery, a genuine route choice, delivery, and precision landing form the finale. A flight-specific fuel allowance supports the longer safe route. |
| 21. Down is the long way up | The station is 22% shorter vertically. The descent, sump, coast climb, crow's nest, and alternating star chambers retain distinct landmarks and safe braking space. |
| 22. Coil me maybe | A 20% smaller spiral progresses from long outer legs into staggered middle baffles and tighter inner preparation. A marked cross-coil opening after star one reaches star two without the long outer return. |
| 23. Uncharted shift | A more compact 30-room expedition adds three connecting loops and runway, chicane, turn-bay, recovery, and star-room roles. Required routes include real staggered baffles rather than only empty rooms. Reaching the exit starts [the finale](#finale-the-ride-home): dock with the rocket, ride it to orbit, and land it on the tower in shifting wind. |

Flights **7, 10, 12, 15, 18, and 20** have complete all-star routes on both
branches. Their shutters open for six seconds in a nine-second cycle, with
a closing warning. A required star never forces the timed aperture.

**Endless** draws its four encounter families from seeded shuffled bags, with
mirrored asteroid/gravity layouts, varied rotor spacing and direction, and bonus
pockets above or below the main line. Quiet recovery chunks remain between
encounters; the HUD reports how far the storm is behind.

### Retries, mastery, and records

Maze crashes and **RETRY THIS MAZE** preserve the seed. **NEW MAZE / NEW SEED**
is a separate pause/results action for unranked play; ranked play retains its
published seed. Maze personal bests compare the same seed only, retaining up to
32 seed records. The flight-log summary shows the most recently completed
seed, not a best across unrelated mazes.

Coasting, braking, optional salvage, and settled deliveries can earn persistent
mastery marks on a completed run. They never add campaign score. Original-layout
times, medals, and ghosts are archived in the save rather than compared with
these courses; settings and unlocked flights are retained.

Medal targets in [the level sheet](docs/level-design.csv) are provisional,
checked against deterministic two-button completion runs. Human playtesting is
still needed to calibrate their difficulty.

The revised layouts use the separate **`campaign-flow-v3`** ranked ruleset, with
the same time-only formula. Matching backend manifests must be published before
online tables/submissions for these layouts become available. Nothing here
deploys or changes the live backend; original-board scores are not mixed in.
Regenerate the client metadata, backend-import manifest, and level sheet with:

```sh
godot --headless --path . --script res://tools/update_campaign_manifests.gd
```

### Reviewing the maps

Open **`build/maps/index.html`** for the generated 23-map overview gallery.
Regenerate it using the actual game renderer:

```sh
godot --path . --rendering-method gl_compatibility --script res://tests/render.gd -- --maps-only
```

Run `bash tools/check.sh` for campaign, branch, procedural-seed, record, and
score checks. Run `bash tools/export_web.sh` to rebuild `build/web/index.html`
for browser play over HTTP.


### Campaign hazards

A new encounter type arrives every third flight, then returns in selected
encounters rather than being added to every later map:

| First flight | Hazard | Behavior |
| --- | --- | --- |
| 3 | Drifting asteroids | Move along marked drift lanes |
| 6 | Tumbling debris | Rotating wreckage drifts across a bounded lane |
| 9 | Patrol drones | Repeat a predictable rectangular patrol |
| 12 | Salvage rival | Races for optional salvage that restores 8% fuel once, without changing the campaign time score |
| 15 | Interceptor | Shows a locked attack line for 1.2 seconds, then charges without homing |
| 18 | Staged traffic | Combines gravity, crossing lanes, and a later interceptor; the final flight reprises all five encounter types |
web


### Crash messages

Edit `data/crash_messages.yaml` to change the crash quips. Each condition has a
list of quoted messages. The **first entry is the headline**: it is used for the
first crash of that kind after every launch. Later crashes of the same kind
rotate through the remaining entries without repeating the previous line, and
without changing gameplay randomness. This dependency-free reader supports only top-level keys
and indented lists of single- or double-quoted strings, plus whole-line comments.
Double apostrophes inside single quotes; use `\"` inside double quotes.
Missing/empty conditions fall back to `generic`, then the original flight advice.
Restart the game after editing; rebuild published web exports to include changes.

Repeat collisions with the same obstacle use `repeat_obstacle` from the second
hit onward, replacing `{obstacle}` with its type. History survives automatic and
practice-checkpoint retries, but clears on a new launch; different procedural
seeds are tracked separately. Then priority is fast dock approach (the existing
cowboy line), cargo loss, fuel exhaustion, wreckage/drone collisions, narrow
opening edges, low-speed bumps, sideways drift, high-speed walls, and generic.
Low speed is at most 95 m/s; high-speed walls start at 220 m/s. Sideways means
travel is 60-120 degrees from the nose above 95 m/s. Narrow edges are the tips
of paired walls with an opening 22-160 units wide. Messages remain visible for
4.5 seconds without delaying the existing half-second retry.

### Campaign scoring

A successful campaign finish scores **`max(0, 216001 - completion_ticks)`**,
using the fixed 120 Hz simulation. A one-tick run scores 216,000; a run finishing
at the 30-minute limit scores 1. Finishes beyond that limit score zero and cannot
submit online. No campaign points accumulate before completion. Every faster
eligible run beats every slower run, regardless of optional pickups, fuel, or
number of burns. Required stars, delivery and precision-landing rules are unchanged.
Results show the time score and tick-derived flight time to three decimal places;
the per-track top 10 also shows the corresponding completion time.

### Endless scoring

The streak starts at **1x** and caps at **5x**. Collecting a star adds 0.25x
after awarding its points. Coasting above 100 m/s adds 0.025x per second;
flying with less than 23 units of obstacle clearance above 155 m/s adds
0.45x per second. Thrusting does not reset the streak; crashing does.

| Event | Points |
| --- | --- |
| Ordinary star | `200 × current streak` |
| Endless bonus-pocket star | `600 × current streak` |
| Near miss | `75 × current streak`, at most once every 1.6 seconds |
| New furthest-right progress in Endless | `forward_units × 0.1 × current streak` |

Each star and salvage pickup pays once per attempt. Endless near misses also
require advancing more than 160 units beyond the previous awarded near miss;
backtracking cannot farm them. A thrust activation is one continuous burn,
not each simulation tick.
Scores accumulate with fractional precision. The live HUD shows whole points;
saved Endless scores are rounded to the nearest integer. Campaign omits score
and streak from its live HUD; Endless displays both live.
Only completed, non-practice campaign runs update campaign records.
Endless saves its forward-scoring best when a non-practice run ends in a crash.
