#!/usr/bin/env python3
"""Rebuild the itch.io marketing kit from project artwork and real Godot gameplay."""

import argparse
import hashlib
import json
import math
import random
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "marketing"
INK = "#120b08"
AMBER = "#ffb32e"
CREAM = "#ffe1a3"
PERIOD = 6
FPS = 20
TILE = 720
SEED = 438901


def transparent_wordmark():
    """Turn the source's ink-colored scanline cuts into actual alpha knockouts."""
    namespace = "http://www.w3.org/2000/svg"
    ET.register_namespace("", namespace)
    tag = lambda name: f"{{{namespace}}}{name}"
    svg = ET.parse(ROOT / "assets/title/wordmark.svg").getroot()
    cuts = next(group for group in svg.findall(tag("g")) if group.get("fill") == INK)
    svg.remove(cuts)
    defs = ET.SubElement(svg, tag("defs"))
    mask = ET.SubElement(defs, tag("mask"), {"id": "scanline-cuts"})
    ET.SubElement(mask, tag("rect"), {"width": "540", "height": "202", "fill": "white"})
    cuts.set("fill", "black")
    mask.append(cuts)
    for group in svg.findall(tag("g")):
        group.set("mask", "url(#scanline-cuts)")
    return ET.tostring(svg, encoding="unicode")


