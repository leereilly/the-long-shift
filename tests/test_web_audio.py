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
    def test_export_outputs_audio_after_input(self):
        web = ROOT / "build/web"
        self.assertTrue((web / "index.html").is_file(), "Run bash tools/export_web.sh first")
        handler = functools.partial(QuietHandler, directory=str(web))
        server = ThreadingHTTPServer(("127.0.0.1", 0), handler)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            with sync_playwright() as p:
                browser = p.chromium.launch(channel="chrome", headless=True, args=[
                    "--use-fake-device-for-media-stream", "--use-fake-ui-for-media-stream",
                ])
                try:
                    page = browser.new_page()
                    page.add_init_script(AUDIO_PROBE)
                    page.goto(f"http://127.0.0.1:{server.server_port}/index.html",
                              wait_until="load")
                    page.wait_for_function(
                        "document.querySelector('#loading').hidden", timeout=30000)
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
                    capture_js = (ROOT / "scripts/breath_capture.js").read_bytes()
                    self.assertTrue(capture_js in (web / "index.pck").read_bytes(),
                                    "The export must contain the live microphone adapter")
                    page.evaluate(capture_js.decode())
                    page.evaluate("""() => {
                        window.breathRequests = 0;
                        window.breathTracks = [];
                        window.breathContexts = [];
                        const Context = window.AudioContext;
                        window.AudioContext = class extends Context {
                            constructor(...args) { super(...args); breathContexts.push(this); }
                        };
                        const getUserMedia = navigator.mediaDevices.getUserMedia.bind(navigator.mediaDevices);
                        navigator.mediaDevices.getUserMedia = async constraints => {
                            breathRequests++;
                            const stream = await getUserMedia(constraints);
                            breathTracks.push(...stream.getTracks());
                            return stream;
                        };
                        const button = document.createElement("button");
                        button.id = "breath-test";
                        button.textContent = "Enable test microphone";
                        button.style = "position:fixed;top:0;left:0;z-index:99999";
                        button.onclick = () => shiftHappensBreath.start();
                        document.body.append(button);
                    }""")
                    output_count = page.evaluate("outputProbes.length")
                    page.locator("#breath-test").click()
                    page.wait_for_function("shiftHappensBreath.read().status === 'live'", timeout=10000)
                    page.wait_for_function("shiftHappensBreath.read().rms > 0.0001", timeout=10000)
                    page.locator("#breath-test").click()
                    self.assertEqual(page.evaluate("breathRequests"), 1)
                    self.assertEqual(page.evaluate("outputProbes.length"), output_count,
                                     "Microphone analysis must not connect captured audio to speakers")
                    page.evaluate("shiftHappensBreath.stop()")
                    page.wait_for_function(
                        "breathContexts.every(c => c.state === 'closed') && breathTracks.every(t => t.readyState === 'ended')")
                    self.assertEqual(page.evaluate("shiftHappensBreath.read().status"), "idle")
                finally:
                    browser.close()
        finally:
            server.shutdown()
            server.server_close()
            thread.join()


if __name__ == "__main__":
    unittest.main()
