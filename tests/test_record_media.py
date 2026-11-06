import importlib.util
import tempfile
import unittest
from pathlib import Path

from PIL import Image

SPEC = importlib.util.spec_from_file_location(
    "record_media", Path(__file__).resolve().parents[1] / "tools/record_media.py",
)
media = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(media)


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


if __name__ == "__main__":
    unittest.main()
