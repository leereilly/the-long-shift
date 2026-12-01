import functools
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import threading
import unittest

from playwright.sync_api import sync_playwright


ROOT = Path(__file__).resolve().parents[1]
AUDIO_PROBE = """
window.outputProbes = [];
const originalConnect = AudioNode.prototype.connect;
const tapped = new WeakSet();
AudioNode.prototype.connect = function(target, ...args) {
    if (target === this.context.destination && !tapped.has(this)) {
        tapped.add(this);
        const analyser = this.context.createAnalyser();
        const probe = {context: this.context, peak: 0};
        window.outputProbes.push(probe);
        originalConnect.call(this, analyser);
        const samples = new Float32Array(analyser.fftSize);
        setInterval(() => {
            analyser.getFloatTimeDomainData(samples);
            for (const sample of samples) {
                probe.peak = Math.max(probe.peak, Math.abs(sample));
            }
        }, 10);
    }
    return originalConnect.call(this, target, ...args);
};
"""


class QuietHandler(SimpleHTTPRequestHandler):
    def log_message(self, format, *args):
        pass


class WebAudioTests(unittest.TestCase):
    def test_boot_is_silent_and_input_cannot_dismiss_opening(self):
        web = ROOT / "build/web"
        self.assertTrue((web / "index.html").is_file(), "Run bash tools/export_web.sh first")
        handler = functools.partial(QuietHandler, directory=str(web))
        server = ThreadingHTTPServer(("127.0.0.1", 0), handler)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            with sync_playwright() as p:
                browser = p.chromium.launch(channel="chrome", headless=True, args=[
                    "--autoplay-policy=user-gesture-required",
                ])
                try:
                    for gesture in ["none", "key", "shift", "click", "touch"]:
                        with self.subTest(gesture=gesture):
                            context = browser.new_context(has_touch=gesture == "touch",
                                                          viewport={"width": 1280, "height": 800})
                            page = context.new_page()
                            errors = []
                            page.on("pageerror", lambda error: errors.append(str(error)))
                            page.add_init_script(AUDIO_PROBE)
                            page.goto(f"http://127.0.0.1:{server.server_port}/index.html", wait_until="load")
                            page.wait_for_function("gameScreen === 'boot' && document.querySelector('#loading').hidden",
                                                   timeout=30000)
                            if gesture == "none":
                                page.wait_for_function("gameScreen === 'web_input_notice'", timeout=15000)
                                probes = page.evaluate("outputProbes.map(p => ({state: p.context.state, peak: p.peak}))")
                                self.assertFalse(any(probe["peak"] > 0.001 for probe in probes),
                                                 f"Audio played without a gesture: {probes}")
                            else:
                                if gesture == "key":
                                    page.keyboard.press("Enter")
                                elif gesture == "shift":
                                    page.keyboard.down("ShiftLeft")
                                    page.keyboard.down("ShiftRight")
                                    page.keyboard.up("ShiftLeft")
                                    page.keyboard.up("ShiftRight")
                                elif gesture == "click":
                                    page.locator("canvas").click(position={"x": 400, "y": 500})
                                else:
                                    page.locator("canvas").tap(position={"x": 400, "y": 500})
                            if gesture != "none":
                                page.wait_for_timeout(200)
                                self.assertEqual(page.evaluate("gameScreen"), "boot",
                                                 "Input must not dismiss the opening logo sequence")
                            page.wait_for_function("gameScreen === 'web_input_notice'", timeout=15000)
                            page.wait_for_timeout(300)
                            self.assertEqual(page.evaluate("gameScreen"), "web_input_notice",
                                             "The web warning remains visible after boot until acknowledged")
                            self.assertFalse(errors, f"Browser script errors: {errors}")
                            context.close()
                finally:
                    browser.close()
        finally:
            server.shutdown()
            server.server_close()
            thread.join()

    def test_export_outputs_audio_after_input(self):
        web = ROOT / "build/web"
        self.assertTrue((web / "index.html").is_file(), "Run bash tools/export_web.sh first")
        handler = functools.partial(QuietHandler, directory=str(web))
        server = ThreadingHTTPServer(("127.0.0.1", 0), handler)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            with sync_playwright() as p:
                browser = p.chromium.launch(channel="chrome", headless=True)
                try:
                    page = browser.new_page()
                    page.add_init_script(AUDIO_PROBE)
                    page.goto(f"http://127.0.0.1:{server.server_port}/index.html",
                              wait_until="load")
                    page.wait_for_function(
                        "document.querySelector('#loading').hidden", timeout=30000)
                    page.wait_for_function("gameScreen === 'web_input_notice'", timeout=15000)
                    page.wait_for_timeout(800)
                    page.locator("canvas").click()
                    page.keyboard.press("ShiftLeft")
                    page.wait_for_timeout(1500)
                    probes = page.evaluate("""() => outputProbes.map(p => ({
                        state: p.context.state, peak: p.peak
                    }))""")
                    self.assertTrue(
                        any(p["state"] == "running" and p["peak"] > 0.001 for p in probes),
                        f"No audio reaches the browser output after input: {probes}",
                    )
                finally:
                    browser.close()
        finally:
            server.shutdown()
            server.server_close()
            thread.join()


if __name__ == "__main__":
    unittest.main()
