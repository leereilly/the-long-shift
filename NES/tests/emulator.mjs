import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { fileURLToPath } from "node:url";
import { NES, Controller } from "../node_modules/jsnes/src/index.js";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const output = path.join(root, "build");
const A = Controller.BUTTON_A;
const B = Controller.BUTTON_B;
const START = Controller.BUTTON_START;

const field = {
  x: 0, y: 2, vx: 4, vy: 6, cargoX: 8, cargoY: 10, cargoVX: 12, cargoVY: 14,
  camera: 16, frames: 18, fuel: 20, score: 22, forward: 24,
  seed: 26, section: 28, storm: 30, angle: 33, state: 34,
  timer: 35, stars: 36, burns: 37, thrust: 38, attached: 39,
  delivered: 40, events: 41, endless: 42, flight: 43, phase: 48,
};

function crc32(data) {
  let crc = 0xffffffff;
  for (const byte of data) {
    crc ^= byte;
    for (let bit = 0; bit < 8; bit++)
      crc = (crc >>> 1) ^ ((crc & 1) ? 0xedb88320 : 0);
  }
  return (crc ^ 0xffffffff) >>> 0;
}

function chunk(name, data) {
  const type = Buffer.from(name);
  const size = Buffer.alloc(4);
  const crc = Buffer.alloc(4);
  size.writeUInt32BE(data.length);
  crc.writeUInt32BE(crc32(Buffer.concat([type, data])));
  return Buffer.concat([size, type, data, crc]);
}

function png(name, pixels) {
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(256, 0);
  ihdr.writeUInt32BE(240, 4);
  ihdr[8] = 8;
  ihdr[9] = 2;
  const rows = Buffer.alloc(240 * (256 * 3 + 1));
  for (let y = 0; y < 240; y++) {
    for (let x = 0; x < 256; x++) {
      const color = pixels[y * 256 + x];
      const offset = y * 769 + 1 + x * 3;
      rows[offset] = color & 255;
      rows[offset + 1] = (color >> 8) & 255;
      rows[offset + 2] = (color >> 16) & 255;
    }
  }
  fs.writeFileSync(path.join(output, name), Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk("IHDR", ihdr), chunk("IDAT", zlib.deflateSync(rows)), chunk("IEND", Buffer.alloc(0)),
  ]));
}

class Cartridge {
  constructor(debug = false, battery) {
    const stem = debug ? "debug" : "shift-happens";
    this.symbols = {};
    for (const line of fs.readFileSync(path.join(output, `${stem}.lbl`), "utf8").trim().split("\n")) {
      const [, address, label] = line.split(/\s+/);
      this.symbols[label.slice(1)] = Number.parseInt(address, 16);
    }
    this.samples = 0;
    this.audioEnergy = 0;
    this.frames = 0;
    this.held = new Set();
    this.nes = new NES({
      onFrame: pixels => { this.pixels = pixels.slice(); },
      onAudioSample: (left, right) => {
        this.samples++;
        this.audioEnergy += Math.abs(left) + Math.abs(right);
      },
    });
    const rom = fs.readFileSync(path.join(output, `shift-happens${debug ? "-debug" : ""}.nes`));
    assert.equal(rom.length, 40976);
    assert.deepEqual([...rom.subarray(0, 10)], [78, 69, 83, 26, 2, 1, 3, 0, 1, 0]);
    this.nes.loadROM(rom);
    if (battery) battery.forEach((v, i) => { this.nes.cpu.mem[0x6000 + i] = v; });
    this.run(180);
    assert.equal(this.read("_screen"), 0, "cartridge boots into the title");
    assert.equal(this.read("_playing"), 0);
    assert(new Set(this.pixels).size >= 2, "title actually renders");
  }

