#!/usr/bin/env python3
"""Build the app icon and TESLOP logo exports from assets/logos/teslop-logo.svg.

Outputs:
  icon.svg, icon.png (1024)                    app icon: thruster mark on a dark CRT tile
  marketing/teslop-logo-{1920,3840}.png        full TESLOP logo on the game's ink background
  marketing/teslop-logo-transparent.png        full TESLOP logo, transparent, 2048 wide

Usage: python3 tools/make_icon.py [--check]
Requires rsvg-convert (librsvg).
"""
from __future__ import annotations

import re
import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "assets/logos/teslop-logo.svg"
ICON_SVG = ROOT / "icon.svg"
ICON_PNG = ROOT / "icon.png"
MARKETING = ROOT / "marketing"
INK = "#120b08"
AMBER = "#ffb32e"
# The mark without the TESLOP lettering, in the source SVG's coordinates.
MARK_VIEWBOX = "300 40 903 720"
EXPORTS = {
    "teslop-logo-1920.png": (1920, 1080, INK),
    "teslop-logo-3840.png": (3840, 2160, INK),
    "teslop-logo-transparent.png": (2048, None, None),
}


def logo_path() -> str:
    match = re.search(r'<path[^>]*\sd="([^"]+)"', SOURCE.read_text())
    if not match:
        raise SystemExit(f"No path found in {SOURCE}")
    return match.group(1)


def icon_svg() -> str:
    d = logo_path()
    x, y, w, h = MARK_VIEWBOX.split()
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024" role="img" aria-label="TESLOP thruster mark">
  <title>THE LONG SHIFT / TESLOP</title>
  <defs>
    <radialGradient id="screen" cx="50%" cy="45%" r="65%">
      <stop offset="0" stop-color="#2a1a0e"/>
      <stop offset="1" stop-color="{INK}"/>
    </radialGradient>
    <filter id="glow" x="-20%" y="-20%" width="140%" height="140%">
      <feGaussianBlur stdDeviation="18" result="blur"/>
      <feMerge><feMergeNode in="blur"/><feMergeNode in="SourceGraphic"/></feMerge>
    </filter>
  </defs>
  <rect width="1024" height="1024" rx="208" fill="url(#screen)"/>
  <rect x="40" y="40" width="944" height="944" rx="176" fill="none" stroke="{AMBER}" stroke-opacity="0.45" stroke-width="10"/>
  <svg x="132" y="209" width="760" height="606" viewBox="{MARK_VIEWBOX}" overflow="hidden">
    <clipPath id="mark"><rect x="{x}" y="{y}" width="{w}" height="{h}"/></clipPath>
    <g clip-path="url(#mark)"><path fill="{AMBER}" fill-rule="evenodd" filter="url(#glow)" d="{d}"/></g>
  </svg>
</svg>
"""


def rsvg(svg: Path, out: Path, width: int, height: int | None = None, background: str | None = None) -> None:
    command = ["rsvg-convert", "-w", str(width)]
    if height is not None:
        command += ["-h", str(height), "--keep-aspect-ratio"]
    if background:
        command += ["-b", background]
    subprocess.run(command + [str(svg), "-o", str(out)], check=True)


def png_size(path: Path) -> tuple[int, int]:
    with path.open("rb") as handle:
        header = handle.read(24)
    return struct.unpack(">II", header[16:24])


def framed_logo(width: int, height: int) -> str:
    # Full logo centred at 62% of the frame height on the ink background.
    source = SOURCE.read_text()
    inner = source[source.index(">", source.index("<svg")) + 1: source.rindex("</svg>")]
    logo_height = height * 0.62
    logo_width = logo_height * 1167 / 907
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">
  <rect width="{width}" height="{height}" fill="{INK}"/>
  <svg x="{(width - logo_width) / 2:.1f}" y="{(height - logo_height) / 2:.1f}" width="{logo_width:.1f}" height="{logo_height:.1f}" viewBox="168 48 1167 907">{inner}</svg>
</svg>
"""


def build() -> None:
    if shutil.which("rsvg-convert") is None:
        raise SystemExit("rsvg-convert is required (brew install librsvg)")
    ICON_SVG.write_text(icon_svg())
    rsvg(ICON_SVG, ICON_PNG, 1024, 1024)
    with tempfile.TemporaryDirectory() as temp:
        for name, (width, height, background) in EXPORTS.items():
            if height is None:
                rsvg(SOURCE, MARKETING / name, width)
                continue
            framed = Path(temp) / f"{name}.svg"
            framed.write_text(framed_logo(width, height))
            rsvg(framed, MARKETING / name, width, height, background)
    print("Wrote icon.svg, icon.png and", ", ".join(f"marketing/{name}" for name in EXPORTS))


def check() -> int:
    problems = []
    if ICON_SVG.read_text() != icon_svg():
        problems.append("icon.svg is stale; run tools/make_icon.py")
    expected = {ICON_PNG: (1024, 1024), MARKETING / "teslop-logo-1920.png": (1920, 1080),
                MARKETING / "teslop-logo-3840.png": (3840, 2160)}
    for path, size in expected.items():
        if not path.exists() or png_size(path) != size:
            problems.append(f"{path.relative_to(ROOT)} missing or not {size[0]}x{size[1]}")
    transparent = MARKETING / "teslop-logo-transparent.png"
    if not transparent.exists() or png_size(transparent)[0] != 2048:
        problems.append("marketing/teslop-logo-transparent.png missing or not 2048 wide")
    for problem in problems:
        print(problem, file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    if "--check" in sys.argv[1:]:
        sys.exit(check())
    build()
