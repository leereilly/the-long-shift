# SHIFT HAPPENS art direction

## Identity

The default cabinet is warm amber/orange against near-black, with crisp
geometric spacecraft, clear negative space, and restrained arcade detail.
Hazards, rewards, exits, and cargo must differ by shape as well as color.
The Godot game is primarily procedural/vector-like; new sprites should
complement that treatment rather than replace it without an explicit request.

`scripts/palette.gd` is authoritative for runtime theme mappings. The default
source-asset palette for a new small sprite is:

| Color | Role |
| --- | --- |
| `#120B08` | Ink/background, when an opaque background is needed |
| `#FFB32E` | Primary amber |
| `#FF8C24` | Hazard/orange accent |
| `#FFE1A3` | Phosphor/highlight |

Declare any asset-specific extension in its manifest and explain why it is
needed. These four colors are a starter sprite palette, not a restriction
on existing photos, theme variants, generated gradients, or CRT output.
Respect the selected runtime theme when integrating new art.

## Pixel rules

Choose native dimensions and a consistent pixel scale before production.
Use fully opaque or fully transparent source pixels, nearest-neighbor
scaling, stable pivots, and deliberate clusters. Treat silhouette readability
at 1x as a requirement. Keep glow, scanlines, bloom, and distortion separate
from the source sprite so display settings remain effective.

For NES assets, use `NES/README.md` and `NES/tools/assets.py`: NES palette
indices, tile sizes, CHR/OAM budgets, and emulator output take precedence over
these RGB export examples. A PNG palette check does not validate NES hardware.

## Asset handoff

Include editable source or a reproducible generator, PNG, dimension/palette
manifest, 1x/4x previews, and a native-resolution gameplay placement. Animated
assets additionally declare row-major frame order, timings, pivot, playback
mode, and event ownership.

Review against an actual dark gameplay background with CRT effects both
enabled and disabled. Reduced-motion and individual effect controls remain
part of the integration acceptance criteria.
