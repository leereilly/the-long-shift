# SHIFT HAPPENS marketing kit

**Two keys. One rocket. Zero brakes.**

Ready-to-upload itch.io artwork, four action-packed gameplay GIFs, 22 transparent
animated field-guide illustrations, five real
gameplay screenshots, a transparent animated logo, and a 1200x630 social card.
Keep the amber cabinet identity across
the page. Screenshots are actual offline gameplay, not mockups or generated scenes.

## What goes where

| itch.io field / use | File | Dimensions |
| --- | --- | --- |
| Cover image, recommended | [Cover](itch/cover-630x500.png) | 630x500 |
| Cover image, high resolution | [Large cover](itch/cover-1260x1000.png) | 1260x1000 |
| Cover image, minimum-size preview | [Small cover](itch/cover-315x250.png) | 315x250 |
| Edit theme > Banner | [Transparent banner](itch/banner-960x400.png) | 960x400 |
| Animated banner alternative | [Transparent thruster logo GIF](logo-thrusters-loop-960.gif) | 960x359 |
| Edit theme > Background, repeat both axes | [Animated GIF tile](backgrounds/starfield-loop-720.gif) | 720x720 |
| Static / reduced-motion background | [PNG tile](backgrounds/starfield-tile-720.png) | 720x720 |
| Screenshots | All five [itch exports](screenshots/itch/) | 1920x1200 each |
| Description / animated gameplay gallery | Four [action GIFs](#action-packed-gameplay-gifs) | 16:10 landscape |
| Description / image-and-text tables | [Field-guide HTML](itch/field-guide.html), [preview](actors/index.html) | All GIFs 320x200; displayed 160x100 |
| Social / Open Graph | [Social card](social-card-1200x630.png) | 1200x630 |

itch.io's [official guide](https://itch.io/docs/creators/getting-started)
specifies the cover's **315:250 aspect ratio**, suggests 630x500, and recommends
three to five screenshots. Screenshot sizes are flexible; these preserve the
game's 16:10 framing without cropping the HUD. The 960px banner is a practical
page-width export, not a mandatory itch.io size.

Use the GIF background with repeat/tile enabled, original size, and no
stretch-to-cover scaling. Its subtle amber stars drift and twinkle on a
seamless six-second loop. The GIF is the compatibility-first upload; a lossless
WebP and a static alternative are included. Preview animation after uploading:
itch.io may process assets differently between fields. See the
[theme documentation](https://itch.io/docs/creators/design).

For HTML5 pages, **Screenshots > Auto** can hide the screenshot sidebar.
Choose Sidebar or embed the five images in the description. Keep the page in
Draft until the game build and image uploads have been checked.

## Recommended theme colors and fonts

| Theme editor setting | Hex / value | Purpose |
| --- | --- | --- |
| BG / page background | `#120B08` | Game's near-black warm ink |
| BG2 / content column | `#21140D` | Slightly lifted dark panel |
| BG2 Alpha | `96%` | Keeps text readable over moving stars |
| Text / body font color | `#FFE1A3` | Warm phosphor, readable on both backgrounds |
| Headers | `#FFB32E` | Primary amber |
| Links | `#FFC15A` | Brighter amber links |
| Buttons | `#FFB32E` | Primary action fill |
| Button text, if separately available | `#120B08` | Dark text on amber, not cream on amber |
| Borders / separators, if available | `#69431F` | Restrained cabinet edge |
| Secondary/decorative text | `#B7844F` | Captions only; use cream for small body copy |
| Hover/accent, if available | `#FF8C24` | Thruster orange |
| Body font | **IBM Plex Mono**, 16-18px | Legible terminal feel |
| Header font | **Space Mono**, bold | Geometric arcade headings |
| Fallback font | **monospace** | No custom font dependency |

The logo uses the game's own geometric vector lettering, not either page font.
Fonts can be selected in itch.io's theme editor; no custom CSS is required for
the main theme. Some optional color controls depend on itch.io's available
settings. Check button label contrast in the live preview. Prefer the static
PNG background and logo for a reduced-motion page.

## Logos

The original wordmark has genuine transparent scanline knockouts, not an
ink-colored rectangle. PNGs preserve antialiased alpha and SVG scales freely.

| SVG | 3840px source | 1920px PNG |
| --- | --- | --- |
| <img src="logo.svg" width="270" alt="Transparent SVG logo"> | <img src="logo-3840.png" width="270" alt="4K-width transparent logo"> | <img src="logo-1920.png" width="270" alt="1920px transparent logo"> |

### Spaceship / left and right thrusters

The game's dart-shaped ship sits in the negative space between **F** and **T**.
Its side thrusters alternate smoothly; the lettering and ship pivot stay fixed.
The aft left jet pushes the tail right and turns the nose left; the aft right
jet does the reverse. Rotation is phase-aligned with the firing jet.
The 60-frame, 2.4-second loop has no reverse cut, dissolve, or duplicated end
frame. The ship never covers the letters.

| Transparent GIF, itch.io-friendly | Transparent lossless WebP |
| --- | --- |
| <img src="logo-thrusters-loop-960.gif" width="460" alt="Looping logo with left and right thrusters"> | <img src="logo-thrusters-loop-1920.webp" width="460" alt="Smooth alpha animated logo"> |

GIF supports only binary transparency; the WebP preserves smooth alpha.
Use PNG as a static fallback.

| 3840px static poster | Four-phase preview on the game background |
| --- | --- |
| <img src="logo-thrusters-3840.png" width="460" alt="Static logo with ship"> | <img src="logo-thrusters-preview.png" width="460" alt="Thruster animation phases"> |

## Covers and banner

These are promotional compositions using the wordmark and real gameplay,
not additional screenshots.

| 1260x1000 | 630x500 | 315x250 |
| --- | --- | --- |
| <img src="itch/cover-1260x1000.png" width="315" alt="High-resolution itch cover"> | <img src="itch/cover-630x500.png" width="315" alt="Recommended itch cover"> | <img src="itch/cover-315x250.png" width="315" alt="Minimum-size itch cover"> |

![Transparent itch.io banner](itch/banner-960x400.png)

## Backgrounds

| Animated GIF | Animated lossless WebP | Static tile |
| --- | --- | --- |
| <img src="backgrounds/starfield-loop-720.gif" width="300" alt="Looping starfield GIF"> | <img src="backgrounds/starfield-loop-720.webp" width="300" alt="Looping starfield WebP"> | <img src="backgrounds/starfield-tile-720.png" width="300" alt="Static tile"> |

| 3840x2160 static background | 3x3 seamless tiling proof |
| --- | --- |
| <img src="backgrounds/starfield-3840x2160.png" width="460" alt="4K starfield"> | <img src="backgrounds/tiling-preview-3x3.png" width="460" alt="Nine starfield tiles without seams"> |

The background is an original procedural page asset matching the game's
starlight, grid, and palette. It is not a screenshot. Star positions wrap
spatially, glow is rendered beyond tile edges, and motion/twinkle periods
close analytically. There are no full-screen flashes.

## Action-packed gameplay GIFs

Four different flight silhouettes: climb a shaft, cross a figure eight, thread
moving hazards, and swing around twin gravity wells. These are real offline
Godot captures using unchanged two-key flight physics and curated showcase
courses, not additional campaign flights. Flight is established offscreen so
there is no slow launch at the start. All takes run at **1x**.
All four GIFs repeat forever, use forward-moving frames, and stay strictly
below **3,000,000 bytes (3 MB)** each. Moving gauntlet retains its original
flight, frame sequence, and timing; only its resolution/palette are compressed
to meet the smaller budget. Upload them to the itch.io description, then check
the live page.

| Vertical shaft climb | Asteroid figure eight |
| --- | --- |
| [<img src="gameplay/slalom-near-misses.gif" width="460" alt="Rocket climbs a vertical shaft through alternating horizontal wall gaps">](gameplay/slalom-near-misses.gif) | [<img src="gameplay/drift-race.gif" width="460" alt="Rocket traces a complete figure eight between asteroids in a fixed wide shot">](gameplay/drift-race.gif) |
| **292-318 m/s.** Upward-scrolling horizontal gates and tight lateral corrections, with 19-unit clearance. | **150-318 m/s.** A fixed-camera crossover, opposite-direction loops, and four asteroid near misses per lap. |

| Moving gauntlet | Twin-well gravity circuit |
| --- | --- |
| [<img src="gameplay/moving-gauntlet.gif" width="460" alt="Rocket drifts between moving asteroids, spinning bars, and narrow gates">](gameplay/moving-gauntlet.gif) | [<img src="gameplay/gravity-hairpin.gif" width="460" alt="Rocket sweeps around two gravity wells in a wide elliptical circuit">](gameplay/gravity-hairpin.gif) |
| **333-374 m/s.** The original sliding rocks, rotating bars, and crowded racing line, unchanged. | **183-285 m/s.** Two lethal cores bend a wide elliptical flight, with three near misses and 14-unit clearance. |

All four run at **30 FPS**, with **6.4-16-second** loops.
Exports preserve aspect ratio and adapt resolution/palette to the upload budget.
GIF timing is quantized to centiseconds. Twelve overlapping frames match the
same racing phase, with adjacent forward frames at the wrap. Random CRT faults
and grain are disabled for legibility and compression; amber glow remains.
[Capture metadata](gameplay/action-gifs.json) records speeds, minimum clearance,
near misses, vertical movement, sideways-drift time, loop closure, sizes, hashes, and seam
measurements. Use the static screenshots below for a reduced-motion page.

## Transparent animated field guide

**[Copy the itch.io table markup](itch/field-guide.html)** or open the
**[styled amber preview](actors/index.html)**. All 22 GIFs have the same
**320x200 transparent canvas**, displayed at **160x100** with left-aligned text.
Upload the GIFs from `actors/`, replace the HTML's relative image URLs with
the uploaded itch.io image URLs, and paste in the description editor's
**HTML/source mode**. Pasting markup as ordinary rich text displays raw tags,
as in the supplied landing-page screenshot. These files are prepared locally,
not uploaded or published.

Each 3.2-second loop uses the actual runtime vector drawings. The isolated
movement is a presentation cycle, not a new sprite style or a complete AI
simulation. GIF transparency is binary: the background is transparent, but
the original dark fills inside solid objects remain. PNG animation sheets and
palette/timing/pivot manifests accompany every GIF.
Gravity rings and the storm front use reinforced presentation strokes so their
normally enormous, faint geometry remains readable at this small GIF size.

| Illustration | Field notes |
| --- | :--- |
| <img src="actors/player.gif" width="160" height="100" alt="Your rocket"> | **Your rocket.** Turn with either Shift, fire with both, and counter-thrust to brake. Pointing the nose does not redirect momentum. |
| <img src="actors/ghost.gif" width="160" height="100" alt="All-stars ghost"> | **All-stars ghost.** Race your saved best all-stars flight. An outline replay, not a second player or a collision hazard. |
| <img src="actors/asteroid.gif" width="160" height="100" alt="Asteroid"> | **Asteroid.** Solid rock with an unforgiving outline. Its glow is decoration. Its hull is not. |
| <img src="actors/drifting-asteroid.gif" width="160" height="100" alt="Drifting asteroid"> | **Drifting asteroid.** Crosses a marked lane. Read the rhythm and coast through instead of chasing the opening. |
| <img src="actors/sliding-asteroid.gif" width="160" height="100" alt="Sliding asteroid"> | **Sliding asteroid.** Oscillates along its track. Safe gaps are temporary, especially with a crate behind you. |
| <img src="actors/debris.gif" width="160" height="100" alt="Tumbling debris"> | **Tumbling debris.** Rotating wreckage drifts across its lane. Leave room for both ship and tether. |
| <img src="actors/patrol.gif" width="160" height="100" alt="Patrol drone"> | **Patrol drone.** Repeats a rectangular patrol. Predictable does not mean harmless. Pick your moment. |
| <img src="actors/rival.gif" width="160" height="100" alt="Salvage rival"> | **Salvage rival.** Races you to optional salvage. Beat it for 8% campaign fuel or 400 base points in endless. |
| <img src="actors/interceptor.gif" width="160" height="100" alt="Interceptor"> | **Interceptor.** Telegraphs its target, locks its aim, then charges. Dodge before the charge, not after. |
| <img src="actors/wall.gif" width="160" height="100" alt="Hull barrier"> | **Hull barrier.** A stationary wall with zero sympathy for momentum. Its marked edges define the solid footprint. |
| <img src="actors/satellite.gif" width="160" height="100" alt="Solar-array satellite"> | **Solar-array satellite.** Endless flight's tall pillars. Arrays, supports, and central bus fill a lethal rectangle. |
| <img src="actors/rotating-bar.gif" width="160" height="100" alt="Rotating barrier"> | **Rotating barrier.** A spinning turnstile with a dangerous sweep. Commit to the opening and keep the tail clear. |
| <img src="actors/shutter.gif" width="160" height="100" alt="Timed shutter"> | **Timed shutter.** Opens, warns, closes, and reopens. The fast route rewards timing; some flights offer a safer bypass. |
| <img src="actors/gravity-well.gif" width="160" height="100" alt="Gravity well"> | **Gravity well.** Bends velocity without turning your nose. Borrow the curve for a slingshot, but never touch the core. |
| <img src="actors/storm.gif" width="160" height="100" alt="The storm"> | **The storm.** Endless mode's advancing deadline. Keep moving forward or it catches up and ends the run. |
| <img src="actors/star.gif" width="160" height="100" alt="Required star"> | **Required star.** Collect every required star to unlock the exit. Campaign scoring rewards time, not pickup points. |
| <img src="actors/orbiting-star.gif" width="160" height="100" alt="Orbiting star"> | **Orbiting star.** A required collectible on a moving orbit. Lead the pickup instead of following behind. |
| <img src="actors/cargo.gif" width="160" height="100" alt="Precious cargo"> | **Precious cargo.** Fly close to auto-tether the crate. Take wide turns and settle it into its bay below 95 m/s. |
| <img src="actors/launch.gif" width="160" height="100" alt="Launch pad"> | **Launch pad.** Your starting marker, not a wall. The rest of the flight is your problem. |
| <img src="actors/checkpoint.gif" width="160" height="100" alt="Practice checkpoint"> | **Practice checkpoint.** Remembers a reached checkpoint for retries. Unlimited practice fuel, no records or progression. |
| <img src="actors/delivery.gif" width="160" height="100" alt="Delivery bay"> | **Delivery bay.** The dashed ring is home for your crate. Slow the cargo below 95 m/s, deliver it, then finish. |
| <img src="actors/exit.gif" width="160" height="100" alt="Exit portal"> | **Exit portal.** Unlock with all required stars and completed delivery. Precision exits require a landing below 95 m/s. |

## Five gameplay screenshots

Captured at **3840x2400** through Godot's real Compatibility renderer with
default amber CRT treatment and SDR output. Every take starts from the actual
campaign launch using seed 1982, a 120 Hz simulation, and only the two input
bits. The shot cue requires powered flight above 125 m/s. No level geometry,
ship positions, HUD values, or effects were painted into the screenshots.
The right column is the smaller upload-ready export of the same frame.

| 4K-width master | itch.io export |
| --- | --- |
| <img src="screenshots/4k/01-thread-the-needle.png" width="460" alt="Thread the needle, 4K master"> | <img src="screenshots/itch/01-thread-the-needle.png" width="460" alt="Thread the needle, itch export"> |
| <img src="screenshots/4k/02-orbital-etiquette.png" width="460" alt="Orbital etiquette, 4K master"> | <img src="screenshots/itch/02-orbital-etiquette.png" width="460" alt="Orbital etiquette, itch export"> |
| <img src="screenshots/4k/03-wide-load.png" width="460" alt="Wide load cargo flight, 4K master"> | <img src="screenshots/itch/03-wide-load.png" width="460" alt="Wide load cargo flight, itch export"> |
| <img src="screenshots/4k/04-rush-hour.png" width="460" alt="Rush hour hazards, 4K master"> | <img src="screenshots/itch/04-rush-hour.png" width="460" alt="Rush hour hazards, itch export"> |
| <img src="screenshots/4k/05-shift-happens.png" width="460" alt="Shift happens finale, 4K master"> | <img src="screenshots/itch/05-shift-happens.png" width="460" alt="Shift happens finale, itch export"> |

## Social card

![1200x630 social card](social-card-1200x630.png)

## Suggested page copy

**Short description:** Two Shift keys, one rocket, zero brakes. Master momentum
in an amber-CRT space arcade game.

**Description:** Turn with either Shift. Fire with both. Release to coast.
Changing direction takes more than pointing the nose: counter-thrust is your
brake. Collect every star, thread moving hazards, borrow gravity, and bring
your cargo home in one piece.

Twenty-two handcrafted flights, a procedural expedition, and seeded endless
survival. Single-player. Desktop keyboard required. Esc pauses.

**Suggested tags:** Arcade, Physics, Space, Retro, Singleplayer, Difficult,
Minimalist, Short. Use only tags suggested by itch.io that accurately describe
the shipped build.

## Rebuild and validation

Requires Python 3 with Pillow (WebP support), Godot, and a graphical desktop.
There are no network calls or live score submissions during capture, and the
capture uses a temporary save rather than the player's progress.

```sh
python3 tools/generate_marketing.py
python3 tools/animate_marketing_logo.py
python3 tools/generate_marketing.py --reuse-captures
python3 tools/generate_marketing.py --check
python3 tools/animate_marketing_logo.py --check
python3 tools/record_action_gifs.py
python3 tools/record_action_gifs.py --reuse-captures
python3 tools/record_action_gifs.py --check
python3 tools/generate_actor_guide.py
python3 tools/generate_actor_guide.py --check
python3 .github/skills/pixel-art-fundamentals/scripts/validate-sprites.py marketing/actors/*-sheet.json --preview-dir build/art-previews
python3 -m unittest discover -s tests -p test_marketing.py
python3 -m unittest discover -s tests -p test_record_media.py
```

The third command refreshes composites, animations, and the manifest after the
logo variant is generated, without recapturing gameplay. To rebuild only the
base kit from existing captures, use the same `--reuse-captures` option.
`manifest.json` records dimensions, sizes, hashes, and provenance;
`captures.json` records the real flight state for each shot; `logo-animation.json`
records the thruster loop's pivot and timing. Checks verify spatial tiling,
period closure, encoded frame counts/durations, exact dimensions, alpha, and
asset integrity. They do not prove itch.io's server-side upload processing.

Action GIF recording also requires FFmpeg/FFprobe. It caches rendered frames and
uses an isolated save under `build/`. The action check verifies
infinite looping, encoded timing, the wrap against typical adjacent-frame
differences, file hashes, upload budgets, at least two near misses, substantial
vertical travel, turning, sustained drift, and collision-free real-physics motion.
It also checks that every GIF in the marketing kit, including the logo,
background, and field guide, is strictly below 3 MB. Rebuilding keeps an existing
Moving gauntlet GIF untouched once it fits; its original source hash is recorded
when compression is necessary.
The marketing manifest is refreshed without rebuilding
unrelated artwork.

The field-guide generator also produces `itch/field-guide.html`, a styled local
preview, 64-frame PNG sheets, and metadata. Use `--reuse-captures` to re-encode
existing actor frames or `--image-base URL` when all uploaded GIFs share a URL
prefix. Its checker verifies matching dimensions, transparent backgrounds,
unclipped/nonempty frames, infinite loops, duration, and hashes. Sheet validation
checks binary alpha, the declared opaque palette, frame grid, timings, and pivot.

All illustration sources are project-authored. The text in promotional
composites uses Pillow's bundled Aileron font (SIL Open Font License 1.1).
No third-party photographs, gameplay mockups, or externally generated images
are included. These assets do not change gameplay, publish a page, or upload
anything to itch.io.
