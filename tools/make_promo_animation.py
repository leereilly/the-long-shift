#!/usr/bin/env python3
"""Animate the 630x500 itch.io promo: the vector roadster drifts around the wordmark.

The car enters from off-screen bottom-left, runs right beneath the logo, drifts
up around its right side (nose sliding ahead of its velocity), then flies off
the top-left. The loop is seamless: the car is off-screen and every trail has
faded before the cycle repeats. The GIF starts mid-drift so static previews
show the car.
"""

import argparse
import importlib.util
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
ITCH = ROOT / "marketing/itch"
BACKGROUND = ITCH / "promo-background.png"
SIZE = (630, 500)
SS = 4  # Supersampling for antialiased vector drawing.
FPS = 25
CYCLE = 4.8  # Seconds; the car is visible for roughly the first 3.7.
MOVE = 3.7
SIM_HZ = 200
CAR_SCALE = 2.5
TRAIL_LIFE = 1.05
SAMPLES = 24
DRIFT_ANGLE = 0.88  # Radians the nose leads the velocity into the turn (~50 degrees).
LOGO = (62, 155, 534, 322)  # Wordmark letter bounds in output pixels; the car stays clear.
# Off-screen bottom-left -> right beneath the logo -> drift up the right side -> off top-left.
WAYPOINTS = [(-140, 590), (-40, 520), (80, 462), (250, 430), (420, 418), (530, 398),
             (575, 338), (590, 240), (580, 142), (505, 88), (390, 72), (260, 56),
             (120, 28), (-30, -30), (-160, -110)]
# Drift ramps in from waypoint 5 to 6, holds around the right side, releases from 9 to 10.
DRIFT = (5, 6, 9, 10)
# Speed (px/s, rescaled to MOVE) along normalized arc length: fast in, slow drift, fast out.
SPEED = ([0.0, 0.25, 0.42, 0.55, 0.68, 0.8, 1.0], [330, 300, 205, 175, 210, 330, 470])

_spec = importlib.util.spec_from_file_location("logo", ROOT / "tools/animate_marketing_logo.py")
logo = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(logo)


