#!/usr/bin/env python3
"""Animate the game's vector ship in the wordmark's F/T gap, without moving the letters."""

import argparse
import json
import math
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "marketing"
FRAMES = 60
DURATION_MS = 40
CENTER = (420, 61)
CANVAS = (680, 342)
INSET = (70, 70)


def space_backdrop(width):
    """A stable, irregular ink cloud with page-colored star pinholes."""
    scale = width / CANVAS[0]
    size = (width, round(CANVAS[1] * scale))
    mask = Image.new("L", size)
    points = []
    for index in range(360):
        angle = math.tau * index / 360
        x, y = math.cos(angle), math.sin(angle)
        ripple = 1 + 0.022 * math.sin(7 * angle + 0.8) + 0.015 * math.sin(13 * angle)
        points.append((
            (340 + math.copysign(abs(x) ** 0.5, x) * 302 * ripple) * scale,
            (171 + math.copysign(abs(y) ** 0.5, y) * 135 * ripple) * scale,
        ))
    ImageDraw.Draw(mask).polygon(points, fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(7 * scale))
    stars = ImageDraw.Draw(mask)
    rng = random.Random(438901)
    for _ in range(150):
        x, y = rng.uniform(54, 626) * scale, rng.uniform(48, 294) * scale
        if mask.getpixel((round(x), round(y))) < 250:
            continue
        radius = rng.uniform(0.35, 0.85) * scale
        stars.ellipse((x - radius, y - radius, x + radius, y + radius), fill=0)
    backdrop = Image.new("RGBA", size, "#120b08")
    backdrop.putalpha(mask)
    return backdrop


def backed_frame(logo, phase, backdrop):
    width = backdrop.width
    foreground = render_frame(logo, phase, round(width * 540 / CANVAS[0]))
    result = backdrop.copy()
    result.alpha_composite(
        foreground,
        (round(INSET[0] * width / CANVAS[0]), round(INSET[1] * width / CANVAS[0])),
    )
    return result


def ship_frame(phase, scale):
    """Same dart silhouette and side-jet attachment points as main.gd."""
    phase %= 1.0
    image = Image.new("RGBA", (round(540 * scale), round(202 * scale)))
    draw = ImageDraw.Draw(image)
    angle = -math.pi / 2 + math.cos(phase * math.tau) * 0.045
    forward = (math.cos(angle), math.sin(angle))
    side = (-forward[1], forward[0])

    def point(ahead, sideways=0):
        return (
            round((CENTER[0] + forward[0] * ahead + side[0] * sideways) * scale),
            round((CENTER[1] + forward[1] * ahead + side[1] * sideways) * scale),
        )

    # Analytic periodic envelopes, not random frame flicker or a reversing dissolve.
    for direction in (-1, 1):
        power = 0.55 + 0.45 * math.sin(phase * math.tau + (math.pi if direction == 1 else 0))
        flutter = 0.92 + 0.08 * math.sin(phase * math.tau * 7)
        length = (5 + 13 * power) * flutter
        draw.polygon(
            [point(-2, direction * 10), point(-8, direction * 11),
             point(-5, direction * (11 + length))],
            fill=(255, 140, 36, round(190 * power)),
        )
        draw.line(
            [point(-5, direction * 10), point(-5, direction * (12 + length * 0.65))],
            fill=(255, 225, 163, round(255 * power)), width=max(1, round(1.1 * scale)),
        )
    outline = [point(18), point(-12, 11), point(-7), point(-12, -11), point(18)]
    draw.polygon(outline[:-1], fill="#302010")
    draw.line(outline, fill="#ffe1a3", width=max(1, round(1.5 * scale)), joint="curve")
    draw.line([point(-12, 11), point(-7), point(-12, -11)],
              fill="#ffb32e", width=max(1, round(1.5 * scale)))
    cockpit = point(4)
    radius = 2.2 * scale
    draw.ellipse((cockpit[0] - radius, cockpit[1] - radius,
                  cockpit[0] + radius, cockpit[1] + radius), fill="#ffb32e")
    return image


def render_frame(logo, phase, width):
    size = (width, round(width * 202 / 540))
    base = logo.resize(size, Image.Resampling.LANCZOS)
    ship = ship_frame(phase, width / 540)
    # No letter may be covered by the ship or either jet, at any frame.
    assert ImageChops.multiply(base.getchannel("A"), ship.getchannel("A")).getbbox() is None
    return Image.alpha_composite(base, ship)


