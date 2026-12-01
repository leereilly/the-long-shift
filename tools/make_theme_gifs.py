#!/usr/bin/env python3
"""Record the opening's branded systems update in every colour scheme and encode README-sized GIF loops.

    python3 tools/make_theme_gifs.py           # capture with Godot, encode, write manifest + preview
    python3 tools/make_theme_gifs.py --check   # validate marketing/themes against themes.json
"""

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "marketing/themes"
WORK = ROOT / "build/theme-gifs"
MANIFEST = "themes.json"
PREVIEW = "wake-up-themes-preview.png"
# 20 fps is exactly 5 centiseconds per GIF frame, so the loop length never drifts.
FPS = 20
# The update shot runs UPDATE_DURATION (8.2 s): boot, thrusters online, then brakes not supported.
SECONDS = 8.0
FADE_IN_FRAMES = 4
FADE_OUT_FRAMES = 8
WIDTH = 640
COLORS = (128, 96, 64, 32)
BUDGET = 1_500_000
# Midway through the update, with a logo and partial progress on screen.
PREVIEW_SECONDS = 2.65
PREVIEW_COLUMNS = 4
PREVIEW_TILE = 400
GIFSICLE = shutil.which("gifsicle") or "/opt/homebrew/bin/gifsicle"
# Godot reports this for a degenerate debris polygon; it never affects the cutscene.
KNOWN_WARNINGS = ("Invalid polygon data, triangulation failed.",)


def gif_name(theme_id):
    return f"wake-up-{theme_id}.gif"


def capture(work):
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    command = ["godot", "--path", ROOT, "--rendering-method", "gl_compatibility", "--audio-driver", "Dummy",
               "-s", "res://tools/theme_capture.gd", "--", work, FPS, SECONDS]
    print("+", " ".join(map(str, command)), flush=True)
    result = subprocess.run(list(map(str, command)), cwd=ROOT, text=True,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=1800)
    (work / "capture.log").write_text(result.stdout)
    errors = [line for line in result.stdout.splitlines()
              if (line.startswith("ERROR:") or "SCRIPT ERROR" in line)
              and not any(known in line for known in KNOWN_WARNINGS)]
    if result.returncode or errors or "THEME_CAPTURE_OK" not in result.stdout:
        raise RuntimeError("Theme capture failed:\n" + result.stdout[-8000:])
    return json.loads((work / "capture.json").read_text())


def fade(frame, blank, weight):
    return frame if weight >= 1 else Image.blend(blank, frame, max(0.0, weight))


def loop_frames(directory, count):
    """Fade in from and out to the theme's empty screen so the wrap lands on a dark frame."""
    size = (WIDTH, round(WIDTH * 800 / 1280))

    def load(path):
        with Image.open(path) as image:
            return image.convert("RGB").resize(size, Image.Resampling.LANCZOS)

    blank = load(directory / "blank.png")
    frames = []
    for index in range(count):
        frame = load(directory / f"{index:04d}.png")
        weight = min(index / FADE_IN_FRAMES, (count - 1 - index + 1) / (FADE_OUT_FRAMES + 1))
        frames.append(fade(frame, blank, weight))
    return frames


