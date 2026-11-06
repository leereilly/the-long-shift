#!/usr/bin/env python3
"""Record the real Godot renderer, then encode a launch MP4 and seamless flight WebPs."""

import argparse
import json
import math
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WEBP_FPS = 60


def run(command, *, log=None):
    print("+", " ".join(map(str, command)), flush=True)
    result = subprocess.run(
        list(map(str, command)), cwd=ROOT, text=True,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=600,
    )
    if log:
        log.write_text(result.stdout)
    if result.returncode or re.search(r"(?:SCRIPT ERROR:|^ERROR:)", result.stdout, re.MULTILINE):
        raise RuntimeError(f"Command failed ({result.returncode}):\n{result.stdout[-12000:]}")
    return result.stdout


def probe(path):
    return json.loads(run([
        "ffprobe", "-v", "error", "-show_format", "-show_streams", "-of", "json", path,
    ]))


def close_loop(frames, period_frames, blend_frames):
    """Put the join inside a dissolve; the wrap itself uses adjacent source frames."""
    if not 0 < blend_frames < period_frames or len(frames) < period_frames + blend_frames:
        raise ValueError("The flight take is too short for a complete loop and overlap.")
    from PIL import Image

    result = [image.copy() for image in frames[blend_frames:period_frames]]
    result.extend(
        Image.blend(frames[period_frames + i], frames[i], (i + 1) / blend_frames)
        for i in range(blend_frames)
    )
    return result


def encode_loop(frames, output, budget):
    from PIL import Image

    durations = [
        round((index + 1) * 1000 / WEBP_FPS) - round(index * 1000 / WEBP_FPS)
        for index in range(len(frames))
    ]
    for width, quality in [(frames[0].width, 76), (frames[0].width, 65), (640, 65), (560, 58), (480, 52)]:
        size = min(width, frames[0].width)
        height = round(frames[0].height * size / frames[0].width)
        resized = [image.resize((size, height), Image.Resampling.LANCZOS) for image in frames]
        resized[0].save(
            output, format="WEBP", save_all=True, append_images=resized[1:],
            duration=durations, loop=0, quality=quality, method=4, minimize_size=True,
        )
        if output.stat().st_size < budget:
            with Image.open(output) as image:
                if image.info.get("loop") != 0 or image.n_frames < 2:
                    raise RuntimeError("Encoded WebP is not an infinitely looping animation.")
                duration = 0
                for index in range(image.n_frames):
                    image.seek(index)
                    image.load()
                    duration += image.info["duration"]
                if duration != sum(durations):
                    raise RuntimeError("Encoded WebP duration differs from the closed source loop.")
                return {
                    "width": size, "height": height, "frames": image.n_frames,
                    "seconds": duration / 1000, "fps": WEBP_FPS, "quality": quality,
                    "bytes": output.stat().st_size, "loop": 0,
                }
    raise RuntimeError(f"Could not fit the flight WebP below {budget:,} bytes.")


def loop_frames(movie, work, name, period, video_filter):
    from PIL import Image

    frames_dir = work / f"{name}-frames"
    frames_dir.mkdir()
    period_frames = round(period * WEBP_FPS)
    blend_frames = round(0.6 * WEBP_FPS)
    run([
        "ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-ss", "2",
        "-i", movie, "-an", "-vf", f"fps={WEBP_FPS},{video_filter}",
        "-frames:v", period_frames + blend_frames, frames_dir / "%04d.png",
    ])
    frames = []
    for path in sorted(frames_dir.glob("*.png")):
        with Image.open(path) as image:
            frames.append(image.convert("RGB"))
    return close_loop(frames, period_frames, blend_frames)


def capture(mode, work, output, args):
    report = work / f"{mode}.json"
    movie = work / f"{mode}.avi"
    run([
        "godot", "--path", ROOT, "--resolution", "1280x800", "--disable-vsync",
        "--write-movie", movie, "--fixed-fps", 30 if mode == "endless" else WEBP_FPS,
        "--script", "res://tools/media_capture.gd", "--",
        "--mode", mode, "--report", report, "--save", work / f"{mode}-save.json",
        "--seconds", args.seconds,
    ], log=output / f"{mode}-capture.log")
    if not report.exists():
        raise RuntimeError(f"{mode} capture ended without a completed-flight report.")
    data = json.loads(report.read_text())
    if data["state"] != "FLYING" or data["minimum_clearance"] <= 0:
        raise RuntimeError(f"{mode} capture did not survive: {data}")
    if mode == "endless" and not math.isclose(
        data["recorded_flight_seconds"], args.seconds, abs_tol=0.01
    ):
        raise RuntimeError("Endless capture did not include the requested flight duration.")
    return movie, data


