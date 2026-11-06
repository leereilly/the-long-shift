---
name: godot-testing
description: Run Godot import checks, deterministic gameplay tests, input regressions, rendered checks, and audio verification. Use for gameplay QA, a regression report, CI failures, or validating a Godot change.
---

# Godot Testing

## Workflow

1. Read the project's test commands and runner conventions. For SHIFT
   HAPPENS, read [project bindings](../godot-input/references/shift-happens.md).
   Finish with the changed behavior and the smallest suite that covers it.
2. For a bug fix, create a focused failing test. Use a fixed timestep, seed,
   input trace, and isolated save path where relevant. A failure must reach
   a nonzero process exit.
3. Run import and affected mechanics checks. Use existing GUT/gdUnit4 or
   SceneTree suites; keep the project's current framework. This portable
   runner handles import plus SceneTree scripts:

   ```sh
   python3 .github/skills/godot-testing/scripts/check-project.py --project .
   ```

   It discovers `res://tests/run.gd` when present. Use `--import-only` for an
   import check, or repeat `--suite res://path/to/test.gd` to select suites.
   Read the report's actual phases: import-only is not gameplay coverage.
4. Inspect the command's exit status and logs. A zero exit containing Godot
   script errors is still a failure. The runner records logs and `report.json`
   under `build/skill-checks/` and fails on errors or timeouts.
5. For rendering changes, run the graphics-dependent suite in a graphical
   session using `--graphical-suite res://tests/render.gd`. For mixer claims,
   use the real-driver audio suite similarly. Headless checks establish
   neither final pixels nor audible playback.
6. Check actual native/browser input when input adapters change. Use
   [godot-input](../godot-input/SKILL.md) for the transition matrix. Capture
   screenshots at matching state, seed, resolution, and display settings
   when comparing visual output.

## Completion

Report executed commands, exit codes, covered behavior, and evidence paths.
For each failure, give reproduction steps, expected/observed behavior, and
the relevant log or image. Keep skipped/unavailable checks distinct from
passing checks. Existing automated tests plus one screenshot do not prove
every level is playable or every platform works.
