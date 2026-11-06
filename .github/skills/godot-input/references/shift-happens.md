# SHIFT HAPPENS bindings

Use this reference only when working in SHIFT HAPPENS. In another repository,
identify the corresponding input adapter, simulation, and tests before using
the workflow.

## Control contract

| Left Shift | Right Shift | Flight action |
| --- | --- | --- |
| Released | Released | Coast with existing momentum |
| Held | Released | Rotate counterclockwise |
| Released | Held | Rotate clockwise |
| Held | Held | Thrust without rotating |

Heading changes preserve existing velocity. Counter-thrust is the brake.
Rotation/coasting consume no fuel. Menu Left Shift advances selection;
Right Shift confirms. Esc's behavior depends on the active screen.

## Where to look

- `README.md`: current behavior, menu semantics, and platform expectations.
  `prompt.txt` is an older brief, not the current implementation contract.
- `project.godot`: engine target and physics tick rate.
- `scripts/main.gd`: `_input`, `_install_web_input`, `_web_key`,
  `_key_changed`, `_lose_focus`, and the game/menu lifecycle.
- `scripts/flight.gd`: `FlightWorld.step`, deterministic motion and events.
- `scripts/interface.gd`: menu selection and HUD presentation.
- `scripts/crt_display.gd`: viewport input forwarding and display composition.
- `tests/run.gd`: flight, input transitions, focus, menus, save, and campaign
  regression checks. Follow its SceneTree runner and nonzero failure exit.
- `tests/render.gd`: graphics-dependent rendering checks.
- `tests/audio.gd`: real-driver audio checks; intentionally fails headless.
- `tools/check.sh`: established headless import and mechanics check.
- `tools/export_web.sh`: established web export.

## Platform traps

Native Shift events require physical location; a generic Shift key name does
not identify the side. The current macOS adapter compensates for aggregate
modifier-state events; preserve its release semantics when changing it.
Browser input identifies `ShiftLeft` and `ShiftRight` by `KeyboardEvent.code`
and clears input on blur/visibility changes. Text entry has separate ownership.

Test real events on each affected platform after testing helper functions.
Avoid replacing the established adapter with generic InputMap actions unless
the task explicitly changes the control contract.

For an explicitly requested NES change, use `NES/README.md` and the NES tests:
its B/A controller mapping is a separate adapter, not a Godot keyboard mapping.
