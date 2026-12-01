#!/usr/bin/env python3
"""Cut a 16:9 and a 9:16 trailer from real Godot gameplay, with in-game sound and soundtrack."""

import argparse
import json
import math
import random
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import animate_marketing_logo as logo_animation  # noqa: E402
from record_media import probe, run  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "marketing/trailer"
MUSIC = ROOT / "assets/audio/casualty-loop-1.wav"
OVERRIDE = ROOT / "override.cfg"
FPS = 60
CAPTURE = (1920, 1200)
TITLE_SECONDS = 4.5
END_SECONDS = 4.0
BEATS = (("TWO KEYS.", 1.5), ("ONE ROCKET.", 2.2), ("ZERO BRAKES.", 2.9))
URL = "leereilly.net/the-long-shift"
FORMATS = {
    "16x9": {"size": (1920, 1080)},
    "9x16": {"size": (1080, 1920), "square": 1080, "square_top": 420},
}
INK, AMBER, CREAM, ORANGE, MUTED = "#120B08", "#FFB32E", "#FFE1A3", "#FF8C24", "#B7844F"
# Godot reports this for a degenerate debris polygon in one frame; it never affects the take.
KNOWN_WARNINGS = ("Invalid polygon data, triangulation failed.",)


def font(size):
    return ImageFont.load_default(size=size)


def ease(value):
    value = min(1.0, max(0.0, value))
    return value * value * (3 - 2 * value)


