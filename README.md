# SHIFT HAPPENS

**Two keys. One rocket. Zero brakes.**

[**Play in your browser**](https://leereilly.net/shift-happens/) · Desktop keyboard required.

A single-player, amber-CRT vector momentum arcade game made in **Godot 4.7.2**.
Twenty handcrafted flights across five worlds, plus seeded endless survival.
Gameplay graphics, particles, and arcade sounds are generated at runtime; the
title artwork and endless-mode soundtrack are bundled with the game.
No account, network, or backend is required to play.

The original amber CRT style and bloom are restored. **True desktop HDR** is
reserved for thruster jets/exhaust and physical collision sparks/explosion rings.
The ship hull, HUD, scenery, stars, reward effects and title art retain their
original SDR brightness. Effect energy adapts live to the display's HDR headroom,
capped at 4 times reference white by default.
In **ADVANCED CRT CALIBRATION / PHOSPHOR GLOW**, adjust **HDR OUTPUT**,
**HDR PEAK / REFERENCE WHITE**, independent **HDR THRUSTERS / EXHAUST** and
**HDR COLLISION SPARKS** switches, **HDR EFFECT INTENSITY**, the existing
**WARM HIGHLIGHT BOOST / SDR**, and independent bloom controls.
Zero HDR effect intensity disables the extra energy without removing the effects.
High contrast bypasses all CRT/HDR treatment. Existing saves with the previous
upgrade's default bloom return to the old defaults; custom calibration is retained.

HDR requires a supported display and OS configuration: macOS/Metal,
Windows/Direct3D 12, or Linux/Wayland with Vulkan. Standard displays automatically
retain the original SDR output. The standalone browser export uses
Compatibility/WebGL 2 and the same CRT treatment: Godot does not support HDR
display output on the web.

Run `godot --path . --script res://tests/hdr.gd` for floating-point HDR pixel
checks, or add `--rendering-method gl_compatibility` to check the SDR fallback.
The HDR test saves `build/qa/hdr-phosphor.exr` with values above reference white.
The full rendering suite also captures actual collision effects in
`build/qa/hdr-collision.exr`.

## Opening story

Launch opens directly on the main menu. Choose **PLAY CAMPAIGN** to watch the
introduction on first play, then identify your pilot (or play as guest) and
launch the first flight. Watching or skipping the introduction is remembered
in your save; subsequent visits offer **CONTINUE CAMPAIGN**. Starting level 1
always shows the cutscenes, including when continuing a campaign at level 1
or choosing it from the flight log. Retrying a flight does not replay them.
Continuing at later levels skips an already-seen introduction; existing saves
with campaign records or unlocked flights also bypass it at those later levels.
**ENDLESS** launches directly, without story or username entry.
The early-flight controls and braking tutorial remains available even if you skip.

The introduction opens with Starman's roadster floating through a slowly drifting,
softly twinkling starfield. Reduced motion keeps the car and stars still.
A native text counter updates each second, showing calendar years and months,
then days, hours, minutes, and seconds since the roadster's launch.
Next comes the OFUX flying-bubble-car broadcast announcing TESLOP's
upgrades, then Starman's cockpit transmission: "A new update is available!"
A third `starman@roadsterv1` terminal downloads the update from 0% to 100%,
shows installation notes, then confirms thrusters installed, configured, and enabled.
Finally, @anolmusk asks Starman to come home, collect space debris, and return
Starlunk satellites to orbit. Campaign pilot selection follows automatically.
The space introduction and broadcast last eight seconds each, the cockpit transmission nine, and the
installer 26 (including 14 seconds to read the message).
The previous roadster broadcast is removed.
Hold **both Shift keys** for 0.8 seconds to skip to the next cutscene. Release
both before skipping again so one continuous hold cannot skip the whole story.
Press **Esc** to skip the entire introduction and continue to campaign pilot selection.
Choose **REPLAY INTRODUCTION** in the campaign **FLIGHT LOG** to watch it again;
finishing or pressing Esc during a replay returns to that menu without starting a flight.

All captions, headlines, terminal messages, and timestamps are native Godot
text; photograph plates come from the supplied references with baked text removed.
Radio waveforms are drawn by Godot and remain static with reduced motion.
Clocks show current system-local time, updated live (not a fixed Pacific time).
Reduced motion displays the completed installation and mission immediately while retaining
the reading interval. Pilot identification and the old launch animation are
replaced; the story starts as the offline guest Starman. Existing local progress and
personal-best records are unchanged.

## Campaign pilot avatar

Starting a campaign (after its first-play introduction) or selecting a campaign flight prompts for a GitHub
username again. An optional `@` is accepted; the previous handle is prefilled.
Look up the public profile, preview the amber avatar, then start the campaign.
This is not a sign-in or proof of account ownership. No passwords or tokens
are requested, and the handle/avatar stay in the current session only.
Retry failed lookups or choose **PLAY AS GUEST** to continue without a network.
Endless and campaign retries/next flights do not interrupt play with this prompt.

Entering `@elonmusk` (case-insensitive, also accepted without `@`) flashes:
"Big fan, Elon. Hope you like. Don't sue plz."

## Music credit

Endless mode features **[Pondering the Cosmos](https://opengameart.org/content/pondering-the-cosmos)**
by **[Ruskerdax](https://opengameart.org/users/ruskerdax)**, released under
**[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)** on OpenGameArt.org.
The original MP3 is bundled unchanged and loops during endless runs. It respects
music volume, master mute, and pause ducking; returning to the title or launching
the campaign restores the generated cabinet music. Cabinet music pitch tuning
applies only to the generated loop, not this recording.

## Controls

| Physical keys | In flight | In menus |
| --- | --- | --- |
| Left Shift | Rotate counterclockwise | Select next option |
| Right Shift | Rotate clockwise | Confirm selection |
| Both | Thrust forward | — |
| Neither | Coast | — |
| Esc | Open pause menu | Go back one menu level (resume from pause; prompt to exit on main menu) |

Choose **EXIT GAME** or press **Esc** on the main menu to confirm exiting:
**Left Shift = Yes**, **Right Shift = No** (Esc also cancels). Exiting saves
progress and closes the desktop game. In the browser, it shows a saved-progress
message instead; close the tab to leave.

Rotation never redirects existing momentum. To brake, turn around while
coasting, then fire both engines against your velocity. Orange outlined/hatched
surfaces and moving bars are lethal; golden stars and ring-shaped portals are safe.
The first three flights teach one idea at a time: **A little push** offers a
clear thrust-and-coast runway; **The long way round** uses wide, staggered gaps
to teach heading changes; **Room to brake** leaves a long approach before an
offset exit bay. Its drifting asteroids introduce watching moving hazards.
Coaching follows actual motion and resets on retries, including practice
checkpoints. Either turning direction works; braking is recognized only after
sustained powered slowing against your travel, not low speed or drag.
These lessons never gate the exit.
Flight four is the first mandatory precision landing, inside a braking bay.

The opening stars reinforce the lesson routes. Later campaign stars take
deliberate detours or demanding lines; no exit requires collecting them. World
finales emphasize a precision bay, a timed rotating-bar sequence, an inner
gravity slingshot versus an outer orbit, cargo threading/delivery, then all
those skills together. Five independent targets appear in the flight log
and results: finish, all stars, par time, at least 90% fuel (with cargo
delivered where applicable), and a level-specific burn limit. `+` marks a
satisfied target.
Targets accumulate across separate successful attempts. Practice, unfinished
attempts and endless runs cannot earn campaign mastery or unlocks.
Existing v1 saves and fastest-flight ghosts are retained; legacy records
only contribute achievements their stored statistics can prove.
The quieter campaign HUD groups flight identity, time and stars above fuel,
speed, contextual coaching and compact Shift-key indicators; off-screen
navigation cues remain, but gameplay has no minimap. Scores, streaks and traveled distance stay in Endless,
with its course seed and scoring notices. Campaign pickup notices
omit points and multipliers; mastery remains in the flight log and results.
Gameplay suppresses simulated title-art burn-in for readability without
changing saved CRT preferences; other screens retain the selected treatment.
Fastest-flight ghosts saved before the opening courses changed are retained,
but their old paths may no longer fit the first three flights.

### Progression sandbox

Flights 5–20 now extend into larger, authored courses: staggered bulkheads,
climbs, switchbacks, orbital curves, cargo chicanes, and longer world finales.
Recovery stretches separate challenges. Optional timed-shutter shortcuts put
a star on the demanding line, with an always-open lower bypass for completion.
Shutters display their countdown, warn before closing, and collide with both
ship and cargo. Later flights also include predictable asteroid crossings.
The first four lessons, flight IDs, unlocks, and existing records are unchanged;
old ghosts remain available but no longer follow the full expanded courses.

The experiments are grouped by flight number in `scripts/campaign_expansion.gd`.
Remove an entry from `COURSES` to restore that flight's original layout, or
tweak its relative waypoints, gates, obstacles, shutter, and par independently.
Course pars are provisional targets, not measured typical completion times.
Practice adds recovery checkpoints and restores encounter timing on respawn;
normal campaign attempts still restart from launch.

### Campaign hazards

A new encounter type arrives every third flight, then returns in later flights:

| First flight | Hazard | Behavior |
| --- | --- | --- |
| 3 | Drifting asteroids | Move along marked drift lanes |
| 6 | Tumbling debris | Rotating wreckage drifts across a bounded lane |
| 9 | Patrol drones | Repeat a predictable rectangular patrol |
| 12 | Salvage rival | Races for a separate, optional 400-point salvage pickup |
| 15 | Interceptor | Shows a locked attack line for 1.2 seconds, then charges without homing |
| 18 | Mixed traffic | Combines all five established encounter types |

Milestone flights explain the new hazard before you start moving. Existing
encounters retain their original placements; recurring encounters occupy spaced
side lanes, while the expanded late courses add deliberate crossings.
Completion and all-star routes remain viable, including while towing cargo. Hazards are lethal
to the rocket and cargo; their movement and collision state pause together.
Interceptors cool down between charges. The salvage rival gives you a head
start after approaching its lane; losing that race never removes campaign stars
or blocks the exit. Salvage can only be awarded once per attempt, and practice
checkpoints restore its state alongside the hazards. Endless retains
its existing seeded encounters.

Ordinary exits accept any speed. Dashed delivery bays and precision landing
portals require **less than 95 m/s**. Fly within a crate's tractor radius to
attach its physical tether; deliver the crate intact to unlock the exit.
Cargo can hit obstacles independently of the rocket.

Fuel resets on every campaign attempt. Rotation and coasting are free. Empty
fuel allows a five-second final coast before automatically retrying. Crashes
produce a short hit-stop and explosion, then restart in approximately half a
second. Endless survival has unlimited fuel, but an advancing storm prevents
standing still. Its speed, corridor difficulty, and hazards increase over time.
Crashes give specific, nonblocking advice for excessive impact speed, ordinary
collisions, lost cargo, fuel exhaustion or the storm; it remains visible after
the fast campaign restart.

Endless alternates seeded slalom gates, rotating bars, asteroid fields and
gravity sections with genuinely open recovery stretches. Generous transitions
allow steering without impossible lateral jumps. Optional bonus
pockets offer triple-value (600-point) stars with a safe bypass and rejoin;
each pickup pays only once. Distance score only advances when crossing a new
furthest-right position: vertical travel, backtracking and revisits still
count as traveled distance, but cannot farm forward score or near-miss bonuses.
Speed progression likewise uses forward territory, not loops.
**FORWARD BEST** uses this scoring baseline; the old **LEGACY** best is retained
separately rather than compared against incompatible scores.

The course seed is displayed on the endless HUD and results.
**RETRY SAME COURSE** keeps the entire course seed;
**NEW COURSE / NORMAL** starts a fresh normal run.
All these menus remain usable with just the two Shift keys.
Endless pillars are drawn as Starlink-inspired satellites with gridded solar
arrays, central buses, and small antenna dishes; campaign pillars retain their
original appearance.

Mouse interaction is available for menus and the in-flight pause button.
Switching tabs or losing window focus clears both keys and pauses safely.
Resume with the Shift-only menu. Browser input uses `KeyboardEvent.code`
(`ShiftLeft` / `ShiftRight`); native input uses physical key location.
Disable your operating system's Sticky Keys shortcut if it interferes.
A desktop keyboard with two independently detectable Shift keys is required;
touch-only devices are not supported.

## Play locally

Install the standard **Godot 4.7.2** editor (not the .NET edition). Import
`project.godot`, then press the editor's Run Project button, or:

```sh
godot --path .
```

The original `prompt.txt` specifies a TypeScript/Canvas stack. The agreed
implementation intentionally replaces that with one native Godot/GDScript
project and a Godot web export, not a second JavaScript implementation.
There is no `npm install` step.

## Record gameplay media

With Godot, Python 3.9+, Pillow (with WebP support), and FFmpeg/ffprobe
(H.264/libx264 and AAC encoding) installed, run (assets are imported automatically):

```sh
python3 tools/record_media.py
```

This creates `build/media/shift-happens-launch.mp4`: a 1280x800, 30 FPS
recording with actual game audio. It opens with a brief initialization card,
explicitly replays the floating-roadster introduction, news, and Starman's TESLOP update,
selects **ENDLESS** using
the Shift menu controls, and survives for **15 seconds**. No network access is
required. Use `--seconds 10` through `--seconds 20` or `--output DIRECTORY` to
customize the take.

It also creates `build/media/shift-happens-orbit.webp`: an eight-second, 60 FPS,
infinitely looping, camera-locked shot around the gravity-well asteroid from
**Orbital etiquette**. This is a separately staged campaign take, not endless
mode: the ship starts with orbital velocity, then the same two-key autopilot
flies with real gravity, fuel, and collisions. The HUD is hidden for this shot.
A short dissolve between matching orbital phases closes the loop without
reversing playback or pausing at the boundary. Encoding automatically reduces
quality/resolution if necessary to stay **below 10 MB**.

The third output, `build/media/shift-happens-scroll.webp`, is an eight-second,
60 FPS landscape loop of rightward flight, weaving through staggered gates,
asteroids, and moving hazards. Its capture-only course repeats every 1,920
world units so obstacles line up across the loop; the ship is flown with real
two-key physics, fuel, and collisions. The camera follows the flight, and the
HUD/radar are hidden. This is a staged repeating course, not a recording of a
random endless seed. Like the orbital loop, it stays below 10 MB and closes
with a short overlap rather than reversed playback.

Generate just this additional loop, without GitHub requests or replacing the
existing MP4 and orbital WebP:

```sh
python3 tools/record_media.py --scroll-only
```

All captures use **fresh default CRT/glitch and audio settings**, including
scanlines, glow, afterimages, noise, jitter, and tearing. The tool uses isolated
temporary saves, never your progress or preferences; only the offline capture
ignores desktop focus changes. It checks the seeded flight plans before
rendering and compares the captured runs against them. `media.json` records
survival, settings, sizes, and music credit; `orbit-seam.png` shows the loop join.
`scroll-media.json` records the scrolling take; `scroll-preview.png` shows four
points along its flight.
Intermediate movies and frame sequences are removed automatically. Generated
media stays in the ignored `build/` directory.

Check flight plans without rendering or contacting GitHub:

```sh
python3 tools/record_media.py --plan-only
python3 -m unittest discover -s tests -p 'test_record_media.py'
```

## Standalone web export

Install the matching Web export templates through Godot's template manager,
or use the included Python 3.9+ standard-library helper. It retrieves only the
two official single-threaded Web templates instead of downloading every platform.

```sh
python3 tools/install_web_templates.py
bash tools/check.sh
bash tools/export_web.sh
python3 -m http.server 8765 --directory build/web
```

Open <http://localhost:8765>. Serve the **whole** `build/web` directory over
HTTP(S), not `file://`. The WebGL 2 Compatibility export is single-threaded:
**no COOP/COEP headers, SharedArrayBuffer, CDN, or third-party assets are needed**.
It works from a GitHub Pages project subdirectory. Audio starts only after an
interaction. The loading shell reports unsupported features and launch errors.

## Campaign and records

1. **Learning to Shift** — thrust, turning, coasting, and counter-thrust landings.
2. **Tight Squeeze** — constrictions, doglegs, moving gates, and rotating barriers.
3. **Gravity Sucks** — planetary attraction, orbital lines, and slingshot routes.
4. **Special Delivery** — automatic pickup, trailing cargo, and gentle delivery.
5. **Shift Gets Real** — combined hazards and the final precision delivery.

Stars, close calls, and controlled coasting build a **SHIFT STREAK** up to 5x.
Gold requires beating the level's par with at least two stars; silver allows
up to 1.65x par; every successful flight earns at least bronze. Completing with
90% fuel earns the additional **NO SHIFT GIVEN** efficiency award.

### Scoring

The streak starts at **1x** and caps at **5x**. Collecting a star adds 0.25x
after awarding its points. Coasting above 100 m/s adds 0.025x per second;
flying with less than 23 units of obstacle clearance above 155 m/s adds
0.45x per second. Thrusting does not reset the streak; crashing does.

| Event | Points |
| --- | --- |
| Ordinary star | `200 × current streak` |
| Endless bonus-pocket star | `600 × current streak` |
| Near miss | `75 × current streak`, at most once every 1.6 seconds |
| Cargo delivered | 800, without a multiplier |
| Campaign rival salvage | 400, without a multiplier |
| Successful campaign finish | `max(0, 2 × par_seconds − flight_seconds) × 35`, plus `remaining_fuel_percent × 15`, plus `300 / max(1, thrust_activations)` |
| New furthest-right progress in Endless | `forward_units × 0.1 × current streak` |

Each star and salvage pickup pays once per attempt. Endless near misses also
require advancing more than 160 units beyond the previous awarded near miss;
backtracking cannot farm them. A thrust activation is one continuous burn,
not each simulation tick. Finish bonuses are not multiplied by the streak.
Scores accumulate with fractional precision. The live HUD shows whole points;
saved scores are rounded to the nearest integer. Campaign scores are saved, but omitted from its HUD and results in
favor of the five mastery targets; Endless displays score and streak live.
Only completed, non-practice campaign runs update campaign records.
Endless saves its forward-scoring best when a non-practice run ends in a crash.

### Local records and ghost ships

The versioned save retains unlocked flights, best time, highest score, fewest
thrust activations, best star count, best medal, efficiency award, total deaths,
total distance, endless high score, settings, and a compact 20 Hz positional
replay for each of **two local ghost ships per campaign level** (adaptively
sampled for unusually long attempts):

| Ghost | Qualifying run | Appearance |
| --- | --- | --- |
| **FASTEST** | Fastest successful finish, with any number of stars | Small pale ship outline, label above |
| **ALL STARS** | Fastest successful finish collecting every star in that attempt | Larger gold/reward-colored outline with a surrounding ring, label below |

Both replay together against your flight clock, have no collisions, and disappear
when their recorded paths end. Shape and label placement distinguish them even
in monochrome themes or when one run holds both records. **PERSONAL-BEST GHOSTS**
in Settings toggles both. No ghost is recorded for practice, failed flights or
Endless. A faster star-skipping run cannot erase the all-stars ghost; a slower
all-stars run cannot erase the fastest ghost. Equal times keep the existing run.
Legacy saves retain their fastest ghost. Their independent best time and star
count cannot prove an all-stars replay, so the second ghost starts with your
next successful all-stars run.

Records are independent: a slower high-scoring run never erases a faster ghost.
Native saves live in Godot's `user://` application
data directory; web saves use browser-local IndexedDB through Godot's persistent
filesystem. Clearing site data removes them; records do not sync across devices.
Invalid saves are preserved and surfaced instead of silently overwritten.

Settings provide independent music/effects volume, mute, reduced motion/flash,
adjustable shake, high contrast, ghosts, and practice mode. Hazard patterns and
shapes supplement color. Open **SETTINGS / AUDIO + CRT** on the main screen or
Settings from pause for the original burn-in, scanline, motion-blur and curvature
intensities, plus **ADVANCED CRT CALIBRATION**. Ten calibration pages independently
control glass geometry, alignment, bezel/reflections, highlight glow, temporal
phosphor persistence, permanent burn-in, scanlines, row jitter/tearing, vertical
hold, and signal ghosts/noise. Select a value to cycle it, using either the mouse
or the two Shift keys. Controls scroll into view with focus; preferences save
automatically and take effect when returning to the flight/title display.
Settings and calibration are deliberately **unfiltered**.

The default **Default Amber** preserves warm amber hues with brighter phosphor.
Cycle **Settings → COLOR SCHEME** with Left Shift / Right Shift or the mouse to
select Green Terminal, Arctic Radar, Synthwave Sunset, Lunar Monochrome,
Martian Dust, Deep-Sea Sonar, Ultraviolet, Solar Flare, Bubblegum Arcade, or
Electric Blueprint. Selection applies immediately to menus and flight, is saved
automatically, and keeps hazards and rewards distinct without changing their shapes.
Old saves without a scheme use Default Amber. Photos and title art retain their colors.
Afterglow retains actual previous-frame highlights, including moving ships,
stars and camera-scrolled obstacles. Nominal persistence duration is the time
to decay to 1% brightness at decay rate 1; trail intensity and the brightness cap
are independent. Disable persistence to stop the feedback passes entirely.
Burn-in is simulated artwork, **not physical monitor damage**: choose the logo
texture, a navigation grid or old instruments, with independent positioning and
softness. Code can supply a different `Texture2D` through
`CRTDisplay.set_burn_texture()`. A zero intensity disables an individual
shadow/tint, and the larger effect families also have explicit on/off controls.

High contrast bypasses **all** CRT effects. Reduced motion disables persistence,
motion blur, rolling bands, noise animation, jitter, tearing, drift and hold
instability without erasing preferences. Menus freeze dynamic interference for
reliable pointer targeting. Pause, screen changes, retries, calibration changes
and window resizing invalidate temporal history so old screens do not linger.
**Practice** opens every level, gives unlimited fuel,
and restores marked checkpoints, including cargo and collected-star state.
Practice flights never unlock campaign progress or set records.

## Arcade sound engine

Open **Settings → AUDIO / ARCADE SOUND ENGINE**. The mixer controls master,
effects, music, thrusters, UI, stereo separation and individual thruster pan.
Speaker settings select **CLEAN VECTOR**, **CLASSIC ARCADE** (default), or
**BROKEN SPEAKER**, plus independent saturation, bitcrusher, bandwidth, hiss,
60 Hz hum, crackle and CRT/audio synchronization. Presets change cabinet
character, not your master volume or individual sound tuning.

The **Sound Library** has preview and tuning buttons for every named effect.
Each sound has its own enable switch, volume, pitch and duration multiplier;
for continuous sounds, duration changes the cached loop length. Thruster and
music previews stop after approximately one second. Previews honor mute,
category volume and per-sound enable switches. All audio pages are unfiltered,
work with mouse or the two Shift keys, and save through the existing validated
`user://shift-happens-v1.json` system. Older saves retain their music/effects
levels and receive the new Classic Arcade defaults.

The generator combines sine, PolyBLEP square/saw, band-limited harmonic triangle,
seeded white/low-pass-filtered noise, exponential frequency sweeps, note sequences,
pitch modulation and smooth envelopes. It soft-clips to conservative 16-bit mono
PCM headroom. Notes and one-shots have short attack/release ramps; continuous
buffers use a 25 ms raised-cosine overlap crossfade. Quality selects 16, 24
(default), or 48 kHz synthesis. The low rate is an intentional retro reduction;
oscillator frequency/harmonics remain below the synthesis Nyquist limit.

PCM is generated once and cached. Only a changed duration regenerates its sound;
changing quality rebuilds the cache. Mixer/preset changes use native Godot bus
effects without regenerating buffers. Separate left/right loops run silently
until activated, then use exponential gain ramps, speed-responsive pitch/drive,
subtle stereo placement and constant-power dual-engine normalization. There is
no per-frame PCM synthesis or generator-buffer underrun risk.

| Game event | Sound behavior |
| --- | --- |
| Left / right Shift in flight | Corresponding independent thruster; both keys run both loops. Existing turn/thrust physics are unchanged. |
| Hull/cargo collision | Impact speed selects small/medium/heavy impact and adjusts gain, pitch and resulting duration; destruction adds a descending noise explosion. A 120 ms contact cooldown prevents chatter. |
| Star collected | Three-note rising arpeggio; pickups less than 1.3 seconds apart rise by semitones, capped at seven steps. |
| Launch / retry / checkpoint | Start motif / checkpoint confirmation. Combo and low-fuel state reset per attempt. |
| Level complete / new record | Completion fanfare / extended high-score sequence. |
| Fuel below 20% | One warning per attempt; practice/endless do not warn. |
| Fuel exhausted / storm death | Failed-attempt descending tones. |
| Cargo attach / delivery / near pass | Individual tractor, delivery and close-pass cues. |
| Menu movement / confirmation | Distinct navigation tick and selection chirp, without double-triggering Shift confirmation. |
| Pause / focus loss / resume | Pause/resume cues, engines fade out, gameplay voices fade, music ducks; UI and previews remain available. |
| First interaction / return to deck / native window close | CRT power-on/off; native close allows the power-off tail to finish before quitting. |
| Horizontal CRT tear | One controller event drives the image displacement and a tiny speaker crackle, gated by the sync/crackle preferences. |
| Heavy crash | Brief shared audio saturation and image instability; visual disruption respects reduced motion and high contrast. |

The game has no fuel pickups or nonlethal scraping physics. Their complete sounds
are available in the library and through `play_event("fuel")` /
`play_event("scrape")`; this does not introduce new gameplay mechanics.

The cabinet owns a namespaced bus tree with separate SFX/UI/music/thruster/speaker
levels, per-engine panning, high/low-pass speaker filters, saturation, lo-fi
bit-depth reduction, compression and a final -1 dB limiter. A fixed twelve-voice
pool drops excess low-priority triggers and fades low-priority voices before
replacing them with important warnings/records. Hiss/hum are quiet cached loops;
crackle uses a reproducible scheduler and a cooldown. Web audio unlocks on the
first interaction to respect browser autoplay restrictions.

## Architecture

| File | Responsibility |
| --- | --- |
| `scripts/flight.gd` | Renderer-independent fixed-step simulation, collision substeps, gravity, cargo constraint, scoring, checkpoints, seeded endless generation |
| `scripts/levels.gd` | Twenty authored level dictionaries, primitives, route guides, and par times |
| `scripts/hazards.gd` | Campaign hazard progression, safe encounter lanes, deterministic movement, drone states, swept collision and optional salvage |
| `scripts/main.gd` | Physical keyboard bridge, screen flow, tutorial, camera, procedural vector drawing, effects, and event orchestration |
| `scripts/interface.gd` | Anchored/container-based native Controls, two-key focus navigation, event-fed HUD, settings and results |
| `scripts/github_pilot.gd` | Bounded public GitHub lookup, session-only pilot identity/score eligibility, avatar loading and amber conversion |
| `scripts/startup.gd` | Skippable campaign introduction, drifting roadster, broadcasts and accessibility-aware simulated terminal update |
| `scripts/crt_display.gd` | Central CRT controller, render-target sizing, feedback scheduling, accessibility overrides and geometry-aware pointer forwarding |
| `scripts/crt_profile.gd` | Calibration metadata, defaults, ranges, save validation and frame-rate-independent phosphor decay |
| `scripts/crt.gdshader` | HDR-aware fullscreen pass with a Compatibility/WebGL 2 fallback, divided into geometry, signal, glow, burn-in, scanline and glass functions |
| `scripts/crt_history.gdshader` | Highlight-only, peak-hold phosphor feedback with bounded brightness |
| `scripts/synth.gd` | Cached sound bank, native bus/DSP tree, independent engines, voice budget, combos/cooldowns and audio lifecycle |
| `scripts/sound_generator.gd` | Reusable deterministic PCM synthesis, band-limited oscillators, envelopes, filtered noise and loop crossfades |
| `scripts/audio_profile.gd` | Sound patches, cabinet presets, per-sound settings metadata, defaults and validation |
| `scripts/progress.gd` | Validated versioned JSON, atomic save replacement, independent records, and compact ghosts |
| `web/shell.html` | Self-contained, high-DPI browser launch shell and feature/error handling |

Physics runs at **120 Hz**, with render interpolation and exponential camera
smoothing. Movement is kinematic math rather than a nondeterministic rigid-body
rocket. Collision uses a separate 11-unit hull circle and movement subdivisions
no longer than 3 units; the 13-unit cargo uses a damped unilateral tether.
Rendering and particles cannot change physical state. Endless generation owns
its seeded RNG, preserves an open corridor, and trims obstacles behind the
player; it does not accumulate replay frames indefinitely.

The display uses Godot **4.7.2's Mobile renderer** on desktop, with explicit
Compatibility overrides for web exports. `scenes/main.tscn` renders the game and HUD **once** into the
source `SubViewport`; one fullscreen shader presents it. Persistence uses two
half-resolution ping-pong targets, with only the writer rendering each frame.
The reader's old texture dependency is detached before each swap, preventing a
render-target cycle. History is accumulated **before** glass/noise/scanline effects,
so CRT artifacts are not recursively amplified. Exponential decay uses elapsed
render time, not a fixed per-frame multiplier, and peak hold avoids stationary
HUD brightness buildup. Desktop source/history buffers use HDR 2D; shader
boundaries convert between linear viewport textures and the authored sRGB CRT
response. A separate transparent viewport draws only thruster and collision
coverage, sharing the original jet/particle geometry and camera transform. The
final pass expands only those masked pixels to the window's current HDR headroom,
excluding the instrument area. The mask is disabled outside flight, on
Compatibility, or when HDR effects are off; no scene-wide HDR boost remains.
Sub-LSB dithering prevents slow-decaying
8-bit web feedback from getting stuck above black. Highlight glow uses twelve bounded taps; analog ghosts
are capped at three samples. No screen mipmap chain, scene rerender, CPU texture
readback or per-frame resource allocation is needed during normal play.

Resize updates the source and history textures while retaining the game's
1440x900 logical coordinate system. Pointer events use the same static geometry,
alignment and aspect-correct rotation as the display shader. Window focus safety
and physical Shift handling still belong to the game.

### Adding a level

Add a dictionary in `Campaign.all()` using `_base()` and the existing primitive
helpers. Coordinates are world units, with zero angle pointing right.
Set `bounds`, `start`, `exit`, `par`, three `stars`, and an intentional `route`.
Add rectangles to `walls`, circles to `circles`, `_slide()` / `_bar()` movers,
and `_well()` gravity fields. Add `cargo` plus `delivery` to gate an exit behind
a delivery; set `precision = true` for a speed-limited landing. Practice
checkpoints are a list of safe positions. Keep clearance for **both** hull and
trailing cargo, and preserve enough braking room for momentum plus a 180° turn.

`route` is only a QA guide: it is not steering assistance, an autopilot, or a
restriction on the player. Free-flight alternate lines around structures trade
time against stars and safety. The test-only pilot follows these guides through
the real two-bit input API and then replays the recorded inputs independently.
Update the campaign count/progression UI if extending beyond the designed 20.

## Checks

```sh
bash tools/check.sh
```

The dependency-free headless runner exits nonzero on failure. It checks
independent/simultaneous Shift handling and release order, momentum/braking,
fuel exhaustion, collision tunneling, gravity, moving-bar geometry, cargo
pickup/delivery/destruction, locked and precision exits, checkpoints,
save round-trips, record/ghost retention, malformed saves, endless fairness
across seeds, focus-loss safety, and **two-button completion plus deterministic
input replay for every campaign flight**. Generated QA traces stay in ignored
`build/qa`. Import caches and compiled web output are not part of `main`.

For actual GL shader/feedback verification on a machine with a display:

```sh
godot --path . --rendering-method gl_compatibility --script res://tests/render.gd
```

This checks source capture, visible afterglow, decay, brightness limiting, history
invalidation, geometry/pointer agreement, resizing and unfiltered settings.
It writes title, flight and calibration screenshots to ignored `build/qa`.
The regular headless suite also covers legacy preference migration, calibration
ranges, feedback scheduling, accessibility and frame-rate-independent decay.

For actual native mixer verification with a working audio output:

```sh
godot --path . --script res://tests/audio.gd
```

This captures **only the cabinet's own output bus**, not a microphone. It checks
audible engine/pickup output, stereo independence, silent release tails and
limiter headroom under overlapping Broken Speaker crashes. Dry synthesized
audition WAVs are written to ignored `build/qa/audio`. The headless suite checks
PCM determinism and boundaries, independent engines, normalization, caching,
star combos, collision cooldowns, voice pressure, preview expiry, preferences
and CRT/audio event synchronization.

## GitHub Pages deployment

`main` holds the private Godot source; **`gh-pages` contains only the exported
standalone web game**, with `.nojekyll`. Publishing never force-pushes.

The GitHub Actions workflow checks the game, installs pinned official Godot
tools/templates, exports a downloadable artifact, and updates `gh-pages` on
pushes to `main`. Pull requests run checks/builds without publishing.
Repository-token pushes explicitly request a Pages rebuild, so automatic
updates do not depend on a workflow-triggering push.
Configure Pages to **Deploy from a branch → gh-pages → / (root)**.

For eligible accounts, a private repository can host the public Pages game
directly. If the account cannot use private-repository Pages, set repository
variable **`PAGES_REPOSITORY`** to the separate public **build-only** repository
(`owner/repository`), and repository secret **`PAGES_DEPLOY_KEY`** to an SSH
private key whose matching write-enabled deploy key belongs only to that
build repository. Source checkout uses the normal repository token; the deploy
key cannot read or modify the private source repository.

Manual publishing after export:

```sh
bash tools/publish_web.sh owner/repository
```

This uses your existing `gh` authentication. Publishing a game necessarily
distributes its compiled code/data; a private source repository is not DRM.
