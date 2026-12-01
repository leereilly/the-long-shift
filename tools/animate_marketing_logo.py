#!/usr/bin/env python3
"""Animate the game's vector roadster in the wordmark's F/T gap, without moving the letters."""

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
CENTER = (420, 171)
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


# Top-down port of VectorArt.roadster (scripts/vector_art.gd), unbanked. Local +y is the car's right.
BODY = [(18, 0), (17.4, 3.6), (15, 6.6), (10, 8.2), (4, 7.6), (-3, 7.6), (-9, 8.6), (-14.5, 8.4),
        (-17, 6.2), (-17.6, 0)]
COCKPIT = [(5.5, 5.6), (8.2, 3.2), (9, 0), (8.2, -3.2), (5.5, -5.6), (-6, -5.4), (-7, 0), (-6, 5.4)]
WHEELS = [(10.5, 9.0), (10.5, -9.0), (-11, 9.5), (-11, -9.5)]
NOZZLES = (3.7, -3.7)
TURN_JET_AHEAD = 15  # Matches VectorArt.TURN_JET_AHEAD: bow jets lever the nose around the center.
INK, LINE, BODY_COLOR, ACCENT = "#302010", "#ffe1a3", "#ffb32e", "#ff8c24"


def _mix(a, b, t):
    rgb = [(int(a[i:i + 2], 16), int(b[i:i + 2], 16)) for i in (1, 3, 5)]
    return "#" + "".join(f"{round(x + (y - x) * t):02x}" for x, y in rgb)


def car_parts():
    """Static roadster primitives in local units: (kind, points, fill, stroke, width)."""
    hull = BODY + [(x, -y) for x, y in reversed(BODY[1:-1])]
    parts = []
    for x, y in WHEELS:
        parts.append(("polygon", [(x + 3.3, y + 1.7), (x + 3.3, y - 1.7), (x - 3.3, y - 1.7),
                                  (x - 3.3, y + 1.7)], INK, BODY_COLOR, 0.9))
    parts += [
        ("polygon", hull, INK, LINE, 1.25),
        ("polygon", COCKPIT, _mix(INK, BODY_COLOR, 0.1), None, 0),
        ("line", COCKPIT[0:5], None, BODY_COLOR, 1.1),
        ("line", COCKPIT[4:] + COCKPIT[:1], None, _mix(INK, BODY_COLOR, 0.4), 0.7),
        ("line", [(11, 0), (16.2, 0)], None, _mix(INK, BODY_COLOR, 0.35), 0.7),
        ("line", [(-15.2, 6.8), (-15.2, -6.8)], None, _mix(INK, BODY_COLOR, 0.8), 1.2),
        ("line", [(-4.5, 0), (4.5, 0)], None, BODY_COLOR, 1.6),
        # Starman, left seat, elbow on the door.
        ("circle", [(0.3, -2.7)], LINE, None, 2.0),
        ("line", [(0.6, -4.4), (2.6, -7.2)], None, LINE, 0.9),
    ]
    for y in NOZZLES:
        parts.append(("line", [(-17.2, y - 1.5), (-20.2, y - 2.1), (-20.2, y + 2.1), (-17.2, y + 1.5)],
                      None, BODY_COLOR, 0.9))
    for y in (4.6, -4.6):
        parts.append(("circle", [(16.2, y)], LINE, None, 1.0))
    for y in (1, -1):
        parts.append(("line", [(-17.3, y * 6.0), (-17.5, y * 7.6)], None, ACCENT, 1.6))
    return parts


def ship_angle(phase):
    return -math.pi / 2 + math.cos(phase * math.tau) * 0.045


def jet_power(phase, direction):
    """Each bow jet fires while the nose swings away from it, toward the opposite side."""
    return 0.55 + 0.45 * math.sin(phase * math.tau + (math.pi if direction == -1 else 0))


def jet_length(phase, direction):
    return (5 + 13 * jet_power(phase, direction)) * (0.92 + 0.08 * math.sin(phase * math.tau * 7))


def jet_shape(phase, direction):
    length = jet_length(phase, direction)
    flame = [(TURN_JET_AHEAD + 2.5, direction * 6.8), (TURN_JET_AHEAD - 2.5, direction * 7.6),
             (TURN_JET_AHEAD, direction * (8 + length))]
    core = [(TURN_JET_AHEAD, direction * 7.2), (TURN_JET_AHEAD, direction * (9 + length * 0.65))]
    return flame, core


