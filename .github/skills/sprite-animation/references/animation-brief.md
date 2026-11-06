# Animation brief

Fill only the fields needed for the requested asset.

| Field | Decision |
| --- | --- |
| Event or state | What starts playback? What stops or retriggers it? |
| Platform | Godot/browser/NES/other, with the applicable tile/frame budget |
| Frame size and count | Exact native pixels; include transparent margins |
| Pivot | Same coordinate in every frame |
| Timing | Per-frame milliseconds and total duration |
| Playback | Loop or one-shot; final-frame and cleanup behavior |
| Directionality | Authored directions, rotation, or safe mirroring |
| Palette | Approved opaque colors; transparency policy |
| Integration | Owning node, state/event source, resource path |
| Evidence | Native-size preview and in-game trigger/retrigger observation |

Use short varied flame cycles for sustained thrust, a readable silhouette
breakup for destruction, and a brief distinct accent for pickups. Treat these
as starting hypotheses, not a required frame count or style.

The sprite manifest validates grid, colors, alpha, and optional timing.
Loop quality, pivots, and runtime triggers require visual/integration review.
