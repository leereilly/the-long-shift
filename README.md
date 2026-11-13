# SHIFT HAPPENS

**Two keys. One rocket. Zero brakes.**

[**Play in your browser**](https://leereilly.net/shift-happens/) · Desktop keyboard required.

A single-player, amber-CRT vector momentum arcade game made in **Godot 4.7.2**.
Twenty-two handcrafted flights and a procedural expedition across five worlds,
plus seeded endless survival.
Gameplay graphics, particles, and arcade sounds are generated at runtime; the
title artwork and endless-mode soundtrack are bundled with the game.
No account, network, or backend is required to play.

The start screen shows **VERSION &lt;short Git SHA&gt;** in the bottom-left
corner. Editor runs read the current checkout; desktop and web exports embed
the revision automatically at build time, with no Git or network needed to play.

## Source repository

Generated builds, release packages, QA captures, and recorded videos belong in
ignored `build/`, `dist/`, or `exports/` directories. Godot's `.godot/` import
cache, NES ROMs, and the generated `shift-happens-starter-skills.zip` are also
ignored. Build the NES ROM with `make -C NES`; regenerate the skills archive with
`python3 tools/package_studio_skills.py`. Publish downloadable builds as GitHub
Release assets rather than committing them to the source repository.

The soundtrack in `assets/audio/` and the images in `marketing/` remain tracked
intentionally. The largest source file is the roughly 12 MB soundtrack; the
marketing kit is roughly 28 MB in total.

## Marketing

The [marketing kit](marketing/README.md) includes transparent static and looping
thruster logos, itch.io covers and banner, a seamless animated starfield, five
real gameplay screenshots with 4K-width masters, a 1200x630 social card, and
recommended itch.io theme colors and fonts. Reusable generators and asset
validation commands are documented alongside the image gallery.

## Online campaign scores

Rebuilt clients load the time-only top 10 for all 23 campaign tracks at startup. The
production API is `https://shift-happens-scores.githubstatus.workers.dev`;
staging uses `https://shift-happens-scores-staging.githubstatus.workers.dev`.
These addresses are configured in `project.godot`. Configured does not mean
deployed: the backend still needs migrations, CORS, secrets, rate-limit bindings,
and release approval. Offline play always remains available.

**Unverified community scores. Names are not authenticated.**

After **10 seconds of inactivity on the main menu**, the cabinet cycles through
one full-screen top-10 leaderboard per campaign flight, **10 seconds per screen**.
Rankings show usernames, amber GitHub avatars when available, and scores; names
without a matching profile use initials instead. Avatars are cosmetic, not proof
of identity. Left/right arrows or Left/Right Shift browse backward/forward,
wrapping across all 23 flights and restarting the screen timer. Any other key
(or a mouse click) returns to the main menu without activating an option.
Settings, pilot entry, and gameplay are never interrupted; unfocused windows
pause the idle timer. Offline, loading, empty, and unavailable boards are labeled.

At campaign pilot selection, enter a 3-24-character ASCII name (letters/digits,
`_` or `-`, starting with a letter/digit; administrative names are reserved).
Use **USE NAME WITHOUT GITHUB LOOKUP**, or optionally look up the avatar and
start normally. Anyone may use any eligible name; GitHub lookup is not sign-in.
Guest play sends no scores. The prompt explains that online names/scores are public.

Campaign uses the new **`campaign-time-v2`** ruleset: **score = 216,001 minus
completion ticks**. At 120 Hz, finishing one second sooner earns 120 more points.
All maps use the same formula; stars, close calls, fuel, thrust count, salvage,
and delivery never add campaign points. Required stars and cargo still gate
completion, and fuel/efficiency/mastery awards remain separate achievements.
Equal-tick runs tie on score; online ties retain the existing first-achieved,
then username ordering, not a fuel bonus.

Only a completed, non-practice campaign run collecting every star qualifies.
Endless is never submitted. A run must use the reviewed layout and 120 Hz
simulation, with a 30-minute cap. The payload derives its score from the current run's ticks
and exact ticks, never merged local records. The relevant top 10 is refreshed
before submission: an empty slot qualifies, otherwise the score must strictly
beat tenth place. If that lookup fails, the game reports the failure and attempts
submission for server validation anyway. This filter is not anti-cheat protection.

Identified online non-practice **Uncharted shift** runs use fixed seed **0**,
including manual and crash retries. Guests, offline runs, and practice keep the
original random-maze behavior. Results distinguish fixed ranked mazes from local
records spanning different mazes.

Results show online status and **TOP 10 / THIS TRACK**. Temporary submission
failures retry up to three times with backoff, then offer manual retry when
allowed. Every retry preserves the exact JSON body and UUIDv4 idempotency key.
Pending requests are session-only, with at most eight retained; quitting does not
save an upload queue. API rejection never prevents local play or record saving.

Environment selection does not require changing source:

```sh
godot --path . -- --scores-environment=staging
godot --path . -- --scores-environment=offline
```

Browser equivalents are `?scores=staging` and `?scores=offline` on the game URL.
Production is the default. The API URL cannot be replaced through a query string.
Older published exports must be rebuilt to include this integration.

The backend's `tools/review-campaign.mjs` generates its enabled TypeScript
definitions, the new additive `0003_campaign_time_v2.sql`, and this game's
`scripts/score_boards.gd` together. The generated GDScript is excluded from its own
source fingerprint. Do not hand-edit these copies or rewrite applied migrations.
The migration closes v1 submissions while preserving legacy rows and opens empty
v2 boards. Deploy the reviewed backend and apply this migration before publishing
the rebuilt client; this source change does not deploy either service. Old mixed
scores are not converted into time scores or included in the new rankings.
Run `godot --headless --path . --script res://tests/scores.gd` for offline protocol,
top-10 filtering, retry, and ranked-seed integration checks.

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
thrust-and-coast runway, then an offset third star and exit above the first two;
**The long way round** uses wide, staggered gaps
to teach heading changes; **Room to brake** leaves a long approach before an
offset exit bay. Its drifting asteroids introduce watching moving hazards.
Coaching follows actual motion and resets on retries, including practice
checkpoints. Either turning direction works; braking is recognized only after
sustained powered slowing against your travel, not low speed or drag.
These lessons never gate the exit.
Flight four is the first mandatory precision landing, inside a braking bay.

The opening stars reinforce the lesson routes. **Every campaign exit requires
all three stars**, including in practice mode. Cargo delivery and precision
landing speed requirements still apply. Locked exits show the star count;
navigation points toward uncollected stars once cargo duties are complete.
Later campaign stars take deliberate detours or demanding lines. World
finales emphasize a precision bay, a timed rotating-bar sequence, an inner
gravity slingshot versus an outer orbit, cargo threading/delivery, then all
those skills together. Five targets appear in the
results: finish, all stars, par time, at least 90% fuel (with cargo
delivered where applicable), and a level-specific burn limit. `+` marks a
satisfied target.
Targets accumulate across separate successful attempts. Practice, unfinished
attempts and endless runs cannot earn campaign mastery or unlocks.
**Flight 1 starts unlocked; bronze or better unlocks the next flight.**
The other 22 flights start locked, including in practice. A slower successful
finish saves its records but earns **NO MEDAL** and leaves Next Flight locked.
Existing earned unlocks, records, and all-stars ghosts are retained.
On the main title menu, type **Up Up Down Down Left Right Left Right B A**
to permanently unlock all maps. The override survives restarts without awarding
medals or changing the earned Continue Campaign pointer; partial codes reset
when leaving the title or losing focus. All 23 mission cards fit in a four-column grid without
scrolling. A glowing **ENDLESS MODE** tile fills the bottom-right slot and
launches survival directly; Shift-key navigation includes it before Replay
Introduction and Back. Mastery and the Continue Campaign progression pointer
still save normally.
Existing v1 saves and all-stars ghosts are retained; legacy records
only contribute achievements their stored statistics can prove.
The quieter campaign HUD groups flight identity, time and stars above fuel,
speed, contextual coaching and compact Shift-key indicators; off-screen
navigation cues remain, but gameplay has no minimap. Scores, streaks and traveled distance stay in Endless,
with its course seed and scoring notices. Campaign pickup notices
omit points and multipliers; mastery remains in results. Flight-log cards show
only the flight name and locked/ready status or saved medal/best time; the compact
mastery row and its legend have been removed.
Hover a card for medal targets. Campaign HUDs show the current flight's gold,
silver, and bronze deadlines, including seed-specific procedural targets.
Gameplay suppresses simulated title-art burn-in for readability without
changing saved CRT preferences; other screens retain the selected treatment.
All-stars ghosts saved before the opening courses changed are retained,
but their old paths may no longer fit the first three flights.

### Progression sandbox

Flights 5–20 now extend into larger, authored courses: staggered bulkheads,
climbs, switchbacks, orbital curves, cargo chicanes, and longer world finales.
Recovery stretches separate challenges. Timed-shutter passages put
a required star on the demanding line, with an always-open lower lane for
staging or returning. Recovery/coast and shortcut/timed section banners are
removed across maps; the actual shutter countdowns and warning colors remain.
Shutters display their countdown, warn before closing, and collide with both
ship and cargo. Later flights also include predictable asteroid crossings.
Flight IDs and existing records are unchanged;
old all-stars ghosts remain available but no longer follow the full expanded courses.

The experiments are grouped by flight number in `scripts/campaign_expansion.gd`.
Remove an entry from `COURSES` to restore that flight's original layout, or
tweak its relative waypoints, gates, obstacles, and shutter independently.
Final medal targets and gold pars come from measured three-star routes in
`scripts/levels.gd`, after the expanded geometry has been applied.
Practice adds recovery checkpoints and restores encounter timing on respawn;
normal campaign attempts still restart from launch.

Flight 21, **Down is the long way up**, adds a VVVVVV-inspired, 3,900 by 6,000
station instead of another horizontal runway. Coast down a deep left shaft,
brake in the sump, climb the right shaft, then descend through interconnected
rooms with alternating doorways and required star alcoves. Named room signs
guide the route; practice checkpoints break up the expedition. Up/down travel
uses the existing thrusters and momentum, not a new gravity-flip control.
This longer flight consumes 2% fuel per powered second instead of 5.5%;
the original twenty flights retain their existing fuel budgets. Flight 1 has
an adjusted par and offset third-star/exit layout.

Flight 22, **Coil me maybe**, winds clockwise through a square spiral maze
to an exit at its heart. A continuous wall prevents cutting straight to the
center. Long outer coasts tighten into shorter inner legs, developing early
counter-thrust braking and repeated right-angle turns. Three required stars
mark successive inward coils; practice checkpoints divide the route.
It uses the same 2%-per-second powered fuel budget as flight 21.

Flight 23, **Uncharted shift**, generates a new connected 30-room maze on every
launch, manual retry, and full crash restart. Its 7,800 by 6,000 footprint is
twice the area of the largest authored map, flight 21. A seeded depth-first
generator connects every room with wide doorways, places the exit at the end of
the longest branch from launch, and scatters optional corner obstacles.
Room signs list exits as N/E/S/W; three required stars add short detours.
The HUD and results show the seed for reproducible testing. Medal deadlines
scale with that maze's required star-and-exit route length. Practice checkpoint
respawns preserve their current maze; full retries reroll it.
This expedition burns 1% fuel per powered second. Records and mastery accumulate
across different layouts, but old ghosts are not displayed on unrelated mazes.
The generator lives in `scripts/procedural_course.gd`; authored flights and
Endless retain their existing layouts and retry behavior.

Across campaign gravity maps, stars within a well's influence slowly orbit that
well on collision-clear circular paths. Orbital radii are adjusted where needed
to stay inside the map and clear of solid geometry. Pickup positions and
navigation use the same simulation clock as drawing; pauses freeze them and
practice checkpoints restore their orbital phase. Stars outside gravity-well
influence stay stationary.

### Campaign hazards

A new encounter type arrives every third flight, then returns in later flights:

| First flight | Hazard | Behavior |
| --- | --- | --- |
| 3 | Drifting asteroids | Move along marked drift lanes |
| 6 | Tumbling debris | Rotating wreckage drifts across a bounded lane |
| 9 | Patrol drones | Repeat a predictable rectangular patrol |
| 12 | Salvage rival | Races for optional salvage, without changing the campaign time score |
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
Collision crashes above 95 m/s within 350 m of a precision portal or an
undelivered cargo bay say: **"Whoah! Slow down there, cowboy!"**
Ordinary exits, slower or distant collisions, and non-collision failures keep
their existing advice.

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

With Python Playwright and Google Chrome installed, check that real audio samples
reach the browser output after input (export first):

```sh
python3 -m unittest discover -s tests -p test_web_audio.py
```

The sound engine grows the bus count instead of calling `add_bus()` to avoid a
Godot Web sample playback bug that otherwise misorders the bus tree and silently
disconnects output.

## itch.io download and browser builds

Prepare all four release upload ZIPs without publishing anything:

```sh
python3 tools/install_web_templates.py --platform web windows linux macos
python3 -m unittest discover -s tests -p test_itch_package.py
python3 tools/package_itch.py
```

The packager uses a temporary copy of the game and adds native presets there;
the normal Web export configuration and reviewed gameplay source stay untouched.
The temporary project enables ETC2/ASTC texture imports for Apple Silicon export.
`GODOT_BIN` or `--godot /path/to/godot` selects the engine executable.
All outputs are in ignored **`build/itch/`**, with export logs in `build/itch-logs/`:

| Upload file | itch.io setting |
| --- | --- |
| `shift-happens-windows-x86_64.zip` | Downloadable / Windows |
| `shift-happens-macos-universal.zip` | Downloadable / macOS (Intel and Apple Silicon) |
| `shift-happens-linux-x86_64.zip` | Downloadable / Linux |
| `shift-happens-web.zip` | HTML / This file will be played in the browser |

Set the project kind to **HTML** to offer the browser game and native downloads
on the same page. The Web ZIP has `index.html` at its root, uses single-threaded
WebGL 2, and needs no SharedArrayBuffer option or special isolation headers.
Use a 960x600 embed with a fullscreen button; a desktop keyboard is required.
`ITCH-UPLOAD.txt` includes setup/testing instructions and `SHA256SUMS.txt`
checksums all four ZIPs. Every ZIP includes player installation instructions.

Windows is not publisher-signed. macOS is ad-hoc signed, not Developer ID signed
or notarized, so downloaded builds may trigger OS trust warnings. Windows/Linux
builds still need testing on those operating systems before public release.
Online v2 scores require the matching deployed backend/migration and an allowlist
entry for the actual itch.io game iframe's HTTPS origin (not necessarily the
project-page origin). The current itch.io embed uses
**`https://html-classic.itch.zone`**. Preserve other approved origins when adding
it to the backend allowlist. A `403` with `ORIGIN_NOT_ALLOWED` explains missing
boards and the in-game `Network request failed (result 4)` submission message:
the browser hides the rejected response behind a CORS failure. Check the Console
and Network panels for the game iframe, not only the outer itch.io page.
Offline guest play needs neither. Preparing these files
does not upload to itch.io, deploy the backend, or apply remote migrations.

