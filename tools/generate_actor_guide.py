#!/usr/bin/env python3
"""Render transparent runtime-vector GIFs and an itch.io image/text field guide."""

import argparse
import hashlib
import html
import importlib.util
import json
from pathlib import Path

from PIL import Image

SPEC = importlib.util.spec_from_file_location("record_media", Path(__file__).with_name("record_media.py"))
media = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(media)
ROOT = media.ROOT
OUTPUT = ROOT / "marketing/actors"
SIZE = (320, 200)
CATALOGUE = [
    ("player", "Your rocket", "Pilot & replay",
     "Two Shift keys. One very opinionated rocket. Turn with either key, fire with both, and counter-thrust to brake."),
    ("ghost", "All-stars ghost", "Pilot & replay",
     "The outline of your saved all-stars best run. A replay to race, not another player or a collision hazard."),
    ("asteroid", "Asteroid", "Rocks & wreckage",
     "Solid rock with an unforgiving outline. Its glow is decoration. Its hull is not."),
    ("drifting-asteroid", "Drifting asteroid", "Rocks & wreckage",
     "Crosses a marked drift lane. Watch the rhythm, then coast past instead of chasing the moving gap."),
    ("sliding-asteroid", "Sliding asteroid", "Rocks & wreckage",
     "Oscillates along a visible track. A safe opening is temporary, especially with cargo in tow."),
    ("debris", "Tumbling debris", "Rocks & wreckage",
     "Rotating wreckage drifts across its lane. Leave room for both your ship and the tether."),
    ("patrol", "Patrol drone", "Traffic with attitude",
     "Repeats a fixed rectangular patrol. Predictable does not mean harmless. Pick your moment."),
    ("rival", "Salvage rival", "Traffic with attitude",
     "Waits, then races you to optional salvage. Beat it for 8% fuel in the campaign, or 400 base points in endless."),
    ("interceptor", "Interceptor", "Traffic with attitude",
     "Telegraphs a target with a dashed line, locks its aim, and charges. Dodge before the charge, not after."),
    ("wall", "Hull barrier", "Gates & gravity",
     "A stationary wall with zero sympathy for momentum. The marked edges define the solid collision footprint."),
    ("satellite", "Solar-array satellite", "Gates & gravity",
     "The tall pillars in endless flight. Arrays, supports, and the central bus all occupy the lethal rectangle."),
    ("rotating-bar", "Rotating barrier", "Gates & gravity",
     "A spinning turnstile with a dangerous sweep. Commit to the opening and keep the tail clear."),
    ("shutter", "Timed shutter", "Gates & gravity",
     "Cycles through open, warning, closing, and reopening. The fast route rewards timing; some flights offer a safer bypass."),
    ("gravity-well", "Gravity well", "Gates & gravity",
     "Bends velocity without turning your nose. Borrow the curve for a slingshot, but never touch the solid core."),
    ("storm", "The storm", "Gates & gravity",
     "Endless mode's advancing deadline. Keep moving forward or it catches up and ends the run."),
    ("star", "Required star", "Stars & precious cargo",
     "Collect every required star to unlock the exit. Campaign scores reward time, not extra pickup points."),
    ("orbiting-star", "Orbiting star", "Stars & precious cargo",
     "A required collectible on a moving orbit. Lead the pickup and intercept its path instead of following behind."),
    ("cargo", "Precious cargo", "Stars & precious cargo",
     "Fly close to auto-tether the crate. Take wide turns and settle it into the delivery bay below 95 m/s."),
    ("launch", "Launch pad", "Safe places, eventually",
     "Your starting point. The pad is a marker, not a wall. The rest of the flight is your problem."),
    ("checkpoint", "Practice checkpoint", "Safe places, eventually",
     "Practice mode remembers a reached checkpoint for retries. Practice gives unlimited fuel, but no records or progression."),
    ("delivery", "Delivery bay", "Safe places, eventually",
     "The dashed ring is home for your crate. Slow the cargo below 95 m/s before delivery, then finish the flight."),
    ("exit", "Exit portal", "Safe places, eventually",
     "Unlock it with all required stars and completed delivery. Precision exits also require a landing below 95 m/s."),
]