def record_scrolling_loop(args, work, output, plan):
    from PIL import Image

    movie, data = capture("scroll", work, output, args)
    for key in ("distance", "fuel"):
        if not math.isclose(data[key], plan["scroll"][key], abs_tol=0.1):
            raise RuntimeError(f"Rendered scrolling {key} does not match the collision-checked plan.")
    frames = loop_frames(movie, work, "scroll", plan["scroll_period"], "scale=960:600")
    path = work / "shift-happens-scroll.webp"
    info = encode_loop(frames, path, 10_000_000)
    preview = Image.new("RGB", (960, 600))
    for index in range(4):
        frame = frames[index * len(frames) // 4]
        preview.paste(frame.resize((480, 300), Image.Resampling.LANCZOS),
                      ((index % 2) * 480, (index // 2) * 300))
    preview_path = work / "scroll-preview.png"
    preview.save(preview_path)
    report = work / "scroll-media.json"
    report.write_text(json.dumps({
        "file": path.name, **info, "capture": data,
        "flight_plan": plan["scroll"], "course_period": plan["scroll_wavelength"],
        "overlap_seconds": 0.6,
        "seam": "Repeating obstacle geometry, overlapping flight phases, adjacent frames at the wrap.",
    }, indent=2) + "\n")
    for artifact in (path, preview_path, report):
        artifact.replace(output / artifact.name)
    print(f"\nScrolling WebP: {output / path.name} "
          f"({info['bytes'] / 1_000_000:.2f} MB, {info['seconds']}s, {info['fps']} FPS)")


def record(args):
    from PIL import Image, ImageDraw, features

    if not features.check("webp"):
        raise RuntimeError("Pillow was built without WebP support.")
    for tool in ("godot", "ffmpeg", "ffprobe"):
        if not shutil.which(tool):
            raise RuntimeError(f"Required executable is not on PATH: {tool}")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    (ROOT / "build").mkdir(exist_ok=True)
    (ROOT / "build/.gdignore").touch()
    run([
        "godot", "--headless", "--path", ROOT, "--editor", "--import",
    ], log=output / "import-capture.log")
    with tempfile.TemporaryDirectory(prefix=".recording-", dir=output) as temporary:
        work = Path(temporary)
        plan_path = work / "plan.json"
        run([
            "godot", "--headless", "--path", ROOT, "--script", "res://tools/media_capture.gd",
            "--", "--mode", "plan", "--report", plan_path, "--seconds", args.seconds,
        ], log=output / "flight-plan.log")
        plan = json.loads(plan_path.read_text())
        if args.plan_only:
            print(json.dumps(plan, indent=2))
            return
        if args.scroll_only:
            record_scrolling_loop(args, work, output, plan)
            return

        endless_movie, endless = capture("endless", work, output, args)
        mp4 = work / "shift-happens-launch.mp4"
        run([
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", endless_movie,
            "-map", "0:v:0", "-map", "0:a:0", "-c:v", "libx264", "-preset", "medium",
            "-crf", "19", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "160k",
            "-movflags", "+faststart", mp4,
        ])
        info = probe(mp4)
        if not any(stream["codec_type"] == "audio" for stream in info["streams"]):
            raise RuntimeError("The MP4 is missing the game's captured soundtrack.")
        if float(info["format"]["duration"]) < args.seconds + 15:
            raise RuntimeError("The MP4 is too short to include the full onboarding and flight.")
        for key in ("distance", "score"):
            if not math.isclose(endless[key], plan["endless"][key], abs_tol=0.1):
                raise RuntimeError(f"Rendered endless {key} does not match the collision-checked plan.")
        orbit_movie, orbit = capture("orbit", work, output, args)
        for key in ("distance", "fuel"):
            if not math.isclose(orbit[key], plan["orbit"][key], abs_tol=0.1):
                raise RuntimeError(f"Rendered orbit {key} does not match the collision-checked plan.")
        if endless["settings"] != orbit["settings"]:
            raise RuntimeError("The two captures did not use identical default settings.")

        loop = loop_frames(orbit_movie, work, "orbit", plan["orbit_period"],
                           "crop=720:720:(iw-720)/2:(ih-720)/2")
        webp = work / "shift-happens-orbit.webp"
        webp_info = encode_loop(loop, webp, 10_000_000)

        # The wrap uses adjacent source frames, not a repeated frame or a reverse cut.
        seam = Image.new("RGB", (720 * 3, 760), "#120b08")
        draw = ImageDraw.Draw(seam)
        for index, (label, frame) in enumerate([
            ("LAST FRAME", loop[-1]), ("FIRST FRAME / NEXT FRAME", loop[0]),
            ("ORBIT / HALF TURN", loop[len(loop) // 2]),
        ]):
            seam.paste(frame, (index * 720, 40))
            draw.text((index * 720 + 16, 12), label, fill="#ffb32e")
        seam_path = work / "orbit-seam.png"
        seam.save(seam_path)
        metadata = {
            "launch": {"file": mp4.name, "bytes": mp4.stat().st_size,
                       "seconds": float(info["format"]["duration"]), "capture": endless},
            "orbit": {"file": webp.name, **webp_info, "capture": orbit,
                      "overlap_seconds": 0.6,
                      "seam": "Adjacent forward-moving source frames across the wrap."},
            "flight_plan": plan,
            "music": {"title": "Pondering the Cosmos", "artist": "Ruskerdax",
                      "license": "CC0-1.0",
                      "source": "https://opengameart.org/content/pondering-the-cosmos"},
        }
        report = work / "media.json"
        report.write_text(json.dumps(metadata, indent=2) + "\n")
        for path in (mp4, webp, seam_path, report):
            path.replace(output / path.name)
        print(f"\nMP4:  {output / mp4.name} ({metadata['launch']['bytes'] / 1_000_000:.2f} MB)")
        print(f"WebP: {output / webp.name} ({webp_info['bytes'] / 1_000_000:.2f} MB, {webp_info['seconds']}s loop)")
        record_scrolling_loop(args, work, output, plan)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seconds", type=int, choices=range(10, 21), default=15, metavar="10..20")
    parser.add_argument("--output", type=Path, default=ROOT / "build/media")
    parser.add_argument("--plan-only", action="store_true", help="Check the flight plans without rendering or network.")
    parser.add_argument("--scroll-only", action="store_true", help="Record only the scrolling obstacle loop, without network.")
    args = parser.parse_args()
    try:
        record(args)
    except (RuntimeError, OSError, subprocess.TimeoutExpired, ImportError) as error:
        print(f"Media recording failed: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