  read(name) { return this.nes.cpu.mem[this.symbols[name]]; }
  write(name, value) { this.nes.cpu.mem[this.symbols[name]] = value; }
  byte(name) { return this.nes.cpu.mem[this.symbols._game + field[name]]; }
  word(name) {
    const at = this.symbols._game + field[name];
    return this.nes.cpu.mem[at] | (this.nes.cpu.mem[at + 1] << 8);
  }
  put(name, value) {
    const at = this.symbols._game + field[name];
    this.nes.cpu.mem[at] = value & 255;
    this.nes.cpu.mem[at + 1] = (value >> 8) & 255;
  }
  putByte(name, value) { this.nes.cpu.mem[this.symbols._game + field[name]] = value; }
  hold(...buttons) {
    for (const b of this.held) this.nes.buttonUp(1, b);
    this.held = new Set(buttons);
    for (const b of this.held) this.nes.buttonDown(1, b);
  }
  run(count) {
    for (let i = 0; i < count; i++) {
      this.nes.frame();
      this.frames++;
    }
  }
  tap(button, settle = 40, heldFrames = 1) {
    this.hold(button);
    this.run(heldFrames);
    this.hold();
    this.run(settle);
  }
  shot(name) { png(name, this.pixels); }
  debugFlight(flight) {
    this.tap(B);
    this.tap(A);
    assert.equal(this.read("_screen"), 1);
    this.write("_flight", flight);
    this.tap(A);
    assert.equal(this.read("_screen"), 5);
    this.tap(A, 160);
    assert.equal(this.read("_playing"), 1);
    assert.equal(this.byte("flight"), flight);
  }
}

const release = new Cartridge();
release.shot("title.png");
assert(release.audioEnergy > 1, "APU music generates actual audio samples");
release.tap(A);
assert.equal(release.read("_screen"), 4);
release.tap(START);
assert.equal(release.read("_screen"), 9);
release.tap(A);
assert.equal(release.read("_screen"), 5);
release.shot("briefing.png");
release.tap(A, 160);
assert.equal(release.read("_playing"), 1);
assert.equal(release.byte("angle"), 0);
const idleFrames = release.word("frames");
release.run(120);
assert.equal(release.word("frames") - idleFrames, 120, "opening flight runs at 60 Hz");
release.hold(A, B);
release.run(80);
assert(release.word("vx") > 0);
assert.equal(release.byte("burns"), 1);
const fuel = release.word("fuel");
const heading = release.byte("angle");
release.hold(B);
release.run(3);
assert.equal(release.byte("angle"), (heading - 9) & 255);
assert.equal(release.word("fuel"), fuel, "rotation does not consume fuel");
release.hold(A, B);
release.run(3);
assert.equal(release.byte("angle"), (heading - 9) & 255);
release.hold(A);
release.run(3);
assert.equal(release.byte("angle"), heading, "either release order resumes the remaining turn");
release.hold(A, B);
release.run(100);
release.shot("flight.png");
assert(release.word("camera") > 0, "the native PPU scrolls the course");
release.hold();
release.tap(START);
assert.equal(release.read("_screen"), 7);
const paused = release.word("frames");
release.run(60);
assert.equal(release.word("frames"), paused, "pause freezes physics");
release.shot("pause.png");
release.tap(START, 160);
assert(release.read("_playing") || release.read("_screen") === 6,
  "resume restores flight, which may coast directly into the exit");
release.hold(A, B);
for (let frame = 0; frame < 600 && release.read("_screen") !== 6; frame++) release.run(1);
release.hold();
release.run(80);
assert.equal(release.read("_screen"), 6, "real controller input completes the opening flight");
release.shot("results.png");
const battery = release.nes.cpu.mem.slice(0x6000, 0x6080);
assert.deepEqual([...battery.slice(0, 4)], [83, 72, 70, 1]);
assert.equal(battery[4], 1, "completion persists the next unlocked flight");
const reboot = new Cartridge(false, battery);
assert.equal(reboot.nes.cpu.mem[reboot.symbols._progress], 1, "battery progress survives a new emulator instance");
reboot.tap(A);
assert.equal(reboot.read("_screen"), 9, "a completed introduction is bypassed");