def ship_frame(phase, scale):
    """Decorative roadster and bow jets in the current wordmark's bottom-row F/T gap."""
    phase %= 1.0
    image = Image.new("RGBA", (round(540 * scale), round(202 * scale)))
    draw = ImageDraw.Draw(image)
    angle = ship_angle(phase)
    forward = (math.cos(angle), math.sin(angle))
    side = (-forward[1], forward[0])

    def point(ahead, sideways=0):
        return (
            round((CENTER[0] + forward[0] * ahead + side[0] * sideways) * scale),
            round((CENTER[1] + forward[1] * ahead + side[1] * sideways) * scale),
        )

    # Analytic periodic envelopes, not random frame flicker or a reversing dissolve.
    for direction in (-1, 1):
        power = jet_power(phase, direction)
        flame, core = jet_shape(phase, direction)
        draw.polygon([point(*v) for v in flame], fill=(255, 140, 36, round(190 * power)))
        draw.line([point(*v) for v in core], fill=(255, 225, 163, round(255 * power)),
                  width=max(1, round(1.1 * scale)))
    for kind, points, fill, stroke, width in car_parts():
        if kind == "circle":
            x, y = point(*points[0])
            radius = width * scale
            draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=fill)
            continue
        pixels = [point(*v) for v in points]
        if kind == "polygon":
            draw.polygon(pixels, fill=fill)
            pixels.append(pixels[0])
        if stroke:
            draw.line(pixels, fill=stroke, width=max(1, round(width * scale)), joint="curve")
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


SVG_NAMES = ("logo-thrusters-animated.svg", "logo-thrusters-animated-transparent.svg")


def _svg_number(value):
    text = f"{value:.2f}".rstrip("0").rstrip(".")
    return "0" if text == "-0" else text


def _svg_values(samples):
    return ";".join(samples + samples[:1])


def _svg_points(points):
    return " ".join(f"{_svg_number(x)},{_svg_number(y)}" for x, y in points)


def car_svg():
    parts = []
    for kind, points, fill, stroke, width in car_parts():
        if kind == "circle":
            x, y = points[0]
            parts.append(f'<circle cx="{_svg_number(x)}" cy="{_svg_number(y)}" r="{_svg_number(width)}" '
                         f'fill="{fill}"/>')
            continue
        tag = "polygon" if kind == "polygon" else "polyline"
        paint = f'fill="{fill}"' if fill else 'fill="none"'
        if stroke:
            paint += f' stroke="{stroke}" stroke-width="{_svg_number(width)}" stroke-linejoin="round"'
        parts.append(f'<{tag} points="{_svg_points(points)}" {paint}/>')
    return parts


def ship_svg():
    """SMIL roadster with the raster loop's analytic rock and jet envelopes, sampled per frame."""
    rotations, jets = [], {-1: {"points": [], "fill": [], "core": [], "line": []},
                           1: {"points": [], "fill": [], "core": [], "line": []}}
    for index in range(FRAMES):
        phase = index / FRAMES
        rotations.append(_svg_number(math.degrees(ship_angle(phase))))
        for direction in (-1, 1):
            power = jet_power(phase, direction)
            flame, core = jet_shape(phase, direction)
            jet = jets[direction]
            jet["points"].append(_svg_points(flame))
            jet["fill"].append(_svg_number(190 * power / 255))
            jet["core"].append(_svg_number(power))
            jet["line"].append(_svg_number(core[1][1]))
    timing = f'dur="{FRAMES * DURATION_MS / 1000:g}s" repeatCount="indefinite" calcMode="linear"'
    parts = [
        f'<g transform="translate({CENTER[0]} {CENTER[1]})" class="ship">',
        f'<g transform="rotate({rotations[0]})">',
        f'<animateTransform attributeName="transform" type="rotate" {timing} '
        f'values="{_svg_values(rotations)}"/>',
    ]
    for direction in (-1, 1):
        jet = jets[direction]
        parts += [
            f'<polygon points="{jet["points"][0]}" fill="#ff8c24" fill-opacity="{jet["fill"][0]}">',
            f'<animate attributeName="points" {timing} values="{_svg_values(jet["points"])}"/>',
            f'<animate attributeName="fill-opacity" {timing} values="{_svg_values(jet["fill"])}"/>',
            "</polygon>",
            f'<line x1="{TURN_JET_AHEAD}" y1="{_svg_number(direction * 7.2)}" x2="{TURN_JET_AHEAD}" '
            f'y2="{jet["line"][0]}" stroke="#ffe1a3" stroke-width="1.1" stroke-opacity="{jet["core"][0]}">',
            f'<animate attributeName="y2" {timing} values="{_svg_values(jet["line"])}"/>',
            f'<animate attributeName="stroke-opacity" {timing} values="{_svg_values(jet["core"])}"/>',
            "</line>",
        ]
    parts += car_svg()
    parts.append("</g></g>")
    return "\n".join(parts)