def gif_frames(frames):
    # GIF only supports binary alpha. WebP retains smooth antialiased transparency.
    colors = [255, 193, 90, 255, 225, 163, 255, 179, 46, 255, 140, 36, 48, 32, 16,
              18, 11, 8]
    palette = Image.new("P", (1, 1))
    palette.putpalette(colors + [0] * (768 - len(colors)))
    result = []
    for frame in frames:
        converted = frame.convert("RGB").quantize(palette=palette, dither=Image.Dither.NONE)
        # Ordered transparency approximates the soft edge without a white matte.
        bayer = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))
        alpha = Image.frombytes("L", frame.size, bytes(
            255 if value <= bayer[(index // frame.width) % 4][index % 4] * 16 + 7 else 0
            for index, value in enumerate(frame.getchannel("A").tobytes())
        ))
        converted.paste(255, mask=alpha)
        converted.info["transparency"] = 255
        result.append(converted)
    return result


def build():
    with Image.open(OUTPUT / "logo-3840.png") as original:
        logo = original.convert("RGBA")
    frame = backed_frame(logo, 0.25, space_backdrop(3840))
    frame.save(OUTPUT / "logo-thrusters-3840.png", optimize=True)
    backdrop = space_backdrop(1920)
    frames = [backed_frame(logo, index / FRAMES, backdrop) for index in range(FRAMES)]
    frames[0].save(
        OUTPUT / "logo-thrusters-loop-1920.webp", save_all=True, append_images=frames[1:],
        duration=DURATION_MS, loop=0, lossless=True, method=4,
    )
    small_size = (960, round(960 * CANVAS[1] / CANVAS[0]))
    small = [frame.resize(small_size, Image.Resampling.LANCZOS) for frame in frames]
    palette_frames = gif_frames(small)
    palette_frames[0].save(
        OUTPUT / "logo-thrusters-loop-960.gif", save_all=True,
        append_images=palette_frames[1:], duration=DURATION_MS, loop=0,
        transparency=255, disposal=2, optimize=False,
    )
    preview = Image.new("RGB", (1920, small_size[1] * 2))
    preview_backdrop = space_backdrop(960)
    for index, phase in enumerate((0.0, 0.25, 0.5, 0.75)):
        poster = backed_frame(logo, phase, preview_backdrop)
        panel = Image.new("RGBA", small_size, "white" if index % 2 == 0 else "#0d1117")
        panel = Image.alpha_composite(panel, poster)
        preview.paste(panel, ((index % 2) * 960, (index // 2) * small_size[1]))
    preview.save(OUTPUT / "logo-thrusters-preview.png", optimize=True)
    metadata = {
        "state": "Decorative marketing loop, autoplay; not an in-game control change.",
        "source": "Existing wordmark plus main.gd's dart hull and left/right side jet positions.",
        "ship_center_in_svg": list(CENTER),
        "period_ms": FRAMES * DURATION_MS,
        "frame_count": FRAMES,
        "durations_ms": [DURATION_MS] * FRAMES,
        "loop": 0,
        "motion": "Fixed pivot, 2.6-degree periodic rock; left aft jet turns nose left, right aft jet turns nose right.",
        "alpha": "Lossless WebP has full alpha. GIF uses ordered binary-alpha dithering, disposal 2, no matte.",
        "backdrop": "Seeded ink cloud with irregular feathered edges and transparent star pinholes; no baked page color.",
        "lettering": "Unmodified, stationary, no ship/letter alpha overlap in any frame.",
        "exports": ["logo-thrusters-3840.png", "logo-thrusters-loop-1920.webp",
                    "logo-thrusters-loop-960.gif", "logo-thrusters-preview.png"],
    }
    (OUTPUT / "logo-animation.json").write_text(json.dumps(metadata, indent=2) + "\n")
    check()


def check():
    with Image.open(OUTPUT / "logo-3840.png") as original:
        logo = original.convert("RGBA")
    assert ImageChops.difference(
        ship_frame(0, 2), ship_frame(1, 2),
    ).getbbox() is None
    for index in range(FRAMES):
        render_frame(logo, index / FRAMES, 540)
    backdrop = space_backdrop(1920)
    alpha = backdrop.getchannel("A")
    assert alpha.getextrema() == (0, 255)
    assert any(0 < value < 255 for value in alpha.tobytes())
    assert alpha.crop((0, 0, 1920, 1)).getbbox() is None
    assert alpha.crop((0, backdrop.height - 1, 1920, backdrop.height)).getbbox() is None
    assert alpha.crop((0, 0, 1, backdrop.height)).getbbox() is None
    assert alpha.crop((1919, 0, 1920, backdrop.height)).getbbox() is None
    assert alpha.crop((480, 230, 1440, 690)).getextrema() == (0, 255)
    for name, size in [
        ("logo-thrusters-loop-1920.webp", backdrop.size),
        ("logo-thrusters-loop-960.gif", (960, round(960 * CANVAS[1] / CANVAS[0]))),
    ]:
        with Image.open(OUTPUT / name) as image:
            assert image.size == size and image.info["loop"] == 0
            assert image.n_frames == FRAMES
            duration = 0
            for index in range(image.n_frames):
                image.seek(index)
                image.load()
                assert image.convert("RGBA").getpixel((0, 0))[3] == 0
                duration += image.info["duration"]
            assert duration == FRAMES * DURATION_MS
    print("PASS: feathered starfield logo loops, 60 frames / 2.4s, clear edges, fixed lettering, jets clear of F/T.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    check() if args.check else build()
