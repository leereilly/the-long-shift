---
name: godot-input
description: Implement and verify Godot keyboard state, simultaneous buttons, input transitions, focus loss, and browser/native parity. Use for Shift-key controls, stuck inputs, menu navigation, or input regressions.
---

# Godot Input

## Workflow

1. Identify the physical inputs, action mapping, and simulation boundary.
   For SHIFT HAPPENS, read the [two-button contract and project bindings](references/shift-happens.md).
   Finish with a truth table covering every input state.
2. Trace platform events into independent button states. Check physical
   location, repeat events, text-entry ownership, and which node consumes
   the event. Finish with one authoritative state transition path.
3. Test each row of the truth table, both press orders, both release orders,
   repeated keydown, rapid taps, and held buttons across pause/resume.
   Assert state, heading, velocity, fuel, and activation counts as applicable.
4. Exercise focus loss and visibility changes while either or both buttons
   are held. Verify keys clear, unsafe play pauses, and resuming cannot
   create an unrequested action.
5. Run deterministic simulation and integration tests through the
   [Godot testing workflow](../godot-testing/SKILL.md).
6. Verify real native events and the exported browser path separately.
   Record the platform, input sequence, observed result, and evidence.
   Synthetic calls to an input helper establish logic coverage, not physical
   keyboard or browser-event coverage.

## Quality gates

- Simultaneous buttons produce their combined action immediately.
- Releasing one button produces the remaining button's action immediately.
- Repeat events cannot toggle state or double-count activations.
- Input state is cleared on the relevant focus/visibility transition.
- Menus and text fields receive the events intended for them.
- Platform workarounds are scoped to that platform and tested for the
  failure they address.

## Deliverable

Provide the input matrix, regression test, executed checks, and platform
coverage. Label untested hardware and browser cases explicitly.
