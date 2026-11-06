---
name: godot-gdscript
description: Implement or refactor Godot GDScript gameplay, scene composition, resources, and signal wiring. Use for .gd or .tscn changes, node lifecycle bugs, or scene ownership problems.
---

# Godot GDScript

## Workflow

1. Read the project's engine configuration, contributing instructions, and
   nearest working implementation. Finish with the relevant engine version,
   node ownership, and current test command identified.
2. Trace the behavior from input through simulation to presentation. For
   SHIFT HAPPENS, read [project bindings](../godot-input/references/shift-happens.md).
   Finish with the affected call sites and preserved behavior named.
3. Add a focused regression test for the changed behavior. Demonstrate its
   failure before applying the fix.
4. Implement the smallest change using typed parameters, return values, and
   state. Keep physics in the existing fixed-step simulation. Separate
   simulation state from drawing, audio, and menu transitions.
5. Connect signals at the owning node's lifecycle boundary. Verify spawned
   nodes have a parent before tree-dependent work and references remain valid
   across retries, scene replacement, and queued deletion.
6. Run the existing checker and affected suites. For import checking or
   SceneTree suites, use the [Godot test runner](../godot-testing/SKILL.md).
   Finish only after the actual command succeeds and its log is checked.

## Implementation rules

- Follow the detected Godot version's API, not an assumed latest version.
- Use scene composition and existing helpers before introducing an autoload.
- Declare data that designers should edit through typed exports or Resources.
- Use signals for events crossing ownership boundaries; retain straightforward
  local calls inside one component.
- Handle optional nodes and resources at the boundary where absence is valid.
  Treat required missing dependencies as actionable errors.
- Keep saved identifiers and existing scene/resource paths compatible.
- Preserve the project's established formatting and localization.

## Deliverable

Provide the implementation, focused tests, commands and outcomes, and any
remaining platform-specific verification. Compilation alone proves neither
input handling nor rendered output.