def indexed_frames(frames):
    samples = Image.new("RGB", (160 * 16, 100))
    for index in range(16):
        samples.paste(frames[index * len(frames) // 16].convert("RGB").resize((160, 100)), (160 * index, 0))
    palette = samples.quantize(colors=127)
    result = []
    for frame in frames:
        image = frame.convert("RGB").quantize(palette=palette, dither=Image.Dither.NONE)
        mask = frame.getchannel("A").point(lambda alpha: 255 if alpha < 32 else 0)
        image.paste(255, mask=mask)
        image.info["transparency"] = 255
        result.append(image)
    return result


def encode_transparent(frames, path):
    indexed = indexed_frames(frames)
    indexed[0].save(path, save_all=True, append_images=indexed[1:], loop=0,
                    duration=50, transparency=255, background=255, disposal=2, optimize=False)
    return indexed


def inspect(path):
    with Image.open(path) as image:
        if image.size != SIZE or image.info.get("loop") != 0 or image.n_frames < 2:
            raise RuntimeError(f"Invalid animated field-guide image: {path}")
        duration = 0
        for index in range(image.n_frames):
            image.seek(index)
            duration += image.info["duration"]
            rgba = image.convert("RGBA")
            bounds = rgba.getbbox()
            if bounds is None or bounds[0] < 2 or bounds[1] < 2 or bounds[2] > SIZE[0] - 2 or bounds[3] > SIZE[1] - 2:
                raise RuntimeError(f"Actor clipped or empty: {path}, frame {index}, bounds {bounds}")
            if rgba.getpixel((0, 0))[3] != 0:
                raise RuntimeError(f"Actor has an opaque background: {path}")
        if duration != 3200:
            raise RuntimeError(f"Actor loop timing changed: {path}")
        return {"width": SIZE[0], "height": SIZE[1], "frames": image.n_frames,
                "seconds": 3.2, "loop": 0, "bytes": path.stat().st_size,
                "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}


def markup(image_base="../actors"):
    lines = ["<!-- Paste into itch.io's HTML/source editor. Upload GIFs, then replace src URLs with their itch.io URLs. -->",
             "<h2>Meet the things trying to ruin your flight</h2>",
             "<p>Two keys. One rocket. A whole lot of bad ideas between you and home.</p>",
             '<table><tbody>']
    previous = None
    for key, title, category, description in CATALOGUE:
        if category != previous:
            lines.append(f'<tr><th colspan="2" align="left"><h3>{html.escape(category)}</h3></th></tr>')
            previous = category
        src = html.escape(f"{image_base.rstrip('/')}/{key}.gif", quote=True)
        lines.append(f'<tr><td width="176" valign="middle"><img src="{src}" width="160" height="100" '
                     f'alt="{html.escape(title, quote=True)}"></td>'
                     f'<td align="left" valign="middle"><strong>{html.escape(title)}</strong>'
                     f'<p>{html.escape(description)}</p></td></tr>')
    lines.append("</tbody></table>")
    return "\n".join(lines) + "\n"


def write_markup(image_base="../actors"):
    table = markup(image_base)
    (ROOT / "marketing/itch/field-guide.html").write_text(table)
    preview = markup(".")
    (OUTPUT / "index.html").write_text(
        '<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width">'
        '<title>THE LONG SHIFT field guide</title><style>'
        'body{background:#120b08;color:#ffe1a3;font:16px/1.55 monospace;max-width:850px;margin:40px auto;padding:0 18px}'
        'h2,h3,strong{color:#ffb32e}table{width:100%;border-collapse:collapse}'
        'td{text-align:left;vertical-align:middle;padding:14px 10px;border-bottom:1px solid #39220e}'
        'th{text-align:left;padding-top:24px}img{display:block;width:160px;height:100px}'
        '@media(max-width:480px){img{width:128px;height:80px}td:first-child{width:128px}}'
        '</style><body>' + preview + "</body></html>\n")


def check():
    report = json.loads((OUTPUT / "manifest.json").read_text())
    if {entry["key"] for entry in report["actors"]} != {item[0] for item in CATALOGUE}:
        raise RuntimeError("The field guide is missing a runtime archetype.")
    for entry in report["actors"]:
        actual = inspect(OUTPUT / entry["gif"])
        if actual["sha256"] != entry["sha256"]:
            raise RuntimeError("A field-guide GIF changed.")
    print(f"PASS: {len(CATALOGUE)} matching-size transparent GIFs; alpha, bounds, loops, timing and hashes.")


def update_manifest():
    path = ROOT / "marketing/manifest.json"
    manifest = json.loads(path.read_text())
    manifest["files"] = [entry for entry in manifest["files"] if not entry["path"].startswith("actors/")]
    for asset in sorted(OUTPUT.iterdir()):
        if asset.suffix not in (".gif", ".png"):
            continue
        with Image.open(asset) as image:
            manifest["files"].append({
                "path": str(asset.relative_to(ROOT / "marketing")), "bytes": asset.stat().st_size,
                "sha256": hashlib.sha256(asset.read_bytes()).hexdigest(),
                "width": image.width, "height": image.height, "mode": image.mode, "frames": image.n_frames,
            })
    manifest["provenance"]["actor_gifs"] = (
        "Project runtime vector drawing helpers; 22 isolated transparent presentation cycles, "
        "320x200 canvases, 3.2-second loops. tools/generate_actor_guide.py."
    )
    path.write_text(json.dumps(manifest, indent=2) + "\n")


def build(reuse=False, image_base="../actors"):
    OUTPUT.mkdir(parents=True, exist_ok=True)
    work = ROOT / "build/actor-frames"
    work.mkdir(parents=True, exist_ok=True)
    (ROOT / "build/.gdignore").touch()
    if not reuse:
        media.run(["godot", "--path", ROOT, "--rendering-method", "gl_compatibility",
                   "--resolution", "320x200", "--fixed-fps", "20",
                   "--script", "res://tools/actor_capture.gd", "--", work],
                  log=ROOT / "build/actor-capture.log")
    actors = []
    for key, title, category, description in CATALOGUE:
        frames = []
        for path in sorted((work / key).glob("*.png"))[:72]:
            with Image.open(path) as image:
                frames.append(image.convert("RGBA"))
        loop = media.close_loop(frames, 64, 8)
        gif = OUTPUT / f"{key}.gif"
        indexed = encode_transparent(loop, gif)
        info = inspect(gif)
        sheet = Image.new("RGBA", (2560, 1600))
        for index, frame in enumerate(indexed):
            sheet.paste(frame.convert("RGBA"), ((index % 8) * 320, (index // 8) * 200))
        sheet.save(OUTPUT / f"{key}-sheet.png")
        colors = sorted({pixel[:3] for frame in indexed for count, pixel in frame.convert("RGBA").getcolors(64000)
                         if pixel[3] == 255})
        (OUTPUT / f"{key}-sheet.json").write_text(json.dumps({
            "image": f"{key}-sheet.png", "size": [2560, 1600], "frame_size": list(SIZE),
            "frame_count": 64, "max_colors": 127, "allow_transparency": True,
            "palette": ["#%02X%02X%02X" % color for color in colors], "durations_ms": [50] * 64,
            "pivot": [160, 100], "loop": True,
        }, indent=2) + "\n")
        actors.append({"key": key, "title": title, "category": category, "description": description,
                       "gif": gif.name, "sheet": f"{key}-sheet.png", **info})
    (OUTPUT / "manifest.json").write_text(json.dumps({
        "provenance": "Project-authored runtime vector drawing helpers in scripts/main.gd and scripts/hazards.gd. "
                      "Isolated presentation cycles, not new gameplay sprites or a complete AI simulation. "
                      "Gravity and storm strokes are reinforced for small transparent GIF legibility.",
        "alpha": "Binary GIF transparency; object interiors retain their original ink-colored fill.",
        "canvas": list(SIZE), "pivot": [160, 100], "actors": actors,
    }, indent=2) + "\n")
    write_markup(image_base)
    check()
    update_manifest()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reuse-captures", action="store_true")
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--image-base", default="../actors", help="Prefix for uploaded GIF URLs in the itch HTML.")
    args = parser.parse_args()
    check() if args.check else build(args.reuse_captures, args.image_base)
