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
QUOTE_SPEC = importlib.util.spec_from_file_location("quotes", ROOT / "tools/make_quote_cards.py")
quotes = importlib.util.module_from_spec(QUOTE_SPEC)
QUOTE_SPEC.loader.exec_module(quotes)
ACTOR_SPEC = importlib.util.spec_from_file_location("actors", ROOT / "tools/generate_actor_guide.py")
actors = importlib.util.module_from_spec(ACTOR_SPEC)
ACTOR_SPEC.loader.exec_module(actors)
THEME_SPEC = importlib.util.spec_from_file_location("theme_gifs", ROOT / "tools/make_theme_gifs.py")
theme_gifs = importlib.util.module_from_spec(THEME_SPEC)
THEME_SPEC.loader.exec_module(theme_gifs)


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
            self.assertGreater(bounds[1], 135)
            self.assertLess(bounds[3], 202)

    def test_ship_does_not_cover_the_current_wordmark(self):
        with Image.open(marketing.OUTPUT / "logo-3840.png") as original:
            logo = original.convert("RGBA")
        for index in range(animation.FRAMES):
            animation.render_frame(logo, index / animation.FRAMES, 540)

    def test_bow_jets_push_the_nose_away_from_the_firing_side(self):
        def nose_x(phase):
            alpha = animation.ship_frame(phase, 4).getchannel("A")
            top = alpha.getbbox()[1]
            nose = alpha.crop((0, top, alpha.width, top + 1)).getbbox()
            return (nose[0] + nose[2] - 1) / 2

        self.assertGreater(animation.TURN_JET_AHEAD, max(x for x, _ in animation.WHEELS))
        for phase in (0.25, 0.75):
            firing = 1 if animation.jet_power(phase, 1) > animation.jet_power(phase, -1) else -1
            self.assertLess((nose_x(phase + 0.1) - nose_x(phase - 0.1)) * firing, 0)

    def test_animated_svg_values_close_the_loop(self):
        import re

        svg = animation.animated_svg()
        animations = re.findall(r'values="([^"]+)"', svg)
        self.assertGreater(len(animations), 2)
        for values in animations:
            samples = values.split(";")
            self.assertEqual(len(samples), animation.FRAMES + 1)
            self.assertEqual(samples[0], samples[-1])

    def test_quote_cards_fit_every_size_and_reject_overlong_quotes(self):
        quote = "Two keys and no brakes. I kept saying one more flight until the sun came up."
        for size in quotes.SIZES.values():
            card = quotes.card(size, quote, "A Player", "itch.io comments")
            self.assertEqual(card.size, size)
            blank = quotes.card(size)
            changed = ImageChops.difference(card, blank).getbbox()
            self.assertGreater(changed[0], 30)
            self.assertLess(changed[2], size[0] - 30)
        with self.assertRaises(ValueError):
            quotes.card(quotes.SIZES["social"], "word " * 400)

    def test_theme_gifs_cover_every_colour_scheme_within_budget(self):
        self.assertEqual(len(theme_gifs.scheme_ids()), 12)
        self.assertEqual(theme_gifs.check(theme_ids=theme_gifs.scheme_ids()), [])


if __name__ == "__main__":
    unittest.main()
