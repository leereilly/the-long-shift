# SHIFT HAPPENS: NES

**Two buttons. One rocket. Zero brakes.**

A native NES homebrew adaptation, written in C and 6502 assembly. No Godot,
browser, BIOS, commercial ROM, or external game assets are required.

## Play

First [build the ROM](#build) with `make -C NES` from the repository root.
Generated ROMs are not committed. Open **`shift-happens.nes`** from this folder
in an NES emulator:

```sh
fceux NES/shift-happens.nes
```

The cartridge uses standard mapper 0 (NROM), NTSC timing, vertical mirroring,
and battery-backed RAM. Keep the emulator's battery-save support enabled.
Mesen should also support this cartridge format, but has not been tested.

| Controller | In flight | In menus |
| --- | --- | --- |
| B alone | Turn counterclockwise | Next option |
| A alone | Turn clockwise | Confirm |
| A + B | Thrust without turning | Use individual presses |
| Neither | Coast | - |
| Start | Pause / resume | Back, where indicated |
| D-pad | No steering | Navigate menus / flight log |
| Select | - | Return to title from campaign results |

Map A and B to two independently detectable keys or controller buttons.
Rotation never changes existing momentum. To brake, coast, turn around,
then thrust against your velocity.

Walls and orange rocks/bars are lethal. Stars are optional. Round exit
portals accept any speed unless marked with a flashing `!`; these precision
exits require a HUD speed below 95. Dashed square delivery bays also require
slow movement.

Fly close to a cargo crate to attach its spring tether automatically. Both
the crate and rocket can crash. Deliver the crate intact to open the exit.
Fuel is used only while thrusting. Empty fuel permits five seconds of final
coasting. Campaign crashes restart automatically after a short explosion.

## Content

- Twenty individually authored, horizontally scrolling flights across
  Learning to Shift, Tight Squeeze, Gravity Sucks, Special Delivery, and
  Shift Gets Real.
- Gradual lessons in thrust, coasting, turning, braking, precision exits,
  gravity, moving hazards, and cargo delivery.
- A flight log with unlocks, best times, and five independent mastery targets:
  finish, all stars, par time, at least 90% fuel, and the course's burn limit.
  Targets accumulate across successful attempts.
- Seeded endless survival: slalom corridors, open recovery stretches,
  narrower late-course gaps, stars, near misses, multipliers, and an
  accelerating pursuing storm. Retry preserves the seed. Backtracking
  cannot farm distance or near-miss points.
- A skippable three-part transmission, three offline pilot callsigns,
  pause/retry menus, and persistent music/SFX toggles.
- Original generated amber pixel art, sixteen rocket orientations, and
  native NES APU music and effects.

This is an NES-specific adaptation, not a pixel-for-pixel port. Courses are
redesigned for a 256x240 display. Gravity uses a bounded piecewise field and
cargo uses a fixed-point spring. The introduction uses text transmissions
instead of photographs. Moving encounters are drifting rocks and rotating
bars rather than the Godot version's complete enemy roster. Endless uses
seeded corridor layouts rather than all of the Godot encounter types.
There are no network lookups, shaders, recorded MP3s, or emulator-only effects.

## Build

Requirements: **cc65**, Make, and Python 3. No Python packages are needed.
On macOS, cc65 is available with `brew install cc65`.

From the repository root:

```sh
make -C NES
```

This generates the original CHR artwork, compiles the cartridge, and writes
`NES/shift-happens.nes` (40,976 bytes). The intermediate ROM, linker map, and
debugger labels are in `NES/build/`.

```sh
make -C NES debug
```

`NES/build/shift-happens-debug.nes` permits launching any of the twenty flights
from **FLIGHT LOG**, without needing to unlock them first. The normal ROM
still enforces unlocks.

## Test

Host-side mechanics tests use the system C compiler with address and
undefined-behavior sanitizers:

```sh
make -C NES test
```

Optional ROM integration tests require Node.js and the pinned JSNES test
dependency. These execute the compiled 6502 ROM, not a JavaScript port:

```sh
cd NES
npm ci
make verify
```

They check graphics, actual APU audio, simultaneous-button release order,
scrolling, pause, a controller-only first-flight completion, battery saves
across a fresh emulator instance, precision exits, cargo attachment/crashes,
automatic retries, seeded endless retry, audio settings, and intro replay.
Later-mechanic tests use the debug cartridge and RAM setup to reach specific
scenarios. Timing assertions cover quiet courses, visible hazards, cargo,
and active gravity with cargo. Screenshots and `validation.json` go to `build/`.

For native **FCEUX** validation, install FCEUX and run:

```sh
make -C NES fceux-test
```

The runner opens an emulator window, supplies controller input, checks the
first flight and battery persistence across a power cycle, captures
screenshots, and exits automatically. It uses a temporary HOME so it cannot
replace your normal emulator settings or saves. A graphical session is
required; the report is `NES/build/fceux-validation.txt`.

Validated with FCEUX 2.7.0 (new PPU) and JSNES 2.1.0. All twenty layouts have
host-side geometry checks; later mechanics have targeted ROM tests. This is
not a claim that every flight has received a full human playthrough.
Physical hardware and Mesen remain untested. PAL timing is not retuned.

## Hardware budget

| Region | Purpose |
| --- | --- |
| `$0000-$00FF` | Zero page, including cc65 runtime registers |
| `$0100-$01FF` | Hardware stack |
| `$0200-$02FF` | 64-sprite OAM shadow |
| `$0300-$06FF` | Globals and static locals, linker-limited to 1 KiB |
| `$0700-$07FF` | Reserved 256-byte C stack |
| `$6000-$607F` | Versioned, checksummed battery save |
| `$6100-$6FFF` | 3,840-byte campaign terrain cache in cartridge RAM |
| `$8000-$FFFF` | 32 KiB PRG ROM, including reset/NMI/IRQ vectors |
| PPU `$0000-$1FFF` | 8 KiB generated CHR ROM |

The header declares 8 KiB cartridge RAM. Only 128 bytes are meaningful save
data; the terrain cache is regenerated when needed and is never trusted
after a reboot. There is no heap or floating-point game math.

The renderer respects the normal 64-sprite/eight-per-scanline limits.
Background columns stream through two nametables; a bounded 24-tile update
and OAM DMA run in vblank. HUD sprites remain screen-fixed. Terrain caching
and deferred HUD formatting keep expensive terrain generation out of flight
frames. Each rocket axis moves at most 2.25 pixels per physics tick, below
the smallest collision footprint, preventing traversal through thin walls.

`src/game.c` is the portable deterministic game core, `src/levels.c` contains
the authored flights, `src/main.c` handles presentation and menus,
`src/hardware.s` handles NMI/input/OAM, and `tools/assets.py` regenerates every
graphics tile. The linker fails rather than silently overflowing the
cartridge's PRG or internal RAM budgets.
