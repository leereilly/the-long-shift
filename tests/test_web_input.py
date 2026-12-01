import re
import functools
import threading
from http.server import ThreadingHTTPServer
import unittest

from tests.test_web_mobile import ENGINE_STUB, ROOT, WEB_BUILD
from tests.test_web_audio import QuietHandler
from playwright.sync_api import sync_playwright


class WebInputTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.playwright = sync_playwright().start()
        cls.browser = cls.playwright.chromium.launch(channel="chrome", headless=True)
        source = (ROOT / "scripts/main.gd").read_text()
        install = source.split("func _install_web_input()", 1)[1]
        cls.adapter = re.search(r'JavaScriptBridge.eval\("""(.*?)"""\)', install, re.S).group(1)

    @classmethod
    def tearDownClass(cls):
        cls.browser.close()
        cls.playwright.stop()

    def setUp(self):
        self.open_page("Win32")

    def open_page(self, platform):
        self.context = self.browser.new_context(viewport={"width": 1280, "height": 800})
        self.page = self.context.new_page()
        shell = (ROOT / "web/shell.html").read_text().replace("$GODOT_HEAD_INCLUDE", "")
        shell = shell.replace('<script src="$GODOT_URL"></script>', f"<script>{ENGINE_STUB}</script>")
        self.page.set_content(shell.replace("$GODOT_CONFIG", "{}"))
        self.page.evaluate("platform => Object.defineProperty(navigator, 'platform', {value: platform})", platform)
        self.page.evaluate("() => { window.events = []; window.shiftHappensInput = (side, down) => events.push([side, down]); }")
        self.page.evaluate(self.adapter)
        self.page.evaluate("shiftHappensSetScreen('game')")
        self.cdp = self.context.new_cdp_session(self.page)
        self.held_shifts = set()

    def shift(self, side, down):
        if down:
            self.held_shifts.add(side)
        else:
            self.held_shifts.discard(side)
        self.cdp.send("Input.dispatchKeyEvent", {
            "type": "keyDown" if down else "keyUp", "key": "Shift",
            "code": "ShiftLeft" if side == 0 else "ShiftRight", "location": side + 1,
            "windowsVirtualKeyCode": 16, "modifiers": 8 if self.held_shifts else 0,
        })

    def tearDown(self):
        self.context.close()

    def test_shift_press_and_release_orders(self):
        for first in (0, 1):
            for release in (0, 1):
                with self.subTest(first=first, release=release):
                    self.page.evaluate("events = []")
                    self.shift(first, True)
                    self.shift(1 - first, True)
                    self.shift(release, False)
                    self.shift(1 - release, False)
                    self.assertEqual(self.page.evaluate("events"),
                                     [[first, True], [1 - first, True], [release, False], [1 - release, False]])

    def test_windows_missing_release_clears_both_and_next_press_works(self):
        self.page.keyboard.down("ShiftLeft")
        self.page.keyboard.down("ShiftRight")
        # Windows Chromium omits the first release; only the final release is delivered.
        self.page.evaluate("""window.dispatchEvent(new KeyboardEvent('keyup', {
            key: 'Shift', code: 'ShiftRight', location: 2, shiftKey: false
        }))""")
        self.assertCountEqual(self.page.evaluate("events.slice(-2)"), [[0, False], [1, False]])
        self.page.keyboard.up("ShiftLeft")
        self.page.keyboard.up("ShiftRight")
        self.page.evaluate("events = []")
        self.page.keyboard.press("ShiftLeft")
        self.assertEqual(self.page.evaluate("events"), [[0, True], [0, False]])

    def test_nonwindows_release_does_not_apply_windows_reconciliation(self):
        self.context.close()
        self.open_page("MacIntel")
        self.page.keyboard.down("ShiftLeft")
        self.page.keyboard.down("ShiftRight")
        self.page.keyboard.up("ShiftRight")
        self.assertEqual(self.page.evaluate("events"), [[0, True], [1, True], [1, False]])
        self.page.keyboard.up("ShiftLeft")
        self.assertEqual(self.page.evaluate("events.at(-1)"), [0, False])

    def test_modifier_reconciliation_does_not_release_touch(self):
        self.page.keyboard.down("ShiftRight")
        self.page.evaluate("shiftHappensTouchChanged(1, true); events = []")
        self.page.evaluate("""window.dispatchEvent(new KeyboardEvent('keyup', {
            key: 'Shift', code: 'ShiftRight', location: 2, shiftKey: false
        }))""")
        self.assertEqual(self.page.evaluate("events"), [])
        self.page.evaluate("shiftHappensTouchChanged(1, false)")
        self.page.keyboard.up("ShiftRight")
        self.assertEqual(self.page.evaluate("events"), [[1, False]])

    def test_steering_keys_only_count_when_enabled(self):
        for key in ("ArrowLeft", "ArrowRight", "a", "d", "w"):
            self.page.keyboard.press(key)
        self.assertEqual(self.page.evaluate("events"), [])

    def test_arrow_and_ad_steering_orders_and_shared_sides(self):
        self.page.evaluate("shiftHappensSetSteerKeys(['ArrowLeft', 'KeyA', 'ArrowRight', 'KeyD'])")
        for left, right in (("ArrowLeft", "ArrowRight"), ("a", "d")):
            with self.subTest(left=left):
                self.page.evaluate("events = []")
                self.page.keyboard.down(right)
                self.page.keyboard.down(left)
                self.page.keyboard.up(right)
                self.page.keyboard.up(left)
                self.assertEqual(self.page.evaluate("events"), [[1, True], [0, True], [1, False], [0, False]])
        self.page.evaluate("events = []")
        self.page.keyboard.down("a")
        self.page.keyboard.down("ArrowLeft")
        self.page.keyboard.down("ShiftLeft")
        self.page.keyboard.up("a")
        self.page.keyboard.up("ShiftLeft")
        self.assertEqual(self.page.evaluate("events"), [[0, True]])
        self.page.keyboard.up("ArrowLeft")
        self.assertEqual(self.page.evaluate("events"), [[0, True], [0, False]])

    def test_steering_keys_clear_when_disabled_or_paused(self):
        self.page.evaluate("shiftHappensSetSteerKeys(['ArrowLeft', 'KeyA', 'ArrowRight', 'KeyD'])")
        self.page.keyboard.down("d")
        self.page.evaluate("shiftHappensSetScreen('pause')")
        self.assertEqual(self.page.evaluate("events"), [[1, True], [1, False]])
        self.page.keyboard.up("d")
        self.page.evaluate("shiftHappensSetScreen('game'); events = []")
        self.page.keyboard.down("ArrowRight")
        self.page.evaluate("shiftHappensSetSteerKeys(['KeyA', 'KeyD'])")
        self.assertEqual(self.page.evaluate("events"), [[1, True], [1, False]])
        self.page.keyboard.up("ArrowRight")
        self.page.keyboard.press("ArrowRight")
        self.assertEqual(self.page.evaluate("events"), [[1, True], [1, False]])

    def test_rebound_keys_all_orders_and_menu_isolation(self):
        self.page.evaluate("shiftHappensSetBindings(['KeyA', 'KeyD'])")
        for first in ('a', 'd'):
            for released in ('a', 'd'):
                other = 'd' if first == 'a' else 'a'
                remaining = 'd' if released == 'a' else 'a'
                self.page.evaluate('events = []')
                self.page.keyboard.down(first)
                self.page.keyboard.down(other)
                self.page.keyboard.up(released)
                self.page.keyboard.up(remaining)
                self.assertEqual(self.page.evaluate('events'), [
                    [int(first == 'd'), True], [int(other == 'd'), True],
                    [int(released == 'd'), False], [int(remaining == 'd'), False]])
        self.page.evaluate("shiftHappensSetScreen('title'); events = []")
        self.page.keyboard.press('a')
        self.assertEqual(self.page.evaluate('events'), [])
        self.page.keyboard.press('ShiftLeft')
        self.assertEqual(self.page.evaluate('events'), [[0, True], [0, False]])

    def test_capture_and_mixed_shift_recovery(self):
        self.page.evaluate("() => { shiftHappensCaptureBinding = code => events.push(code); }")
        self.page.keyboard.press('a')
        self.assertEqual(self.page.evaluate('events'), ['KeyA'])
        self.page.evaluate("shiftHappensCaptureBinding = null; shiftHappensSetBindings(['KeyA', 'ShiftRight']); events = []")
        self.page.keyboard.down('a')
        self.page.keyboard.down('ShiftRight')
        self.page.keyboard.up('ShiftRight')
        self.assertEqual(self.page.evaluate('events'), [[0, True], [1, True], [1, False]])
        self.page.evaluate("window.dispatchEvent(new Event('blur'))")
        self.assertEqual(self.page.evaluate('events.at(-1)'), [2, False])

    def test_rebound_keys_clear_across_pause_and_resume(self):
        self.page.evaluate("shiftHappensSetBindings(['KeyA', 'KeyD'])")
        self.page.keyboard.down('a')
        self.page.evaluate("shiftHappensSetScreen('pause')")
        self.page.keyboard.up('a')
        self.page.evaluate("shiftHappensSetScreen('game'); events = []")
        self.page.keyboard.press('a')
        self.assertEqual(self.page.evaluate('events'), [[0, True], [0, False]])

    def test_sources_repeat_focus_and_text_entry(self):
        self.page.keyboard.down("ShiftLeft")
        self.page.keyboard.down("ShiftLeft")
        self.page.evaluate("shiftHappensTouchChanged(0, true)")
        self.page.keyboard.up("ShiftLeft")
        self.page.evaluate("shiftHappensTouchChanged(0, false)")
        self.assertEqual(self.page.evaluate("events"), [[0, True], [0, False]])
        self.page.keyboard.down("ShiftLeft")
        self.page.keyboard.down("ShiftRight")
        self.page.evaluate("window.dispatchEvent(new Event('blur'))")
        self.assertEqual(self.page.evaluate("events.at(-1)"), [2, False])
        self.page.keyboard.up("ShiftLeft")
        self.page.keyboard.up("ShiftRight")
        self.page.evaluate("events = []; shiftHappensTextEntry = true")
        self.page.keyboard.press("ShiftLeft")
        self.page.keyboard.press("ArrowRight")
        self.assertEqual(self.page.evaluate("events"), [])

    def test_shift_location_fallback(self):
        self.page.evaluate("""() => {
            for (const down of [true, false]) window.dispatchEvent(new KeyboardEvent(down ? 'keydown' : 'keyup', {
                key: 'Shift', location: 2, shiftKey: down
            }));
        }""")
        self.assertEqual(self.page.evaluate("events"), [[1, True], [1, False]])

    def test_export_warning_once_per_page_load(self):
        self.assertTrue((WEB_BUILD / 'index.html').is_file(), 'Run bash tools/export_web.sh first')
        server = ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(QuietHandler, directory=str(WEB_BUILD)))
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        errors = []
        self.page.on('pageerror', lambda error: errors.append(str(error)))
        self.page.on('console', lambda message: errors.append(message.text) if 'SCRIPT ERROR' in message.text else None)
        self.page.route('https://shift-happens-scores.githubstatus.workers.dev/**',
                        lambda route: route.fulfill(status=503, body='offline'))
        self.page.add_init_script("""(() => {
            let setter;
            Object.defineProperty(window, 'shiftHappensSetBindings', {
                get: () => setter,
                set: fn => { setter = value => { window.savedBindings = value; return fn(value); }; }
            });
        })();""")
        try:
            self.page.goto(f'http://127.0.0.1:{server.server_port}/index.html')
            self.page.wait_for_function("gameScreen === 'web_input_notice'", timeout=60000)
            self.page.screenshot(path=str(ROOT / 'build/qa/web-input-warning.png'))
            self.page.keyboard.press('Enter')
            self.page.wait_for_function("gameScreen === 'title'")
            self.page.keyboard.press('ArrowDown')
            self.page.keyboard.press('ArrowDown')
            self.page.keyboard.press('Enter')
            self.page.wait_for_function("gameScreen === 'settings'")
            self.page.wait_for_timeout(200)
            self.page.screenshot(path=str(ROOT / 'build/qa/web-controls-settings.png'))
            self.page.mouse.click(1118, 103)
            self.page.keyboard.press('Enter')
            self.page.wait_for_function("typeof shiftHappensCaptureBinding === 'function'")
            self.page.keyboard.press('a')
            self.page.wait_for_function("savedBindings[0] === 'KeyA' && !window.shiftHappensCaptureBinding")
            self.page.keyboard.press('ShiftLeft')
            self.page.keyboard.press('Enter')
            self.page.wait_for_function("typeof shiftHappensCaptureBinding === 'function'")
            self.page.keyboard.press('d')
            self.page.wait_for_function("savedBindings[1] === 'KeyD' && !window.shiftHappensCaptureBinding")
            self.page.screenshot(path=str(ROOT / 'build/qa/web-rebound-controls.png'))
            self.page.keyboard.press('Escape')
            self.page.wait_for_function("gameScreen === 'title'")
            self.page.wait_for_timeout(300)
            self.assertEqual(self.page.evaluate('gameScreen'), 'title')
            self.page.keyboard.type('ROCKETMAN')
            self.page.wait_for_function("gameScreen === 'finale'")
            self.page.evaluate("""() => {
                const input = window.shiftHappensInput;
                window.boostEvents = [];
                window.shiftHappensInput = (side, down) => { boostEvents.push([side, down]); input(side, down); };
            }""")
            self.page.keyboard.down('a')
            self.page.keyboard.down('d')
            self.page.keyboard.up('a')
            self.page.keyboard.up('d')
            self.assertEqual(self.page.evaluate('boostEvents'), [[0, True], [1, True], [0, False], [1, False]])
            self.page.keyboard.down('Escape')
            self.page.wait_for_function("gameScreen === 'title'")
            self.page.keyboard.up('Escape')
            self.page.wait_for_timeout(5500)
            self.page.reload()
            self.page.wait_for_function("gameScreen === 'web_input_notice'", timeout=60000)
            self.assertEqual(self.page.evaluate('savedBindings'), ['KeyA', 'KeyD'])
            self.assertEqual(errors, [])
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=5)