def backdrop(size):
    width, height = size
    image = Image.new("RGBA", size, INK)
    draw = ImageDraw.Draw(image)
    rng = random.Random(1982)
    for _ in range(width * height // 7000):
        x, y, radius = rng.uniform(0, width), rng.uniform(0, height), rng.uniform(0.6, 1.8)
        draw.ellipse((x - radius, y - radius, x + radius, y + radius),
                     fill=(255, 225, 163, rng.randint(25, 90)))
    vignette = Image.new("L", size, 0)
    ImageDraw.Draw(vignette).ellipse((-width * 0.25, -height * 0.2, width * 1.25, height * 1.2), fill=255)
    vignette = vignette.filter(ImageFilter.GaussianBlur(min(size) / 6))
    dark = Image.new("RGBA", size, (0, 0, 0, 255))
    return Image.composite(image, dark, vignette)


def scanlines(image):
    lines = Image.new("RGBA", image.size)
    draw = ImageDraw.Draw(lines)
    for y in range(0, image.height, 4):
        draw.line([(0, y), (image.width, y)], fill=(0, 0, 0, 46))
    image.alpha_composite(lines)
    return image


def glow_text(layer, xy, text, size, fill, anchor="mm", alpha=1.0):
    if alpha <= 0:
        return
    text_layer = Image.new("RGBA", layer.size)
    ImageDraw.Draw(text_layer).text(xy, text, font=font(size), fill=fill, anchor=anchor)
    if alpha < 1:
        text_layer.putalpha(text_layer.getchannel("A").point(lambda value: round(value * alpha)))
    layer.alpha_composite(text_layer.filter(ImageFilter.GaussianBlur(size / 7)))
    layer.alpha_composite(text_layer)


_LOGOS = {}


def logo_frame(logo, time, width, alpha=1.0):
    key = (id(logo), width)
    if key not in _LOGOS:
        _LOGOS[key] = logo.resize((width, round(width * logo.height / logo.width)), Image.Resampling.LANCZOS)
    frame = logo_animation.render_frame(_LOGOS[key], (time / 2.4) % 1.0, width)
    if alpha < 1:
        frame.putalpha(frame.getchannel("A").point(lambda value: round(value * alpha)))
    glow = frame.filter(ImageFilter.GaussianBlur(width / 90))
    result = Image.new("RGBA", frame.size)
    result.alpha_composite(glow)
    result.alpha_composite(frame)
    return result


def title_frame(base, logo, time, size):
    width, height = size
    image = base.copy()
    vertical = height > width
    logo_width = round(width * (0.84 if vertical else 0.58))
    appear = ease(time / 0.8)
    mark = logo_frame(logo, time, logo_width, appear)
    top = round(height * (0.30 if vertical else 0.24) + (1 - appear) * 24)
    image.alpha_composite(mark, ((width - mark.width) // 2, top))
    beat_size = round(width * (0.085 if vertical else 0.036))
    baseline = top + mark.height + round(beat_size * (1.9 if vertical else 1.6))
    texts = [text for text, _ in BEATS]
    if not vertical:
        spacing = beat_size * 0.9
        widths = [ImageDraw.Draw(image).textlength(text, font=font(beat_size)) for text in texts]
        x = (width - sum(widths) - spacing * (len(widths) - 1)) / 2
    for index, (text, start) in enumerate(BEATS):
        alpha = ease((time - start) / 0.18)
        color = ORANGE if index == len(BEATS) - 1 else CREAM
        if vertical:
            glow_text(image, (width / 2, baseline + index * beat_size * 1.45), text, beat_size, color, "ma", alpha)
        else:
            glow_text(image, (x, baseline), text, beat_size, color, "la", alpha)
            x += widths[index] + spacing
    fade = ease((time - (TITLE_SECONDS - 0.25)) / 0.25)
    if fade:
        image.alpha_composite(Image.new("RGBA", size, (18, 11, 8, round(255 * fade))))
    return scanlines(image)


def end_frame(base, logo, time, size):
    width, height = size
    image = base.copy()
    vertical = height > width
    mark = logo_frame(logo, time, round(width * (0.78 if vertical else 0.46)))
    top = round(height * (0.25 if vertical else 0.14))
    image.alpha_composite(mark, ((width - mark.width) // 2, top))
    unit = width * (0.05 if vertical else 0.03)
    y = top + mark.height + unit * 2.2
    for text, scale, color in (("PLAY FREE IN YOUR BROWSER", 1.0, CREAM), (URL, 1.25, AMBER),
                               ("TWO KEYS. ONE ROCKET. ZERO BRAKES.", 0.75, MUTED)):
        glow_text(image, (width / 2, y), text, round(unit * scale), color, "ma")
        y += unit * scale * 2.1
    fade = 1 - ease(time / 0.3)
    if fade:
        image.alpha_composite(Image.new("RGBA", size, (18, 11, 8, round(255 * fade))))
    return scanlines(image)


def render_cards(work, name, size):
    with Image.open(ROOT / "marketing/logo-3840.png") as source:
        logo = source.convert("RGBA")
    base = backdrop(size)
    for kind, seconds, painter in (("title", TITLE_SECONDS, title_frame), ("end", END_SECONDS, end_frame)):
        directory = work / f"{name}-{kind}"
        directory.mkdir()
        for index in range(round(seconds * FPS)):
            painter(base, logo, index / FPS, size).convert("RGB").save(directory / f"{index:04d}.png", compress_level=1)


def caption_layer(path, size, caption, area):
    """A full-frame transparent overlay, so ffmpeg needs no per-caption positioning."""
    width, height = size
    layer = Image.new("RGBA", size)
    vertical = height > width
    text_size = round(width * (0.07 if vertical else 0.032))
    if vertical:
        center = (width / 2, area[1] + (height - area[1]) * 0.42)
        glow_text(layer, center, caption, text_size, ORANGE if caption == "ZERO BRAKES" else CREAM)
        ImageDraw.Draw(layer).text((width / 2, center[1] + text_size * 1.3), URL,
                                   font=font(round(text_size * 0.42)), fill=AMBER, anchor="ma")
    else:
        x, y = round(width * 0.05), round(height * 0.86)
        draw = ImageDraw.Draw(layer)
        draw.rectangle((x, y - text_size * 0.75, x + 8, y + text_size * 0.75), fill=AMBER)
        glow_text(layer, (x + 30, y), caption, text_size, ORANGE if caption == "ZERO BRAKES" else CREAM, "lm")
    layer.save(path)


def vertical_frame(path, size, square, square_top):
    width, height = size
    image = backdrop(size)
    with Image.open(ROOT / "marketing/logo-1920.png") as source:
        logo = source.convert("RGBA")
    mark = logo_frame(logo, 0.6, round(width * 0.62))
    image.alpha_composite(mark, ((width - mark.width) // 2, (square_top - mark.height) // 2 + 10))
    draw = ImageDraw.Draw(image)
    draw.rectangle((0, square_top - 3, width, square_top - 2), fill=AMBER)
    draw.rectangle((0, square_top + square + 1, width, square_top + square + 2), fill=AMBER)
    scanlines(image).convert("RGB").save(path)


def capture(work, output):
    if OVERRIDE.exists():
        raise RuntimeError("override.cfg already exists; refusing to replace a local project override.")
    report, save = work / "capture.json", work / "capture-save.json"
    movie = work / "gameplay.avi"
    run(["godot", "--headless", "--path", ROOT, "--editor", "--import"], log=output / "import.log")
    OVERRIDE.write_text("[display]\nwindow/size/window_width_override=%d\nwindow/size/window_height_override=%d\n"
                        % CAPTURE)
    try:
        command = ["godot", "--path", ROOT, "--disable-vsync", "--write-movie", movie, "--fixed-fps", FPS,
                   "--script", "res://tools/trailer_capture.gd", "--", report, save]
        print("+", " ".join(map(str, command)), flush=True)
        result = subprocess.run(list(map(str, command)), cwd=ROOT, text=True,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=900)
    finally:
        OVERRIDE.unlink(missing_ok=True)
    (output / "capture.log").write_text(result.stdout)
    errors = [line for line in result.stdout.splitlines()
              if (line.startswith("ERROR:") or "SCRIPT ERROR" in line)
              and not any(known in line for known in KNOWN_WARNINGS)]
    if result.returncode or errors or "TRAILER_CAPTURE_OK" not in result.stdout:
        raise RuntimeError("Trailer capture failed:\n" + result.stdout[-8000:])
    data = json.loads(report.read_text())
    info = probe(movie)
    video = next(stream for stream in info["streams"] if stream["codec_type"] == "video")
    if (int(video["width"]), int(video["height"])) != CAPTURE:
        raise RuntimeError(f"Capture rendered at {video['width']}x{video['height']}, not {CAPTURE}.")
    return movie, data


def encode(work, movie, data, name, spec):
    size = spec["size"]
    width, height = size
    render_cards(work, name, size)
    lead, frames = data["lead_frames"], data["total_frames"]
    gameplay = frames / FPS
    total = TITLE_SECONDS + gameplay + END_SECONDS
    inputs = ["-framerate", FPS, "-i", work / f"{name}-title/%04d.png",
              "-i", movie,
              "-framerate", FPS, "-i", work / f"{name}-end/%04d.png",
              "-i", MUSIC]
    filters = [f"[1:v]trim=start_frame={lead}:end_frame={lead + frames},setpts=PTS-STARTPTS"]
    if "square" in spec:
        square, top = spec["square"], spec["square_top"]
        side = CAPTURE[1]
        frame_path = work / f"{name}-frame.png"
        vertical_frame(frame_path, size, square, top)
        inputs += ["-loop", 1, "-framerate", FPS, "-t", f"{gameplay:.4f}", "-i", frame_path]
        filters[0] += f",crop={side}:{side}:{(CAPTURE[0] - side) // 2}:0,scale={square}:{square}[square]"
        filters.append(f"[4:v][square]overlay=0:{top}:shortest=1[g0]")
        caption_area = (0, top + square)
    else:
        filters[0] += f",crop={width}:{height}:0:{(CAPTURE[1] - height) // 2}[g0]"
        caption_area = (0, height)
    first_caption = len([value for value in inputs if value == "-i"])
    label = "g0"
    for index, cut in enumerate(data["cuts"]):
        path = work / f"{name}-caption-{index}.png"
        caption_layer(path, size, cut["caption"], caption_area)
        inputs += ["-i", path]
        start, end = cut["start_frame"] / FPS, (cut["start_frame"] + cut["frames"]) / FPS
        filters.append(f"[{label}][{first_caption + index}:v]overlay=0:0:enable='between(t,{start:.4f},{end - 0.001:.4f})'"
                       f"[g{index + 1}]")
        label = f"g{index + 1}"
    filters += [
        f"[{label}]format=yuv420p,setsar=1[game]",
        "[0:v]format=yuv420p,setsar=1[title]",
        "[2:v]format=yuv420p,setsar=1[end]",
        "[title][game][end]concat=n=3:v=1:a=0[video]",
        f"[1:a]aresample=48000,atrim=start={lead / FPS:.4f}:duration={gameplay:.4f},asetpts=PTS-STARTPTS,"
        f"volume=2.6,adelay={round(TITLE_SECONDS * 1000)}:all=1,apad[sfx]",
        f"[3:a]aresample=48000,atrim=0:{total:.4f},asetpts=PTS-STARTPTS,volume=0.7,"
        f"afade=t=in:d=0.5,afade=t=out:st={total - 1.8:.4f}:d=1.8[music]",
        f"[sfx][music]amix=inputs=2:duration=longest:normalize=0,atrim=0:{total:.4f},"
        "loudnorm=I=-14:TP=-1.5:LRA=11,aresample=48000[audio]",
    ]
    output = work / f"the-long-shift-trailer-{name}.mp4"
    run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", *inputs,
         "-filter_complex", ";".join(filters), "-map", "[video]", "-map", "[audio]",
         "-r", FPS, "-c:v", "libx264", "-preset", "slow", "-crf", "18", "-pix_fmt", "yuv420p",
         "-profile:v", "high", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart",
         "-t", f"{total:.4f}", output])
    poster = work / f"the-long-shift-trailer-{name}-poster.png"
    shutil.copy(work / f"{name}-title/{round((TITLE_SECONDS - 0.4) * FPS):04d}.png", poster)
    return output, poster


def check(directory=OUTPUT):
    report = json.loads((directory / "trailer.json").read_text())
    for name, spec in FORMATS.items():
        path = directory / f"the-long-shift-trailer-{name}.mp4"
        info = probe(path)
        video = next(stream for stream in info["streams"] if stream["codec_type"] == "video")
        audio = [stream for stream in info["streams"] if stream["codec_type"] == "audio"]
        duration = float(info["format"]["duration"])
        if (int(video["width"]), int(video["height"])) != spec["size"] or video["codec_name"] != "h264":
            raise RuntimeError(f"{path.name} is not {spec['size']} H.264.")
        if video["avg_frame_rate"] != f"{FPS}/1":
            raise RuntimeError(f"{path.name} is not {FPS} FPS.")
        if not 15 <= duration <= 30:
            raise RuntimeError(f"{path.name} runs {duration:.2f}s, outside 15 to 30 seconds.")
        if len(audio) != 1 or audio[0]["codec_name"] != "aac":
            raise RuntimeError(f"{path.name} needs exactly one AAC soundtrack.")
        start = TITLE_SECONDS + 0.2
        levels = subprocess.run(
            ["ffmpeg", "-hide_banner", "-ss", str(start), "-t", "3", "-i", path, "-vn",
             "-af", "volumedetect", "-f", "null", "-"], capture_output=True, text=True).stderr
        mean = float(levels.split("mean_volume:")[1].split("dB")[0])
        if mean < -35:
            raise RuntimeError(f"{path.name} gameplay audio is nearly silent ({mean} dB).")
        if not math.isclose(duration, report["formats"][name]["seconds"], abs_tol=0.1):
            raise RuntimeError(f"{path.name} duration differs from trailer.json.")
    print("PASS: 16:9 and 9:16 trailers are H.264/AAC, 60 FPS, 15 to 30 seconds, with gameplay audio.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=OUTPUT)
    parser.add_argument("--check", action="store_true", help="Validate existing trailers without rendering.")
    args = parser.parse_args()
    output = args.output.resolve()
    try:
        if args.check:
            check(output)
            return 0
        for tool in ("godot", "ffmpeg", "ffprobe"):
            if not shutil.which(tool):
                raise RuntimeError(f"Required executable is not on PATH: {tool}")
        output.mkdir(parents=True, exist_ok=True)
        (ROOT / "build").mkdir(exist_ok=True)
        (ROOT / "build/.gdignore").touch()
        with tempfile.TemporaryDirectory(prefix="trailer-", dir=ROOT / "build") as temporary:
            work = Path(temporary)
            movie, data = capture(work, work)
            formats = {}
            for name, spec in FORMATS.items():
                video, poster = encode(work, movie, data, name, spec)
                seconds = float(probe(video)["format"]["duration"])
                formats[name] = {"file": video.name, "poster": poster.name, "width": spec["size"][0],
                                 "height": spec["size"][1], "seconds": round(seconds, 3),
                                 "bytes": video.stat().st_size}
                for path in (video, poster):
                    path.replace(output / path.name)
            (output / "trailer.json").write_text(json.dumps({
                "fps": FPS, "title_seconds": TITLE_SECONDS, "end_seconds": END_SECONDS,
                "tagline": " ".join(text for text, _ in BEATS), "capture": data, "formats": formats,
                "music": {"title": "Casualty Loop 1", "artist": "White Bat Audio",
                          "source": "https://whitebataudio.itch.io/free-cyberpunk-loop-pack"},
                "sound": "The game's own synthesized thruster, near-miss, and crash effects are captured by Movie Maker.",
            }, indent=2) + "\n")
        check(output)
    except (RuntimeError, OSError, subprocess.TimeoutExpired, KeyError, StopIteration) as error:
        print(f"Trailer failed: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
