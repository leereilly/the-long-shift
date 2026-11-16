class_name TeslopOS
extends RefCounted

# The roadster's unhelpful onboard software: a deadpan ticker, a few fake
# faults, and reactions to what the driver is (or is not) doing.
# Presentation only; it never touches the simulation.

const ADS := [
	"BRAKES+ is now available. $9.99/mo. Cancel anytime you can stop.",
	"FIRMWARE 2026.11.3 is ready. Installing mid-flight is recommended.",
	"Your free trial of STEERING ends in 3 days.",
	"Reminder: this vehicle is not rated for space. Or roads.",
	"Tip: both Shift keys make it go. Neither makes it stop.",
	"Your call is important to us. Estimated wait: 4.2 light-years.",
	"Rate your drive! Five stars are available. You have collected fewer.",
	"Left turn signal fluid is low.",
	"Autopilot is unavailable. It has seen how you drive.",
	"Scheduled service overdue by 71,000,000 km.",
	"Cup holder firmware updated. Cups remain your responsibility.",
	"You are the 1st caller. There are no other callers.",
]
const IDLE := [
	[10.0, "Vehicle is in PARK. Space is not."],
	[22.0, "Take your time. The heat death of the universe is scheduled for later."],
	[38.0, "Hold BOTH Shift keys. We wrote it on the screen and everything."],
	[60.0, "Idle fee: $0.37 per minute. Billing has started."],
	[95.0, "Starman has fallen asleep. Again."],
	[150.0, "Fine. We will wait. We are software."],
]
const DEATH_MILESTONES := {
	10: "Fleet Services: vehicle #10 dispatched. There is no vehicle #11. (There is.)",
	25: "Fleet Services: 25 roadsters. Thank you for being a valued repeat customer.",
	50: "Fleet Services: 50 roadsters. The factory has asked us to ask you to stop.",
	100: "Fleet Services: 100 roadsters. A commemorative plaque has also been destroyed.",
	250: "Fleet Services: 250 roadsters. You are now our largest source of debris.",
	500: "Fleet Services: 500 roadsters. We have stopped counting. (We have not.)",
	1000: "Fleet Services: 1,000 roadsters. Honestly, respect.",
}
const RETRY_LINES := {
	3: "TESLOP Care: have you tried not hitting things?",
	6: "TESLOP Care: a replacement driver was requested. Nobody volunteered.",
	10: "TESLOP Care: the obstacle has filed a restraining order.",
	15: "TESLOP Care: we admire the commitment, if not the results.",
	25: "TESLOP Care: at this point the wall is winning on points.",
}
const BLUESCREEN := [
	"*** STOP: 0x0000DEAD  ROADSTER.SYS",
	"",
	"DRIVER_IRQL_NOT_LESS_OR_EQUAL",
	"The driver is the problem.",
	"",
	"A problem has been detected and your vehicle has been",
	"distributed to prevent damage to the wall.",
	"",
	"If this is the first time you have seen this screen:",
	"it will not be the last.",
	"",
	"Collecting insurance data ............ 100%",
	"Dumping physical driver .............. done",
	"",
	"Rebooting optimism_",
]

var message := ""
var age := 0.0
var duration := 0.0
var session_deaths := 0
var level_deaths := 0
var bluescreen := 0.0
var sticky := 0.0
var honks := 0
var _level_key := ""
var _idle := 0.0
var _idle_step := 0
var _ad_clock := 0.0
var _ad_wait := 55.0
var _ads: Array = []
var _taps: Array[float] = []
var _tap_side := -1
var _sticky_ready := 0.0
var _sticky_shown := 0
var _clock := 0.0
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()

func post(text: String, seconds := 6.5) -> void:
	message = text
	age = 0.0
	duration = seconds

func busy() -> bool:
	return age < duration

# Typewriter reveal; the ticker fades during its last half second.
func visible_text() -> String:
	return message.substr(0, int(age * 55.0)) if busy() else ""

func opacity() -> float:
	return clampf((duration - age) * 2.0, 0.0, 1.0) if busy() else 0.0

func begin_level(key: String) -> void:
	if key != _level_key:
		_level_key = key
		level_deaths = 0
	_idle = 0.0
	_idle_step = 0
	sticky = 0.0
	_taps.clear()

func hazard_lights() -> bool:
	return _idle >= float(IDLE[0][0])

func update(dt: float, waiting_on_pad: bool, calm_flight: bool) -> void:
	_clock += dt
	age += dt
	bluescreen = maxf(0.0, bluescreen - dt)
	sticky = maxf(0.0, sticky - dt)
	if waiting_on_pad:
		_idle += dt
		if _idle_step < IDLE.size() and _idle >= float(IDLE[_idle_step][0]):
			post(IDLE[_idle_step][1])
			_idle_step += 1
	else:
		_idle = 0.0
		_idle_step = 0
	if calm_flight:
		_ad_clock += dt
		if _ad_clock >= _ad_wait and not busy():
			_ad_clock = 0.0
			_ad_wait = _rng.randf_range(50.0, 85.0)
			if _ads.is_empty():
				_ads = ADS.duplicate()
			post(_ads.pop_at(_rng.randi_range(0, _ads.size() - 1)))

# Returns true when this wreck earns the one-per-session blue screen.
func crashed(lifetime_deaths: int) -> bool:
	session_deaths += 1
	level_deaths += 1
	if DEATH_MILESTONES.has(lifetime_deaths):
		post(DEATH_MILESTONES[lifetime_deaths], 8.0)
	elif RETRY_LINES.has(level_deaths):
		post(RETRY_LINES[level_deaths], 7.0)
	if session_deaths == 13:
		bluescreen = 2.6
		return true
	return false

# Five quick taps of one Shift key. Everyone knows what happens next.
func shift_tapped(side: int) -> bool:
	if side != _tap_side:
		_tap_side = side
		_taps.clear()
	_taps.append(_clock)
	while not _taps.is_empty() and _clock - _taps[0] > 1.6:
		_taps.pop_front()
	if _taps.size() >= 5 and _clock >= _sticky_ready and _sticky_shown < 3:
		_taps.clear()
		_sticky_ready = _clock + 90.0
		_sticky_shown += 1
		sticky = 5.0
		return true
	return false

func honk() -> String:
	honks += 1
	match honks:
		3: post("In space, no one can hear you honk. We checked.")
		10: post("Horn usage has been reported to the Horn Usage Department.")
		25: post("The horn is now billed per honk.")
	return "HONK" if honks % 7 != 0 else "meep"
