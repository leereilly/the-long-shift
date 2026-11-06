#!/usr/bin/env python3
"""Validate PNG sprite sheets against explicit dimensions and opaque palettes."""

import argparse
import json
import math
from pathlib import Path
import re
import sys

try:
    from PIL import Image
except ImportError:
    raise SystemExit("Pillow is required. Install this skill's scripts/requirements.txt.") from None


def positive_integer(value, name):
    if type(value) is not int or value <= 0:
        raise ValueError(f"{name} must be a positive integer")
    return value


def dimensions(value, name):
    if not isinstance(value, list) or len(value) != 2:
        raise ValueError(f"{name} must contain width and height")
    return tuple(positive_integer(item, name) for item in value)


def validate_asset(manifest, preview_dir=None):
    manifest = Path(manifest).resolve()
    data = json.loads(manifest.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise ValueError("manifest must be a JSON object")
    size = dimensions(data.get("size"), "size")
    frame_size = dimensions(data.get("frame_size"), "frame_size")
    count = positive_integer(data.get("frame_count"), "frame_count")
    limit = positive_integer(data.get("max_colors"), "max_colors")
    if size[0] * size[1] > 16_777_216:
        raise ValueError("sprite sheet exceeds the 16-megapixel validation limit")
    if any(size[i] % frame_size[i] for i in range(2)):
        raise ValueError("sheet dimensions must be multiples of frame dimensions")
    if (size[0] // frame_size[0]) * (size[1] // frame_size[1]) != count:
        raise ValueError("frame_count must match the complete sheet grid")
    allow_transparency = data.get("allow_transparency", True)
    if type(allow_transparency) is not bool:
        raise ValueError("allow_transparency must be a boolean")
    colors = data.get("palette")
    if not isinstance(colors, list) or not colors:
        raise ValueError("palette must be a nonempty list of #RRGGBB colors")
    palette = set()
    for color in colors:
        if not isinstance(color, str) or not re.fullmatch(r"#[0-9a-fA-F]{6}", color):
            raise ValueError("palette entries must be opaque #RRGGBB colors")
        palette.add(tuple(int(color[i:i + 2], 16) for i in (1, 3, 5)) + (255,))
    if "durations_ms" in data:
        durations = data["durations_ms"]
        if not isinstance(durations, list) or len(durations) != count:
            raise ValueError("durations_ms must contain one duration per frame")
        if any(
            type(value) not in (int, float) or not math.isfinite(value) or value <= 0
            for value in durations
        ):
            raise ValueError("frame durations must be positive finite milliseconds")
    image_name = data.get("image")
    if not isinstance(image_name, str) or not image_name or Path(image_name).is_absolute():
        raise ValueError("image must be a path relative to the manifest")
    image_path = (manifest.parent / image_name).resolve()
    if not image_path.is_relative_to(manifest.parent):
        raise ValueError("image must stay within the manifest folder")
    with Image.open(image_path) as source:
        if source.format != "PNG" or getattr(source, "n_frames", 1) != 1:
            raise ValueError("export a static PNG sprite sheet")
        if source.size != size:
            raise ValueError(f"image dimensions {source.size} do not match {size}")
        image = source.convert("RGBA")
    visible = set()
    pixels = image.load()
    for y in range(size[1]):
        for x in range(size[0]):
            color = pixels[x, y]
            if color[3] not in (0, 255):
                raise ValueError(f"semi-transparent pixel at ({x}, {y})")
            if color[3] == 0:
                if not allow_transparency:
                    raise ValueError(f"transparency is disabled: ({x}, {y})")
                continue
            if color not in palette:
                raise ValueError(f"pixel at ({x}, {y}) is outside the approved palette: {color}")
            visible.add(color)
            if len(visible) > limit:
                raise ValueError(f"visible color limit exceeded: {len(visible)} > {limit}")
    previews = []
    if preview_dir is not None:
        directory = Path(preview_dir).resolve()
        directory.mkdir(parents=True, exist_ok=True)
        outputs = [directory / f"{manifest.stem}-{scale}x.png" for scale in (1, 4)]
        if any(output.resolve() == image_path for output in outputs):
            raise ValueError("preview output would overwrite the source image")
        for scale, output in zip((1, 4), outputs):
            image.resize(
                (size[0] * scale, size[1] * scale), Image.Resampling.NEAREST,
            ).save(output)
            previews.append(str(output))
    return {
        "image": str(image_path), "size": list(size), "frame_size": list(frame_size),
        "frame_count": count, "colors": len(visible), "previews": previews,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifests", nargs="+", type=Path)
    parser.add_argument("--preview-dir", type=Path)
    args = parser.parse_args()
    results = []
    failed = False
    for manifest in args.manifests:
        try:
            results.append(validate_asset(manifest, args.preview_dir))
        except (ValueError, OSError, Image.DecompressionBombError) as error:
            failed = True
            print(f"{manifest}: {error}", file=sys.stderr)
    print(json.dumps({"status": "failed" if failed else "passed", "assets": results}, indent=2))
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
