# SHIFT HAPPENS marketing kit

**Two keys. One rocket. Zero brakes.**

Ready-to-upload itch.io artwork, five real gameplay screenshots, a transparent
animated logo, and a 1200x630 social card. Keep the amber cabinet identity across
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
python3 -m unittest discover -s tests -p test_marketing.py
```

The third command refreshes composites, animations, and the manifest after the
logo variant is generated, without recapturing gameplay. To rebuild only the
base kit from existing captures, use the same `--reuse-captures` option.
`manifest.json` records dimensions, sizes, hashes, and provenance;
`captures.json` records the real flight state for each shot; `logo-animation.json`
records the thruster loop's pivot and timing. Checks verify spatial tiling,
period closure, encoded frame counts/durations, exact dimensions, alpha, and
asset integrity. They do not prove itch.io's server-side upload processing.

All illustration sources are project-authored. The text in promotional
composites uses Pillow's bundled Aileron font (SIL Open Font License 1.1).
No third-party photographs, gameplay mockups, or externally generated images
are included. These assets do not change gameplay, publish a page, or upload
anything to itch.io.