## Campaign and records

1. **Learning to Shift** — thrust, turning, coasting, and counter-thrust landings.
2. **Tight Squeeze** — constrictions, doglegs, moving gates, and rotating barriers.
3. **Gravity Sucks** — planetary attraction, orbital lines, and slingshot routes.
4. **Special Delivery** — automatic pickup, trailing cargo, and gentle delivery.
5. **Shift Gets Real** — combined hazards and the final precision delivery.

### Flight-by-flight guide

These descriptions cover the current Godot/browser campaign, including the
expanded courses. Each world contains four core flights, with three additional
exploration flights in the final world. Later flights build on
earlier mechanics rather than always introducing a new one. Three stars are
required to exit every flight; timed-shutter passages have an open lower staging
lane, but their star still requires entering the aperture.

| Flight | Name | What is introduced or developed |
| --- | --- | --- |
| 1 | A little push | Introduces thrust and coasting through two aligned stars, then a heading change to the third star and exit above their line. All three stars are required. |
| 2 | The long way round | Introduces changing heading without redirecting existing momentum, using wide, staggered gaps. |
| 3 | Room to brake | Teaches counter-thrust braking before an offset exit bay. Introduces drifting asteroids and watching their marked lanes; the exit still accepts any speed. |
| 4 | Actually, some brakes | First mandatory precision landing: brake inside a protected bay and enter the portal below 95 m/s. |
| 5 | Thread the needle | Opens Tight Squeeze with narrower passages and staggered bulkheads. Develops small corrections and braking before the next gap. |
| 6 | Dogleg days | Introduces tumbling debris. Develops advance heading changes through a climb and a switchback around a gantry. |
| 7 | Mind the gap | Introduces sliding obstacles and the first required timed-shutter star. Watch the countdown and use the lower lane to stage an approach. |
| 8 | Turnstile | Introduces rotating bars. The world finale combines timed machinery, staggered gaps, and recovery stretches. |
| 9 | Attractive nuisance | Opens Gravity Sucks with gravity wells and predictable rectangular patrol drones. Learn how attraction bends your travel and intercept slowly orbiting stars. |
| 10 | Orbital etiquette | Develops stronger orbital curves, moving-star interception, and counter-thrust corrections, then combines a climb around a well with a required shutter star. |
| 11 | Between two worlds | Introduces paired gravity wells. An extended S-curve develops balancing opposing pulls, intercepting orbiting stars, and recovering between them. |
| 12 | Slingshot express | Introduces the salvage rival's optional 400-point race. The world finale develops faster inner slingshots versus gentler outer orbits, with orbiting stars, rotating machinery, and a timed passage. |
| 13 | Precious cargo | Opens Special Delivery with automatic tractor-radius pickup, a physical trailing tether, and intact delivery below 95 m/s to unlock the exit. Broad bends teach settling the load. |
| 14 | Wide load | Develops clearance for both rocket and crate through constrictions and a cargo chicane. Leave room for the tethered load to swing. |
| 15 | Handle with flair | Introduces the interceptor's warned, locked-line charge. Develops wide cargo turns and the choice between towing through a shutter or taking the lower bypass. |
| 16 | Fragile, not timid | Cargo-world finale: thread gaps, time sliding obstacles and rotating bars, coast through recovery stretches, then deliver the crate intact. |
| 17 | Rush hour | Opens Shift Gets Real with faster moving obstacles and a deliberate asteroid crossing. Develops choosing a high-speed line versus a more forgiving outer lane. |
| 18 | Heavy traffic | Introduces the mixed-traffic lesson using all five established encounter types. Combines gravity, rotating bars, a timed shortcut, and a further asteroid crossing. |
| 19 | Signed, sealed, shifted | Develops express cargo delivery through moving machinery and a long switchback. Brake before the return leg so the crate can follow safely. |
| 20 | Shift happens | Combined-skills finale: tow cargo around gravity wells, climb past machinery, recover, choose a shutter or bypass, deliver intact, and finish with a precision landing below 95 m/s. |
| 21 | Down is the long way up | VVVVVV-inspired exploration station. Develops long downward and upward coasts, braking at shaft ends, and navigating interconnected rooms with staggered doorways, required star alcoves, and a larger fuel budget. |
| 22 | Coil me maybe | Fly clockwise through a continuous square spiral to its central exit. Develops repeated corner braking as long outer corridors tighten into shorter inner turns, with required stars on each coil and practice checkpoints. |
| 23 | Uncharted shift | A new seeded 30-room maze each attempt, twice the area of the largest authored flight. Develops exploration, reading room exits, and braking through broad doorways, with required star detours and a longer fuel budget. |

