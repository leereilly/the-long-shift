---
name: sprite-animation
description: Design and export pixel-art animation loops and one-shot effects. Use for thrust, explosions, pickups, sprite sheets, frame timing, pivots, and Godot sprite-animation integration.
---

# Sprite Animation

## Workflow

1. Apply [pixel-art-fundamentals](../pixel-art-fundamentals/SKILL.md) and read
   [the animation brief](references/animation-brief.md). Finish with a named
   event/state, frame budget, playback mode, duration, and pivot.
2. Block the key poses at native size, then add only the in-betweens that
   improve timing or readability. Keep the canvas and pivot consistent.
3. Preview at the intended speed against the game background. For a loop,
   inspect the last-to-first transition; for a one-shot, inspect trigger,
   final frame, cleanup, and retrigger behavior.
4. Export an editable source or generator, a row-major PNG sheet, and its
   manifest. Record positive durations per frame and whether playback loops.
   Use the pixel-art validator to check dimensions, palette, alpha, and
   timing metadata and generate 1x/4x previews.
5. Integrate with the detected engine's existing animation/event mechanism.
   In Godot, choose SpriteFrames, AnimationPlayer, or the existing procedural
   effect based on ownership and timing; keep gameplay state authoritative.
6. Trigger the animation in game, including rapid retrigger, pause/resume,
   death/retry, and reduced-motion settings. Finish with a capture or
   equivalent observed evidence and the affected regression checks passing.

## Quality gates

- Stable canvas/pivot, intentional bounds, and documented pixel scale.
- Timings survive export/import; sheet order matches the runtime animation.
- Thrust loops last only while thrust is active. Explosions clean up once.
- Pickup effects distinguish acquisition from persistent collectible artwork.
- Seamless loops avoid a duplicated end-frame dwell unless intentional.
- Collision footprints remain independent from decorative frame extents.

## Deliverable

Source, sheet, manifest, timing/loop/pivot metadata, previews, validation,
and integration evidence. An exported sheet alone does not establish that
the runtime animation plays correctly.