const timing = [];
for (const flight of [3, 7, 11, 12, 15, 19]) {
  const cart = new Cartridge(true);
  cart.debugFlight(flight);
  const before = cart.word("frames");
  cart.run(120);
  timing.push({ flight: flight + 1, steps: cart.word("frames") - before, videoFrames: 120 });
  assert.equal(cart.word("frames") - before, 120, `flight ${flight + 1} idle timing stays at 60 Hz`);
  assert.equal(cart.byte("state"), 0, `flight ${flight + 1} has a safe spawn`);
  if (flight === 12) {
    cart.put("x", 112 * 16);
    cart.run(10);
    assert.equal(cart.byte("attached"), 1);
    cart.shot("cargo.png");
    cart.put("cargoY", 32 * 16);
    cart.run(2);
    assert.equal(cart.byte("state"), 1, "cargo collision destroys the flight");
    cart.run(180);
    assert.equal(cart.byte("state"), 0, "campaign crashes automatically retry");
    assert.equal(cart.byte("attached"), 0);
  }
  if (flight === 3) {
    cart.put("x", 720 * 16);
    cart.put("y", 136 * 16);
    cart.put("vx", 500);
    cart.run(1);
    assert.equal(cart.byte("state"), 0, "precision exit rejects a fast arrival");
    cart.put("vx", 0);
    cart.run(80);
    assert.equal(cart.read("_screen"), 6, "precision exit accepts a slow arrival");
  }
  if (flight === 11) cart.shot("gravity.png");
  if ([7, 11, 15, 19].includes(flight)) {
    const hazardX = { 7: 496, 11: 720, 15: 544, 19: 688 }[flight];
    cart.put("x", (hazardX - 20) * 16);
    cart.put("y", 64 * 16);
    if (flight >= 15) {
      cart.putByte("attached", 1);
      cart.put("cargoX", (hazardX - 44) * 16);
      cart.put("cargoY", 64 * 16);
    }
    cart.run(3);
    cart.tap(START, 60, 4);
    cart.tap(START, 160, 4);
    assert.equal(cart.read("_playing"), 1, `flight ${flight + 1} resumes (screen ${cart.read("_screen")})`);
    const crowded = cart.word("frames");
    cart.run(120);
    timing.push({ flight: `${flight + 1} hazard/cargo`, steps: cart.word("frames") - crowded, videoFrames: 120 });
    assert.equal(cart.word("frames") - crowded, 120, `flight ${flight + 1} hazard/cargo timing stays at 60 Hz`);
    assert.equal(cart.byte("state"), 0);
    cart.shot(`flight-${flight + 1}.png`);
    if (flight === 19) {
      cart.put("x", 600 * 16);
      cart.put("y", 112 * 16);
      cart.put("cargoX", 576 * 16);
      cart.put("cargoY", 112 * 16);
      const gravityFrames = cart.word("frames");
      cart.run(60);
      timing.push({ flight: "20 active gravity/cargo", steps: cart.word("frames") - gravityFrames, videoFrames: 60 });
      assert.equal(cart.word("frames") - gravityFrames, 60, "active gravity and cargo keep the NTSC frame budget");
      assert.equal(cart.byte("state"), 0);
      assert(cart.word("vx") > 32768, "gravity actually accelerates the ship toward the planet");
      cart.shot("gravity-cargo.png");
    }
  }
}

const endless = new Cartridge();
endless.tap(B);
endless.tap(B);
endless.tap(A, 160);
assert.equal(endless.byte("endless"), 1);
const seed = endless.word("seed");
endless.shot("endless.png");
endless.put("x", 100 * 16);
endless.run(1);
const score = endless.word("score");
endless.put("x", 90 * 16);
endless.run(1);
endless.put("x", 100 * 16);
endless.run(1);
assert.equal(endless.word("score"), score, "backtracking cannot farm distance points");
endless.put("storm", 110);
endless.run(160);
assert.equal(endless.read("_screen"), 8);
endless.tap(A, 160);
assert.equal(endless.word("seed"), seed, "retry preserves the seed");

const settings = new Cartridge();
settings.tap(B);
settings.tap(B);
settings.tap(B);
settings.tap(A);
assert.equal(settings.read("_screen"), 2);
settings.tap(A);
settings.tap(B);
settings.tap(A);
const mutedBattery = settings.nes.cpu.mem.slice(0x6000, 0x6080);
assert.equal(mutedBattery[5], 0);
assert.equal(mutedBattery[6], 0);
const muted = new Cartridge(false, mutedBattery);
const energyBefore = muted.audioEnergy;
muted.run(120);
assert.equal(muted.audioEnergy, energyBefore, "music and SFX mute settings persist and silence the APU");
for (let i = 0; i < 5; i++) muted.tap(B);
muted.tap(A);
assert.equal(muted.read("_screen"), 4);
muted.tap(START);
assert.equal(muted.read("_screen"), 0, "replaying the intro returns to the title without starting a campaign");

fs.writeFileSync(path.join(output, "validation.json"), JSON.stringify({
  emulator: "JSNES 2.1.0", romBytes: 40976,
  checks: ["boot", "rendering", "audio", "input release order", "scrolling", "pause",
    "controller-only first-flight completion", "battery reboot", "precision exits",
    "cargo attachment and collision", "automatic retry", "gravity flight", "endless", "seeded retry",
    "persisted audio mute", "intro replay return", "NTSC frame budget"],
  timing,
}, null, 2) + "\n");
console.log("PASS: native ROM boot, graphics, APU audio, controls, scrolling, first-flight completion, saves, cargo, precision exits, endless");
console.table(timing);
