#!/usr/bin/env python3
"""Export portable desktop and single-threaded web ZIPs for manual itch.io uploads."""

import argparse
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import zipfile


ROOT = Path(__file__).resolve().parents[1]
TARGETS = {
    "windows": ("itch Windows", "THE LONG SHIFT.exe", "shift-happens-windows-x86_64.zip"),
    "macos": ("itch macOS", "THE LONG SHIFT.zip", "shift-happens-macos-universal.zip"),
    "linux": ("itch Linux", "shift-happens.x86_64", "shift-happens-linux-x86_64.zip"),
    "web": ("Web", "index.html", "shift-happens-web.zip"),
}
CONTROLS = """THE LONG SHIFT
Two keys. One rocket. Zero brakes.

Desktop keyboard required.
Left Shift: rotate left. Right Shift: rotate right.
Left Arrow / A and Right Arrow / D steer too, alongside Shift.
Hold both: thrust. Release both: coast.
Rebind boosts in Settings > Controls.
Bindings save automatically; Restore Shift Controls restores the defaults.
In menus, Left Shift selects and Right Shift confirms. Esc pauses/goes back.
Disable OS Sticky Keys if prompted. Focus loss safely pauses play.

Campaign rankings use completion time: score = 216001 - simulation ticks.
Collect every star and complete any delivery to finish.
The game works offline; online community scores are unverified.
Progress is saved in this device's user data, not in this download folder.
Campaign music: Casualty Loops 1 and 2 by White Bat Audio.
Menu, opening, and landing music: Casualty Loop 3 by White Bat Audio.
Endless music: Pondering the Cosmos by Ruskerdax (CC0), OpenGameArt.org.
Powered by Godot Engine (MIT): https://godotengine.org/license/
"""
INSTALL = {
    "windows": """Extract the entire ZIP into a folder, then run THE LONG SHIFT.exe.
Keep its .pck and any bundled DLLs alongside the executable.
Windows x86-64. This release is not publisher-signed; Windows may warn.
Only run a download whose source you trust.
""",
    "macos": """Extract the ZIP, then move THE LONG SHIFT.app into Applications and open it.
Universal binary: Apple Silicon and Intel.
The app is ad-hoc signed, not Apple Developer ID signed or notarized.
macOS may block a downloaded app. If you trust this download, use Apple's
documented approval flow in System Settings > Privacy & Security > Open Anyway.
Do not disable Gatekeeper globally.
""",
    "linux": """Extract the entire ZIP, keep its .pck beside shift-happens.x86_64,
and run ./shift-happens.x86_64. If your extractor drops executable permissions,
run chmod +x shift-happens.x86_64 first.
Linux x86-64; a graphical desktop and compatible graphics drivers are required.
""",
    "web": """This archive is for browser hosting, not a desktop installation.
Upload this ZIP directly to itch.io and mark it playable in the browser.
For local testing, extract it and serve the folder over HTTP, not file://:
    python3 -m http.server 8765
Open http://localhost:8765 in a current browser with WebGL 2.
Optimized for desktop; mobile is playable in landscape.
Hold the left 50% to turn left, right 50% to turn right, both halves to thrust.
Release both to coast. Tap menu buttons; tap the in-game pause icon to pause.
Tap the username field or Enter name for the phone keyboard; submit with Play
or choose Play as Guest. Fullscreen is optional and browser-dependent.
This build is single-threaded; SharedArrayBuffer and COOP/COEP are not required.
Click or tap the game to focus it; audio starts after your first interaction.
Browser progress is stored separately from desktop progress.
The first main menu warns about missed Shift releases in Windows browsers.
The arrow keys and A and D are supported; configure controls in Settings > Controls.
Try toggling Sticky Keys or Firefox.
For the best experience, download the native version for your operating system.
""",
}
UPLOAD = """THE LONG SHIFT / itch.io upload instructions

These are release exports, not source archives. No upload has been performed.

1. On the itch.io Edit game page, select Kind of project: HTML.
2. Upload shift-happens-web.zip. Mark "This file will be played in the browser".
   index.html is at the ZIP root. Use an embedded size of 960 x 600 (16:10),
   enable Mobile Friendly. Choose Embed in page with Click to Play for optional
   fullscreen on desktop; the bottom-right host fullscreen button is optional.
   itch.io always uses its fullscreen launch layout on mobile. This is separate
   from browser-native fullscreen, which the game's mobile toolbar can request.
   Browsers that block the native API can still play in landscape.
   SharedArrayBuffer support is not required: this build uses no web threads.
3. Upload the other ZIPs as downloadable files and select their platform tags:
   shift-happens-windows-x86_64.zip: Windows
   shift-happens-macos-universal.zip: macOS
   shift-happens-linux-x86_64.zip: Linux
4. Keep the page in Draft until tested on itch.io in its actual iframe.
   Test keyboard focus, both Shift keys, two-finger touch, portrait rotation,
   pause/resume, native username entry, optional fullscreen, sound and saved
   progress on desktop and mobile.
   macOS is ad-hoc signed, not notarized. Windows is not publisher-signed.
5. To enable campaign-flow-v3 leaderboards, first publish matching backend
   manifests from docs/campaign-flow-manifests.json. The time-score backend
   still needs its 0003_campaign_time_v2.sql migration. Add the EXACT HTTPS origin of
   itch.io's game iframe to the backend browser-origin allowlist, preserving
   other approved origins. The project-page origin may differ from the iframe.
   Offline guest play works without this. No backend changes are deployed here.

SHA256SUMS.txt contains checksums of the ZIPs packaged in this run.
Native ZIPs contain player installation instructions. The web ZIP can also be
offered separately as a self-hostable browser download.
"""


