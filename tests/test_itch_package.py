import importlib.util
from pathlib import Path
import tempfile
import unittest
import zipfile


SPEC = importlib.util.spec_from_file_location(
    "package_itch", Path(__file__).resolve().parents[1] / "tools/package_itch.py",
)
packaging = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(packaging)


class ItchPackageTests(unittest.TestCase):
    def test_windows_archive_uses_renamed_executable_and_pack(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            folder = root / "windows"
            folder.mkdir()
            (folder / "THE LONG SHIFT.exe").write_bytes(b"executable")
            (folder / "THE LONG SHIFT.pck").write_bytes(b"pack")
            archive = root / "windows.zip"
            packaging.make_zip(folder, archive, packaging.INSTALL["windows"])
            packaging.validate_zip(archive, "windows")
            with zipfile.ZipFile(archive) as result:
                self.assertIn("THE LONG SHIFT.exe", result.read("INSTALL.txt").decode())

    def test_linux_archive_retains_executable_permissions_and_omits_import_junk(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            folder = root / "linux"
            folder.mkdir()
            executable = folder / "shift-happens.x86_64"
            executable.write_bytes(b"executable")
            executable.chmod(0o755)
            (folder / "shift-happens.pck").write_bytes(b"pack")
            (folder / "icon.png.import").write_text("editor metadata")
            (folder / ".DS_Store").write_bytes(b"finder metadata")
            archive = root / "linux.zip"
            packaging.make_zip(folder, archive, "Extract and run.")
            packaging.validate_zip(archive, "linux")
            with zipfile.ZipFile(archive) as result:
                self.assertEqual(
                    set(result.namelist()),
                    {"shift-happens.x86_64", "shift-happens.pck", "INSTALL.txt"},
                )

    def test_web_index_must_be_at_archive_root(self):
        with tempfile.TemporaryDirectory() as temporary:
            archive = Path(temporary) / "web.zip"
            with zipfile.ZipFile(archive, "w") as result:
                for name in ("index.html", "index.js", "index.wasm", "index.pck"):
                    result.writestr("web/" + name, b"data")
            with self.assertRaisesRegex(RuntimeError, "Missing files"):
                packaging.validate_zip(archive, "web")


if __name__ == "__main__":
    unittest.main()
