#!/usr/bin/env python3
"""Capture distinct real-physics flight loops below a strict 3 MB upload limit."""

import argparse
import hashlib
import importlib.util
import json
import shutil
import statistics
import subprocess
from pathlib import Path

from PIL import Image, ImageChops, ImageStat

try:
    import numpy as np
except ImportError:
    np = None

SPEC = importlib.util.spec_from_file_location("record_media", Path(__file__).with_name("record_media.py"))
media = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(media)
ROOT = media.ROOT
OUTPUT = ROOT / "marketing/gameplay"
FPS = 30
GIF_BUDGET = 3_000_000
GIF_WIDTHS = (960, 880, 800, 768, 720, 640, 560, 480, 400, 320)
# 31 / 15 colours plus gifsicle's transparent slot fill 5- / 4-bit LZW code tables exactly.
PALETTE_SIZES = (31, 23, 19, 15)
STICKY_LEVELS = 4
GIFSICLE = "gifsicle"


def difference(first, second):
    return sum(ImageStat.Stat(ImageChops.difference(first.convert("RGB"), second.convert("RGB"))).mean) / 3


def inspect_gif(path):
    frames = []
    duration = 0
    with Image.open(path) as image:
        if image.info.get("loop") != 0 or image.n_frames < 2:
            raise RuntimeError(f"Not an infinitely looping GIF: {path}")
        size = image.size
        for index in range(image.n_frames):
            image.seek(index)
            duration += image.info["duration"]
            frames.append(image.convert("RGB"))
    seam = difference(frames[-1], frames[0])
    adjacent = [difference(a, b) for a, b in zip(frames, frames[1:])]
    if seam > max(2.0, statistics.median(adjacent) * 2):
        raise RuntimeError(f"Visible loop boundary in {path}: {seam:.3f}")
    return {"width": size[0], "height": size[1], "frames": len(frames),
            "seconds": duration / 1000, "fps": FPS, "loop": 0,
            "bytes": path.stat().st_size, "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "seam_mean_rgb_difference": round(seam, 4),
            "median_adjacent_difference": round(statistics.median(adjacent), 4)}


