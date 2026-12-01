# THE LONG SHIFT marketing kit

**Two keys. One rocket. Zero brakes.**

Ready-to-upload itch.io artwork, four action-packed gameplay GIFs, 22 transparent
animated field-guide illustrations, five real
gameplay screenshots, a transparent animated logo (GIF, WebP, and SMIL SVG),
a 1200x630 social card, in-game shareable result cards, amber CRT quote-card
templates, and a 24-second trailer in 16:9 and 9:16.
Keep the amber cabinet identity across
the page. Screenshots are actual offline gameplay, not mockups or generated scenes.

## What goes where

| itch.io field / use | File | Dimensions |
| --- | --- | --- |
| Cover image, recommended | [Cover](itch/cover-630x500.png) | 630x500 |
| Cover image, high resolution | [Large cover](itch/cover-1260x1000.png) | 1260x1000 |
| Cover image, minimum-size preview | [Small cover](itch/cover-315x250.png) | 315x250 |
| Edit theme > Banner | [Transparent banner](itch/banner-960x400.png) | 960x400 |
| Animated banner alternative | [Transparent thruster logo GIF](logo-thrusters-loop-960.gif) | 960x483 |
| Edit theme > Background, repeat both axes | [Animated GIF tile](backgrounds/starfield-loop-720.gif) | 720x720 |
| Static / reduced-motion background | [PNG tile](backgrounds/starfield-tile-720.png) | 720x720 |
| Screenshots | All five [itch exports](screenshots/itch/) | 1920x1200 each |
| Description / animated gameplay gallery | Four [action GIFs](#action-packed-gameplay-gifs) | 16:10 landscape |
| Description / image-and-text tables | [Field-guide HTML](itch/field-guide.html), [preview](actors/index.html) | All GIFs 320x200; displayed 160x100 |
| Social / Open Graph | [Social card](social-card-1200x630.png) | 1200x630 |
| Web pages, press kit, README | [Animated SVG logo](logo-thrusters-animated.svg), [transparent](logo-thrusters-animated-transparent.svg) | 680x342 / 540x202 |
| Source-code link icon, inline with text | [Amber GitHub Invertocat](github-invertocat-amber.svg), PNG [16](github-invertocat-amber-16.png) / [20](github-invertocat-amber-20.png) / [32](github-invertocat-amber-32.png) / [512](github-invertocat-amber-512.png) | Transparent, square |
| Description link buttons | [View source](itch/buttons/view-source.png), [File a bug](itch/buttons/file-a-bug.png), [Request a feature](itch/buttons/request-a-feature.png); [HTML snippet](itch/buttons/itch-description.html) | 692x144, displayed 346 wide |
| Description heading boosters | [Left](itch/boosters/booster-left.gif) and [right](itch/boosters/booster-right.gif) GIFs; [HTML snippet](itch/boosters/itch-heading.html) | 120x48, displayed 60x24 |
| Player brag posts | [Shareable result cards](#shareable-result-cards), saved in-game | 1200x630 |
| Reviews and player quotes | [Quote cards](#quote-cards) | 1200x630, 1080x1080, 1080x1920 |
| itch.io video embed, YouTube, X | [16:9 trailer](trailer/the-long-shift-trailer-16x9.mp4) | 1920x1080, 60 FPS |
| TikTok, Reels, Shorts | [9:16 trailer](trailer/the-long-shift-trailer-9x16.mp4) | 1080x1920, 60 FPS |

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

The game's vector roadster (a top-down port of `VectorArt.roadster`, with
Starman, wheels, and twin boosters) sits between **F** and **T** in the
bottom-row **SHIFT**. Its bow turning jets, mounted ahead of the front wheels as
in-game, alternate smoothly; the lettering and car pivot stay fixed. The right
bow jet pushes the nose left and the left bow jet pushes it right. Rotation is
phase-aligned with the firing jet.
The 60-frame, 2.4-second loop has no reverse cut, dissolve, or duplicated end
frame. The ship never covers the letters.

| Transparent GIF, itch.io-friendly | Transparent lossless WebP |
| --- | --- |
| <img src="logo-thrusters-loop-960.gif" width="460" alt="Looping logo with left and right thrusters"> | <img src="logo-thrusters-loop-1920.webp" width="460" alt="Smooth alpha animated logo"> |

GIF supports only binary transparency; the WebP preserves smooth alpha.
Use PNG as a static fallback.

### TESLOP logo and app icon

The TESLOP thruster mark from the opening sequence and main menu is also the
game's app icon. `tools/make_icon.py` builds every file from
`assets/logos/teslop-logo.svg`:

| App icon (`icon.svg`, `icon.png` 1024px) | On ink, 1920x1080 / 3840x2160 | Transparent, 2048px wide |
| --- | --- | --- |
| <img src="../icon.png" width="160" alt="TESLOP app icon"> | <img src="teslop-logo-1920.png" width="270" alt="TESLOP logo on the game's dark background"> | <img src="teslop-logo-transparent.png" width="200" alt="Transparent TESLOP logo"> |

The icon crops off the lettering so the mark stays legible at small sizes.

### Animated SVG logo

The same thruster loop as a lightweight vector file (19 KB with the ink-cloud
backdrop, 11 KB transparent). The ship's rotation, jet shapes, and jet opacity are
sampled from the raster animation's own formulas into 61 SMIL keyframes, so the
loop closes on an identical first and last value. It scales cleanly to any size,
plays in an `<img>` tag in every modern browser, and needs no JavaScript.

| With backdrop | Transparent |
| --- | --- |
| <img src="logo-thrusters-animated.svg" width="460" alt="Animated SVG logo with thrusters"> | <img src="logo-thrusters-animated-transparent.svg" width="460" alt="Transparent animated SVG logo"> |

Some upload fields (including itch.io covers) do not accept SVG; use the GIF
or WebP there.

| 3840px static poster | Four-phase preview on light and dark backgrounds |
| --- | --- |
| <img src="logo-thrusters-3840.png" width="460" alt="Static logo with ship"> | <img src="logo-thrusters-preview.png" width="460" alt="Thruster animation phases"> |

## Covers and banner

These are promotional compositions using the wordmark and real gameplay,
not additional screenshots.

| 1260x1000 | 630x500 | 315x250 |
| --- | --- | --- |
| <img src="itch/cover-1260x1000.png" width="315" alt="High-resolution itch cover"> | <img src="itch/cover-630x500.png" width="315" alt="Recommended itch cover"> | <img src="itch/cover-315x250.png" width="315" alt="Minimum-size itch cover"> |

![Transparent itch.io banner](itch/banner-960x400.png)

## Description buttons and heading boosters

Upload these images to the itch.io description, then replace each `src` in
the HTML snippets with the uploaded image URL. itch.io descriptions do not
allow custom CSS, so the buttons are images inside links.

| View source | File a bug | Request a feature |
| --- | --- | --- |
| <img src="itch/buttons/view-source.png" width="230" alt="View source"> | <img src="itch/buttons/file-a-bug.png" width="230" alt="File a bug"> | <img src="itch/buttons/request-a-feature.png" width="230" alt="Request a feature"> |

The bug and feature buttons open the repository's `bug_report.yml` and
`feature_request.yml` issue forms. Rebuild with `python3 tools/make_itch_buttons.py`
(requires network access for Octicons and Space Mono).

Flank a heading with the booster GIFs: <img src="itch/boosters/booster-left.gif" width="60" height="24" alt=""> **SUMMARY** <img src="itch/boosters/booster-right.gif" width="60" height="24" alt="">

Both GIFs share one 3.5-second Shift-key loop: left burst, off, right burst,
off, both, off. Each plume points away from the heading. GIF transparency is
binary, so soft glow edges are flattened onto the page's dark brown. GIFs that
load at different times can drift slightly out of sync. Rebuild with
`python3 tools/make_itch_boosters.py`.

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
course and timing, recaptured with the current roadster and hazard rendering.
Resolution and palette adapt to the smaller budget. Upload them to the itch.io
description, then check the live page.

| Vertical shaft climb | Asteroid figure eight |
| --- | --- |
| [<img src="gameplay/slalom-near-misses.gif" width="460" alt="Rocket climbs a vertical shaft through alternating horizontal wall gaps">](gameplay/slalom-near-misses.gif) | [<img src="gameplay/drift-race.gif" width="460" alt="Rocket traces a complete figure eight between asteroids in a fixed wide shot">](gameplay/drift-race.gif) |
| **292-318 m/s.** Upward-scrolling horizontal gates and tight lateral corrections, with 19-unit clearance. | **150-318 m/s.** A fixed-camera crossover, opposite-direction loops, and four asteroid near misses per lap. |

| Moving gauntlet | Twin-well gravity circuit |
| --- | --- |
| [<img src="gameplay/moving-gauntlet.gif" width="460" alt="Rocket drifts between moving asteroids, spinning bars, and narrow gates">](gameplay/moving-gauntlet.gif) | [<img src="gameplay/gravity-hairpin.gif" width="460" alt="Rocket sweeps around two gravity wells in a wide elliptical circuit">](gameplay/gravity-hairpin.gif) |
| **333-374 m/s.** The original sliding rocks, rotating bars, and crowded racing line, unchanged. | **183-285 m/s.** Two lethal cores bend a wide elliptical flight, with three near misses and 14-unit clearance. |

All four run at **30 FPS**, with **6.4-16-second** loops.
Exports share one 560x350 size and adapt their palette to the upload budget.
GIF timing is quantized to centiseconds. Twelve overlapping frames match the
same racing phase, with adjacent forward frames at the wrap. Random CRT faults
and grain are disabled for legibility and compression; Default Amber glow remains.
[Capture metadata](gameplay/action-gifs.json) records speeds, minimum clearance,
near misses, vertical movement, sideways-drift time, loop closure, sizes, hashes, and seam
measurements. Use the static screenshots below for a reduced-motion page.

**Encoding.** The game draws one hue at a time, so each GIF gets a small palette
built from its own frames (15-31 amber shades) rather than a generic 64-128 colour
one. Pixels that shimmer by 4 levels or less are held steady between frames, and
`gifsicle -O3` stores only what changes. All four share one size, **560x350**:
the widest at which every GIF, including the busiest (moving gauntlet), fits the
budget. `--check` fails if the sizes differ. The smaller files then spend their
headroom on a fuller 31-shade palette. Alternatives were rejected: gifski, ffmpeg
palettegen and `gifsicle --lossy` were larger or blurrier at the same width.
The encoder needs gifsicle and NumPy (`brew install gifsicle`, `pip install numpy`).

## Color theme GIFs

`themes/` has the opening wake-up sequence (Waking up, then the TESLOP, STARLEAK
and SPACEFLEX logos) once per color theme. All 12 GIFs are captured from the real
cutscene through the CRT display: 640x400, 8.5 s at 20 FPS. They loop forever and
fade from and to dark, so the loop cut is seamless. Each uses its own 128-color
palette plus `gifsicle -O3`, which keeps every file at about 230-300 KB.
`wake-up-themes-preview.png` is a contact sheet and `themes.json` records sizes
and hashes. The main README embeds the grid.

## Transparent animated field guide

### Copyable itch.io object / obstacle embeds

Upload the GIFs to the itch.io description first. Replace each `actors/...gif`
URL below with its uploaded image URL, then paste this in **HTML/source mode**.
The relative URLs also work when previewing this repository's marketing folder.

```html
<table>
  <thead><tr><th>Object / obstacle</th><th>What to watch for</th></tr></thead>
  <tbody>
    <tr><td><img src="actors/player.gif" width="160" height="100" alt="Your rocket"></td><td><strong>Your rocket:</strong> turn with either Shift, thrust with both. Momentum does not follow the nose.</td></tr>
    <tr><td><img src="actors/ghost.gif" width="160" height="100" alt="All-stars ghost"></td><td><strong>Ghost:</strong> race your saved best all-stars flight.</td></tr>
    <tr><td><img src="actors/asteroid.gif" width="160" height="100" alt="Asteroid"></td><td><strong>Asteroid:</strong> solid rock; leave room for your tail.</td></tr>
    <tr><td><img src="actors/drifting-asteroid.gif" width="160" height="100" alt="Drifting asteroid"></td><td><strong>Drifting asteroid:</strong> read the rhythm before crossing its lane.</td></tr>
    <tr><td><img src="actors/sliding-asteroid.gif" width="160" height="100" alt="Sliding asteroid"></td><td><strong>Sliding asteroid:</strong> safe gaps are temporary.</td></tr>
    <tr><td><img src="actors/debris.gif" width="160" height="100" alt="Tumbling debris"></td><td><strong>Debris:</strong> leave room for both ship and tether.</td></tr>
    <tr><td><img src="actors/patrol.gif" width="160" height="100" alt="Patrol drone"></td><td><strong>Patrol drone:</strong> predict its route and pick your moment.</td></tr>
    <tr><td><img src="actors/rival.gif" width="160" height="100" alt="Salvage rival"></td><td><strong>Salvage rival:</strong> beat it to optional salvage.</td></tr>
    <tr><td><img src="actors/interceptor.gif" width="160" height="100" alt="Interceptor"></td><td><strong>Interceptor:</strong> dodge its telegraphed charge.</td></tr>
    <tr><td><img src="actors/wall.gif" width="160" height="100" alt="Hull barrier"></td><td><strong>Hull barrier:</strong> its marked edges are solid.</td></tr>
    <tr><td><img src="actors/satellite.gif" width="160" height="100" alt="Solar-array satellite"></td><td><strong>Satellite:</strong> its arrays and central bus are lethal.</td></tr>
    <tr><td><img src="actors/rotating-bar.gif" width="160" height="100" alt="Rotating barrier"></td><td><strong>Rotating barrier:</strong> commit to the opening and keep the tail clear.</td></tr>
    <tr><td><img src="actors/shutter.gif" width="160" height="100" alt="Timed shutter"></td><td><strong>Timed shutter:</strong> opens, warns, closes, and reopens.</td></tr>
    <tr><td><img src="actors/gravity-well.gif" width="160" height="100" alt="Gravity well"></td><td><strong>Gravity well:</strong> borrow its curve, but never touch the core.</td></tr>
    <tr><td><img src="actors/storm.gif" width="160" height="100" alt="The storm"></td><td><strong>The storm:</strong> Endless mode's advancing deadline.</td></tr>
    <tr><td><img src="actors/star.gif" width="160" height="100" alt="Required star"></td><td><strong>Required star:</strong> collect them to unlock the exit.</td></tr>
    <tr><td><img src="actors/orbiting-star.gif" width="160" height="100" alt="Orbiting star"></td><td><strong>Orbiting star:</strong> lead the pickup instead of chasing it.</td></tr>
    <tr><td><img src="actors/cargo.gif" width="160" height="100" alt="Precious cargo"></td><td><strong>Cargo:</strong> auto-tether it, then take wide turns.</td></tr>
    <tr><td><img src="actors/launch.gif" width="160" height="100" alt="Launch pad"></td><td><strong>Launch pad:</strong> your starting marker, not a wall.</td></tr>
    <tr><td><img src="actors/checkpoint.gif" width="160" height="100" alt="Checkpoint marker"></td><td><strong>Checkpoint marker:</strong> an illustration from the field guide, not a campaign unlock.</td></tr>
    <tr><td><img src="actors/delivery.gif" width="160" height="100" alt="Delivery bay"></td><td><strong>Delivery bay:</strong> settle cargo below 95 m/s.</td></tr>
    <tr><td><img src="actors/exit.gif" width="160" height="100" alt="Exit portal"></td><td><strong>Exit portal:</strong> complete the required pickups and delivery to leave.</td></tr>
  </tbody>
</table>
```

### Copyable controls and unlock callouts

Shift is the only keyboard flight control. Windows Chrome/Edge can miss releases
while both Shifts are held; suggest Firefox if this occurs. Mobile uses the full
viewport and the game's HUD pause button, not a separate footer. Fullscreen depends
on browser and embed permissions.

```html
<h2>HOW TO FLY</h2>
<table>
  <thead><tr><th>Control</th><th>Action</th></tr></thead>
  <tbody>
    <tr><td><kbd>Left Shift</kbd></td><td>Turn left.</td></tr>
    <tr><td><kbd>Right Shift</kbd></td><td>Turn right.</td></tr>
    <tr><td>Hold both Shift keys</td><td>Thrust without turning.</td></tr>
    <tr><td>Release both Shift keys</td><td>Coast. Point back along your movement and thrust to brake.</td></tr>
    <tr><td>Menus: Left / Right Shift</td><td>Left selects the next option; Right confirms.</td></tr>
    <tr><td><kbd>Esc</kbd> / tap <strong>II</strong> in the HUD</td><td>Pause flight. Resume with the in-game menu.</td></tr>
    <tr><td>Mobile: hold left / right half below the HUD</td><td>Turn; hold both halves to thrust and release both to coast.</td></tr>
  </tbody>
</table>
<p>On mobile, the first title-screen tap requests fullscreen where supported. No bottom control bar.</p>

<h2>COMPLETE ALL THE LEVELS TO UNLOCK ENDLESS MODE</h2>
<p>Finish all 23 campaign flights, including the procedural expedition, to unlock seeded Endless survival.</p>

<h2>11 NEW THEMES</h2>
<p>Default Amber plus 11 additional single-hue color themes. Choose yours in Settings; themes are available from the start.</p>
```

### Default Amber celebration

`copilot-celebration.gif` now uses warm Default Amber / cream phosphor on the
game's dark ink background. Only its GIF color palettes changed: all 66 frames,
timing, transparency, disposal and endless looping are preserved.

<img src="copilot-celebration.gif" width="250" alt="Copilot celebration in Default Amber">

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
The roadster's bank, full exhaust plume, and unlocked exit's sweeping rays fit
inside their thumbnail canvases.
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

## Shareable result cards

Players can make their own marketing. The results screen has a fourth action,
**SAVE SHARE CARD**, which renders a 1200x630 PNG in the game itself: the
wordmark, the flight number and name (or endless seed), the pilot's GitHub
username, and the completion time in large glowing digits. The pilot's GitHub
avatar sits circle-cropped to the left of the time, with the vector roadster
drifting around it: the skid marks enter from the avatar's lower left and the
car exits heading up. Without an avatar the circle shows the pilot's initials.
Endless cards add the score. There is no grade or leaderboard rank. Cards always use the default amber
palette so they look the same in every feed.

On the web build the PNG downloads through the browser. On desktop it is saved to
`Pictures/The Long Shift/`, falling back to the game's user data folder, and the
results screen shows the saved path. Practice runs are labelled as practice.

| Campaign flight | Endless survival |
| --- | --- |
| <img src="result-cards/the-long-shift-flight-07-41-275s.png" width="460" alt="Share card: Flight 07 of 23 completed in 41.275 seconds"> | <img src="result-cards/the-long-shift-endless-1982-96-42s.png" width="460" alt="Share card: endless seed 1982, survived 96.42 seconds"> |

These samples come from the real renderer through `tools/result_card_capture.gd`.
The flight sample uses a generated identicon in place of a real avatar; the endless
sample shows the initials fallback.

## Quote cards

Amber CRT frames for press and player quotes, in three sizes: 1200x630 (link
previews), 1080x1080 (feeds), and 1080x1920 (stories). Each card has the cabinet
frame with corner brackets, phosphor glow, scanlines, the wordmark, and the
play URL. Quote text wraps and shrinks to fit, and any quote too long for a size
fails loudly instead of overflowing.

Blank templates (`quotes/template-*.png`) are ready for any image editor. To fill
them in code, add entries to [`quotes/quotes.json`](quotes/quotes.json) (`quote`,
`author`, optional `source`) or pass one quote on the command line:

```sh
python3 tools/make_quote_cards.py
python3 tools/make_quote_cards.py --quote "One more flight." --author "A Player" --source "itch.io"
```

The bundled entry is a clearly labelled placeholder. Replace it with real quotes,
used with permission, before publishing.

| 1200x630 | 1080x1080 | 1080x1920 |
| --- | --- | --- |
| <img src="quotes/example-player-social-1200x630.png" width="300" alt="Landscape quote card"> | <img src="quotes/example-player-square-1080x1080.png" width="220" alt="Square quote card"> | <img src="quotes/example-player-story-1080x1920.png" width="130" alt="Story quote card"> |

## Trailer

A 24-second trailer in two cuts with the same edit:

- [16:9, 1920x1080](trailer/the-long-shift-trailer-16x9.mp4) for itch.io, YouTube, and X.
- [9:16, 1080x1920](trailer/the-long-shift-trailer-9x16.mp4) for TikTok, Reels, and Shorts.

1. **Title (4.5s).** The animated thruster logo fades in, then the tagline lands
   one beat at a time: "TWO KEYS." "ONE ROCKET." "ZERO BRAKES."
2. **Gameplay (15.2s).** Five hard cuts, about three seconds each: **Thread the
   gaps** (vertical shaft), **Drift the corners** (asteroid figure eight),
   **Dodge what moves** (moving gauntlet), **Slingshot gravity** (twin wells),
   and **Zero brakes**. In the last cut the pilot opens both thrusters and hits a
   gate at full speed, and the camera holds on the wreck.
3. **End card (4s).** Logo, "PLAY FREE IN YOUR BROWSER", and the URL.

Gameplay is recorded by Godot's Movie Maker from the real renderer at 1920x1200
and 60 FPS, with the same collision-checked courses as the action GIFs. The
recording keeps the game's own synthesized sound effects (thrusters, near misses,
the crash) and mutes the in-game music. The edit then lays **Casualty Loop 1**
by White Bat Audio (from the [Free Cyberpunk Loop Pack](https://whitebataudio.itch.io/free-cyberpunk-loop-pack)),
the first campaign flight's music, under the whole trailer so it runs continuously
across hard cuts. The mix is loudness-normalized to about -14 LUFS for social
platforms. The 16:9 cut crops the center 1920x1080. The 9:16 cut shows a square
center crop between a logo band and a caption band. Both include a poster frame
(`trailer/*-poster.png`). `trailer/trailer.json` records the cut list, timings,
capture report, and music credit.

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
python3 tools/record_action_gifs.py --refresh-gauntlet
python3 tools/record_action_gifs.py --reuse-captures
python3 tools/record_action_gifs.py --check
python3 tools/generate_actor_guide.py
python3 tools/generate_actor_guide.py --check
python3 tools/animate_marketing_logo.py --svg
python3 tools/make_quote_cards.py
python3 tools/make_quote_cards.py --check
python3 tools/make_trailer.py
python3 tools/make_trailer.py --check
python3 tools/make_icon.py
python3 tools/make_icon.py --check
python3 tools/make_theme_gifs.py
python3 tools/make_theme_gifs.py --check
godot --path . --rendering-method gl_compatibility --script res://tools/result_card_capture.gd -- "$PWD/marketing/result-cards"
python3 .github/skills/pixel-art-fundamentals/scripts/validate-sprites.py marketing/actors/*-sheet.json --preview-dir build/art-previews
python3 -m unittest discover -s tests -p test_marketing.py
python3 -m unittest discover -s tests -p test_record_media.py
```

The first command also regenerates all eight cosmetic plate previews used by
the main README. The third command refreshes composites, animations, and the
manifest after the logo variant is generated, without recapturing gameplay.
To rebuild only the base kit from existing captures, use the same
`--reuse-captures` option.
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
background, and field guide, is strictly below 3 MB. Default rebuilds keep an
existing Moving gauntlet GIF untouched once it fits; `--refresh-gauntlet`
recaptures it from its original course and timing. Its original source hash is
recorded when only compression is necessary.
The marketing manifest is refreshed without rebuilding
unrelated artwork.

`--svg` rebuilds and checks only the two animated SVG logos. The trailer
build takes about four minutes. It needs FFmpeg/FFprobe and a graphical desktop,
and it writes a temporary `override.cfg` for the 1920x1200 capture window,
which it always removes afterwards. It refuses to run if you already have an
`override.cfg`. Its check verifies H.264/AAC, 60 FPS, exact dimensions, a
15-30 second runtime, and audible gameplay sound.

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
