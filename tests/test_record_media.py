import importlib.util
import json
import random
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from PIL import Image

SPEC = importlib.util.spec_from_file_location(
    "record_media", Path(__file__).resolve().parents[1] / "tools/record_media.py",
)
media = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(media)
ACTION_SPEC = importlib.util.spec_from_file_location(
    "record_action_gifs", Path(__file__).resolve().parents[1] / "tools/record_action_gifs.py",
)
action = importlib.util.module_from_spec(ACTION_SPEC)
ACTION_SPEC.loader.exec_module(action)


class MediaLoopTests(unittest.TestCase):
    def setUp(self):
        self.frames = [Image.new("RGB", (8, 8), (index * 10, 0, 0)) for index in range(12)]

    def test_overlap_closes_on_adjacent_forward_frames(self):
        loop = media.close_loop(self.frames, period_frames=8, blend_frames=4)
        self.assertEqual(len(loop), 8)
        self.assertEqual(loop[-1].tobytes(), self.frames[3].tobytes())
        self.assertEqual(loop[0].tobytes(), self.frames[4].tobytes())
        self.assertEqual(loop[4].getpixel((0, 0)), (60, 0, 0))

    def test_incomplete_take_or_invalid_overlap_is_rejected(self):
        for period, blend in [(10, 4), (8, 0), (8, 8)]:
            with self.subTest(period=period, blend=blend), self.assertRaises(ValueError):
                media.close_loop(self.frames, period, blend)

    def test_encoded_animation_repeats_with_the_expected_duration(self):
        loop = media.close_loop(self.frames, 8, 4)
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "orbit.webp"
            info = media.encode_loop(loop, path, budget=10_000_000)
            self.assertEqual(info["seconds"], 0.133)
            self.assertEqual(info["fps"], 60)
            self.assertEqual(info["loop"], 0)
            self.assertLess(info["bytes"], 10_000_000)
            with Image.open(path) as image:
                self.assertGreater(image.n_frames, 1)
                durations = []
                for index in range(image.n_frames):
                    image.seek(index)
                    image.load()
                    durations.append(image.info["duration"])
                self.assertEqual(durations, [17, 16, 17, 17, 16, 17, 17, 16])

    def test_impossible_file_budget_is_not_silently_exceeded(self):
        with tempfile.TemporaryDirectory() as directory:
            with self.assertRaisesRegex(RuntimeError, "Could not fit"):
                media.encode_loop(self.frames[:2], Path(directory) / "orbit.webp", budget=1)

    def test_landscape_loop_preserves_its_aspect_ratio(self):
        frames = [image.resize((16, 10)) for image in self.frames[:4]]
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "scroll.webp"
            info = media.encode_loop(frames, path, budget=10_000_000)
            self.assertEqual((info["width"], info["height"]), (16, 10))
            with Image.open(path) as image:
                self.assertEqual(image.size, (16, 10))

    def test_action_gif_preserves_timing_and_repeats_forever(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "action.gif"
            info = action.encode_gif([self.frames[index % 2] for index in range(12)], path)
            self.assertEqual(info["seconds"], 0.4)
            self.assertEqual(info["frames"], 12)
            with Image.open(path) as image:
                self.assertEqual(image.info["loop"], 0)
                self.assertEqual(image.size, (8, 8))
                duration = 0
                for index in range(image.n_frames):
                    image.seek(index)
                    duration += image.info["duration"]
                self.assertEqual(duration, 400)

    def test_action_gif_rejects_a_still_or_oversized_upload(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "action.gif"
            with self.assertRaises(ValueError):
                action.encode_gif(self.frames[:1], path)
            with self.assertRaisesRegex(RuntimeError, "budget"):
                action.encode_gif(self.frames, path, budget=1)

    def test_action_gif_rejects_a_visible_wrap_jump(self):
        with tempfile.TemporaryDirectory() as directory:
            with self.assertRaisesRegex(RuntimeError, "Visible loop boundary"):
                action.encode_gif(self.frames, Path(directory) / "jump.gif")

    def test_action_gif_default_fits_strict_three_megabyte_budget(self):
        rng = random.Random(1982)
        frames = [Image.frombytes("RGB", (640, 400), rng.randbytes(640 * 400 * 3))
                  for _ in range(24)]
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "busy.gif"
            info = action.encode_gif(frames, path)
            self.assertLess(path.stat().st_size, 3_000_000)
            self.assertEqual(info["frames"], 24)
            self.assertEqual(info["seconds"], 0.8)
            self.assertEqual(info["width"] * 5, info["height"] * 8)

    def test_matching_gifs_share_the_widest_size_that_fits_every_loop(self):
        rng = random.Random(1982)
        busy = [Image.frombytes("RGB", (640, 400), rng.randbytes(640 * 400 * 3)) for _ in range(24)]
        calm = [self.frames[index % 2].resize((640, 400)) for index in range(24)]
        with tempfile.TemporaryDirectory() as directory:
            infos = action.encode_matching([(busy, Path(directory) / "busy.gif"),
                                            (calm, Path(directory) / "calm.gif")])
            self.assertEqual(infos[0]["width"], infos[1]["width"])
            self.assertEqual(infos[0]["height"], infos[1]["height"])
            self.assertLess(infos[1]["width"], 640)
            self.assertTrue(all(info["bytes"] < 3_000_000 for info in infos))

    def test_record_reuses_frames_without_overwriting_source_pngs(self):
        metrics = {"minimum_clearance": 8, "near_misses": 3, "vertical_travel": 300,
                   "drift_fraction": 0.65, "turning_fraction": 0.4, "minimum_speed": 220,
                   "loop_position_error": 4}
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            work = root / "build/remade-gif-frames"
            source = work / "test-flight"
            source.mkdir(parents=True)
            for index in range(12):
                self.frames[index % 2].save(source / f"{index:04d}.png")
            original = (source / "0011.png").read_bytes()
            (work / "captures.json").write_text(json.dumps([{
                "name": "test-flight", "metrics": metrics,
                "period_frames": 8, "overlap_frames": 4,
            }]))
            output = root / "marketing/gameplay"
            with patch.object(action, "ROOT", root), patch.object(action, "OUTPUT", output), \
                    patch.object(action, "update_manifest"):
                action.record(reuse_captures=True)
            self.assertEqual((source / "0011.png").read_bytes(), original)
            with Image.open(output / "test-flight.gif") as image:
                self.assertEqual(image.format, "GIF")
                self.assertEqual(image.n_frames, 8)

    def test_showcase_requires_real_movement_drift_and_near_misses(self):
        metrics = {"minimum_clearance": 8, "near_misses": 3, "vertical_travel": 300,
                   "drift_fraction": 0.65, "turning_fraction": 0.4, "minimum_speed": 220,
                   "loop_position_error": 4}
        action.validate_motion(metrics)
        for field, value in (("minimum_clearance", 0), ("near_misses", 0),
                             ("vertical_travel", 10), ("drift_fraction", 0),
                             ("turning_fraction", 0), ("minimum_speed", 20),
                             ("loop_position_error", 100)):
            with self.subTest(field=field), self.assertRaises(RuntimeError):
                action.validate_motion({**metrics, field: value})

    def test_full_refresh_rebuilds_gauntlet_from_current_frames(self):
        metrics = {"minimum_clearance": 8, "near_misses": 3, "vertical_travel": 300,
                   "drift_fraction": 0.65, "turning_fraction": 0.4, "minimum_speed": 220,
                   "loop_position_error": 4}
        take = {"name": "moving-gauntlet", "metrics": metrics,
                "period_frames": 8, "overlap_frames": 4}
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            work = root / "build/remade-gif-frames"
            source = work / take["name"]
            source.mkdir(parents=True)
            for index in range(12):
                self.frames[index % 2].save(source / f"{index:04d}.png")
            (work / "captures.json").write_text(json.dumps([take]))
            output = root / "marketing/gameplay"
            output.mkdir(parents=True)
            path = output / "moving-gauntlet.gif"
            old_frames = [Image.new("RGB", (8, 8), (80 + index % 2 * 10, 0, 0))
                          for index in range(12)]
            info = action.encode_gif(old_frames, path)
            original = path.read_bytes()
            (output / "action-gifs.json").write_text(json.dumps({"files": [
                {"file": path.name, **info, "capture": take}]}))
            with patch.object(action, "ROOT", root), patch.object(action, "OUTPUT", output), \
                    patch.object(action, "update_manifest"):
                action.record(reuse_captures=True, refresh_gauntlet=True)
            self.assertNotEqual(path.read_bytes(), original)
            with Image.open(path) as image:
                self.assertEqual(image.n_frames, take["period_frames"])


if __name__ == "__main__":
    unittest.main()