def preview_loop(frames, path, indices):
    preview = Image.new("RGB", (960, 600))
    for index, frame_index in enumerate(indices):
        preview.paste(frames[frame_index].resize((480, 300)),
                      ((index % 2) * 480, (index // 2) * 300))
    preview.save(path)


def require_encoder_tools():
    if np is None:
        raise RuntimeError("tools/record_action_gifs.py needs NumPy for palette fitting: pip install numpy")
    if not shutil.which(GIFSICLE):
        raise RuntimeError("tools/record_action_gifs.py needs gifsicle for frame-difference GIF "
                           "optimization: brew install gifsicle (or apt-get install gifsicle)")


def hold_small_changes(frames):
    """Keep a pixel's last shown value until it moves by more than STICKY_LEVELS.

    The CRT glow and grid shimmer by a level or two every frame; holding them steady lets
    gifsicle encode those pixels as transparent instead of re-sending most of the screen.
    """
    held = np.asarray(frames[0], np.int16)
    result = [held.astype(np.uint8)]
    for frame in frames[1:]:
        current = np.asarray(frame, np.int16)
        moved = np.abs(current - held).max(axis=-1) > STICKY_LEVELS
        held = np.where(moved[..., None], current, held)
        result.append(held.astype(np.uint8))
    return result


def nearest_entry(pixels, palette):
    pixels = pixels.astype(np.float32)
    palette = palette.astype(np.float32)
    result = np.empty(len(pixels), np.uint8)
    for start in range(0, len(pixels), 65536):
        chunk = pixels[start:start + 65536]
        result[start:start + 65536] = np.argmin(((chunk[:, None] - palette[None]) ** 2).sum(-1), axis=1)
    return result


def fit_amber_palette(frames, colors):
    """Fit a small palette to the frames' own amber ramp.

    Sample pixels are balanced across 64 luminance bands (population ** 0.5) so the vast
    near-black background cannot starve the bright ship, hazard and glow highlights, then a
    deterministic k-means seeded along the luminance ramp refines the entries.
    """
    rng = np.random.default_rng(1982)
    count = min(24, len(frames))
    pixels = np.concatenate([frames[index * len(frames) // count].reshape(-1, 3)
                             for index in range(count)]).astype(np.float32)
    luminance = pixels @ np.array([0.299, 0.587, 0.114], np.float32)
    bands = np.minimum((luminance / 4).astype(int), 63)
    quota = np.bincount(bands, minlength=64) ** 0.5
    quota *= 100_000 / quota.sum()
    picks = [rng.choice(np.flatnonzero(bands == band), max(1, int(quota[band])))
             for band in range(64) if quota[band]]
    pixels = pixels[np.concatenate(picks)]
    order = np.argsort(pixels @ np.array([0.299, 0.587, 0.114], np.float32), kind="stable")
    centres = pixels[order[np.linspace(0, len(pixels) - 1, colors).astype(int)]].copy()
    for _ in range(20):
        labels = nearest_entry(pixels, centres)
        for entry in range(colors):
            members = pixels[labels == entry]
            if len(members):
                centres[entry] = members.mean(axis=0)
    return np.clip(np.round(centres), 0, 255).astype(np.uint8)


def index_frames(frames, palette):
    lookup = np.zeros(1 << 24, np.uint8)
    known = np.zeros(1 << 24, bool)
    result = []
    for frame in frames:
        keys = (frame[..., 0].astype(np.int32) << 16) | (frame[..., 1].astype(np.int32) << 8) | frame[..., 2]
        unique = np.unique(keys)
        new = unique[~known[unique]]
        if len(new):
            rgb = np.stack([new >> 16, (new >> 8) & 255, new & 255], axis=1)
            lookup[new] = nearest_entry(rgb, palette)
            known[new] = True
        result.append(lookup[keys])
    return result


def write_gif(frames, palette, path, durations):
    images = []
    flat = palette.tobytes()
    for indices in index_frames(frames, palette):
        image = Image.fromarray(indices, "P")
        image.putpalette(flat)
        images.append(image)
    raw = path.with_name(path.name + ".raw")
    try:
        images[0].save(raw, format="GIF", save_all=True, append_images=images[1:],
                       duration=durations, loop=0, optimize=False, disposal=1)
        subprocess.run([GIFSICLE, "-O3", "--no-warnings", str(raw), "-o", str(path)], check=True)
    finally:
        raw.unlink(missing_ok=True)


def encode_gif(frames, path, budget=GIF_BUDGET, widths=GIF_WIDTHS):
    """Widest first: fitted 31/23/19/15-colour amber palettes, held shimmer, gifsicle -O3 deltas."""
    if len(frames) < 2:
        raise ValueError("A gameplay GIF needs multiple frames.")
    require_encoder_tools()
    durations = [10 * (round((i + 1) * 100 / FPS) - round(i * 100 / FPS))
                 for i in range(len(frames))]
    for width in dict.fromkeys(min(width, frames[0].width) for width in widths):
        height = round(frames[0].height * width / frames[0].width)
        held = hold_small_changes([frame.convert("RGB").resize((width, height), Image.Resampling.LANCZOS)
                                   for frame in frames])
        attempts = {}
        for colors in (PALETTE_SIZES[-1], *PALETTE_SIZES[:-1]):
            palette = fit_amber_palette(held, colors)
            write_gif(held, palette, path, durations)
            attempts[colors] = path.stat().st_size < budget
            if not attempts[PALETTE_SIZES[-1]]:
                break
            if colors != PALETTE_SIZES[-1] and attempts[colors]:
                return {**inspect_gif(path), "palette_colors": colors}
        if attempts[PALETTE_SIZES[-1]]:
            write_gif(held, fit_amber_palette(held, PALETTE_SIZES[-1]), path, durations)
            return {**inspect_gif(path), "palette_colors": PALETTE_SIZES[-1]}
    raise RuntimeError(f"GIF exceeds its {budget:,}-byte upload budget.")


def read_gif_frames(path):
    frames = []
    with Image.open(path) as image:
        for index in range(image.n_frames):
            image.seek(index)
            frames.append(image.convert("RGB"))
    return frames


def encode_matching(loops):
    """Encode every loop at one shared size: the widest that keeps all of them under budget."""
    shared = min(encode_gif(frames, path)["width"] for frames, path in loops)
    return [encode_gif(frames, path, widths=(shared,)) for frames, path in loops]


def validate_motion(metrics, minimum_speed=180):
    if (metrics["minimum_clearance"] <= 0 or metrics["near_misses"] < 2
            or metrics["vertical_travel"] < 180 or metrics["drift_fraction"] < 0.3
            or metrics["turning_fraction"] < 0.1 or metrics["minimum_speed"] < minimum_speed
            or metrics["loop_position_error"] > 20):
        raise RuntimeError(f"Showcase lacks collision-free near misses and drift: {metrics}")


def check():
    for path in (ROOT / "marketing").rglob("*.gif"):
        if path.stat().st_size >= GIF_BUDGET:
            raise RuntimeError(f"GIF exceeds the upload budget: {path}")
    report = json.loads((OUTPUT / "action-gifs.json").read_text())
    for entry in report["files"]:
        actual = inspect_gif(OUTPUT / entry["file"])
        for key in ("sha256", "frames", "seconds", "width", "height", "loop"):
            if actual[key] != entry[key]:
                raise RuntimeError(f"GIF integrity changed: {entry['file']} / {key}")
        if actual["bytes"] >= GIF_BUDGET:
            raise RuntimeError("GIF exceeds the upload budget.")
        validate_motion(entry["capture"]["metrics"], entry["capture"].get("minimum_speed", 180))
    if len({(entry["width"], entry["height"]) for entry in report["files"]}) != 1:
        raise RuntimeError("Gameplay GIFs must share one size.")
    print(f"PASS: {len(report['files'])} gameplay GIFs, near misses, drift, movement, seams and <3 MB budgets.")


def record(reuse_captures=False, refresh_gauntlet=False):
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (ROOT / "build").mkdir(exist_ok=True)
    (ROOT / "build/.gdignore").touch()
    if not reuse_captures:
        media.run(["godot", "--headless", "--path", ROOT, "--editor", "--import"],
                  log=ROOT / "build/action-import.log")
    entries = []
    work = ROOT / "build/remade-gif-frames"
    work.mkdir(exist_ok=True)
    if not reuse_captures:
        media.run(["godot", "--path", ROOT, "--rendering-method", "gl_compatibility",
                   "--resolution", "960x600", "--disable-vsync", "--fixed-fps", FPS,
                   "--script", "res://tools/action_capture.gd", "--", work],
                  log=ROOT / "build/action-capture.log")
    captures = json.loads((work / "captures.json").read_text())
    old_report = OUTPUT / "action-gifs.json"
    previous = {entry["file"]: entry for entry in json.loads(old_report.read_text())["files"]} \
        if old_report.exists() else {}
    loops = []
    for take in captures:
        validate_motion(take["metrics"], take.get("minimum_speed", 180))
        path = OUTPUT / f"{take['name']}.gif"
        if (take["name"] == "moving-gauntlet" and not refresh_gauntlet
                and path.exists() and path.name in previous):
            source = inspect_gif(path)
            loops.append((read_gif_frames(path), path,
                          {**previous[path.name], "preserved_source_sha256": source["sha256"]}))
            continue
        paths = sorted((work / take["name"]).glob("*.png"))
        count = take["period_frames"] + take["overlap_frames"]
        frames = []
        for frame_path in paths[:count]:
            with Image.open(frame_path) as image:
                frames.append(image.convert("RGB"))
        loop = media.close_loop(frames, take["period_frames"], take["overlap_frames"])
        loops.append((loop, path, {"file": path.name, "capture": take, "playback_speed": 1,
                                   "overlap_seconds": take["overlap_frames"] / FPS}))
        preview_loop(loop, OUTPUT / f"{take['name']}-preview.png",
                     [index * len(loop) // 4 for index in range(4)])
    infos = encode_matching([(frames, path) for frames, path, _ in loops])
    entries = [{**entry, **info} for (_, _, entry), info in zip(loops, infos)]
    (OUTPUT / "action-gifs.json").write_text(json.dumps({
        "provenance": "Actual offline Godot renderer and unchanged two-key physics, seed 1982. "
                      "Vertical shaft, asteroid figure eight, moving gauntlet and twin-well circuit. "
                      + ("Moving gauntlet is recaptured from its original course and timing. "
                         if refresh_gauntlet else
                         "Moving gauntlet preserves its existing frame sequence and timing, compressed only. ")
                      + "Steady flight is established offscreen before collision-checked recording.",
        "seam": "Twelve overlapping frames close repeated flight phases; wraps use adjacent forward frames.",
        "files": entries,
    }, indent=2) + "\n")
    check()
    update_manifest()


def update_manifest():
    path = ROOT / "marketing/manifest.json"
    manifest = json.loads(path.read_text())
    manifest["files"] = [entry for entry in manifest["files"]
                         if not entry["path"].startswith("gameplay/")]
    for asset in sorted(OUTPUT.iterdir()):
        if asset.suffix not in (".gif", ".png"):
            continue
        with Image.open(asset) as image:
            manifest["files"].append({
                "path": str(asset.relative_to(ROOT / "marketing")),
                "bytes": asset.stat().st_size,
                "sha256": hashlib.sha256(asset.read_bytes()).hexdigest(),
                "width": image.width, "height": image.height, "mode": image.mode,
                "frames": image.n_frames,
            })
    manifest["provenance"]["gameplay_gifs"] = (
        "Offline Godot vertical shaft, asteroid figure eight, unchanged moving-gauntlet flight and "
        "twin-well circuit; unchanged two-key physics, 1x playback, every GIF <3,000,000 bytes. "
        "tools/record_action_gifs.py."
    )
    path.write_text(json.dumps(manifest, indent=2) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--reuse-captures", action="store_true",
                        help="Re-encode the cached gameplay frames without opening Godot.")
    parser.add_argument("--refresh-gauntlet", action="store_true",
                        help="Recapture Moving gauntlet from its original course instead of keeping the existing GIF.")
    args = parser.parse_args()
    check() if args.check else record(args.reuse_captures, args.refresh_gauntlet)