### Medal times and campaign unlocks

All three stars and any cargo/landing requirements must be satisfied. Gold,
silver, and bronze are awarded at or below their listed deadlines. Bronze or
better unlocks the next flight; missing bronze does not invalidate the finish
or erase an older medal. Practice times never save medals, records, or unlocks.
Completing with 90% fuel earns the additional **NO SHIFT GIVEN** efficiency award.

These are initial tuning targets, not measured human averages. Authored targets
use deterministic three-star completion runs with real rotation, thrust,
braking, hazards, and cargo physics. Gold allows 1.05x that clean-run time,
silver 1.35x, and bronze 2x, each rounded up to the next five seconds.
The QA suite replays every route and verifies that gold remains achievable.

| Flight | Name | Clean run | Bronze | Silver | Gold |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | A little push | 19.88s | 40s | 30s | 25s |
| 2 | The long way round | 28.11s | 60s | 40s | 30s |
| 3 | Room to brake | 22.68s | 50s | 35s | 25s |
| 4 | Actually, some brakes | 20.45s | 45s | 30s | 25s |
| 5 | Thread the needle | 46.79s | 95s | 65s | 50s |
| 6 | Dogleg days | 74.46s | 150s | 105s | 80s |
| 7 | Mind the gap | 61.55s | 125s | 85s | 65s |
| 8 | Turnstile | 63.34s | 130s | 90s | 70s |
| 9 | Attractive nuisance | 49.64s | 100s | 70s | 55s |
| 10 | Orbital etiquette | 73.44s | 150s | 100s | 80s |
| 11 | Between two worlds | 61.80s | 125s | 85s | 65s |
| 12 | Slingshot express | 78.24s | 160s | 110s | 85s |
| 13 | Precious cargo | 51.41s | 105s | 70s | 55s |
| 14 | Wide load | 57.41s | 115s | 80s | 65s |
| 15 | Handle with flair | 72.88s | 150s | 100s | 80s |
| 16 | Fragile, not timid | 65.41s | 135s | 90s | 70s |
| 17 | Rush hour | 59.86s | 120s | 85s | 65s |
| 18 | Heavy traffic | 59.40s | 120s | 85s | 65s |
| 19 | Signed, sealed, shifted | 69.40s | 140s | 95s | 75s |
| 20 | Shift happens | 94.77s | 190s | 130s | 100s |
| 21 | Down is the long way up | 140.73s | 285s | 190s | 150s |
| 22 | Coil me maybe | 177.32s | 355s | 240s | 190s |
| 23 | Uncharted shift (seed 0 example) | 201.67s | 415s | 280s | 220s |

