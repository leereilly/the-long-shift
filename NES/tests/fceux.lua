-- Run from NES/: fceux --loadlua tests/fceux.lua build/shift-happens.nes
local script = debug.getinfo(1, "S").source:sub(2)
local build = script:match("(.*/)") .. "../build/"
local symbols = {}
for line in io.lines(build .. "shift-happens.lbl") do
    local address, name = line:match("^al%s+(%x+)%s+%.(.+)")
    if address then symbols[name] = tonumber(address, 16) end
end
local log = assert(io.open(build .. "fceux-validation.txt", "w"))
local function check(condition, message)
    if not condition then
        log:write("FAIL: " .. message .. "\n")
        log:close()
        os.exit(1)
    end
    log:write("PASS: " .. message .. "\n")
    log:flush()
end
local function read(name)
    return memory.readbyte(symbols[name])
end
local function byte(offset)
    return memory.readbyte(symbols._game + offset)
end
local function word(offset)
    return byte(offset) + byte(offset + 1) * 256
end
local function run(frames, keys)
    keys = keys or {}
    for i = 1, frames do
        joypad.set(1, {
            A = keys.A or false, B = keys.B or false,
            start = keys.start or false, select = false,
            up = false, down = false, left = false, right = false
        })
        FCEU.frameadvance()
    end
end
local function tap(button, settle)
    run(1, {[button] = true})
    run(settle or 40)
end
FCEU.speedmode("maximum")
run(180)
check(read("_screen") == 0 and read("_playing") == 0, "native FCEUX cartridge boot")
gui.savescreenshotas(build .. "fceux-title.png")
tap("A")
check(read("_screen") == 4, "story opens")
tap("start")
check(read("_screen") == 9, "story skip leads to offline pilot")
tap("A")
check(read("_screen") == 5, "flight briefing")
tap("A", 160)
check(read("_playing") == 1, "campaign launches")
local frames = word(18)
run(120)
check(word(18) - frames == 120, "NTSC opening flight: 120 logic steps / 120 video frames")
run(80, {A = true, B = true})
check(word(4) > 0 and byte(37) == 1, "simultaneous buttons thrust")
local angle = byte(33)
local fuel = word(20)
run(3, {B = true})
check(byte(33) == (angle - 9) % 256 and word(20) == fuel, "B-only release rotates without fuel")
run(3, {A = true, B = true})
run(3, {A = true})
check(byte(33) == angle, "A-only release rotates clockwise")
run(100, {A = true, B = true})
check(word(16) > 0, "native horizontal PPU scrolling")
gui.savescreenshotas(build .. "fceux-flight.png")
tap("start")
check(read("_screen") == 7, "Start pauses")
frames = word(18)
run(60)
check(word(18) == frames, "pause freezes physics")
tap("start", 120)
for i = 1, 600 do
    if read("_screen") == 6 then break end
    run(1, {A = true, B = true})
end
run(100)
check(read("_screen") == 6, "controller-only first-flight completion")
check(memory.readbyte(0x6000) == 83 and memory.readbyte(0x6004) == 1, "checksummed battery progress written")
gui.savescreenshotas(build .. "fceux-results.png")
FCEU.poweron()
run(240)
check(read("_screen") == 0 and memory.readbyte(symbols._progress) == 1, "battery progress survives power cycle")
log:write("ALL NATIVE FCEUX CHECKS PASSED\n")
log:close()
os.exit(0)