def fitted_palette(frames, colors):
    """One adaptive palette per theme, sampled across the whole loop."""
    sample = frames[::max(1, len(frames) // 24)]
    strip = Image.new("RGB", (sample[0].width, sample[0].height * len(sample)))
    for index, frame in enumerate(sample):
        strip.paste(frame, (0, index * frame.height))
    return strip.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)


def encode(frames, path):
    for colors in COLORS:
        palette = fitted_palette(frames, colors)
        indexed = [frame.quantize(palette=palette, dither=Image.Dither.NONE) for frame in frames]
        indexed[0].save(path, save_all=True, append_images=indexed[1:], duration=1000 // FPS,
                        loop=0, disposal=1, optimize=False)
        subprocess.run([GIFSICLE, "-O3", "--no-comments", "--no-names", "--no-extensions",
                        "--loopcount=forever", "-b", str(path)], check=True)
        if path.stat().st_size <= BUDGET:
            return colors
    raise RuntimeError(f"{path.name} is {path.stat().st_size} bytes, over the {BUDGET} byte budget.")


def duration_ms(image):
    total = 0
    for index in range(image.n_frames):
        image.seek(index)
        total += image.info.get("duration", 0)
    image.seek(0)
    return total


def font(size):
    return ImageFont.load_default(size=size)


def contact_sheet(entries, stills, path):
    width, height = PREVIEW_TILE, round(PREVIEW_TILE * stills[0].height / stills[0].width)
    stills = [still.resize((width, height), Image.Resampling.LANCZOS) for still in stills]
    gap, caption = 12, 30
    rows = -(-len(stills) // PREVIEW_COLUMNS)
    sheet = Image.new("RGB", (PREVIEW_COLUMNS * (width + gap) + gap, rows * (height + caption + gap) + gap), "#050505")
    draw = ImageDraw.Draw(sheet)
    for index, (entry, still) in enumerate(zip(entries, stills)):
        x = gap + (index % PREVIEW_COLUMNS) * (width + gap)
        y = gap + (index // PREVIEW_COLUMNS) * (height + caption + gap)
        sheet.paste(still, (x, y))
        draw.rectangle((x, y + height, x + width - 1, y + height + caption), fill="#" + entry["background"])
        draw.text((x + width / 2, y + height + caption / 2), entry["name"].upper(), font=font(16),
                  fill="#" + entry["primary"], anchor="mm")
    sheet.quantize(colors=256, method=Image.Quantize.MEDIANCUT).save(path, optimize=True)


def build():
    if shutil.which("godot") is None:
        raise RuntimeError("godot must be on PATH.")
    report = capture(WORK)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    entries, stills = [], []
    for theme in report["themes"]:
        frames = loop_frames(WORK / theme["id"], int(theme["frames"]))
        path = OUTPUT / gif_name(theme["id"])
        colors = encode(frames, path)
        stills.append(frames[round(PREVIEW_SECONDS * FPS)])
        with Image.open(path) as image:
            entry = {"id": theme["id"], "name": theme["name"], "file": path.name,
                     "bytes": path.stat().st_size, "width": image.width, "height": image.height,
                     # Pillow merges identical consecutive frames into longer delays.
                     "frames": image.n_frames, "source_frames": len(frames), "fps": FPS,
                     "seconds": duration_ms(image) / 1000,
                     "colors": colors, "background": theme["background"], "primary": theme["primary"]}
        entries.append(entry)
        print(f"{path.relative_to(ROOT)}: {entry['bytes']:,} bytes, {entry['frames']} frames, {colors} colours")
    contact_sheet(entries, stills, OUTPUT / PREVIEW)
    manifest = {"scene": "FlightStartup.Scene.UPDATE", "renderer": report["renderer"],
                "capture_size": report["size"], "wake_up_duration": report["wake_up_duration"],
                "fps": FPS, "seconds": SECONDS, "budget_bytes": BUDGET, "preview": PREVIEW,
                "command": "python3 tools/make_theme_gifs.py", "themes": entries}
    (OUTPUT / MANIFEST).write_text(json.dumps(manifest, indent=2) + "\n")
    shutil.rmtree(WORK)


def check(directory=OUTPUT, theme_ids=None):
    """Return a list of problems with the encoded theme GIFs; empty means everything matches."""
    problems = []
    manifest_path = directory / MANIFEST
    if not manifest_path.exists():
        return [f"Missing {manifest_path}."]
    manifest = json.loads(manifest_path.read_text())
    entries = manifest.get("themes", [])
    if theme_ids is not None and [entry["id"] for entry in entries] != list(theme_ids):
        problems.append("Manifest themes do not match the game's colour schemes.")
    if not (directory / manifest.get("preview", PREVIEW)).exists():
        problems.append("Missing the contact sheet preview.")
    budget = int(manifest.get("budget_bytes", BUDGET))
    for entry in entries:
        path = directory / entry["file"]
        if entry["file"] != gif_name(entry["id"]) or not path.exists():
            problems.append(f"Missing {entry['file']}.")
            continue
        size = path.stat().st_size
        if size != entry["bytes"] or size > budget:
            problems.append(f"{entry['file']} is {size} bytes (manifest {entry['bytes']}, budget {budget}).")
        with Image.open(path) as image:
            if (image.width, image.height) != (entry["width"], entry["height"]):
                problems.append(f"{entry['file']} is {image.width}x{image.height}.")
            if image.n_frames != entry["frames"] or image.info.get("loop") != 0:
                problems.append(f"{entry['file']} has {image.n_frames} frames or does not loop forever.")
            duration = duration_ms(image)
            expected = entry["source_frames"] * 1000 / entry["fps"]
            if duration != round(expected) or abs(entry["seconds"] * 1000 - duration) > 1:
                problems.append(f"{entry['file']} runs {duration} ms, not {entry['source_frames']} frames at {entry['fps']} fps.")
    return problems


def scheme_ids():
    source = (ROOT / "scripts/palette.gd").read_text()
    block = source.split("const SCHEMES := {", 1)[1].split("}", 1)[0]
    return [line.split('"')[1] for line in block.splitlines() if line.strip().startswith('"')]


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true", help="validate existing outputs without running Godot")
    args = parser.parse_args()
    if not args.check:
        build()
    problems = check(theme_ids=scheme_ids())
    for problem in problems:
        print("THEME GIF CHECK:", problem, file=sys.stderr)
    if not problems:
        print(f"Theme GIFs OK: {len(scheme_ids())} themes in {OUTPUT.relative_to(ROOT)}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
