#!/usr/bin/env python3
"""Amber CRT quote cards: blank templates plus filled cards from quotes.json or the command line."""

import argparse
import json
import random
import re
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "marketing/quotes"
QUOTES = OUTPUT / "quotes.json"
LOGO = ROOT / "marketing/logo-1920.png"
URL = "leereilly.net/the-long-shift"
INK, PANEL, AMBER, CREAM = "#120B08", "#21140D", "#FFB32E", "#FFE1A3"
ORANGE, MUTED, EDGE = "#FF8C24", "#B7844F", "#69431F"
SIZES = {"social": (1200, 630), "square": (1080, 1080), "story": (1080, 1920)}


def font(size):
    return ImageFont.load_default(size=size)


def slug(text):
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")[:48] or "quote"


def frame(size):
    """The empty template: starfield, cabinet frame, glow, logo, URL and scanlines."""
    width, height = size
    unit = min(width, height) / 630
    image = Image.new("RGBA", size, INK)
    draw = ImageDraw.Draw(image)
    rng = random.Random(1982)
    for _ in range(int(width * height / 9000)):
        x, y, radius = rng.uniform(0, width), rng.uniform(0, height), rng.uniform(0.5, 1.4) * unit
        draw.ellipse((x - radius, y - radius, x + radius, y + radius),
                     fill=(255, 225, 163, rng.randint(25, 80)))
    margin = round(24 * unit)
    box = (margin, margin, width - margin, height - margin)
    glow = Image.new("RGBA", size)
    ImageDraw.Draw(glow).rectangle(box, outline=AMBER, width=round(6 * unit))
    image.alpha_composite(glow.filter(ImageFilter.GaussianBlur(10 * unit)))
    draw.rectangle(box, outline=EDGE, width=max(2, round(2 * unit)))
    inset = round(10 * unit)
    draw.rectangle((box[0] + inset, box[1] + inset, box[2] - inset, box[3] - inset),
                   outline=(255, 179, 46, 140), width=1)
    arm, thick = round(46 * unit), max(3, round(5 * unit))
    for x, y, dx, dy in ((box[0], box[1], 1, 1), (box[2], box[1], -1, 1),
                         (box[2], box[3], -1, -1), (box[0], box[3], 1, -1)):
        draw.line([(x, y + dy * arm), (x, y), (x + dx * arm, y)], fill=AMBER, width=thick)
    with Image.open(LOGO) as source:
        logo = source.convert("RGBA")
    logo_width = round(min(width * 0.36, 300 * unit))
    logo = logo.resize((logo_width, round(logo.height * logo_width / logo.width)), Image.Resampling.LANCZOS)
    footer = height - margin - round(36 * unit)
    image.alpha_composite(logo, (box[0] + round(40 * unit), footer - logo.height))
    small = font(round(18 * unit))
    draw.text((box[2] - round(40 * unit), footer), URL.upper(), font=small, fill=AMBER, anchor="rs")
    return image, box, unit, footer - logo.height


def scanlines(image):
    lines = Image.new("RGBA", image.size)
    draw = ImageDraw.Draw(lines)
    for y in range(0, image.height, 4):
        draw.line([(0, y), (image.width, y)], fill=(0, 0, 0, 40))
    image.alpha_composite(lines)
    return image


def wrap(draw, text, face, width):
    lines, line = [], ""
    for word in text.split():
        candidate = f"{line} {word}".strip()
        if draw.textlength(candidate, font=face) <= width or not line:
            line = candidate
        else:
            lines.append(line)
            line = word
    return lines + ([line] if line else [])


def card(size, quote="", author="", source=""):
    image, box, unit, logo_top = frame(size)
    left, right = box[0] + round(56 * unit), box[2] - round(56 * unit)
    top, bottom = box[1] + round(56 * unit), logo_top - round(30 * unit)
    text_layer = Image.new("RGBA", size)
    draw = ImageDraw.Draw(text_layer)
    quote_mark = font(round(120 * unit))
    draw.text((left - round(8 * unit), top - round(30 * unit)), "\u201c", font=quote_mark, fill=ORANGE)
    if quote:
        attribution = " / ".join(part for part in (author, source) if part).upper()
        attribution_size = min(round(24 * unit), round((right - left) / 28))
        attribution_lines = wrap(draw, "- " + attribution, font(attribution_size), right - left) \
            if attribution else []
        room = bottom - top - round(70 * unit) - round(attribution_size * 1.4) * (len(attribution_lines) + 1)
        for points in range(min(round(64 * unit), round((right - left) / 11)), round(20 * unit), -2):
            face = font(points)
            lines = wrap(draw, quote, face, right - left)
            spacing = round(points * 0.32)
            if len(lines) * (points + spacing) <= room:
                break
        else:
            raise ValueError(f"Quote is too long for the {size[0]}x{size[1]} card.")
        y = top + round(70 * unit) + (room - len(lines) * (points + spacing)) // 2
        for line in lines:
            draw.text((left, y), line, font=face, fill=CREAM)
            y += points + spacing
        y += round(18 * unit)
        for line in attribution_lines:
            draw.text((right, y), line, font=font(attribution_size), fill=AMBER, anchor="ra")
            y += round(attribution_size * 1.4)
    image.alpha_composite(text_layer.filter(ImageFilter.GaussianBlur(6 * unit)))
    image.alpha_composite(text_layer)
    return scanlines(image).convert("RGB")


def build(quotes):
    OUTPUT.mkdir(parents=True, exist_ok=True)
    written = []
    for name, size in SIZES.items():
        path = OUTPUT / f"template-{name}-{size[0]}x{size[1]}.png"
        card(size).save(path, optimize=True)
        written.append(path)
    for entry in quotes:
        for name, size in SIZES.items():
            path = OUTPUT / f"{slug(entry['author'] or entry['quote'])}-{name}-{size[0]}x{size[1]}.png"
            card(size, entry["quote"], entry.get("author", ""), entry.get("source", "")).save(path, optimize=True)
            written.append(path)
    return written


def check():
    quotes = json.loads(QUOTES.read_text())
    expected = {f"template-{name}-{w}x{h}.png": (w, h) for name, (w, h) in SIZES.items()}
    for entry in quotes:
        for name, (w, h) in SIZES.items():
            expected[f"{slug(entry['author'] or entry['quote'])}-{name}-{w}x{h}.png"] = (w, h)
    for filename, size in expected.items():
        with Image.open(OUTPUT / filename) as image:
            assert image.size == size and image.mode == "RGB", filename
    print(f"PASS: {len(expected)} quote cards and templates at their declared sizes.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--quote", help="Make one card set from this quote instead of quotes.json.")
    parser.add_argument("--author", default="")
    parser.add_argument("--source", default="")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    if args.check:
        check()
        return
    quotes = ([{"quote": args.quote, "author": args.author, "source": args.source}]
              if args.quote else json.loads(QUOTES.read_text()))
    for path in build(quotes):
        print(path.relative_to(ROOT))


if __name__ == "__main__":
    main()
