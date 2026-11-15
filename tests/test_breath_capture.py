import subprocess
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


class BrowserBreathTests(unittest.TestCase):
    def test_detection_and_async_permission_cleanup(self):
        script = r"""
const assert = require("node:assert/strict");
const {features, createCapture} = require("./scripts/breath_capture.js");
const sine = Float32Array.from({length:2048}, (_, i) => Math.sin(i * 2 * Math.PI * 220 / 48000) * .1);
assert(features(sine, 48000).tonality > .9);
let seed = 1;
const wind = Float32Array.from({length:2048}, () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return ((seed / 4294967296) - .5) * .3;
});
assert(features(wind, 48000).tonality < .3);
let asks = 0, stops = 0, closes = 0, resolvePermission;
const track = {readyState:"live", muted:false, stop() {stops++;}};
const stream = {getTracks:()=>[track], getAudioTracks:()=>[track]};
class Context {
    state = "running"; sampleRate = 48000;
    resume() {return Promise.resolve();}
    close() {closes++; return Promise.resolve();}
    createMediaStreamSource() {return {connect(){}, disconnect(){}};}
    createAnalyser() {return {fftSize:2048, disconnect(){}, getFloatTimeDomainData(a){a.set(wind);}};}
}
const environment = {isSecureContext:true, AudioContext:Context, document:{hidden:false},
    navigator:{mediaDevices:{getUserMedia() {asks++; return new Promise(r => {resolvePermission = r;});}}}};
(async () => {
    const mic = createCapture(environment);
    const pending = mic.start();
    await mic.start();
    assert.equal(asks, 1);
    assert.equal(mic.read().status, "requesting");
    mic.stop();
    resolvePermission(stream);
    await pending;
    assert.equal(stops, 1, "a late permission grant must stop every acquired track");
    assert.equal(mic.read().status, "idle");
    const live = mic.start();
    resolvePermission(stream);
    await live;
    assert.equal(mic.read().status, "live");
    track.readyState = "ended";
    assert.equal(mic.read().status, "error");
    assert.equal(stops, 2);
    const denied = createCapture({...environment,
        navigator:{mediaDevices:{getUserMedia:async()=>{throw {name:"NotAllowedError"};}}}});
    await denied.start();
    assert.match(denied.read().error, /denied/);
    class RejectedContext extends Context {
        resume() {return Promise.reject(new Error("Audio context activation failed"));}
    }
    const rejected = createCapture({...environment, AudioContext:RejectedContext,
        navigator:{mediaDevices:{getUserMedia:async()=>stream}}});
    await rejected.start();
    assert.equal(rejected.read().status, "error", "failed audio activation releases acquired tracks");
    track.readyState = "live";
    const hidden = createCapture({...environment,
        navigator:{mediaDevices:{getUserMedia:async()=>stream}}});
    await hidden.start();
    environment.document.hidden = true;
    assert.equal(hidden.read().status, "error", "a hidden page releases its microphone");
    assert(closes >= 3);
})().catch(error => {console.error(error); process.exitCode = 1;});
"""
        result = subprocess.run(["node", "-e", script], cwd=ROOT, capture_output=True, text=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()
