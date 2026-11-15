import importlib.util
from pathlib import Path
import tempfile
import unittest

from PIL import Image, ImageChops, ImageDraw


ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("marketing", ROOT / "tools/generate_marketing.py")
marketing = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(marketing)
ANIMATION_SPEC = importlib.util.spec_from_file_location(
    "logo_animation", ROOT / "tools/animate_marketing_logo.py",
)
animation = importlib.util.module_from_spec(ANIMATION_SPEC)
ANIMATION_SPEC.loader.exec_module(animation)
ACTOR_SPEC = importlib.util.spec_from_file_location("actors", ROOT / "tools/generate_actor_guide.py")
actors = importlib.util.module_from_spec(ACTOR_SPEC)
ACTOR_SPEC.loader.exec_module(actors)


class MarketingTests(unittest.TestCase):
    def test_actor_gif_keeps_transparent_background_without_previous_frame_trails(self):
        frames = []
        for index in range(64):
            frame = Image.new("RGBA", actors.SIZE)
            x = 100 if index % 2 == 0 else 180
            ImageDraw.Draw(frame).rectangle((x, 70, x + 20, 90), fill="#FFB32E")
            frames.append(frame)
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "actor.gif"
            actors.encode_transparent(frames, path)
            self.assertEqual(actors.inspect(path)["seconds"], 3.2)
            with Image.open(path) as image:
                image.seek(1)
                frame = image.convert("RGBA")
                self.assertEqual(frame.getpixel((110, 80))[3], 0)
                self.assertEqual(frame.getpixel((190, 80))[3], 255)

    def test_starfield_tiles_with_glow_even_when_moving_across_edges(self):
        for phase in (0, 0.137, 0.5, 0.992):
            tile = marketing.starfield(phase)
            expected = Image.new("RGB", (marketing.TILE * 2, marketing.TILE * 2))
            for x in range(2):
                for y in range(2):
                    expected.paste(tile, (x * marketing.TILE, y * marketing.TILE))
            actual = marketing.starfield(phase, size=expected.size)
            self.assertIsNone(ImageChops.difference(actual, expected).getbbox())

    def test_starfield_period_and_temporal_wrap_are_continuous(self):
        self.assertIsNone(ImageChops.difference(
            marketing.starfield(0), marketing.starfield(1),
        ).getbbox())
        self.assertIsNone(ImageChops.difference(
            marketing.starfield(-1 / 120), marketing.starfield(119 / 120),
        ).getbbox())
        self.assertIsNotNone(ImageChops.difference(
            marketing.starfield(0), marketing.starfield(0.25),
        ).getbbox())

    def test_logo_knockouts_are_transparent_not_ink_rectangles(self):
        svg = marketing.transparent_wordmark()
        self.assertIn('mask="url(#scanline-cuts)"', svg)
        self.assertNotIn('fill="#120b08"', svg)

    def test_ship_stays_in_gap_and_has_a_periodic_wrap(self):
        self.assertIsNone(ImageChops.difference(
            animation.ship_frame(0, 1), animation.ship_frame(1, 1),
        ).getbbox())
        for index in range(animation.FRAMES):
            bounds = animation.ship_frame(index / animation.FRAMES, 1).getbbox()
            self.assertGreater(bounds[0], 382)
            self.assertLess(bounds[2], 455)
            self.assertGreater(bounds[1], 25)
            self.assertLess(bounds[3], 110)

    def test_aft_side_jets_turn_the_nose_toward_the_firing_side(self):
        def nose_x(phase):
            alpha = animation.ship_frame(phase, 4).getchannel("A")
            top = alpha.getbbox()[1]
            nose = alpha.crop((0, top, alpha.width, top + 1)).getbbox()
            return (nose[0] + nose[2] - 1) / 2

        for phase, direction in ((0.25, -1), (0.75, 1)):
            self.assertGreater((nose_x(phase + 0.1) - nose_x(phase - 0.1)) * direction, 0)


if __name__ == "__main__":
    unittest.main()
