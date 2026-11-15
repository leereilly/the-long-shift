#!/usr/bin/env python3
"""Capture distinct real-physics flight loops below a strict 3 MB upload limit."""

import argparse
import hashlib
import importlib.util
import json
import statistics
from pathlib import Path

from PIL import Image, ImageChops, ImageStat

SPEC = importlib.util.spec_from_file_location("record_media", Path(__file__).with_name("record_media.py"))
media = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(media)
ROOT = media.ROOT
OUTPUT = ROOT / "marketing/gameplay"
FPS = 30
GIF_BUDGET = 3_000_000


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


def encode_gif(frames, path, budget=GIF_BUDGET):
    if len(frames) < 2:
        raise ValueError("A gameplay GIF needs multiple frames.")
    samples = Image.new("RGB", (160 * min(24, len(frames)), 100))
    for index in range(min(24, len(frames))):
        frame = frames[index * len(frames) // min(24, len(frames))]
        samples.paste(frame.resize((160, 100)), (index * 160, 0))
    durations = [10 * (round((i + 1) * 100 / FPS) - round(i * 100 / FPS))
                 for i in range(len(frames))]
    for width in dict.fromkeys(min(width, frames[0].width) for width in (960, 800, 640, 560, 480, 400, 320)):
        height = round(frames[0].height * width / frames[0].width)
        resized = [frame.resize((width, height), Image.Resampling.LANCZOS) for frame in frames]
        for colors in (128, 64):
            palette = samples.quantize(colors=colors)
            indexed = [frame.quantize(palette=palette, dither=Image.Dither.NONE) for frame in resized]
            indexed[0].save(path, format="GIF", save_all=True, append_images=indexed[1:],
                           duration=durations, loop=0, optimize=True, disposal=1)
            if path.stat().st_size < budget:
                return {**inspect_gif(path), "palette_colors": colors}
    raise RuntimeError(f"GIF exceeds its {budget:,}-byte upload budget.")


def fit_existing_gif(path):
    info = inspect_gif(path)
    if info["bytes"] < GIF_BUDGET:
        return info
    frames = []
    with Image.open(path) as image:
        for index in range(image.n_frames):
            image.seek(index)
            frames.append(image.convert("RGB"))
    compressed = encode_gif(frames, path)
    if any(compressed[key] != info[key] for key in ("frames", "seconds", "fps", "loop")):
        raise RuntimeError("Compression changed the preserved gauntlet's playback.")
    return {**compressed, "preserved_source_sha256": info["sha256"]}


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
    print(f"PASS: {len(report['files'])} gameplay GIFs, near misses, drift, movement, seams and <3 MB budgets.")


def record(reuse_captures=False):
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
    for take in captures:
        validate_motion(take["metrics"], take.get("minimum_speed", 180))
        path = OUTPUT / f"{take['name']}.gif"
        if take["name"] == "moving-gauntlet" and path.exists() and path.name in previous:
            entry = previous[path.name]
            entries.append({**entry, **fit_existing_gif(path)})
            continue
        paths = sorted((work / take["name"]).glob("*.png"))
        count = take["period_frames"] + take["overlap_frames"]
        frames = []
        for frame_path in paths[:count]:
            with Image.open(frame_path) as image:
                frames.append(image.convert("RGB"))
        loop = media.close_loop(frames, take["period_frames"], take["overlap_frames"])
        info = encode_gif(loop, path)
        entries.append({"file": path.name, **info, "capture": take,
                        "playback_speed": 1, "overlap_seconds": take["overlap_frames"] / FPS})
        preview_loop(loop, OUTPUT / f"{take['name']}-preview.png",
                     [index * len(loop) // 4 for index in range(4)])
    (OUTPUT / "action-gifs.json").write_text(json.dumps({
        "provenance": "Actual offline Godot renderer and unchanged two-key physics, seed 1982. "
                      "Vertical shaft, asteroid figure eight, moving gauntlet and twin-well circuit. "
                      "Moving gauntlet preserves its existing frame sequence and timing, compressed only. "
                      "Steady flight is established offscreen before collision-checked recording.",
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
    args = parser.parse_args()
    check() if args.check else record(args.reuse_captures)