def starfield(phase=0.0, offset=(0, 0), size=(TILE, TILE)):
    """Periodic space and time, including wrapped glow at every tile edge."""
    phase %= 1.0
    requested_size = size
    padding = 12
    size = (size[0] + padding * 2, size[1] + padding * 2)
    offset = (offset[0] - padding, offset[1] - padding)
    image = Image.new("RGB", size, INK)
    draw = ImageDraw.Draw(image)
    grid = 90
    for x in range(-offset[0] % grid, size[0], grid):
        draw.line((x, 0, x, size[1]), fill="#191009")
    for y in range(-offset[1] % grid, size[1], grid):
        draw.line((0, y, size[0], y), fill="#191009")
    rng = random.Random(SEED)
    glow = Image.new("RGB", size)
    lights = ImageDraw.Draw(glow)
    for index in range(110):
        x, y = rng.randrange(TILE), rng.randrange(TILE)
        depth = rng.choice((0, 0, 1, 1, 2))
        radius = rng.choice((1, 1, 1, 2))
        frequency = rng.choice((1, 1, 2))
        angle = rng.random() * math.tau
        brightness = 0.3 + 0.3 * (0.5 + 0.5 * math.sin(math.tau * phase * frequency + angle))
        # A small orbital drift closes exactly without a fast, distracting page scroll.
        px = (x - round(math.sin(phase * math.tau) * 8 * depth) - offset[0]) % TILE
        py = (y + round((math.cos(phase * math.tau) - 1) * 5 * depth) - offset[1]) % TILE
        color = tuple(round(channel * brightness) for channel in (255, 225, 163))
        for xx in range(px - TILE, size[0] + TILE, TILE):
            for yy in range(py - TILE, size[1] + TILE, TILE):
                box = (xx - radius, yy - radius, xx + radius, yy + radius)
                draw.ellipse(box, fill=color)
                lights.ellipse(box, fill=tuple(value // 2 for value in color))
                if index % 23 == 0:
                    draw.line((xx - 4, yy, xx + 4, yy), fill=color)
                    draw.line((xx, yy - 4, xx, yy + 4), fill=color)
    result = ImageChops.add(image, glow.filter(ImageFilter.GaussianBlur(3)))
    return result.crop((padding, padding, padding + requested_size[0],
                        padding + requested_size[1]))


def save(image, relative):
    path = OUTPUT / relative
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, optimize=True)
    return path


def fit_logo(logo, width):
    return logo.resize((width, round(width * logo.height / logo.width)), Image.Resampling.LANCZOS)


def label_plate(text, font_size=25):
    # Pillow's bundled font keeps regeneration independent of OS font installations.
    font = ImageFont.load_default(size=font_size)
    box = font.getbbox(text)
    image = Image.new("RGBA", (box[2] + 8, box[3] - box[1] + 8))
    ImageDraw.Draw(image).text((4, 4 - box[1]), text, font=font, fill=CREAM)
    return image


def composite(size, logo, screenshot, *, compact=False):
    image = starfield(size=size).convert("RGBA")
    width, height = size
    # Gameplay is deliberately separate from the logo; these are promotional layouts,
    # not mislabeled screenshots.
    band_height = round(height * (0.39 if compact else 0.49))
    ratio = width / screenshot.width
    resized = screenshot.resize((width, round(screenshot.height * ratio)), Image.Resampling.LANCZOS)
    center_y = resized.height // 2
    band = resized.crop((0, center_y - band_height // 2, width, center_y + band_height // 2))
    image.alpha_composite(band.convert("RGBA"), (0, height - band_height))
    draw = ImageDraw.Draw(image)
    draw.line((0, height - band_height, width, height - band_height), fill="#69431f", width=2)
    mark = fit_logo(logo, round(width * (0.74 if compact else 0.49)))
    x = (width - mark.width) // 2 if compact else round(width * 0.055)
    y = round(height * 0.055)
    image.alpha_composite(mark, (x, y))
    text = label_plate("TWO KEYS. ONE ROCKET. ZERO BRAKES.", max(12, round(width * 0.018)))
    text_x = (width - text.width) // 2 if compact else x
    image.alpha_composite(text, (text_x, y + mark.height + round(height * 0.035)))
    if not compact:
        text = label_plate("MOMENTUM / ARCADE / SPACE", max(12, round(width * 0.015)))
        image.alpha_composite(text, (round(width * 0.67), round(height * 0.15)))
    return image.convert("RGB")


def run_capture(destination):
    command = [
        "godot", "--path", str(ROOT), "--rendering-method", "gl_compatibility",
        "--audio-driver", "Dummy", "--resolution", "960x600",
        "--script", "res://tools/marketing_capture.gd", "--", str(destination),
    ]
    result = subprocess.run(command, cwd=ROOT, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, timeout=600)
    print(result.stdout)
    if result.returncode or re.search(r"SCRIPT ERROR:|^ERROR:", result.stdout, re.MULTILINE):
        raise RuntimeError("Godot marketing capture failed.")


def build(reuse_captures=False):
    OUTPUT.mkdir(exist_ok=True)
    (OUTPUT / "logo.svg").write_text(transparent_wordmark() + "\n")
    if not reuse_captures:
        with tempfile.TemporaryDirectory(prefix="shift-marketing-") as directory:
            work = Path(directory)
            (work / "logo.svg").write_text(transparent_wordmark())
            run_capture(work)
            (OUTPUT / "screenshots/4k").mkdir(parents=True, exist_ok=True)
            for path in work.glob("*.png"):
                destination = OUTPUT / ("logo-3840.png" if path.name.startswith("logo")
                                        else "screenshots/4k/" + path.name)
                path.replace(destination)
            (work / "captures.json").replace(OUTPUT / "captures.json")
    logo = Image.open(OUTPUT / "logo-3840.png").convert("RGBA")
    save(fit_logo(logo, 1920), "logo-1920.png")
    banner = Image.new("RGBA", (960, 400))
    mark = fit_logo(logo, 820)
    banner.alpha_composite(mark, ((960 - mark.width) // 2, 20))
    tagline = label_plate("TWO KEYS. ONE ROCKET. ZERO BRAKES.", 24)
    banner.alpha_composite(tagline, ((960 - tagline.width) // 2, 353))
    save(banner, "itch/banner-960x400.png")
    for path in sorted((OUTPUT / "screenshots/4k").glob("*.png")):
        with Image.open(path) as image:
            save(image.resize((1920, 1200), Image.Resampling.LANCZOS),
                 "screenshots/itch/" + path.name)
    with Image.open(OUTPUT / "screenshots/4k/05-shift-happens.png") as hero:
        cover = composite((1260, 1000), logo, hero, compact=True)
        save(cover, "itch/cover-1260x1000.png")
        for size in ((630, 500), (315, 250)):
            save(cover.resize(size, Image.Resampling.LANCZOS),
                 f"itch/cover-{size[0]}x{size[1]}.png")
        save(composite((1200, 630), logo, hero), "social-card-1200x630.png")
    frames = [starfield(index / (PERIOD * FPS)) for index in range(PERIOD * FPS)]
    save(frames[0], "backgrounds/starfield-tile-720.png")
    save(starfield(size=(3840, 2160)), "backgrounds/starfield-3840x2160.png")
    frames[0].save(
        OUTPUT / "backgrounds/starfield-loop-720.webp", save_all=True,
        append_images=frames[1:], duration=1000 // FPS, loop=0, lossless=True, method=4,
    )
    # A shared palette prevents frame-to-frame palette flicker and preserves the ink.
    palette = frames[0].quantize(colors=128)
    gif_frames = [frame.quantize(palette=palette, dither=Image.Dither.NONE) for frame in frames]
    gif_frames[0].save(
        OUTPUT / "backgrounds/starfield-loop-720.gif", save_all=True,
        append_images=gif_frames[1:], duration=1000 // FPS, loop=0, optimize=True, disposal=1,
    )
    save(starfield(size=(TILE * 3, TILE * 3)), "backgrounds/tiling-preview-3x3.png")
    manifest = {
        "direction": "Existing amber CRT vector identity; original wordmark, real gameplay.",
        "provenance": {
            "logo": "Project-authored assets/title/wordmark.svg; scanline cuts converted to alpha.",
            "screenshots": "Unretouched Godot Compatibility renderer, SDR, 120 Hz two-key simulation.",
            "composites": "Original layouts using the project wordmark and captured gameplay.",
            "background": "Seeded procedural starfield matching main.gd's ink, starlight and grid.",
            "text": "Pillow bundled Aileron font; SIL Open Font License 1.1.",
            "external_images": "None. No generated gameplay or third-party image assets.",
        },
        "animation": {"seconds": PERIOD, "fps": FPS, "frames": PERIOD * FPS,
                      "tile_size": [TILE, TILE], "seed": SEED, "loop": "infinite"},
        "files": [],
    }
    for path in sorted(OUTPUT.rglob("*")):
        if path.suffix not in (".png", ".gif", ".webp", ".svg"):
            continue
        entry = {"path": str(path.relative_to(OUTPUT)), "bytes": path.stat().st_size,
                 "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
        if path.suffix != ".svg":
            with Image.open(path) as image:
                entry.update(width=image.width, height=image.height, mode=image.mode,
                             frames=getattr(image, "n_frames", 1))
        manifest["files"].append(entry)
    (OUTPUT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    check()


def check():
    manifest = json.loads((OUTPUT / "manifest.json").read_text())
    captures = json.loads((OUTPUT / "captures.json").read_text())
    assert len(captures) == 5 and len({take["flight"] for take in captures}) == 5
    assert all(take["thrusting"] and take["speed"] > 125 for take in captures)
    assert all(take.get("screen") == "game" for take in captures)
    assert all(take["cargo_attached"] for take in captures if take["flight"] in (14, 20))
    for entry in manifest["files"]:
        path = OUTPUT / entry["path"]
        assert hashlib.sha256(path.read_bytes()).hexdigest() == entry["sha256"], path
        if path.suffix == ".svg":
            continue
        with Image.open(path) as image:
            assert image.size == (entry["width"], entry["height"]), path
            image.load()
            if path.name in ("logo-3840.png", "logo-1920.png", "logo-thrusters-3840.png") or "banner-" in path.name:
                alpha = image.getchannel("A")
                assert alpha.getextrema() == (0, 255), path
                assert image.getpixel((0, 0))[3] == 0, path
            if path.parent.name == "backgrounds" and "loop-" in path.name:
                assert image.info["loop"] == 0 and image.n_frames == PERIOD * FPS, path
                duration = 0
                for index in range(image.n_frames):
                    image.seek(index)
                    image.load()
                    duration += image.info["duration"]
                assert duration == PERIOD * 1000, path
    for relative, size in [
        ("social-card-1200x630.png", (1200, 630)),
        ("itch/banner-960x400.png", (960, 400)),
        ("itch/cover-315x250.png", (315, 250)),
        ("itch/cover-630x500.png", (630, 500)),
        ("itch/cover-1260x1000.png", (1260, 1000)),
    ]:
        with Image.open(OUTPUT / relative) as image:
            assert image.size == size
    assert ImageChops.difference(starfield(0), starfield(1)).getbbox() is None
    tiled = starfield(size=(TILE * 3, TILE * 3))
    expected = Image.new("RGB", tiled.size)
    tile = starfield()
    for x in range(3):
        for y in range(3):
            expected.paste(tile, (x * TILE, y * TILE))
    assert ImageChops.difference(tiled, expected).getbbox() is None
    print(f"PASS: {len(manifest['files'])} marketing assets; "
          "hashes, sizes, alpha, animation and 3x3 tiling.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reuse-captures", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    check() if args.check else build(args.reuse_captures)