def backdrop_svg():
    """The raster ink cloud and star pinholes as an SVG mask, without baked page color."""
    points = []
    for index in range(0, 360, 2):
        angle = math.tau * index / 360
        x, y = math.cos(angle), math.sin(angle)
        ripple = 1 + 0.022 * math.sin(7 * angle + 0.8) + 0.015 * math.sin(13 * angle)
        points.append(f"{_svg_number(340 + math.copysign(abs(x) ** 0.5, x) * 302 * ripple)},"
                      f"{_svg_number(171 + math.copysign(abs(y) ** 0.5, y) * 135 * ripple)}")
    rng = random.Random(438901)
    stars = []
    for _ in range(150):
        x, y = rng.uniform(54, 626), rng.uniform(48, 294)
        radius = rng.uniform(0.35, 0.85)
        # The cloud outline is a superellipse; keep pinholes clear of its feathered edge.
        if ((x - 340) / 285) ** 4 + ((y - 171) / 120) ** 4 < 1:
            stars.append(f'<circle cx="{_svg_number(x)}" cy="{_svg_number(y)}" r="{_svg_number(radius)}"/>')
    return "\n".join([
        '<defs><filter id="feather" x="-10%" y="-10%" width="120%" height="120%">'
        '<feGaussianBlur stdDeviation="7"/></filter>',
        f'<mask id="space-cloud" maskUnits="userSpaceOnUse" x="0" y="0" width="{CANVAS[0]}" height="{CANVAS[1]}">',
        f'<polygon points="{" ".join(points)}" fill="white" filter="url(#feather)"/>',
        f'<g fill="black">{"".join(stars)}</g>',
        "</mask></defs>",
        f'<rect width="{CANVAS[0]}" height="{CANVAS[1]}" fill="#120b08" mask="url(#space-cloud)"/>',
    ])


def animated_svg(backdrop=True):
    source = (OUTPUT / "logo.svg").read_text()
    wordmark = source[source.index(">", source.index("<svg")) + 1:source.rindex("</svg>")]
    wordmark = wordmark.replace("<title>THE LONG SHIFT</title>", "").strip()
    size = CANVAS if backdrop else (540, 202)
    inner = f"{wordmark}\n{ship_svg()}"
    body = (f'{backdrop_svg()}\n<g transform="translate({INSET[0]} {INSET[1]})">\n{inner}\n</g>'
            if backdrop else inner)
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{size[0]}" height="{size[1]}" '
            f'viewBox="0 0 {size[0]} {size[1]}" role="img">\n<title>THE LONG SHIFT</title>\n'
            f'{body}\n</svg>\n')


def build_svg():
    for name, backdrop in zip(SVG_NAMES, (True, False)):
        (OUTPUT / name).write_text(animated_svg(backdrop))


def check_svg():
    import xml.etree.ElementTree as ET

    for name, backdrop in zip(SVG_NAMES, (True, False)):
        text = (OUTPUT / name).read_text()
        assert text == animated_svg(backdrop), f"{name} is stale; rerun with --svg."
        root = ET.fromstring(text)
        animations = [element for element in root.iter()
                      if element.tag.endswith(("animate", "animateTransform"))]
        assert len(animations) == 9
        for element in animations:
            values = element.get("values").split(";")
            assert element.get("dur") == "2.4s" and element.get("repeatCount") == "indefinite"
            assert len(values) == FRAMES + 1 and values[0] == values[-1]
        assert "<image" not in text and "href" not in text.replace("url(#", "")


def build():
    build_svg()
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
        "source": "Current assets/title/wordmark.svg with the game's vector roadster and bow turning jets.",
        "ship_center_in_svg": list(CENTER),
        "period_ms": FRAMES * DURATION_MS,
        "frame_count": FRAMES,
        "durations_ms": [DURATION_MS] * FRAMES,
        "loop": 0,
        "motion": "Fixed pivot, 2.6-degree periodic rock; right bow jet pushes the nose left, left bow jet pushes it right, as in-game.",
        "alpha": "Lossless WebP has full alpha. GIF uses ordered binary-alpha dithering, disposal 2, no matte.",
        "backdrop": "Seeded ink cloud with irregular feathered edges and transparent star pinholes; no baked page color.",
        "lettering": "Unmodified, stationary, no ship/letter alpha overlap in any frame.",
        "exports": ["logo-thrusters-3840.png", "logo-thrusters-loop-1920.webp",
                    "logo-thrusters-loop-960.gif", "logo-thrusters-preview.png"],
    }
    (OUTPUT / "logo-animation.json").write_text(json.dumps(metadata, indent=2) + "\n")
    check()


def check():
    check_svg()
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
    print("PASS: animated SVGs and feathered starfield logo loops, 60 frames / 2.4s, clear edges, fixed lettering, jets clear of F/T.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--svg", action="store_true", help="Rebuild only the animated SVG logos.")
    args = parser.parse_args()
    if args.check:
        check()
    elif args.svg:
        build_svg()
        check_svg()
        print("PASS: animated SVG logos loop over 2.4s with 60 samples and no embedded rasters.")
    else:
        build()