def run_export(godot, project, arguments, log):
    with log.open("w") as output:
        result = subprocess.run(
            [godot, "--headless", "--path", str(project), *arguments],
            stdout=output,
            stderr=subprocess.STDOUT,
        )
    text = log.read_text(errors="replace")
    if result.returncode or re.search(r"^(?:SCRIPT ERROR:|ERROR:)", text, re.MULTILINE):
        raise RuntimeError(f"Godot failed; see {log}\n{text[-6000:]}")


def make_zip(directory, destination, instructions):
    with zipfile.ZipFile(destination, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for path in sorted(directory.rglob("*")):
            if path.is_file() and path.name not in {".DS_Store", ".nojekyll"} and path.suffix != ".import":
                archive.write(path, path.relative_to(directory).as_posix())
        archive.writestr("INSTALL.txt", instructions)


def validate_zip(path, target):
    with zipfile.ZipFile(path) as archive:
        bad = archive.testzip()
        if bad:
            raise RuntimeError(f"Corrupt archive member: {bad}")
        names = archive.namelist()
        if any(name.startswith("/") or ".." in Path(name).parts for name in names):
            raise RuntimeError("Archive contains an unsafe path")
        if target == "web":
            required = {"index.html", "index.js", "index.wasm", "index.pck"}
        elif target == "windows":
            required = {"THE LONG SHIFT.exe", "THE LONG SHIFT.pck"}
        elif target == "linux":
            required = {"shift-happens.x86_64", "shift-happens.pck"}
            if not archive.getinfo("shift-happens.x86_64").external_attr >> 16 & 0o111:
                raise RuntimeError("Linux executable permissions are missing")
        else:
            required = {"THE LONG SHIFT.app/Contents/Info.plist"}
            executables = [
                info for info in archive.infolist()
                if "/Contents/MacOS/" in info.filename and not info.is_dir()
            ]
            if not executables or not all(info.external_attr >> 16 & 0o111 for info in executables):
                raise RuntimeError("macOS executable permissions are missing")
        if not required.issubset(names):
            raise RuntimeError(f"Missing files: {required - set(names)}")
        if any(name.endswith((".gd", ".tscn", ".tmp", ".log")) for name in names):
            raise RuntimeError("Source or temporary files leaked into the upload archive")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", "godot"))
    parser.add_argument(
        "--targets", nargs="+", choices=list(TARGETS), default=list(TARGETS),
        help="platforms to package (default: all)",
    )
    args = parser.parse_args()
    targets = {target: TARGETS[target] for target in TARGETS if target in args.targets}
    build = ROOT / "build"
    build.mkdir(exist_ok=True)
    (build / ".gdignore").touch()
    output = build / "itch"
    logs = build / "itch-logs"
    output.mkdir(exist_ok=True)
    logs.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="itch-export-", dir=build) as temporary:
        stage = Path(temporary)
        project = stage / "project"
        project.mkdir()
        for directory in ("addons", "assets", "data", "scenes", "scripts", "web"):
            shutil.copytree(ROOT / directory, project / directory)
        for name in ("project.godot", "icon.svg", "icon.png"):
            shutil.copy2(ROOT / name, project / name)
        settings = (project / "project.godot").read_text()
        settings = re.sub(
            r"^textures/vram_compression/import_etc2_astc=.*\n", "", settings,
            flags=re.MULTILINE,
        )
        settings = settings.replace(
            "[rendering]\n",
            "[rendering]\ntextures/vram_compression/import_etc2_astc=true\n", 1,
        )
        (project / "project.godot").write_text(settings)
        presets = (ROOT / "export_presets.cfg").read_text()
        presets += "\n" + (ROOT / "tools/itch_native_presets.cfg").read_text()
        (project / "export_presets.cfg").write_text(presets)
        run_export(args.godot, project, ["--editor", "--import"], logs / "import.log")
        for target, (preset, executable, filename) in targets.items():
            folder = stage / target
            folder.mkdir()
            print(f"Exporting {target}...", flush=True)
            run_export(
                args.godot, project,
                ["--export-release", preset, str(folder / executable)],
                logs / f"{target}.log",
            )
            destination = output / filename
            instructions = CONTROLS + "\nINSTALLATION\n" + INSTALL[target]
            if target == "macos":
                shutil.copy2(folder / executable, destination)
                with zipfile.ZipFile(destination, "a", zipfile.ZIP_DEFLATED) as archive:
                    archive.writestr("INSTALL.txt", instructions)
            else:
                make_zip(folder, destination, instructions)
            validate_zip(destination, target)
            print(f"Packaged {destination} ({destination.stat().st_size / 1048576:.1f} MiB)")
    (output / "ITCH-UPLOAD.txt").write_text(UPLOAD)
    checksums = []
    for _, _, filename in targets.values():
        digest = hashlib.sha256((output / filename).read_bytes()).hexdigest()
        checksums.append(f"{digest}  {filename}\n")
    (output / "SHA256SUMS.txt").write_text("".join(checksums))
    print(f"Ready for manual upload: {output}")


if __name__ == "__main__":
    main()