Flight 23 recalculates targets for every generated maze, using required route
length divided by an effective 135 m/s as its reference, then the same medal
multipliers and rounding. That speed includes the measured cost of braking
and star detours, rather than assuming continuous top speed. The HUD shows
the current seed's actual deadlines. Sixteen seeded all-star routes verify
achievability; practice checkpoint retries retain their original targets.

In Endless, stars, close calls, and controlled coasting build a **SHIFT STREAK**
up to 5x. Endless stays available without campaign unlocks.

### Documentation updates

The README now includes all twenty-three flight descriptions, bronze-gated
progression, the permanent title-screen Konami override, and measured medal
targets, covering new mechanics,
hazard introductions, and expanded-course challenges. Repository commit
instructions in [AGENTS.md](AGENTS.md) require a README update with every commit
to note its changes and keep this guide current.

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

### Local records and ghost ships

The versioned save retains unlocked flights, best time, highest score, fewest
thrust activations, best star count, best medal, efficiency award, total deaths,
total distance, endless high score, settings, and a compact 20 Hz positional
replay for **one local ghost ship per campaign level**: the fastest successful
finish collecting every star in that attempt (adaptively sampled for unusually
long attempts).

The **ALL STARS** ghost is a gold/reward-colored outline with a surrounding ring
and label below. It replays against your flight clock, has no collisions, and
disappears when its recorded path ends. **ALL-STARS GHOST** in Settings toggles
its visibility. No ghost is recorded for practice, failed flights or Endless;
procedural mazes do not display ghosts from unrelated layouts. Slower runs,
equal times, and faster runs missing stars cannot replace the ghost.

Existing all-stars replays are retained. The obsolete fastest-only replay is
removed from older saves. Legacy independent best time and star count cannot
prove an all-stars replay, so saves without one start recording with the next
successful all-stars run. Legacy mixed campaign points are preserved as
`legacy_score`; the new `score_ruleset` is `campaign-time-v2`, and its best score
starts at zero until a new eligible all-stars run establishes an exact-tick score.
Migration is saved once and never guesses ticks from legacy floating-point times.
Other records remain independent and are retained.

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
| `scripts/levels.gd` | Twenty-two authored flights, the procedural preview, route guides, and measured medal targets |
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

`route` and `star_route` are only QA guides: they are not steering assistance,
an autopilot, or a restriction on the player. Free-flight alternate lines around
structures still need all three stars. The test-only pilot follows `star_route`
and intercepts moving collectibles through
the real two-bit input API and then replays the recorded inputs independently.
Update `Campaign.LEVEL_COUNT` if adding another flight.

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
