<p align="center">
    <img src="assets/title/wordmark.svg" width="50%" alt="The Long Shift logo" />
</p>

## The summary

A single-player, amber-CRT vector momentum arcade game made in Godot. Twenty-two handcrafted flights and a procedurally-generated expedition across five worlds, a rocket-landing finale, plus seeded endless survival.

[Play The Long Shift on itch.io](https://leereilly.itch.io/the-long-shift).
GitHub Pages redirects there instead of hosting a second copy of the game.
The redirect records a Google Analytics page view (`G-K6GL40J18G`) before
leaving, with a 1.5-second fallback if tracking is blocked or slow. Without
JavaScript, it redirects immediately without tracking.
The Pages publisher deploys `web/pages/`; standalone web exports and the CI web
build artifact remain available for itch.io and local play.

## The story

In 2018, ANOL MUSK launches a TESLOP into space. The evening news is delighted. There are currently no plans to bring it back.

Years pass. The roadster drifts. Its dashboard has one opinion: *DESTINATION: NOT SET. RETURN ROUTE: NOT FOUND.*

Then a faint signal: TESLOP announces rocket-powered cars, and existing owners may receive the upgrade through a software update. Starman is an existing owner. Rocket thrusters: online. Brakes: not supported.

*Your shift is up, Starman. Come home.* Collect some Starleak debris along the way. Anol Musk will appreciate this.

### The opening

Godot's default boot splash is off. Desktop builds open on a loading screen
with the roadster boosting left to right and its percentage underneath. The
car's nose reaches the far right at 100%, once the game scene has loaded.
Scripts compile on the main thread a few at a time each frame, and the crossing
always takes at least 0.9 seconds, so a fast load still shows the boost. The web build's download
screen in `web/shell.html` shows the car and download percentage (plus a retry
message if the launch fails) and skips the in-engine one.

Before the title, a nine-second credit sequence shows **MADE WITH** Godot,
**MADE FOR** Game Off, **MADE BY** Panda and Tuna Productions, and **MADE ALONGSIDE**
GitHub Copilot. **MADE** stays fixed on a centered top line, with **WITH / FOR /
BY / ALONGSIDE** centered underneath. Logo changes use a quick 180 ms full-screen
CRT tear and static pulse, including over **MADE**, whose layout stays fixed. Reduced Motion and High Contrast
use a simple transition; the interference respects the tearing and electronic
noise controls. Each logo change also plays a short burst of static noise
(**BOOT / LOGO CHANGE STATIC** in **AUDIO** settings) in place of the old chimes;
the Godot chime and launch sound still bookend the sequence. All opening logos,
including Copilot, match the selected theme. The credit heading disappears
before the main menu begins to appear. The build number stays hidden on the
loading screen, the logo sequence and the opening story.

The final newsroom fills the screen inside its faux TV border, without a
controls footer. It advances automatically; keyboard scene navigation still
works. The credits menu shares the leaderboard's starfield backdrop, with a
constellation tracing the GitHub Invertocat to the right of the credits.

The campaign opens with a four-part cinematic, about 43 seconds before the optional username entry. It runs on its own, plays fully with captions when muted, and settles every shot without drift, flicker, or typing under Reduced Motion.

1. **Public triumph.** The 2018 newsroom report, with its roadster inset and captions, cuts to the roadster facing away from Earth while the broadcast decays into static. The receding globe has recognizable continents, cloud bands and a shaded limb, tinted to match the active CRT palette.
2. **Private consequence.** Quiet. A time-adrift counter rolls through the years since launch, then the dim dashboard reports that there is no destination and no route home. A faint radio crackle creeps in under the end of the hold.
3. **A way home.** Radio static resolves into a *YEARS LATER* report about rocket-powered cars for existing owners. Back on the roadster, the dashboard lights up: *YOUR VEHICLE IS ELIGIBLE.*
4. **Hope, then the catch.** A five-second branded update installs the rocket: thrusters online, brakes not supported. The mission arrives, followed by the username entry and the first flight.

## The ~~gameplay~~ GIFs

| Vertical shaft climb | Asteroid figure eight |
| --- | --- |
| [<img src="marketing/gameplay/slalom-near-misses.gif" width="460" alt="Rocket climbs a vertical shaft through alternating horizontal wall gaps">](gameplay/slalom-near-misses.gif) | [<img src="marketing/gameplay/drift-race.gif" width="460" alt="Rocket traces a complete figure eight between asteroids in a fixed wide shot">](gameplay/drift-race.gif) ||

| Moving gauntlet | Twin-well gravity circuit |
| --- | --- |
| [<img src="marketing/gameplay/moving-gauntlet.gif" width="460" alt="Rocket drifts between moving asteroids, spinning bars, and narrow gates">](gameplay/moving-gauntlet.gif) | [<img src="marketing/gameplay/gravity-hairpin.gif" width="460" alt="Rocket sweeps around two gravity wells in a wide elliptical circuit">](gameplay/gravity-hairpin.gif) |

## The controls

The default boost keys are Left Shift and Right Shift. The **Left / Right arrow
keys** and **A / D** always steer too, in flights and the landing finale, and
combine with the boost keys: a side stays on until every key for it is released.
In the finale, the arrows browse scenes until the playable descent. In **Settings > Controls**,
select either boost and press a letter, number, or either Shift to rebind it.
Try **A / D** in Windows browsers. H (horn), S (skip tutorial), and menu keys
remain reserved; both boosts need different keys. Bindings save automatically,
apply to flights and the landing finale, and can be reset with **RESTORE SHIFT
CONTROLS**. Menus retain their existing arrow/Shift/Enter navigation. In
Settings, **TAB** opens the next tab along the top (Shift+TAB goes back),
including from the audio and CRT sub-pages; the footer notes this.

The web export shows a dismissible warning once on its first main menu per
page load: Windows browsers can miss Shift releases. It suggests toggling
Sticky Keys, trying Firefox, or downloading the native version for your
operating system. A highlighted box says the arrow keys and A / D are
supported, and that controls can be configured in **Settings > Controls**.
Desktop builds never show this warning.

During flight, the HUD keeps its timer, fuel, speed and star count, but no
long coaching, route or course-hint paragraphs cover the action. The first
flight shows a short centered controls note for four seconds, then clears it.

<table>
  <thead><tr><th>Control</th><th>Action</th></tr></thead>
  <tbody>
    <tr><td><kbd>Left Shift</kbd></td><td>Turn left.</td></tr>
    <tr><td><kbd>Right Shift</kbd></td><td>Turn right.</td></tr>
    <tr><td><kbd>Left</kbd> / <kbd>A</kbd> and <kbd>Right</kbd> / <kbd>D</kbd></td><td>Turn left / right, alongside the Shift keys. Hold both sides to thrust.</td></tr>
    <tr><td>Hold both Shift keys</td><td>Thrust without turning.</td></tr>
    <tr><td>Release both Shift keys</td><td>Coast. Point back along your movement and thrust to brake.</td></tr>
    <tr><td>Menus: Left / Right Shift</td><td>Left selects the next option; Right confirms.</td></tr>
    <tr><td>Opening cards and cinematics: <kbd>Left</kbd> / <kbd>Right</kbd></td><td>Browse the preceding or next scene. In the story and finale, Space advances and holding Esc skips.</td></tr>
    <tr><td><kbd>Esc</kbd> / tap <strong>II</strong> in the HUD</td><td>Pause flight. Resume with the in-game menu.</td></tr>
    <tr><td>Mobile: hold left / right half below the HUD</td><td>Turn; hold both halves to thrust and release both to coast.</td></tr>
  </tbody>
</table>
<p>On mobile, the first title-screen tap requests fullscreen where supported. No bottom control bar.</p>

## One more flight

The first campaign flight opens with the introduction and an optional GitHub
username or guest choice. Once seen or skipped, continuing an unfinished first
flight does not replay the introduction; retrying a flight never does. Selecting
a completed first flight from the flight log shows its opening again. **Replay
Introduction** in the flight log returns to the log without launching a flight.
Later flights reuse a saved username, and endless bypasses the introduction.
Username entry uses the active CRT palette, including focus and selected text,
with a larger GitHub Invertocat, an **ENTER** button, and a secondary
**PLAY AS GUEST INSTEAD** button.

The opening advances on its own; Space or Right moves to the next shot, Left
returns to the previous one, and holding Esc skips straight to the username
choice. Advancing or skipping stops the outgoing shot's sound and reveals cleanly.

A subtle build SHA appears on menus and in flight for bug reports (not on
the loading, logo or opening-story screens). Arrow navigation
never interrupts username editing or rewinds the playable landing.

The playable landing is a live 0FUX News feed. The station logo and controls
sit below the tracking shot, and the newscaster appears in the closing report
after the catch or crash. On a successful catch, the tower rail acts as a thumb
while four hinged beams reach out from the vertical tower and curl around the
rocket like fingers around a beer bottle.
Both closing reports use the current CRT color theme.
The landing has no popup windows. A theme-unlock notice appears only after the
final newscast when that run newly completes the campaign; replays, practice,
and the ROCKETMAN shortcut do not repeat it.

## The objects

| Illustration | Field notes |
| --- | :--- |
| <img src="marketing/actors/player.gif" width="160" height="100" alt="Your rocket"> | **Your rocket.** Turn with either Shift, fire with both, and counter-thrust to brake. Pointing the nose does not redirect momentum. |
| <img src="marketing/actors/ghost.gif" width="160" height="100" alt="All-stars ghost"> | **All-stars ghost.** Race your saved best all-stars flight. An outline replay, not a second player or a collision hazard. |
| <img src="marketing/actors/asteroid.gif" width="160" height="100" alt="Asteroid"> | **Asteroid.** Solid rock with an unforgiving outline. Its glow is decoration. Its hull is not. |
| <img src="marketing/actors/drifting-asteroid.gif" width="160" height="100" alt="Drifting asteroid"> | **Drifting asteroid.** Crosses a marked lane. Read the rhythm and coast through instead of chasing the opening. |
| <img src="marketing/actors/sliding-asteroid.gif" width="160" height="100" alt="Sliding asteroid"> | **Sliding asteroid.** Oscillates along its track. Safe gaps are temporary, especially with a crate behind you. |
| <img src="marketing/actors/debris.gif" width="160" height="100" alt="Tumbling debris"> | **Tumbling debris.** Rotating wreckage drifts across its lane. Leave room for both ship and tether. |
| <img src="marketing/actors/patrol.gif" width="160" height="100" alt="Patrol drone"> | **Patrol drone.** Repeats a rectangular patrol. Predictable does not mean harmless. Pick your moment. |
| <img src="marketing/actors/rival.gif" width="160" height="100" alt="Salvage rival"> | **Salvage rival.** Races you to optional salvage. Beat it for 8% campaign fuel or 400 base points in endless. |
| <img src="marketing/actors/interceptor.gif" width="160" height="100" alt="Interceptor"> | **Interceptor.** Telegraphs its target, locks its aim, then charges. Dodge before the charge, not after. |
| <img src="marketing/actors/wall.gif" width="160" height="100" alt="Hull barrier"> | **Hull barrier.** A stationary wall with zero sympathy for momentum. Its marked edges define the solid footprint. |
| <img src="marketing/actors/satellite.gif" width="160" height="100" alt="Solar-array satellite"> | **Solar-array satellite.** Endless flight's tall pillars. Arrays, supports, and central bus fill a lethal rectangle. |
| <img src="marketing/actors/rotating-bar.gif" width="160" height="100" alt="Rotating barrier"> | **Rotating barrier.** A spinning turnstile with a dangerous sweep. Commit to the opening and keep the tail clear. |
| <img src="marketing/actors/shutter.gif" width="160" height="100" alt="Timed shutter"> | **Timed shutter.** Opens, warns, closes, and reopens. The fast route rewards timing; some flights offer a safer bypass. |
| <img src="marketing/actors/gravity-well.gif" width="160" height="100" alt="Gravity well"> | **Gravity well.** Bends velocity without turning your nose. Borrow the curve for a slingshot, but never touch the core. |
| <img src="marketing/actors/storm.gif" width="160" height="100" alt="The storm"> | **The storm.** Endless mode's advancing deadline. Keep moving forward or it catches up and ends the run. |
| <img src="marketing/actors/star.gif" width="160" height="100" alt="Required star"> | **Required star.** Collect every required star to unlock the exit. Campaign scoring rewards time, not pickup points. |
| <img src="marketing/actors/orbiting-star.gif" width="160" height="100" alt="Orbiting star"> | **Orbiting star.** A required collectible on a moving orbit. Lead the pickup instead of following behind. |
| <img src="marketing/actors/cargo.gif" width="160" height="100" alt="Precious cargo"> | **Precious cargo.** Fly close to auto-tether the crate. Take wide turns and settle it into its bay below 95 m/s. |
| <img src="marketing/actors/launch.gif" width="160" height="100" alt="Launch pad"> | **Launch pad.** Your starting marker, not a wall. The rest of the flight is your problem. |
| <img src="marketing/actors/checkpoint.gif" width="160" height="100" alt="Practice checkpoint"> | **Practice checkpoint.** Remembers a reached checkpoint for retries. Unlimited practice fuel, no records or progression. |
| <img src="marketing/actors/delivery.gif" width="160" height="100" alt="Delivery bay"> | **Delivery bay.** The dashed ring is home for your crate. Slow the cargo below 95 m/s, deliver it, then finish. |
| <img src="marketing/actors/exit.gif" width="160" height="100" alt="Exit portal"> | **Exit portal.** Unlock with all required stars and completed delivery. Precision exits require a landing below 95 m/s. |

## The leaderboards

Each campaign flight has an online top 10, ranked by completion time. The table
shows rank, username, then time. Set a username to enter it; the GitHub mark
and fixed `@` prefix identify the optional account name. Startup loads all 23
top-ten boards in one batch request; the carousel rotates cached tables without
downloading them again. Opening a flight's score screen or selecting Refresh
still requests that board. Changing your username batch-refreshes the boards when
there are eligible saved records and
submits saved best times under the new name wherever they make the top 10
or improve that name's entry. Only bests set by that name, or by a guest, are
sent: each saved best records the pilot who set its score, so switching from one
name to another on a shared device never posts the first pilot's times under the
second. Bests saved before this tagging existed are only claimed when a device
that never had a username names its pilot for the first time. Each pilot on a
device keeps their own best times and all-stars ghost (guests share one), so a
new name's first finish is a **NEW BEST TIME!** even if someone else on the
device was faster, and you only ever race your own ghost. Saves from before
this keep their ghosts with whoever was signed in. Unlocks and the Flight Log
stay shared by everyone on the device.

New eligible runs go straight to server validation, without a leaderboard
preflight. During the session, equal or slower runs are skipped only when that
username and board already have a server-acknowledged best. Stale public tables
cannot block a new run. Changed submission receipts include updated standings
when available, avoiding a follow-up download; unchanged receipts trigger none.
Older servers fall back to individual startup reads and a single-board refresh
after a changed receipt. Batch failures do not fan out into repeated reads.

A run only counts if its flight matches the layout hash its board publishes.
Cosmetic extras that cannot change a time, such as flight 2's orbitable support
satellite, are left out of that hash, so adding one never quietly unranks a
flight. The test suite checks that every flight still matches its board.

## The source

Build outputs and logs stay local and are ignored by Git. Unused image-generation
drafts in `generated_images/` are also excluded from Git and Godot imports;
finished game and marketing assets remain in `assets/` and `marketing/`.

## The credits

@leereilly (Vibing)
@callumreilly (Playtesting)
@alistairreilly (Playing GTA6 instead)
@michellereilly (Modeling)

The in-game **CREDITS** screen also credits the music: Casualty by White Bat
Audio (Free Cyberpunk Loop Pack) and Pondering the Cosmos by Ruskerdax (CC0,
OpenGameArt.org). See [The soundtrack](#the-soundtrack).

## The inspiration

- Neon Skylines (my favorte Game Off entry of all time)
- Elon's flying cars the week
- The theme, SHIFT obv.

## The license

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
[Third-party notices](THIRD_PARTY_NOTICES.md) and the soundtrack section below.

For releases, make `LICENSE`, `EULA.md`, and `THIRD_PARTY_NOTICES.md` accessible
alongside the download or browser game, and include required notices for the
exact Godot build and bundled assets. The repository documents alone do not
automatically appear in exported builds.

## The soundtrack

Campaign flights rotate through **Casualty** by White Bat Audio, from the
[Free Cyberpunk Loop Pack](https://whitebataudio.itch.io/free-cyberpunk-loop-pack)
([download](https://drive.google.com/file/d/12_5XMvwcfZ27XpO-JsbWPFKsjld812bT/view)).
Flights alternate loops 1 and 2. Loop 3 plays on the main menu, through the
opening sequence, and during the landing finale instead of during maps.
Endless runs play **Pondering the Cosmos** by Ruskerdax. All tracks loop at their original
pitch and follow the game's music volume, mute, and pause settings. Returning
to the title restores Casualty Loop 3.
Crashing stops the music without silencing crash effects. Retrying the map
restarts its song from the beginning, including automatic retries.

The cutscenes play the main menu music, Casualty Loop 3, throughout. The
opening layers its own sound bridges on top: a newsroom sting and
bed, signal static that starts as a faint crackle before the second report, a
faint cabin hum, and an eligibility chime. Each is
individually tunable in **AUDIO** settings under its **STORY /** entry.

## The themes

All six **CAMERA & DEPTH** effects default to **ON** for fresh settings and
missing preferences in older saves. Explicit saved OFF choices are preserved,
and Reduced Motion / High Contrast still suppress the relevant effects.
The audio mixer no longer exposes a quality/sample-rate setting; existing
saved audio quality is retained internally.

Complete all the levels and you'll unlock 11 new themes. Each preview loops the opening's rocket-upgrade shot.

| | | | |
|:-:|:-:|:-:|:-:|
| <img src="marketing/themes/wake-up-defaultamber.gif" width="240" alt="Default Amber"><br>Default Amber | <img src="marketing/themes/wake-up-greenterminal.gif" width="240" alt="Green Terminal"><br>Green Terminal | <img src="marketing/themes/wake-up-arcticradar.gif" width="240" alt="Arctic Radar"><br>Arctic Radar | <img src="marketing/themes/wake-up-synthwavesunset.gif" width="240" alt="Synthwave Sunset"><br>Synthwave Sunset |
| <img src="marketing/themes/wake-up-lunarmonochrome.gif" width="240" alt="Lunar Monochrome"><br>Lunar Monochrome | <img src="marketing/themes/wake-up-martiandust.gif" width="240" alt="Martian Dust"><br>Martian Dust | <img src="marketing/themes/wake-up-deepseasonar.gif" width="240" alt="Deep-Sea Sonar"><br>Deep-Sea Sonar | <img src="marketing/themes/wake-up-ultraviolet.gif" width="240" alt="Ultraviolet"><br>Ultraviolet |
| <img src="marketing/themes/wake-up-solarflare.gif" width="240" alt="Solar Flare"><br>Solar Flare | <img src="marketing/themes/wake-up-bubblegumarcade.gif" width="240" alt="Bubblegum Arcade"><br>Bubblegum Arcade | <img src="marketing/themes/wake-up-electricblueprint.gif" width="240" alt="Electric Blueprint"><br>Electric Blueprint | <img src="marketing/themes/wake-up-redalert.gif" width="240" alt="Red Alert"><br>Red Alert |

## The future

Maybe I'll keep working on this.
