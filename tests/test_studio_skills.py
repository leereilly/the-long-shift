import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


def load(name, relative):
    spec = importlib.util.spec_from_file_location(name, ROOT / relative)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


sprites = load(
    "sprite_validator",
    ".github/skills/pixel-art-fundamentals/scripts/validate-sprites.py",
)
godot = load("godot_checker", ".github/skills/godot-testing/scripts/check-project.py")
packager = load("skill_packager", "tools/package_studio_skills.py")


class SpriteValidationTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.image = self.root / "ship.png"
        image = Image.new("RGBA", (16, 8), (0, 0, 0, 0))
        image.putpixel((1, 1), (255, 179, 46, 255))
        image.putpixel((9, 1), (255, 140, 36, 255))
        image.save(self.image)
        self.data = {
            "image": "ship.png",
            "size": [16, 8],
            "frame_size": [8, 8],
            "frame_count": 2,
            "palette": ["#FFB32E", "#FF8C24"],
            "max_colors": 2,
            "allow_transparency": True,
            "durations_ms": [80, 120],
        }

    def manifest(self):
        path = self.root / "ship.json"
        path.write_text(json.dumps(self.data), encoding="utf-8")
        return path

    def test_valid_sheet_and_nearest_neighbor_previews(self):
        result = sprites.validate_asset(self.manifest(), self.root / "previews")
        self.assertEqual(result["frame_count"], 2)
        self.assertEqual(result["colors"], 2)
        self.assertEqual(len(result["previews"]), 2)
        with Image.open(result["previews"][0]) as native:
            self.assertEqual(native.size, (16, 8))
        with Image.open(result["previews"][1]) as zoom:
            self.assertEqual(zoom.size, (64, 32))
            self.assertEqual(zoom.getpixel((4, 4)), (255, 179, 46, 255))
            self.assertEqual(zoom.getpixel((7, 7)), (255, 179, 46, 255))
            self.assertEqual(zoom.getpixel((8, 8))[3], 0)

    def test_rejects_wrong_dimensions_and_frame_grid(self):
        for key, value in [("size", [8, 8]), ("frame_size", [7, 8]), ("frame_count", 3)]:
            with self.subTest(key=key):
                original = self.data[key]
                self.data[key] = value
                with self.assertRaises(ValueError):
                    sprites.validate_asset(self.manifest())
                self.data[key] = original

    def test_rejects_partial_alpha_and_disallowed_transparency(self):
        with Image.open(self.image) as image:
            image.putpixel((0, 0), (255, 179, 46, 128))
            image.save(self.image)
        with self.assertRaisesRegex(ValueError, "semi-transparent"):
            sprites.validate_asset(self.manifest())
        with Image.open(self.image) as image:
            image.putpixel((0, 0), (0, 0, 0, 0))
            image.save(self.image)
        self.data["allow_transparency"] = False
        with self.assertRaisesRegex(ValueError, "transparency"):
            sprites.validate_asset(self.manifest())

    def test_rejects_unapproved_colors_and_color_limit(self):
        self.data["palette"] = ["#FFB32E"]
        with self.assertRaisesRegex(ValueError, "palette"):
            sprites.validate_asset(self.manifest())
        self.data["palette"] = ["#FFB32E", "#FF8C24"]
        self.data["max_colors"] = 1
        with self.assertRaisesRegex(ValueError, "color limit"):
            sprites.validate_asset(self.manifest())

    def test_checks_timings_and_metadata_types(self):
        for key, value in [
            ("durations_ms", [80]), ("durations_ms", [80, 0]),
            ("frame_count", True), ("max_colors", 0), ("palette", ["#BAD"]),
            ("allow_transparency", "yes"),
        ]:
            with self.subTest(key=key, value=value):
                original = self.data[key]
                self.data[key] = value
                with self.assertRaises(ValueError):
                    sprites.validate_asset(self.manifest())
                self.data[key] = original

    def test_ignores_hidden_rgb_of_fully_transparent_pixels(self):
        with Image.open(self.image) as image:
            image.putpixel((0, 0), (1, 2, 3, 0))
            image.save(self.image)
        self.assertEqual(sprites.validate_asset(self.manifest())["colors"], 2)

    def test_rejects_image_paths_outside_manifest_folder(self):
        self.data["image"] = "../ship.png"
        with self.assertRaisesRegex(ValueError, "manifest"):
            sprites.validate_asset(self.manifest())

    def test_preview_cannot_overwrite_source_through_symlink(self):
        source = self.image.read_bytes()
        (self.root / "ship-4x.png").symlink_to(self.image)
        with self.assertRaisesRegex(ValueError, "overwrite"):
            sprites.validate_asset(self.manifest(), self.root)
        self.assertEqual(self.image.read_bytes(), source)
        self.assertFalse((self.root / "ship-1x.png").exists())

    def test_cli_failure_is_nonzero(self):
        self.data["max_colors"] = 1
        result = subprocess.run(
            [sys.executable, str(Path(sprites.__file__)), str(self.manifest())],
            capture_output=True, text=True, check=False,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("color limit", result.stderr)


class GodotCheckTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / "project.godot").write_text("config_version=5\n", encoding="utf-8")

    def test_zero_exit_with_script_error_still_fails(self):
        process = subprocess.CompletedProcess(["godot"], 0, "SCRIPT ERROR: broken\n")
        with patch.object(godot.subprocess, "run", return_value=process):
            phase = godot.run_phase(["godot"], self.root, self.root / "test.log", 10)
        self.assertEqual(phase["status"], "failed")
        self.assertEqual(phase["exit_code"], 0)

    def test_nonzero_and_timeout_are_failures_with_evidence(self):
        process = subprocess.CompletedProcess(["godot"], 1, "failed\n")
        with patch.object(godot.subprocess, "run", return_value=process):
            phase = godot.run_phase(["godot"], self.root, self.root / "test.log", 10)
        self.assertEqual(phase["status"], "failed")
        with patch.object(
            godot.subprocess, "run",
            side_effect=subprocess.TimeoutExpired(["godot"], 10, output=b"partial\n"),
        ):
            phase = godot.run_phase(["godot"], self.root, self.root / "timeout.log", 10)
        self.assertEqual(phase["status"], "failed")
        self.assertIn("partial", (self.root / "timeout.log").read_text())

    def test_import_only_is_reported_as_import_only(self):
        with patch.object(
            godot.subprocess, "run",
            return_value=subprocess.CompletedProcess(["godot"], 0, "Godot OK\n"),
        ) as run:
            code, report = godot.check_project(self.root, "godot", import_only=True)
        self.assertEqual(code, 0)
        self.assertEqual(report["coverage"], "import-only")
        self.assertEqual(len(report["phases"]), 1)
        self.assertEqual(run.call_count, 1)
        self.assertTrue((self.root / "build/skill-checks/report.json").is_file())

    def test_rejects_missing_or_escaping_suite_before_execution(self):
        for suite in ("res://missing.gd", "res://../outside.gd", "/tmp/test.gd"):
            with self.subTest(suite=suite), patch.object(godot.subprocess, "run") as run:
                with self.assertRaises(ValueError):
                    godot.check_project(self.root, "godot", suites=[suite])
                run.assert_not_called()

    def test_default_suite_and_graphical_mode_are_distinct(self):
        (self.root / "tests").mkdir()
        (self.root / "tests/run.gd").touch()
        (self.root / "tests/render.gd").touch()
        success = subprocess.CompletedProcess(["godot"], 0, "PASS\n")
        with patch.object(godot.subprocess, "run", return_value=success) as run:
            code, report = godot.check_project(self.root, "godot")
        self.assertEqual(code, 0)
        self.assertEqual(len(report["phases"]), 2)
        self.assertIn("--headless", run.call_args_list[-1].args[0])
        with patch.object(godot.subprocess, "run", return_value=success) as run:
            godot.check_project(
                self.root, "godot", graphical_suites=["res://tests/render.gd"],
            )
        self.assertNotIn("--headless", run.call_args_list[-1].args[0])

    def test_import_failure_stops_before_running_suites(self):
        (self.root / "tests").mkdir()
        (self.root / "tests/run.gd").touch()
        with patch.object(
            godot.subprocess, "run",
            return_value=subprocess.CompletedProcess(["godot"], 0, "ERROR: invalid\n"),
        ) as run:
            code, report = godot.check_project(self.root, "godot")
        self.assertEqual(code, 1)
        self.assertEqual(run.call_count, 1)
        self.assertEqual(len(report["phases"]), 1)


class SkillPackTests(unittest.TestCase):
    def test_zip_contains_exactly_six_skills_and_is_reproducible(self):
        with tempfile.TemporaryDirectory() as directory:
            one = Path(directory) / "one.zip"
            two = Path(directory) / "two.zip"
            packager.package(ROOT, one)
            packager.package(ROOT, two)
            self.assertEqual(one.read_bytes(), two.read_bytes())
            with zipfile.ZipFile(one) as archive:
                self.assertIsNone(archive.testzip())
                names = archive.namelist()
                skills = [name.split("/")[2] for name in names if name.endswith("/SKILL.md")]
                self.assertEqual(set(skills), set(packager.SKILLS))
                self.assertEqual(len(skills), 6)
                self.assertIn("docs/ART_DIRECTION.md", names)
                self.assertIn("tools/package_studio_skills.py", names)
                self.assertFalse(any("__pycache__" in name or name.endswith(".pyc") for name in names))
                self.assertTrue(all(not name.startswith("/") and ".." not in name.split("/") for name in names))


if __name__ == "__main__":
    unittest.main()