def catmull_rom(points, samples=SAMPLES):
    pts = [points[0]] + points + [points[-1]]
    out = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = (np.array(p, float) for p in pts[i - 1:i + 3])
        for t in np.linspace(0, 1, samples, endpoint=False):
            t2, t3 = t * t, t * t * t
            out.append(0.5 * (2 * p1 + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2
                              + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(np.array(points[-1], float))
    return np.array(out)


def simulate():
    """Return per-sim-step position, heading, thrust and turn rate over one cycle."""
    dense = catmull_rom(WAYPOINTS)
    seg = np.linalg.norm(np.diff(dense, axis=0), axis=1)
    s = np.concatenate([[0], np.cumsum(seg)])
    length = s[-1]
    grid = np.linspace(0, length, 3000)
    path = np.column_stack([np.interp(grid, s, dense[:, 0]), np.interp(grid, s, dense[:, 1])])
    tangent = np.gradient(path, axis=0)
    angle = np.unwrap(np.arctan2(tangent[:, 1], tangent[:, 0]))
    marks = [s[index * SAMPLES] for index in DRIFT]
    # Counterclockwise on screen, so the nose leads with a negative (left) slip.
    drift = -DRIFT_ANGLE * np.interp(grid, marks, [0, 1, 1, 0], left=0, right=0)
    speed = np.interp(grid / length, *SPEED)
    elapsed = np.concatenate([[0], np.cumsum(np.diff(grid) / speed[1:])])
    elapsed *= MOVE / elapsed[-1]
    steps = int(CYCLE * SIM_HZ)
    times = np.arange(steps) / SIM_HZ
    moving = times <= MOVE
    along = np.interp(np.minimum(times, MOVE), elapsed, grid)
    x = np.interp(along, grid, path[:, 0])
    y = np.interp(along, grid, path[:, 1])
    velocity_angle = np.interp(along, grid, angle)
    # Oversteer: the nose swings into the turn beyond the direction of travel.
    slip = np.interp(along, grid, drift)
    target = velocity_angle + slip
    heading = np.empty(steps)
    heading[0] = target[0]
    response = 1 - math.exp(-1 / (SIM_HZ * 0.11))
    for i in range(1, steps):
        heading[i] = heading[i - 1] + (target[i] - heading[i - 1]) * response
    turn = np.gradient(heading) * SIM_HZ
    thrust = np.clip(0.55 + 0.45 * np.abs(slip) + np.gradient(np.interp(along, grid, speed)) * 4, 0.35, 1.0)
    return {"t": times, "x": x, "y": y, "heading": heading, "turn": turn, "thrust": thrust,
            "moving": moving}


def local(state, i, ahead, side=0.0):
    a = state["heading"][i]
    fx, fy = math.cos(a), math.sin(a)
    return (state["x"][i] + (fx * ahead - fy * side) * CAR_SCALE,
            state["y"][i] + (fy * ahead + fx * side) * CAR_SCALE)


def draw_car(draw, state, i, flicker):
    def px(ahead, side=0.0):
        x, y = local(state, i, ahead, side)
        return (x * SS, y * SS)

    thrust = state["thrust"][i]
    for nozzle in logo.NOZZLES:
        length = (10 + 16 * thrust) * (0.88 + 0.12 * flicker)
        draw.polygon([px(-20.2, nozzle - 2.2), px(-20.2, nozzle + 2.2), px(-20.2 - length, nozzle)],
                     fill=(255, 140, 36, 215))
        draw.line([px(-20.2, nozzle), px(-20.2 - length * 0.6, nozzle)], fill=(255, 225, 163, 255),
                  width=round(1.3 * SS))
    # A bow jet fires on the side opposite the rotation, as in VectorArt and the logo loop.
    rate = state["turn"][i]
    if abs(rate) > 0.25:
        direction = 1 if rate < 0 else -1
        power = min(1.0, abs(rate) / 2.2)
        length = (5 + 13 * power) * (0.9 + 0.1 * flicker)
        ahead = logo.TURN_JET_AHEAD
        draw.polygon([px(ahead + 2.5, direction * 6.8), px(ahead - 2.5, direction * 7.6),
                      px(ahead, direction * (8 + length))], fill=(255, 140, 36, round(200 * power)))
    for kind, points, fill, stroke, width in logo.car_parts():
        if kind == "circle":
            cx, cy = px(*points[0])
            r = width * CAR_SCALE * SS
            draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=fill)
            continue
        pixels = [px(*p) for p in points]
        if kind == "polygon":
            draw.polygon(pixels, fill=fill)
            pixels.append(pixels[0])
        if stroke:
            draw.line(pixels, fill=stroke, width=max(1, round(width * CAR_SCALE * SS * 0.9)), joint="curve")


def render(background):
    state = simulate()
    frame_count = round(CYCLE * FPS)
    frames, positions = [], []
    step = SIM_HZ // FPS
    for f in range(frame_count):
        i = f * step
        now = state["t"][i]
        trails = Image.new("RGBA", (SIZE[0] * SS, SIZE[1] * SS))
        draw = ImageDraw.Draw(trails)
        start = max(0, i - int(TRAIL_LIFE * SIM_HZ))
        for nozzle in logo.NOZZLES:
            previous = None
            for j in range(start, i + 1, 2):
                if not state["moving"][j]:
                    previous = None
                    continue
                point = local(state, j, -20.5, nozzle)
                point = (point[0] * SS, point[1] * SS)
                if previous is not None:
                    fade = 1 - (now - state["t"][j]) / TRAIL_LIFE
                    draw.line([previous, point], fill=(255, 179, 46, round(255 * fade ** 1.3)),
                              width=round((1.2 + 3.0 * fade) * SS))
                    draw.line([previous, point], fill=(255, 225, 163, round(255 * fade ** 2.2)),
                              width=round((0.5 + 1.0 * fade) * SS))
                previous = point
        trails = trails.resize(SIZE, Image.Resampling.LANCZOS)
        glow = trails.filter(ImageFilter.GaussianBlur(6))
        frame = background.copy()
        frame.alpha_composite(glow)
        frame.alpha_composite(glow)
        frame.alpha_composite(trails)
        if state["moving"][i]:
            car = Image.new("RGBA", (SIZE[0] * SS, SIZE[1] * SS))
            draw_car(ImageDraw.Draw(car), state, i, math.sin(now * 53.0))
            car = car.resize(SIZE, Image.Resampling.LANCZOS)
            frame.alpha_composite(car.filter(ImageFilter.GaussianBlur(3)))
            frame.alpha_composite(car)
            positions.append((f, state["x"][i], state["y"][i], car.getchannel("A").getbbox()))
        else:
            positions.append((f, None, None, None))
        frames.append(frame.convert("RGB"))
    return frames, positions, state


def poster_index(positions):
    """Start the GIF mid-drift (car at its right-most point) for static thumbnails."""
    visible = [(x, f) for f, x, _, _ in positions if x is not None]
    return max(visible)[1]


def save(frames, start):
    ordered = frames[start:] + frames[:start]
    duration = round(1000 / FPS)
    sample = Image.new("RGB", (SIZE[0], SIZE[1] * 6))
    for k, frame in enumerate(ordered[::max(1, len(ordered) // 6)][:6]):
        sample.paste(frame, (0, k * SIZE[1]))
    palette = sample.quantize(colors=255, method=Image.Quantize.MEDIANCUT)
    gif = [frame.quantize(palette=palette, dither=Image.Dither.NONE) for frame in ordered]
    gif_path = ITCH / "promo-630x500-animated.gif"
    gif[0].save(gif_path, save_all=True, append_images=gif[1:], duration=duration, loop=0,
                optimize=False, disposal=1)
    ordered[0].save(ITCH / "promo-630x500-animated.webp", save_all=True, append_images=ordered[1:],
                    duration=duration, loop=0, quality=90, method=5)
    ordered[0].save(ITCH / "promo-630x500-animated-poster.png", optimize=True)
    return gif_path


def check(positions):
    for _, x, _, box in positions:
        if box is None:
            continue
        overlap = box[0] < LOGO[2] and box[2] > LOGO[0] and box[1] < LOGO[3] and box[3] > LOGO[1]
        assert not overlap, f"car or its jets overlap the wordmark: {box}"
    visible = [p for p in positions if p[1] is not None]
    first, last = visible[0], visible[-1]
    assert first[1] < 0 and first[2] > SIZE[1] - 40, "car must enter from off-screen bottom-left"
    assert last[1] < 0 and last[2] < 0, "car must exit off-screen top-left"
    assert positions[-1][1] is None and positions[0][1] is not None
    gif = ITCH / "promo-630x500-animated.gif"
    with Image.open(gif) as image:
        assert image.size == SIZE and image.info.get("loop") == 0
        total = 0
        for index in range(image.n_frames):
            image.seek(index)
            total += image.info["duration"]
        # Pillow merges identical idle frames, so check the loop time, not the frame count.
        assert abs(total - CYCLE * 1000) <= 1000 / FPS, total
    print(f"PASS: {gif.relative_to(ROOT)} {SIZE[0]}x{SIZE[1]}, {CYCLE}s loop at {FPS} fps, "
          f"seamless loop, clear of the wordmark, {gif.stat().st_size / 1048576:.2f} MiB")


def main():
    argparse.ArgumentParser(description=__doc__).parse_args()
    with Image.open(BACKGROUND) as source:
        background = source.convert("RGBA").resize(SIZE, Image.Resampling.LANCZOS)
    frames, positions, _ = render(background)
    save(frames, poster_index(positions))
    check(positions)


if __name__ == "__main__":
    main()
