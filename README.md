<p align="center">
    <img src="marketing/logo-thrusters-loop-1920.webp" width="50%" alt="Shift Happens logo" />
</p>

**Two keys. One rocket. Zero brakes.**

[**Play in your browser**](https://leereilly.net/shift-happens/) · Desktop keyboard required.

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

| Physical keys | In flight | In menus |
| --- | --- | --- |
| Left Shift | Rotate counterclockwise | Select next option |
| Right Shift | Rotate clockwise | Confirm selection |
| Both | Thrust forward | — |
| Neither | Coast | — |
| Esc | Open pause menu | Go back one menu level (resume from pause; prompt to exit on main menu) |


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
