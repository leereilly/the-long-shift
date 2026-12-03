<p align="center">
  <a href="https://leereilly.itch.io/the-long-shift"><img src="marketing/gameplay/moving-gauntlet-logo.gif" width="50%" alt="The Long Shift logo above a looping flight through the moving gauntlet" /></a>
  <img src="review.gif" width="50%" />
</p>

## The summary

A single-player, amber-CRT vector momentum arcade game made in Godot. Twenty-two handcrafted flights and a procedurally-generated expedition across five worlds, a rocket-landing finale, plus seeded endless survival.

[Play The Long Shift on itch.io](https://leereilly.itch.io/the-long-shift).

## The story

Teslop put a car in space for the publicity. Starleak filled the neighborhood with satellites. Spaceflex says its landing tower can catch a rocket.

You’re about to find out how much of that was marketing.

Starman and his roadster have been circling the sun for eight years. Their long shift in space could soon be over. All you have to do is dodge asteroids, tow corporate space junk, and land a rocket on live TV using two Shift keys.

Nobody’s coming to get you. Anol Musk looks forward to your return!

SHIFT HAPPENS.

## The ~~gameplay~~ GIFs

| Vertical shaft climb | Asteroid figure eight |
| --- | --- |
| [<img src="marketing/gameplay/slalom-near-misses.gif" width="460" alt="Rocket climbs a vertical shaft through alternating horizontal wall gaps">](gameplay/slalom-near-misses.gif) | [<img src="marketing/gameplay/drift-race.gif" width="460" alt="Rocket traces a complete figure eight between asteroids in a fixed wide shot">](gameplay/drift-race.gif) ||

| Moving gauntlet | Twin-well gravity circuit |
| --- | --- |
| [<img src="marketing/gameplay/moving-gauntlet.gif" width="460" alt="Rocket drifts between moving asteroids, spinning bars, and narrow gates">](gameplay/moving-gauntlet.gif) | [<img src="marketing/gameplay/gravity-hairpin.gif" width="460" alt="Rocket sweeps around two gravity wells in a wide elliptical circuit">](gameplay/gravity-hairpin.gif) |

## The controls

<table>
  <thead><tr><th>Control</th><th>Action</th></tr></thead>
  <tbody>
    <tr><td><kbd>Left Shift</kbd></td><td>Turn left.</td></tr>
    <tr><td><kbd>Right Shift</kbd></td><td>Turn right.</td></tr>
    <tr><td>Hold both Shift keys</td><td>Thrust without turning.</td></tr> In the story and finale, Space advances and holding Esc skips.</td></tr>
    <tr><td>Mobile: hold left / right half below the HUD</td><td>Turn; hold both halves to thrust and release both to coast.</td></tr>
  </tbody>
</table>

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

You're lookin' at it.

## The credits

@leereilly (Vibing)
@callumreilly (Playtesting)
@alistairreilly (Playing GTA6 instead)
@michellereilly (Modeling)

The in-game **CREDITS** screen also credits the music: Casualty by White Bat Audio (Free Cyberpunk Loop Pack) and Pondering the Cosmos by Ruskerdax (CC0, OpenGameArt.org). See [The soundtrack](#the-soundtrack).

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


## The themes

Complete all the levels and you'll unlock 11 new themes. Each preview loops the opening's rocket-upgrade shot.

| | | | |
|:-:|:-:|:-:|:-:|
| <img src="marketing/themes/wake-up-defaultamber.gif" width="240" alt="Default Amber"><br>Default Amber | <img src="marketing/themes/wake-up-greenterminal.gif" width="240" alt="Green Terminal"><br>Green Terminal | <img src="marketing/themes/wake-up-arcticradar.gif" width="240" alt="Arctic Radar"><br>Arctic Radar | <img src="marketing/themes/wake-up-synthwavesunset.gif" width="240" alt="Synthwave Sunset"><br>Synthwave Sunset |
| <img src="marketing/themes/wake-up-lunarmonochrome.gif" width="240" alt="Lunar Monochrome"><br>Lunar Monochrome | <img src="marketing/themes/wake-up-martiandust.gif" width="240" alt="Martian Dust"><br>Martian Dust | <img src="marketing/themes/wake-up-deepseasonar.gif" width="240" alt="Deep-Sea Sonar"><br>Deep-Sea Sonar | <img src="marketing/themes/wake-up-ultraviolet.gif" width="240" alt="Ultraviolet"><br>Ultraviolet |
| <img src="marketing/themes/wake-up-solarflare.gif" width="240" alt="Solar Flare"><br>Solar Flare | <img src="marketing/themes/wake-up-bubblegumarcade.gif" width="240" alt="Bubblegum Arcade"><br>Bubblegum Arcade | <img src="marketing/themes/wake-up-electricblueprint.gif" width="240" alt="Electric Blueprint"><br>Electric Blueprint | <img src="marketing/themes/wake-up-redalert.gif" width="240" alt="Red Alert"><br>Red Alert |

## The future

Maybe I'll keep working on this.
