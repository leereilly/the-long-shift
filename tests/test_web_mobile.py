import functools
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import threading
import unittest

from playwright.sync_api import sync_playwright

from tests.test_web_audio import AUDIO_PROBE, QuietHandler


ROOT = Path(__file__).resolve().parents[1]
ENGINE_STUB = """class Engine {
    static getMissingFeatures() { return []; }
    startGame() { return Promise.resolve(); }
}"""


class WebMobileTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.playwright = sync_playwright().start()
        cls.browser = cls.playwright.chromium.launch(channel="chrome", headless=True)

    @classmethod
    def tearDownClass(cls):
        cls.browser.close()
        cls.playwright.stop()

    def setUp(self):
        self.context = self.browser.new_context(
            viewport={"width": 844, "height": 390}, is_mobile=True, has_touch=True)
        self.page = self.context.new_page()
        shell = (ROOT / "web/shell.html").read_text()
        shell = shell.replace("$GODOT_HEAD_INCLUDE", "")
        shell = shell.replace('<script src="$GODOT_URL"></script>',
                              f"<script>{ENGINE_STUB}</script>")
        self.shell = shell.replace("$GODOT_CONFIG", "{}")
        self.page.set_content(self.shell)
        self.page.wait_for_function("document.querySelector('#loading').hidden")
        self.page.evaluate("""() => {
            window.events = [];
            window.shiftHappensTouchChanged = (side, down) => events.push([side, down]);
            window.shiftHappensInput = (side, down) => events.push([side, down]);
            window.shiftHappensSetScreen('game');
        }""")
        self.cdp = self.context.new_cdp_session(self.page)
        self.previous_points = []

    def tearDown(self):
        self.context.close()

    def touches(self, kind, points):
        dispatched = points
        if kind == "touchEnd" and points:
            remaining = {i for i, _, _ in points}
            dispatched = [point for point in self.previous_points if point[0] not in remaining]
        self.cdp.send("Input.dispatchTouchEvent", {
            "type": kind,
            "touchPoints": [{"id": i, "x": x, "y": y} for i, x, y in dispatched],
        })
        self.previous_points = points

    def test_mobile_copy_and_portrait_rotation(self):
        self.assertIn("left 50%", self.page.locator("#touch-help").inner_text())
        self.assertNotIn("Shift", self.page.locator("#touch-help").inner_text())
        self.assertIn("Optimized for desktop", self.page.locator("#device-hint").inner_text())
        self.page.set_viewport_size({"width": 390, "height": 844})
        self.page.locator("#rotate").wait_for(state="visible")
        self.assertIn("landscape", self.page.locator("#rotate").inner_text())
        self.assertIn([2, False], self.page.evaluate("events"))
        self.page.set_viewport_size({"width": 844, "height": 390})
        self.page.locator("#rotate").wait_for(state="hidden")

    def test_independent_halves_and_release_orders(self):
        self.touches("touchStart", [(1, 100, 150)])
        self.touches("touchStart", [(1, 100, 150), (2, 700, 150)])
        self.touches("touchEnd", [(2, 700, 150)])
        self.touches("touchEnd", [])
        self.assertEqual(self.page.evaluate("events"),
                         [[0, True], [1, True], [0, False], [1, False]])
        self.page.evaluate("events = []")
        self.touches("touchStart", [(1, 700, 150)])
        self.touches("touchStart", [(1, 700, 150), (2, 100, 150)])
        self.touches("touchEnd", [(2, 100, 150)])
        self.touches("touchEnd", [])
        self.assertEqual(self.page.evaluate("events"),
                         [[1, True], [0, True], [1, False], [0, False]])

    def test_slide_same_half_cancel_and_screen_change(self):
        self.touches("touchStart", [(1, 100, 150), (2, 200, 150)])
        self.touches("touchMove", [(1, 700, 150), (2, 200, 150)])
        self.touches("touchEnd", [(1, 700, 150)])
        self.touches("touchCancel", [])
        self.assertEqual(self.page.evaluate("events"),
                         [[0, True], [1, True], [0, False], [1, False]])
        self.touches("touchStart", [(1, 100, 150)])
        self.page.evaluate("shiftHappensSetScreen('pause')")
        self.assertEqual(self.page.evaluate("events.slice(-2)"),
                         [[0, True], [0, False]])
        self.touches("touchEnd", [])
        self.page.evaluate("events = []")
        self.touches("touchStart", [(1, 100, 150)])
        self.touches("touchEnd", [])
        self.assertEqual(self.page.evaluate("events"), [])

    def test_back_button_and_focus_loss_clear_touches(self):
        self.page.locator("#touch-back").tap()
        self.assertEqual(self.page.evaluate("events"), [[4, False]])
        self.touches("touchStart", [(1, 100, 150), (2, 700, 150)])
        self.page.evaluate("window.dispatchEvent(new Event('blur'))")
        self.assertEqual(self.page.evaluate("events.slice(-2)"),
                         [[0, False], [1, False]])

    def test_desktop_retains_keyboard_instructions(self):
        with self.browser.new_context(viewport={"width": 1280, "height": 800}) as context:
            page = context.new_page()
            page.set_content(self.shell)
            self.assertIn("Left Shift", page.locator("#control-hint").inner_text())
            self.assertFalse(page.locator("#touch-bar").is_visible())
            self.assertFalse(page.locator("#rotate").is_visible())

    def test_native_username_editor_and_screen_cleanup(self):
        self.page.evaluate("""() => {
            window.names = [];
            window.submissions = [];
            window.shiftHappensUsernameChanged = (value, submit = false) => {
                names.push(value);
                if (submit) submissions.push(value);
            };
            window.shiftHappensSetScreen('pilot');
            window.shiftHappensSetUsername('PreviousPilot', true);
        }""")
        self.page.locator("#touch-name").tap()
        field = self.page.get_by_role("textbox", name="Pilot username")
        field.tap()
        field.fill("MobilePilot")
        self.assertEqual(self.page.evaluate("names"), ["MobilePilot"])
        self.page.get_by_role("button", name="Play", exact=True).tap()
        self.assertFalse(field.is_visible())
        self.assertEqual(self.page.evaluate("submissions"), ["MobilePilot"])
        self.page.locator("#touch-name").tap()
        self.assertEqual(field.input_value(), "MobilePilot")
        field.press("Escape")
        self.assertFalse(field.is_visible())
        self.assertEqual(self.page.evaluate("submissions"), ["MobilePilot"])
        self.page.locator("#touch-name").tap()
        self.page.evaluate("shiftHappensSetScreen('game')")
        self.assertFalse(field.is_visible())
        self.assertFalse(self.page.locator("#touch-name").is_visible())
        self.assertEqual(self.page.evaluate("events"), [])

    def test_username_editor_disabled_while_security_notice_is_open(self):
        self.page.evaluate("""() => {
            window.shiftHappensSetScreen('pilot');
            window.shiftHappensSetUsername('MobilePilot', false);
        }""")
        self.assertTrue(self.page.locator("#touch-name").is_disabled())
        self.page.evaluate("shiftHappensEditUsername()")
        self.assertFalse(self.page.get_by_role("textbox", name="Pilot username").is_visible())

    def test_username_filters_pastes_and_keeps_prefix_outside_value(self):
        self.page.evaluate("""() => {
            window.names = [];
            window.shiftHappensUsernameChanged = value => names.push(value);
            shiftHappensSetScreen('pilot');
            shiftHappensSetUsername('', true);
            shiftHappensEditUsername();
        }""")
        field = self.page.get_by_role("textbox", name="Pilot username")
        field.fill("@Ab_c./ é-7")
        self.assertEqual(field.input_value(), "Abc-7")
        self.assertEqual(self.page.evaluate("names.at(-1)"), "Abc-7")
        self.assertEqual(self.page.locator("#username-prefix").inner_text(), "@")
        field.evaluate("(input) => input.setSelectionRange(2, 2)")
        self.page.keyboard.insert_text("@é")
        self.assertEqual(field.input_value(), "Abc-7")
        self.page.keyboard.insert_text("Z")
        self.assertEqual(field.input_value(), "AbZc-7")
        field.fill("@" + "a" * 39 + "!")
        self.assertEqual(field.input_value(), "a" * 39)

    def test_small_phone_toolbar_does_not_cover_game(self):
        self.page.set_viewport_size({"width": 568, "height": 320})
        for screen in ("game", "pilot"):
            self.page.evaluate("shiftHappensSetScreen", screen)
            self.page.wait_for_function("""() => {
                const canvas = document.querySelector('#canvas').getBoundingClientRect();
                const toolbar = document.querySelector('#touch-bar').getBoundingClientRect();
                return canvas.bottom <= toolbar.top + 1;
            }""")
            self.assertTrue(self.page.locator("#touch-fullscreen").is_visible())
            self.assertTrue(self.page.locator("#touch-back").is_visible())

    def test_fullscreen_is_opt_in_and_failure_keeps_game_playable(self):
        self.page.evaluate("""() => {
            window.fullscreenRequests = 0;
            document.documentElement.requestFullscreen = () => {
                fullscreenRequests++;
                return Promise.reject(new Error('Blocked by host'));
            };
        }""")
        self.assertEqual(self.page.evaluate("fullscreenRequests"), 0)
        self.page.locator("#touch-fullscreen").tap()
        self.page.wait_for_function("fullscreenRequests === 1")
        self.assertIn("Fullscreen unavailable", self.page.locator("#touch-help").inner_text())
        self.assertTrue(self.page.locator("#canvas").is_visible())
        self.touches("touchStart", [(1, 100, 150), (2, 700, 150)])
        self.touches("touchEnd", [])
        self.assertEqual(self.page.evaluate("events"),
                         [[0, True], [1, True], [0, False], [1, False]])

    def test_fullscreen_contains_toolbar_and_can_be_exited(self):
        # Headless Chrome can reject fullscreen even with a trusted user gesture.
        self.page.evaluate("""() => {
            let active = null;
            Object.defineProperty(document, 'fullscreenElement', {get: () => active});
            document.documentElement.requestFullscreen = function() {
                active = this;
                document.dispatchEvent(new Event('fullscreenchange'));
                return Promise.resolve();
            };
            document.exitFullscreen = () => {
                active = null;
                document.dispatchEvent(new Event('fullscreenchange'));
                return Promise.resolve();
            };
        }""")
        self.page.locator("#touch-fullscreen").tap()
        self.page.wait_for_function("document.fullscreenElement === document.documentElement")
        self.assertEqual(self.page.locator("#touch-fullscreen").inner_text(), "Exit full")
        self.assertTrue(self.page.locator("#touch-back").is_visible())
        self.page.locator("#touch-fullscreen").tap()
        self.page.wait_for_function("!document.fullscreenElement")
        self.assertEqual(self.page.locator("#touch-fullscreen").inner_text(), "Fullscreen")

    def test_export_campaign_touch_audio_and_rotation(self):
        web = ROOT / "build/web"
        self.assertTrue((web / "index.html").is_file(), "Run bash tools/export_web.sh first")
        server = ThreadingHTTPServer(
            ("127.0.0.1", 0), functools.partial(QuietHandler, directory=str(web)))
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            self.page.add_init_script(AUDIO_PROBE)
            self.page.route("https://shift-happens-scores.githubstatus.workers.dev/**",
                            lambda route: route.fulfill(status=503, body="offline"))
            self.page.goto(f"http://127.0.0.1:{server.server_port}/index.html")
            self.page.wait_for_function("document.querySelector('#loading').hidden", timeout=60000)
            box = self.page.locator("canvas").bounding_box()
            self.assertLessEqual(box["y"] + box["height"],
                                 self.page.locator("#touch-bar").bounding_box()["y"])
            width = box["height"] * 1.6
            left = (box["width"] - width) / 2
            self.page.touchscreen.tap(left + width * 0.15, box["height"] * 0.535)
            self.page.wait_for_function("document.querySelector('#touch-back').textContent === 'Skip'")
            self.page.locator("#touch-back").tap()
            self.page.wait_for_function("document.querySelector('#touch-back').textContent === 'Back'")
            self.page.locator("#touch-back").tap()
            self.page.wait_for_function("!document.querySelector('#touch-name').disabled")
            self.page.evaluate("""() => {
                window.syncedNames = [];
                const original = window.shiftHappensSetUsername;
                window.shiftHappensSetUsername = (value, editable) => {
                    syncedNames.push([value, editable]);
                    original(value, editable);
                };
            }""")
            self.page.locator("#touch-name").tap()
            field = self.page.get_by_role("textbox", name="Pilot username")
            field.wait_for(state="visible")
            field.tap()
            self.page.keyboard.type("MobilePilot")
            self.assertEqual(field.input_value(), "MobilePilot")
            self.assertEqual(self.page.evaluate("syncedNames.at(-1)"), ["MobilePilot", True])
            self.page.keyboard.press("Enter")
            field.wait_for(state="hidden")
            self.page.wait_for_function("document.querySelector('#touch-back').textContent === 'Pause'")
            self.assertFalse(self.page.locator("#touch-name").is_visible())
            self.assertFalse(field.is_visible())
            self.page.wait_for_function("window.shiftHappensUsernameChanged === null")
            self.page.evaluate("""() => {
                window.events = [];
                const original = window.shiftHappensInput;
                window.shiftHappensInput = (side, down) => {
                    events.push([side, down]);
                    original(side, down);
                };
            }""")
            self.touches("touchStart", [(1, 200, 150)])
            self.touches("touchStart", [(1, 200, 150), (2, 650, 150)])
            self.page.wait_for_function(
                "outputProbes.some(p => p.context.state === 'running' && p.peak > 0.001)")
            self.touches("touchEnd", [(2, 650, 150)])
            self.touches("touchEnd", [])
            self.assertEqual(self.page.evaluate("events"),
                             [[0, True], [1, True], [0, False], [1, False]])
            self.page.evaluate("events = []")
            self.page.keyboard.down("ShiftLeft")
            self.page.keyboard.down("ShiftLeft")
            self.touches("touchStart", [(1, 200, 150)])
            self.touches("touchEnd", [])
            self.page.keyboard.up("ShiftLeft")
            self.assertEqual(self.page.evaluate("events"), [[0, True], [0, False]])
            self.touches("touchStart", [(1, 200, 150), (2, 650, 150)])
            self.page.set_viewport_size({"width": 390, "height": 844})
            self.page.locator("#rotate").wait_for(state="visible")
            self.page.wait_for_function("document.querySelector('#touch-back').textContent === 'Back'")
            self.assertIn([2, False], self.page.evaluate("events"))
            self.page.set_viewport_size({"width": 844, "height": 390})
            self.page.locator("#rotate").wait_for(state="hidden")
            self.assertEqual(self.page.locator("#touch-back").inner_text(), "Back")
            self.page.locator("#touch-back").tap()
            self.page.wait_for_function("document.querySelector('#touch-back').textContent === 'Pause'")
        finally:
            server.shutdown()
            server.server_close()
            thread.join()


if __name__ == "__main__":
    unittest.main()
