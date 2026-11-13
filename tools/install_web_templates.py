#!/usr/bin/env python3
"""Install selected official Godot templates, using ZIP range reads (Web by default)."""

import argparse
import io
import os
from pathlib import Path
import shutil
import sys
import tempfile
import urllib.request
import zipfile


class RemoteZip(io.RawIOBase):
    def __init__(self, url):
        with urllib.request.urlopen(
            urllib.request.Request(url, method="HEAD"), timeout=60
        ) as response:
            self.url = response.url
            self.size = int(response.headers["Content-Length"])
        self.position = 0
        self.cache_start = 0
        self.cache = b""

    def seekable(self):
        return True

    def readable(self):
        return True

    def tell(self):
        return self.position

    def seek(self, offset, whence=os.SEEK_SET):
        if whence == os.SEEK_SET:
            self.position = offset
        elif whence == os.SEEK_CUR:
            self.position += offset
        elif whence == os.SEEK_END:
            self.position = self.size + offset
        else:
            raise ValueError("Unsupported seek origin")
        return self.position

    def read(self, size=-1):
        if size < 0:
            size = self.size - self.position
        size = min(size, self.size - self.position)
        if size <= 0:
            return b""
        end = self.position + size
        if not (
            self.cache_start <= self.position
            and end <= self.cache_start + len(self.cache)
        ):
            fetch_end = min(self.size, self.position + max(size, 65536))
            request = urllib.request.Request(
                self.url,
                headers={"Range": f"bytes={self.position}-{fetch_end - 1}"},
            )
            with urllib.request.urlopen(request, timeout=120) as response:
                expected_range = f"bytes {self.position}-{fetch_end - 1}/{self.size}"
                if response.status != 206 or response.headers.get("Content-Range") != expected_range:
                    raise OSError("The official download server did not honor the ZIP byte range")
                self.cache = response.read()
            self.cache_start = self.position
            if len(self.cache) != fetch_end - self.position:
                raise OSError("Incomplete template download; rerun this command")
        start = self.position - self.cache_start
        self.position = end
        return self.cache[start : start + size]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", default="4.7.2")
    parser.add_argument(
        "--platform", nargs="+", choices=["web", "windows", "linux", "macos"],
        default=["web"],
    )
    args = parser.parse_args()
    version = args.version
    if not all(part.isdigit() for part in version.split(".")):
        parser.error("--version must be a stable numeric Godot version")
    if sys.platform == "darwin":
        base = Path.home() / "Library/Application Support/Godot/export_templates"
    elif sys.platform == "win32":
        base = Path(os.environ["APPDATA"]) / "Godot/export_templates"
    else:
        base = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "godot/export_templates"
    destination = base / f"{version}.stable"
    platforms = {
        "web": ["web_nothreads_release.zip", "web_nothreads_debug.zip"],
        "windows": ["windows_release_x86_64.exe", "windows_debug_x86_64.exe"],
        "linux": ["linux_release.x86_64", "linux_debug.x86_64"],
        "macos": ["macos.zip"],
    }
    names = list(dict.fromkeys(name for platform in args.platform for name in platforms[platform]))
    if all((destination / name).is_file() for name in names):
        print(f"Selected templates already installed: {destination}")
        return
    url = (
        "https://github.com/godotengine/godot-builds/releases/download/"
        f"{version}-stable/Godot_v{version}-stable_export_templates.tpz"
    )
    with RemoteZip(url) as remote, zipfile.ZipFile(remote) as archive:
        destination.mkdir(parents=True, exist_ok=True)
        for name in names:
            if (destination / name).is_file():
                continue
            print(f"Installing official {version} / {name}", flush=True)
            # Reading the ZIP entry validates its CRC before replacing an installed template.
            data = archive.read(f"templates/{name}")
            with tempfile.NamedTemporaryFile(dir=destination, delete=False) as output:
                temporary = Path(output.name)
                output.write(data)
            try:
                if name.endswith(".zip"):
                    with zipfile.ZipFile(temporary) as inner:
                        bad = inner.testzip()
                        if bad is not None:
                            raise OSError(f"Corrupt template member: {bad}")
                else:
                    signature = b"MZ" if name.endswith(".exe") else b"\x7fELF"
                    if not data.startswith(signature):
                        raise OSError(f"Invalid native template: {name}")
                    temporary.chmod(0o755)
                shutil.move(str(temporary), str(destination / name))
            finally:
                temporary.unlink(missing_ok=True)
    print(f"Installed selected templates in {destination}")


if __name__ == "__main__":
    main()
