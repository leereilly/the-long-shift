---
name: game-feel
description: Tune game responsiveness, thrust, momentum, braking, impact feedback, and retry pacing. Use when movement feels sluggish, actions lack feedback, difficulty changes, or a playtest needs measurable hypotheses.
---

# Game Feel

## Workflow

1. State one player-facing problem and one testable hypothesis. Define a
   baseline route/input trace and observable measures before editing.
   For SHIFT HAPPENS, read the [control contract](../godot-input/references/shift-happens.md).
2. Record the baseline: acceleration, turn time, stopping distance, drift,
   burn count, failure reason, and retry delay as relevant. Keep the seed,
   timestep, route, and starting state fixed for comparison.
3. Change one coherent group of parameters. Separate changes to physical
   response from presentation changes so the cause remains identifiable.
4. Layer proportionate feedback: ignition, sustained thrust, pickup,
   collision, destruction, and completion should be distinguishable.
   Use the existing audio, particle, camera, and timing hooks.
5. Replay the baseline and a demanding edge case. Finish with measured
   before/after results plus a real-time play observation.
6. Run [mechanics tests](../godot-testing/SKILL.md) and check accessibility
   settings, pause, retries, and saved preferences. Feedback must stop or
   resume consistently with the event it represents.

## SHIFT HAPPENS invariants

- Turning changes heading, not existing momentum.
- Braking remains deliberate counter-thrust; steering assistance changes
  the mechanic and requires an explicit design decision.
- Keep collision geometry independent from decorative glow and particles.
- Ordinary exits, precision bays, and cargo exits retain distinct acceptance
  rules.
- Presentation effects preserve readable hazards and respect their individual
  settings and reduced-motion behavior.

In another game, replace these invariants with that game's stated contract.

## Deliverable

Report the hypothesis, changed parameters, measurements, selected result, and
executed checks. Include a short capture when a visual/audio claim needs it.
Leave unrelated balance and art decisions unchanged.
