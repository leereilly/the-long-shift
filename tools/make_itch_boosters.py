#!/usr/bin/env python3
"""Render left/right booster GIFs that flank itch.io headings: [LEFT] HEADING [RIGHT].

Both GIFs share one timeline, like the Shift keys: left burst, off, right burst,
off, both, off, repeat. Each flame points away from the heading text, using the
in-game plume colors (scripts/main.gd _draw_rocket_jets).
"""

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "marketing/itch/boosters"
SIZE = (120, 48)  # 2x of the 60x24 display size.
SS = 6
FPS = 25
MATTE = (26, 16, 11)  # itch.io content column over the starfield; GIF alpha is binary.
AMBER, ORANGE, PHOSPHOR = (255, 179, 46), (255, 140, 36), (255, 225, 163)
# (seconds, left firing, right firing)
TIMELINE = [(0.6, True, False), (0.4, False, False), (0.6, False, True),
            (0.4, False, False), (0.9, True, True), (0.6, False, False)]


def envelope(t, length):
    """Fast ignition, fluttering burn, short cut-off."""
    if t < 0 or t > length:
        return 0.0
    return min(1.0, t / 0.06) * min(1.0, (length - t) / 0.08)


def power(side, t):
    start = 0.0
    for length, left, right in TIMELINE:
        if (left, right)[side] and start <= t < start + length:
            return envelope(t - start, length)
        start += length
    return 0.0


def frame(burn, t):
    """Left-side booster: nozzle beside the heading on the right, plume blowing left."""
    w, h = SIZE[0] * SS, SIZE[1] * SS
    cy = h / 2
    glow = Image.new("RGBA", (w, h))
    art = Image.new("RGBA", (w, h))
    mouth, throat = 96 * SS, 114 * SS
    if burn > 0:
        flutter = 0.8 + 0.2 * math.sin(t * 83.0)
        length = 84 * SS * flutter * (0.35 + 0.65 * burn)
        tip = mouth - length
        draw = ImageDraw.Draw(glow)
        draw.polygon([(mouth, cy - 10 * SS), (tip, cy), (mouth, cy + 10 * SS)],
                     fill=ORANGE + (round(255 * burn),))
        draw = ImageDraw.Draw(art)
        draw.polygon([(mouth, cy - 8 * SS), (tip, cy), (mouth, cy + 8 * SS)],
                     fill=ORANGE + (round(150 * burn),))
        draw.line([(mouth, cy), (mouth - length * 0.56, cy)], fill=PHOSPHOR + (round(255 * burn),),
                  width=round(4.4 * SS))
        tail = 0.95 + 0.12 * math.sin(t * 51.0)
        draw.line([(tip + length * 0.04, cy), (mouth - length * tail, cy)], fill=ORANGE + (round(90 * burn),),
                  width=round(3 * SS))
    draw = ImageDraw.Draw(art)
    # Nozzle bell, as in VectorArt: a widening bracket open toward the plume.
    bell = [(throat, cy - 5 * SS), (mouth, cy - 9 * SS), (mouth, cy + 9 * SS), (throat, cy + 5 * SS)]
    draw.polygon(bell, fill=(48, 32, 16, 255))
    draw.line(bell + [bell[0]], fill=AMBER + (255,), width=round(2.4 * SS), joint="curve")
    draw.line([(throat + 3 * SS, cy - 3.5 * SS), (throat + 3 * SS, cy + 3.5 * SS)],
              fill=AMBER + (255,), width=round(3 * SS))
    if burn > 0:
        draw.ellipse((mouth - 3 * SS, cy - 3 * SS, mouth + 3 * SS, cy + 3 * SS), fill=PHOSPHOR + (round(255 * burn),))
    glow = glow.resize(SIZE, Image.Resampling.LANCZOS).filter(ImageFilter.GaussianBlur(4))
    art = art.resize(SIZE, Image.Resampling.LANCZOS)
    result = Image.new("RGBA", SIZE)
    result.alpha_composite(glow)
    result.alpha_composite(art)
    return result


def to_gif(image):
    """Flatten soft edges onto the page matte; fully clear pixels stay transparent."""
    alpha = image.getchannel("A")
    flat = Image.new("RGBA", SIZE, MATTE + (255,))
    flat.alpha_composite(image)
    quantized = flat.convert("RGB").quantize(colors=255, method=Image.Quantize.MEDIANCUT,
                                             dither=Image.Dither.NONE)
    mask = alpha.point(lambda value: 255 if value < 24 else 0)
    quantized.paste(255, mask=mask)
    return quantized


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    cycle = sum(length for length, *_ in TIMELINE)
    count = round(cycle * FPS)
    for side, name in ((0, "booster-left"), (1, "booster-right")):
        frames = []
        for index in range(count):
            t = index / FPS
            image = frame(power(side, t), t + side * 0.37)
            if side == 1:
                image = image.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            frames.append(to_gif(image))
        path = OUTPUT / f"{name}.gif"
        frames[0].save(path, save_all=True, append_images=frames[1:], duration=round(1000 / FPS),
                       loop=0, transparency=255, disposal=2, optimize=False)
        frames_png = frames[round(0.3 * FPS) if side == 0 else round(1.3 * FPS)]
        frames_png.convert("RGBA").save(OUTPUT / f"{name}-preview.png")
        with Image.open(path) as check:
            total = 0
            for i in range(check.n_frames):
                check.seek(i)
                total += check.info["duration"]
            assert check.size == SIZE and abs(total - cycle * 1000) < 1000 / FPS, total
        print(f"{path.relative_to(ROOT)}  {SIZE[0]}x{SIZE[1]}  {cycle}s loop  {path.stat().st_size} bytes")
    (OUTPUT / "itch-heading.html").write_text(
        '<h3><img src="booster-left.gif" width="60" height="24" alt=""> The Summary '
        '<img src="booster-right.gif" width="60" height="24" alt=""></h3>\n')


if __name__ == "__main__":
    main()
