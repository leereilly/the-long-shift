<p align="center">
    <img src="marketing/logo-thrusters-loop-1920.webp" width="50%" alt="Shift Happens logo" />
</p>

<!-- Logo: tools/animate_marketing_logo.py regenerates the seamless thruster loop
     with an irregular, feathered dark backdrop and transparent star pinholes
     for readability in both light and dark themes. -->

**Two keys. One rocket. Zero brakes.**

[**Play in your browser**](https://leereilly.net/shift-happens/) · Optimized for desktop; mobile is playable in landscape.

A single-player, amber-CRT vector momentum arcade game made in **Godot 4.7.2**.
Twenty-two handcrafted flights and a procedural expedition across five worlds,
plus seeded endless survival.
Gameplay graphics, particles, and arcade sounds are generated at runtime; the
title artwork and endless-mode soundtrack are bundled with the game.
No account, network, or backend is required to play.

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
counter-thrust braking. The pilot-identity screen then lets you use an optional
GitHub handle/avatar or **stay Starman and play as a guest**. The download is
fictional, not a real software update. Hold both Shift keys to skip one scene;
release them before skipping again, or press Esc to leave the story.

This is an unofficial parody inspired by the real 2018 space-roadster launch.
The characters, flying-car broadcast and automatic upgrade are fictional, not
claims about real announcements or endorsements. The current story images are
placeholders pending replacement artwork.

## Music credit

Endless mode features **[Pondering the Cosmos](https://opengameart.org/content/pondering-the-cosmos)**
by **[Ruskerdax](https://opengameart.org/users/ruskerdax)**, released under
**[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)** on OpenGameArt.org.
The original MP3 is bundled unchanged and loops during endless runs. It respects
music volume, master mute, and pause ducking; returning to the title or launching
the campaign restores the generated cabinet music. Cabinet music pitch tuning
applies only to the generated loop, not this recording.

## Controls

**Mobile web:** Turn your phone to landscape. Hold the **left 50% of the
screen** to rotate left and the **right 50%** to rotate right. Hold both halves
with two fingers to thrust; release both to coast. Tap menu buttons directly.
The touch toolbar provides Pause/Back and persistent control instructions.
On the pilot screen, tap the username field or **Enter name** to open a native
text field with the phone keyboard, then tap **Done** to return to the avatar,
name-only, or guest choices. No account or username is required.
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
| Esc | Open pause menu | Go back one menu level (resume from pause; prompt to exit on main menu) |

**Color themes:** Settings applies the selected theme to ships, hazards,
collectibles, particles, guides, and HUD/menu colors. Hazards and rewards use
brightness variations of the theme's foreground, not unrelated red, blue, or
green accents. Default Amber retains its original warm shades.

**Main menu:** The logo, space artwork, and five actions remain. Headers,
slogans, story captions, online-loading status, and everything below Exit
(statistics, control hints, footer, and version label) are removed. CRT burn-in
does not reintroduce ghost text on this screen.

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
| 23. Uncharted shift | A more compact 30-room expedition adds three connecting loops and runway, chicane, turn-bay, recovery, and star-room roles. Required routes include real staggered baffles rather than only empty rooms. |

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
list of quoted messages; extra entries are chosen randomly without changing
gameplay randomness. This dependency-free reader supports only top-level keys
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
