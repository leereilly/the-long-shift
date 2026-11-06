---
name: pixel-art-fundamentals
description: Create, critique, and validate pixel-art sprites, tiles, and palettes. Use for retro asset design, silhouette reviews, sprite exports, or checking dimensions, alpha, and palette compliance.
---

# Pixel Art Fundamentals

## Workflow

1. Read `docs/ART_DIRECTION.md` from the repository root before creating
   assets. In another project, establish its art direction first. Finish
   with the target platform, pixel dimensions, palette, and intended use.
2. Establish silhouette, pivot, and visual hierarchy at native resolution.
   Make a rough asset and inspect it against the actual game background.
3. Build deliberate pixel clusters, consistent edge treatment, and restrained
   shading. Source pixels are fully opaque or fully transparent. Keep glow,
   bloom, and scanlines in a separate presentation layer.
4. Export PNG plus an editable source or reproducible generator. Record the
   sheet/frame dimensions, frame count, palette, and color limit in an asset
   manifest using [the example](references/asset-manifest.example.json).
5. Run the validator from the repository root:

   ```sh
   python3 .github/skills/pixel-art-fundamentals/scripts/validate-sprites.py \
     path/to/asset.json --preview-dir build/art-previews
   ```

   Pillow is required; its dependency declaration is in
   `scripts/requirements.txt`. Finish when validation exits zero and the
   1x/4x nearest-neighbor previews exist.
6. Review those previews and an in-game placement. Confirm silhouette,
   contrast, scale, and hazard/reward identity. A validator pass checks
   encoding constraints, not artistic readability.

## Deliverables

- Editable source or generator and exported PNG.
- JSON manifest beside the asset; its image path is relative to that manifest.
- Native-size and 4x previews.
- Validation result and gameplay-readability observation.

For multiple frames, also use [sprite-animation](../sprite-animation/SKILL.md).
Use generated concepts as references, then normalize the actual game asset
to its required pixel grid and palette.
