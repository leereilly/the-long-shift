import functools
import os
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import subprocess
import threading
import unittest

from playwright.sync_api import sync_playwright

from tests.test_web_audio import AUDIO_PROBE, QuietHandler


ROOT = Path(__file__).resolve().parents[1]
WEB_BUILD = Path(os.environ.get("SHIFT_HAPPENS_WEB_BUILD", ROOT / "build/web"))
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

    def wait_for_export_title(self):
        self.page.wait_for_function("gameScreen === 'boot'", timeout=15000)
        self.page.wait_for_function("gameScreen === 'web_input_notice'", timeout=15000)
        self.page.keyboard.press("Enter")
        self.page.wait_for_function("gameScreen === 'title'", timeout=5000)
        self.page.wait_for_timeout(600)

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
        self.page.set_viewport_size({"width": 390, "height": 844})
        self.page.locator("#rotate").wait_for(state="visible")
        self.assertIn("landscape", self.page.locator("#rotate").inner_text())
        self.assertIn([2, False], self.page.evaluate("events"))
        self.page.set_viewport_size({"width": 844, "height": 390})
        self.page.locator("#rotate").wait_for(state="hidden")

    def test_full_viewport_without_footer(self):
        self.assertEqual(self.page.locator("#touch-back").count(), 0)
        for width, height in ((844, 390), (568, 320)):
            self.page.set_viewport_size({"width": width, "height": height})
            box = self.page.locator("canvas").bounding_box()
            self.assertAlmostEqual(box["height"], height, delta=1)
            self.assertAlmostEqual(box["width"], width, delta=1)
        self.assertFalse(self.page.locator("#touch-help").evaluate("e => e.getBoundingClientRect().height > 1"))

    def test_touch_hud_tap_does_not_thrust(self):
        self.page.touchscreen.tap(700, 20)
        self.assertEqual(self.page.evaluate("events"), [])

    def test_first_title_touch_requests_fullscreen_once(self):
        self.page.evaluate("""() => {
            window.fullscreenRequests = 0;
            document.documentElement.requestFullscreen = () => {
                fullscreenRequests++;
                return Promise.reject(new Error('Blocked by host'));
            };
            shiftHappensSetScreen('title');
        }""")
        self.page.touchscreen.tap(100, 150)
        self.page.touchscreen.tap(100, 150)
        self.assertEqual(self.page.evaluate("fullscreenRequests"), 1)
        self.page.evaluate("shiftHappensSetScreen('game')")
        self.assertFalse(self.page.locator("#touch-fullscreen").is_visible())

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

    def test_focus_loss_clears_touches_without_footer_button(self):
        self.assertEqual(self.page.locator("#touch-back").count(), 0)
        self.touches("touchStart", [(1, 100, 150), (2, 700, 150)])
        self.page.evaluate("window.dispatchEvent(new Event('blur'))")
        self.assertEqual(self.page.evaluate("events.slice(-2)"),
                         [[0, False], [1, False]])

    def test_practice_is_not_available(self):
        self.assertEqual(self.page.locator("#touch-practice").count(), 0)
        self.assertTrue(self.page.evaluate("typeof shiftHappensOfferPractice === 'undefined'"))

    def test_loading_shows_roadster_and_percentage(self):
        shell = self.shell.replace("return Promise.resolve();", "return new Promise(() => {});")
        page = self.context.new_page()
        try:
            page.set_content(shell)
            loading = page.locator("#loading")
            self.assertTrue(loading.is_visible())
            self.assertEqual(loading.inner_text().strip(), "0%")
            self.assertTrue(page.locator("#loader-car").is_visible())
            percent = page.locator("#loader-percent")
            self.assertTrue(percent.is_visible())
            self.assertGreaterEqual(percent.bounding_box()["y"], page.locator("#loader-track").bounding_box()["y"]
                                    + page.locator("#loader-track").bounding_box()["height"])
            visible = loading.evaluate("""e => [...e.querySelectorAll('*')]
                .filter(n => !n.closest('svg') && n.checkVisibility() && n.getBoundingClientRect().width > 0)
                .map(n => n.id)""")
            self.assertEqual(visible, ["loader", "loader-track", "loader-percent"])
        finally:
            page.close()

    def test_loading_roadster_reaches_far_right_at_full_progress(self):
        shell = self.shell.replace("startGame() { return Promise.resolve(); }",
                                   "startGame(o) { window.reportProgress = o.onProgress; return new Promise(() => {}); }")
        with self.browser.new_context(viewport={"width": 1280, "height": 800}, reduced_motion="reduce") as context:
            page = context.new_page()
            page.set_content(shell)
            track = page.locator("#loader-track")
            car = page.locator("#loader-car")
            percent = page.locator("#loader-percent")
            self.assertEqual(percent.inner_text(), "0%")
            start = car.bounding_box()
            self.assertAlmostEqual(start["x"], track.bounding_box()["x"], delta=1)
            page.evaluate("reportProgress(50, 100)")
            self.assertEqual(track.get_attribute("aria-valuenow"), "50")
            self.assertEqual(percent.inner_text(), "50%")
            self.assertGreater(car.bounding_box()["x"], start["x"])
            page.evaluate("reportProgress(100, 100)")
            self.assertEqual(track.get_attribute("aria-valuenow"), "100")
            self.assertEqual(percent.inner_text(), "100%")
            box, end = track.bounding_box(), car.bounding_box()
            self.assertAlmostEqual(end["x"] + end["width"], box["x"] + box["width"], delta=1)
            page.evaluate("reportProgress(150, 100)")
            self.assertEqual(percent.inner_text(), "100%")
            page.evaluate("reportProgress(-10, 100)")
            self.assertEqual(percent.inner_text(), "0%")

    def test_completed_load_shows_100_before_hiding(self):
        shell = self.shell.replace(
            "startGame() { return Promise.resolve(); }",
            "startGame() { return new Promise(resolve => { window.completeLoading = resolve; }); }")
        page = self.context.new_page()
        try:
            page.set_content(shell)
            page.evaluate("completeLoading()")
            page.wait_for_function("document.querySelector('#loader-percent').textContent === '100%'")
            self.assertTrue(page.locator("#loading").is_visible())
            self.assertEqual(page.locator("#loader-track").get_attribute("aria-valuenow"), "100")
            page.locator("#loading").wait_for(state="hidden", timeout=2000)
        finally:
            page.close()

    def test_desktop_retains_keyboard_instructions(self):
        with self.browser.new_context(viewport={"width": 1280, "height": 800}) as context:
            page = context.new_page()
            page.set_content(self.shell)
            label = page.locator("canvas").get_attribute("aria-label")
            self.assertIn("Left Shift", label)
            self.assertIn("A and D also steer", label)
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
            window.shiftHappensSetUsername('PreviousPilot', true, true);
        }""")
        self.page.locator("#touch-name").tap()
        field = self.page.get_by_role("textbox", name="GitHub username")
        field.tap()
        field.fill("MobilePilot")
        self.assertEqual(self.page.evaluate("names"), ["MobilePilot"])
        self.page.get_by_role("button", name="Save", exact=True).tap()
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
        self.assertFalse(self.page.get_by_role("textbox", name="GitHub username").is_visible())

    def test_story_touches_reach_next_scene_button_without_shift_shortcuts(self):
        self.page.evaluate("shiftHappensSetScreen('startup')")
        self.assertIn("Next Scene", self.page.locator("#touch-help").inner_text())
        self.page.evaluate("events = []")
        self.touches("touchStart", [(1, 100, 150), (2, 700, 150)])
        self.touches("touchEnd", [])
        self.assertEqual(self.page.evaluate("events"), [])

    def test_final_news_hides_browser_controls_and_restores_them_afterward(self):
        self.page.evaluate("shiftHappensSetScreen('return_broadcast')")
        self.assertFalse(self.page.locator("#touch-bar").is_visible())
        self.page.evaluate("shiftHappensSetScreen('title')")
        self.assertTrue(self.page.locator("#touch-bar").is_visible())

    def test_username_filters_pastes_with_fixed_github_prefix(self):
        self.page.evaluate("""() => {
            window.names = [];
            window.shiftHappensUsernameChanged = value => names.push(value);
            shiftHappensSetScreen('pilot');
            shiftHappensSetUsername('', true);
            shiftHappensEditUsername();
        }""")
        field = self.page.get_by_role("textbox", name="GitHub username")
        self.assertEqual(self.page.locator("#username-prefix").inner_text(), "@")
        self.assertTrue(self.page.locator("#username-github-mark").is_visible())
        field.fill("@Ab_c./ é-7")
        self.assertEqual(field.input_value(), "Abc-7")
        self.assertEqual(self.page.evaluate("names.at(-1)"), "Abc-7")
        field.evaluate("(input) => input.setSelectionRange(2, 2)")
        self.page.keyboard.insert_text("@é")
        self.assertEqual(field.input_value(), "Abc-7")
        self.page.keyboard.insert_text("Z")
        self.assertEqual(field.input_value(), "AbZc-7")
        field.fill("@" + "a" * 39 + "!")
        self.assertEqual(field.input_value(), "a" * 39)

    def test_build_revision_appears_above_mobile_overlays(self):
        self.assertTrue(self.page.evaluate("typeof shiftHappensSetBuildVersion === 'function'"))
        self.page.evaluate("shiftHappensSetBuildVersion('abc1234')")
        self.page.evaluate("shiftHappensSetScreen('pilot'); shiftHappensSetUsername('', true); shiftHappensEditUsername()")
        self.assertEqual(self.page.locator("#username-build-version").inner_text(), "BUILD abc1234")
        self.page.evaluate("shiftHappensSetScreen('game')")
        self.page.set_viewport_size({"width": 390, "height": 844})
        self.assertEqual(self.page.locator("#rotate-build-version").inner_text(), "BUILD abc1234")

    def test_export_arrow_navigation_and_build_revision(self):
        self.assertTrue((WEB_BUILD / "index.html").is_file(), "Run bash tools/export_web.sh first")
        server = ThreadingHTTPServer(
            ("127.0.0.1", 0), functools.partial(QuietHandler, directory=str(WEB_BUILD)))
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        errors = []
        self.page.on("pageerror", lambda error: errors.append(str(error)))
        try:
            self.page.route("https://shift-happens-scores.githubstatus.workers.dev/**",
                            lambda route: route.fulfill(status=503, body="offline"))
            self.page.goto(f"http://127.0.0.1:{server.server_port}/index.html")
            self.page.wait_for_function("document.querySelector('#loading').hidden", timeout=60000)
            self.page.wait_for_function("gameScreen === 'boot'", timeout=15000)
            for key in ("ArrowRight", "ArrowRight", "ArrowLeft", "ArrowRight"):
                self.page.keyboard.press(key)
                self.page.wait_for_timeout(100)
            self.assertEqual(self.page.evaluate("gameScreen"), "boot")
            self.page.keyboard.press("ArrowRight")
            self.page.wait_for_function("gameScreen === 'web_input_notice'", timeout=15000)
            self.page.keyboard.press("Enter")
            self.page.wait_for_function("gameScreen === 'title'")
            self.page.wait_for_timeout(600)
            revision = subprocess.check_output(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, text=True).strip()
            self.assertEqual(self.page.locator("#username-build-version").text_content(), "BUILD " + revision)
            self.assertIn(f'data-build-revision="{revision}"', (WEB_BUILD / "index.html").read_text())
            self.page.keyboard.press("ShiftRight")
            self.page.wait_for_function("gameScreen === 'startup'")
            # Five shots precede the mission; arrows browse them without skipping ahead.
            for _ in range(5):
                self.page.keyboard.press("ArrowRight")
                self.page.wait_for_timeout(100)
            self.assertEqual(self.page.evaluate("gameScreen"), "startup")
            self.page.keyboard.press("ArrowLeft")
            self.page.keyboard.press("ArrowRight")
            self.assertEqual(self.page.evaluate("gameScreen"), "startup")
            self.page.keyboard.press("ArrowRight")
            self.page.wait_for_function("gameScreen === 'pilot'")
            self.page.keyboard.press("Escape")
            self.page.wait_for_function("!document.querySelector('#touch-name').disabled")
            self.page.locator("#touch-name").tap()
            field = self.page.get_by_role("textbox", name="GitHub username")
            field.fill("@BrowserPilot")
            self.assertEqual(field.input_value(), "BrowserPilot")
            field.press("ArrowLeft")
            self.assertEqual(field.evaluate("e => e.selectionStart"), len("BrowserPilot") - 1)
            self.page.get_by_role("button", name="Save", exact=True).tap()
            self.page.wait_for_function("gameScreen === 'startup'")
            self.page.keyboard.press("ArrowLeft")
            self.page.keyboard.press("ArrowRight")
            self.page.keyboard.press("ArrowRight")
            self.page.wait_for_function("gameScreen === 'game'")
            self.assertEqual(errors, [])
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=5)

    def test_small_phone_controls_do_not_reserve_a_footer(self):
        self.page.set_viewport_size({"width": 568, "height": 320})
        for screen in ("game", "pilot"):
            self.page.evaluate("shiftHappensSetScreen", screen)
            self.page.wait_for_function("""() => {
                const canvas = document.querySelector('#canvas').getBoundingClientRect();
                return canvas.top <= 1 && canvas.bottom >= innerHeight - 1;
            }""")
            self.assertEqual(self.page.locator("#touch-fullscreen").is_visible(), screen == "pilot")
            self.assertEqual(self.page.locator("#touch-back").count(), 0)

    def test_fullscreen_is_opt_in_and_failure_keeps_game_playable(self):
        self.page.evaluate("shiftHappensSetScreen('title')")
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
        self.page.evaluate("shiftHappensSetScreen('game')")
        self.touches("touchStart", [(1, 100, 150), (2, 700, 150)])
        self.touches("touchEnd", [])
        self.assertEqual(self.page.evaluate("events"),
                         [[0, True], [1, True], [0, False], [1, False]])

    def test_fullscreen_contains_game_and_can_be_exited_from_menu(self):
        self.page.evaluate("shiftHappensSetScreen('title')")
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
        self.assertEqual(self.page.locator("#touch-fullscreen").get_attribute("aria-label"), "Exit fullscreen")
        self.assertEqual(self.page.locator("#touch-back").count(), 0)
        self.page.locator("#touch-fullscreen").tap()
        self.page.wait_for_function("!document.fullscreenElement")
        self.assertEqual(self.page.locator("#touch-fullscreen").get_attribute("aria-label"), "Enter fullscreen")

    def test_export_shift_controls_and_touch_hud_pause(self):
        web = WEB_BUILD
        self.assertTrue((web / "index.html").is_file(), "Run bash tools/export_web.sh first")
        server = ThreadingHTTPServer(
            ("127.0.0.1", 0), functools.partial(QuietHandler, directory=str(web)))
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        errors = []
        self.page.on("pageerror", lambda error: errors.append(str(error)))
        try:
            self.page.route("https://shift-happens-scores.githubstatus.workers.dev/**",
                            lambda route: route.fulfill(status=503, body="offline"))
            self.page.goto(f"http://127.0.0.1:{server.server_port}/index.html")
            self.page.wait_for_function("document.querySelector('#loading').hidden", timeout=60000)
            self.wait_for_export_title()
            self.page.keyboard.press("ShiftRight")
            self.page.wait_for_function("gameScreen === 'startup'")
            self.page.keyboard.down("Escape")
            self.page.wait_for_function("gameScreen === 'pilot'", timeout=5000)
            self.page.keyboard.up("Escape")
            self.page.keyboard.press("Escape")
            self.page.wait_for_function("!document.querySelector('#touch-name').disabled")
            self.page.locator("#touch-name").tap()
            self.page.locator('#username-form button[type="submit"]').tap()
            self.page.wait_for_function("['startup', 'game'].includes(gameScreen)")
            if self.page.evaluate("gameScreen") == "startup":
                self.page.keyboard.press("Space")
            self.page.wait_for_function("gameScreen === 'game'")
            self.page.wait_for_timeout(200)
            self.assertEqual(self.page.locator("#touch-back").count(), 0)
            self.assertFalse(self.page.locator("#touch-fullscreen").is_visible())
            self.page.evaluate("""() => {
                window.events = [];
                const original = shiftHappensInput;
                window.shiftHappensInput = (side, down) => { events.push([side, down]); original(side, down); };
            }""")
            for side, down, held in [(0, True, True), (1, True, True), (0, False, True), (1, False, False)]:
                self.cdp.send("Input.dispatchKeyEvent", {
                    "type": "keyDown" if down else "keyUp", "key": "Shift",
                    "code": "ShiftLeft" if side == 0 else "ShiftRight", "location": side + 1,
                    "windowsVirtualKeyCode": 16, "modifiers": 8 if held else 0,
                })
                self.page.wait_for_timeout(50)
            self.assertEqual(self.page.evaluate("events"), [[0, True], [1, True], [0, False], [1, False]])
            box = self.page.locator("canvas").bounding_box()
            self.assertAlmostEqual(box["height"], self.page.viewport_size["height"], delta=1)
            self.page.screenshot(path=str(ROOT / "build/qa/web-mobile-full-viewport.png"))
            width = min(box["width"], box["height"] * 1.6)
            left = box["x"] + (box["width"] - width) / 2
            self.page.touchscreen.tap(left + width * (1380 / 1440), box["y"] + box["height"] * (52 / 900))
            self.page.wait_for_function("gameScreen === 'pause'", timeout=5000)
            self.page.keyboard.press("Escape")
            self.page.wait_for_function("gameScreen === 'game'")
            self.page.evaluate("window.dispatchEvent(new Event('blur'))")
            self.page.wait_for_function("gameScreen === 'pause'")
            self.assertEqual(errors, [])
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=5)

    def test_export_cutscene_controls_are_immediate_and_escape_requires_hold(self):
        web = WEB_BUILD
        self.assertTrue((web / "index.html").is_file(), "Run bash tools/export_web.sh first")
        server = ThreadingHTTPServer(
            ("127.0.0.1", 0), functools.partial(QuietHandler, directory=str(web)))
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        errors = []
        self.page.on("pageerror", lambda error: errors.append(str(error)))
        try:
            self.page.route("https://shift-happens-scores.githubstatus.workers.dev/**",
                            lambda route: route.fulfill(status=503, body="offline"))
            self.page.goto(f"http://127.0.0.1:{server.server_port}/index.html")
            self.page.wait_for_function("document.querySelector('#loading').hidden", timeout=60000)
            self.wait_for_export_title()
            self.page.keyboard.press("ShiftRight")
            self.page.wait_for_function("gameScreen === 'startup'")
            self.assertIn("Hold Esc", self.page.locator("#touch-help").inner_text())
            self.page.screenshot(path=str(ROOT / "build/qa/web-cutscene-immediate-hint.png"))
            self.page.keyboard.down("Escape")
            self.page.wait_for_timeout(250)
            self.page.keyboard.up("Escape")
            self.page.wait_for_timeout(900)
            self.assertEqual(self.page.evaluate("gameScreen"), "startup")
            for _ in range(5):
                self.page.keyboard.press("Space")
                self.page.wait_for_timeout(100)
                self.assertEqual(self.page.evaluate("gameScreen"), "startup")
            self.page.keyboard.press("Space")
            self.page.wait_for_function("gameScreen === 'pilot'")
            self.page.keyboard.press("Escape")
            self.page.wait_for_function("!document.querySelector('#touch-name').disabled")
            self.page.keyboard.press("Escape")
            self.page.wait_for_function("gameScreen === 'startup'")
            self.page.keyboard.press("Space")
            self.page.wait_for_function("gameScreen === 'game'")
            self.page.reload()
            self.page.wait_for_function("document.querySelector('#loading').hidden", timeout=60000)
            self.wait_for_export_title()
            self.page.keyboard.press("ShiftRight")
            self.page.wait_for_function("gameScreen === 'startup'")
            self.page.keyboard.down("Escape")
            self.page.wait_for_function("gameScreen === 'pilot'", timeout=5000)
            self.page.keyboard.up("Escape")
            self.assertEqual(errors, [])
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=5)

    def test_export_uninterrupted_opening_and_identity(self):
        web = WEB_BUILD
        self.assertTrue((web / "index.html").is_file(), "Run bash tools/export_web.sh first")
        server = ThreadingHTTPServer(
            ("127.0.0.1", 0), functools.partial(QuietHandler, directory=str(web)))
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        errors = []
        self.page.on("pageerror", lambda error: errors.append(str(error)))
        try:
            self.page.route("https://shift-happens-scores.githubstatus.workers.dev/**",
                            lambda route: route.fulfill(status=503, body="offline"))
            self.page.goto(f"http://127.0.0.1:{server.server_port}/index.html")
            self.page.wait_for_function("document.querySelector('#loading').hidden", timeout=60000)
            self.wait_for_export_title()
            self.page.keyboard.press("ShiftRight")
            self.page.wait_for_function("gameScreen === 'startup'")
            # The opening plays on its own; capture each shot at a readable moment.
            elapsed = 0
            for at, shot in [(4500, "01-launch"), (14000, "02-adrift"), (22000, "03-years-later"),
                             (27500, "04-eligible"), (35000, "05-thrusters"), (41000, "06-mission")]:
                self.page.wait_for_timeout(at - elapsed)
                elapsed = at
                self.assertEqual(self.page.evaluate("gameScreen"), "startup")
                self.page.screenshot(path=str(ROOT / f"build/qa/web-story-{shot}.png"))
            self.page.wait_for_function("gameScreen === 'pilot'", timeout=15000)
            self.assertTrue(self.page.locator("#touch-name").is_disabled())
            self.page.screenshot(path=str(ROOT / "build/qa/web-story-avatar-notice.png"))
            self.page.keyboard.press("Escape")
            self.page.wait_for_function("!document.querySelector('#touch-name').disabled")
            self.page.locator("#touch-name").tap()
            self.page.get_by_role("textbox", name="GitHub username").fill("@SceneSixPilot")
            self.page.get_by_role("button", name="Save", exact=True).tap()
            self.page.wait_for_function("gameScreen === 'startup'")
            self.page.wait_for_timeout(3700)
            self.page.screenshot(path=str(ROOT / "build/qa/web-story-user-reply.png"))
            # After the reply holds, the opening hands over to the first flight by itself.
            self.page.wait_for_function("gameScreen === 'game'", timeout=10000)
            self.assertFalse(self.page.locator("#touch-name").is_visible())
            self.assertEqual(errors, [])
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=5)

    def test_export_username_menu_campaign_entry_touch_audio_and_rotation(self):
        web = WEB_BUILD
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
            self.wait_for_export_title()
            self.assertEqual(self.page.locator("#replay-dialog").count(), 0)
            self.assertTrue(self.page.evaluate("typeof window.shiftHappensReplay === 'undefined'"))
            previous = ""
            for name in ("MenuPilot", "ChangedPilot"):
                # Endless is locked, so ENTER USERNAME is the sixth title option.
                for _ in range(5):
                    self.page.keyboard.press("ShiftLeft")
                self.page.keyboard.press("ShiftRight")
                self.page.wait_for_function("gameScreen === 'pilot'")
                self.page.keyboard.press("Escape")
                self.page.wait_for_function("!document.querySelector('#touch-name').disabled")
                self.page.locator("#touch-name").tap()
                field = self.page.get_by_role("textbox", name="GitHub username")
                self.assertEqual(field.input_value(), previous)
                field.fill(name)
                self.page.get_by_role("button", name="Save", exact=True).tap()
                self.page.wait_for_function("gameScreen === 'title'")
                previous = name
            box = self.page.locator("canvas").bounding_box()
            self.assertAlmostEqual(box["height"], self.page.viewport_size["height"], delta=1)
            width = box["height"] * 1.6
            left = (box["width"] - width) / 2
            self.page.touchscreen.tap(left + width * 0.15, box["height"] * (431 / 900))
            self.page.wait_for_function("gameScreen === 'startup'")
            self.page.keyboard.down("Escape")
            self.page.wait_for_function("gameScreen === 'game'", timeout=5000)
            self.page.keyboard.up("Escape")
            self.page.wait_for_function("gameScreen === 'game'")
            self.assertFalse(self.page.locator("#touch-name").is_visible())
            self.assertFalse(self.page.locator("#username-editor").is_visible())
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
            self.page.wait_for_function("gameScreen === 'pause'")
            self.assertIn([2, False], self.page.evaluate("events"))
            self.page.set_viewport_size({"width": 844, "height": 390})
            self.page.locator("#rotate").wait_for(state="hidden")
            self.assertEqual(self.page.locator("#touch-back").count(), 0)
            self.page.keyboard.press("Escape")
            self.page.wait_for_function("gameScreen === 'game'")
            self.page.wait_for_timeout(1000)
            self.page.reload()
            self.page.wait_for_function("document.querySelector('#loading').hidden", timeout=60000)
            self.wait_for_export_title()
            # Endless is locked, so ENTER USERNAME is the sixth title option.
            for _ in range(5):
                self.page.keyboard.press("ShiftLeft")
            self.page.keyboard.press("ShiftRight")
            self.page.wait_for_function("gameScreen === 'pilot'")
            self.page.keyboard.press("Escape")
            self.page.wait_for_function("!document.querySelector('#touch-name').disabled")
            self.page.locator("#touch-name").tap()
            field = self.page.get_by_role("textbox", name="GitHub username")
            self.assertEqual(field.input_value(), "ChangedPilot")
            self.page.get_by_role("button", name="Save", exact=True).tap()
            self.page.wait_for_function("gameScreen === 'title'")
            self.page.keyboard.press("ShiftRight")
            self.page.wait_for_function("gameScreen === 'game'", timeout=5000)
            self.assertFalse(self.page.locator("#username-editor").is_visible())
        finally:
            server.shutdown()
            server.server_close()
            thread.join()


if __name__ == "__main__":
    unittest.main()
