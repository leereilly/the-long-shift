#!/usr/bin/env python3
"""Exercise the actual cartridge in FCEUX without using the player's saves."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def main():
    root = Path(__file__).resolve().parents[1]
    emulator = shutil.which("fceux")
    if not emulator:
        raise SystemExit("FCEUX is missing. Install it, then run make fceux-test.")
    report = root / "build/fceux-validation.txt"
    report.unlink(missing_ok=True)
    with tempfile.TemporaryDirectory(prefix="fceux-test-", dir=root / "build") as home:
        env = dict(os.environ, HOME=home)
        with (root / "build/fceux-output.txt").open("w") as log:
            try:
                result = subprocess.run(
                    [emulator, "--no-config", "1", "--sound", "0", "--newppu", "1",
                     "--loadlua", str(root / "tests/fceux.lua"),
                     str(root / "build/shift-happens.nes")],
                    cwd=root, env=env, stdout=log, stderr=subprocess.STDOUT, timeout=90,
                    check=False,
                )
            except subprocess.TimeoutExpired:
                raise SystemExit("FCEUX timed out. See build/fceux-output.txt.") from None
    text = report.read_text() if report.exists() else ""
    print(text, end="")
    if result.returncode or "ALL NATIVE FCEUX CHECKS PASSED" not in text:
        print((root / "build/fceux-output.txt").read_text(), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
