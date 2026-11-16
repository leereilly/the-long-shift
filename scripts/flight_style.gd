class_name FlightStyle
extends RefCounted

# Observes a flight and awards style. It never writes to FlightWorld: times,
# ranked scores, ghosts and replays are unaffected by anything in here.

const DRIFT_SPEED := 120.0
const GRADES := [
	[1500.0, "S", "This assessment has been forwarded to your insurer."],
	[850.0, "A", "TESLOP Legal would like a word."],
	[400.0, "B", "Sideways, but on purpose. Allegedly."],
	[150.0, "C", "Competent. Suspiciously competent."],
	[0.0, "D", "You arrived. That is the nicest thing we can say."]]
const NEAR_NAMES := ["CLOSE SHAVE", "CLOSER SHAVE", "PAINT TRANSFER", "INSURANCE FRAUD"]
const DONUT_NAMES := {1: "DONUT", 2: "DOUBLE DONUT", 3: "TRIPLE DONUT", 5: "DIZZY YET?",
	8: "PLEASE STOP", 13: "BAKER'S DOZEN"}

var total := 0.0
var tally: Dictionary = {}
var callouts: Array[Dictionary] = []
var drifting := false
var drift_time := 0.0
var slide_time := 0.0
var donuts := 0
var _spin := 0.0
var _spin_idle := 0.0
var _near_chain := 0
var _near_clock := 0.0
var _reverse_time := 0.0
var _reverse_cooldown := 0.0
var _cruised := false
var _top_speed := false
var _well := -1
var _well_entry := Vector2.ZERO
var _well_time := 0.0
var _well_thrust := 0.0

func reset() -> void:
	total = 0.0
	tally.clear()
	callouts.clear()
	drifting = false
	drift_time = 0.0
	slide_time = 0.0
	donuts = 0
	_spin = 0.0
	_spin_idle = 0.0
	_near_chain = 0
	_near_clock = 0.0
	_reverse_time = 0.0
	_reverse_cooldown = 0.0
	_cruised = false
	_top_speed = false
	_well = -1

func _award(label: String, points: float, detail := "") -> void:
	total += points
	tally[label] = int(tally.get(label, 0)) + 1
	callouts.append({"text": label, "detail": detail, "points": points})

# Sideways travel: the nose is 40-140 degrees away from the direction of travel.
static func sideways(world: FlightWorld) -> bool:
	var speed := world.velocity.length()
	if speed < DRIFT_SPEED:
		return false
	return absf(Vector2.from_angle(world.angle).cross(world.velocity / speed)) > 0.64

func observe(world: FlightWorld, dt: float) -> void:
	if world.state != FlightWorld.State.FLYING or world.breath.waiting():
		return
	var speed := world.velocity.length()
	var forward := Vector2.from_angle(world.angle)
	var heading_dot := forward.dot(world.velocity / speed) if speed > 1.0 else 1.0
	_near_clock += dt
	_reverse_cooldown = maxf(0.0, _reverse_cooldown - dt)
	if sideways(world):
		drift_time += dt
		drifting = drift_time > 0.25
		if world.thrusting:
			slide_time += dt
	else:
		if drift_time >= 1.2:
			var label := "DRIFT"
			if drift_time >= 7.0:
				label = "THAT IS JUST FLYING SIDEWAYS"
			elif drift_time >= 4.0:
				label = "SCENIC DRIFT"
			elif drift_time >= 2.5:
				label = "LONG DRIFT"
			if slide_time >= 0.8:
				label = "POWERSLIDE" if drift_time < 2.5 else "LONG POWERSLIDE"
			_award(label, minf(drift_time, 6.0) * 60.0 + slide_time * 90.0, "%.1fs" % drift_time)
		drift_time = 0.0
		slide_time = 0.0
		drifting = false
	if world.turning != 0 and not world.thrusting:
		if signf(_spin) != float(world.turning) and _spin != 0.0:
			_spin = 0.0
		_spin += world.turning * FlightWorld.TURN_SPEED * dt
		_spin_idle = 0.0
		if absf(_spin) >= TAU:
			_spin -= signf(_spin) * TAU
			donuts += 1
			if DONUT_NAMES.has(donuts):
				_award(DONUT_NAMES[donuts], 40.0, "Tyres not included." if donuts == 1
					else "Achievement of no value unlocked." if donuts == 13 else "")
	else:
		_spin_idle += dt
		if _spin_idle > 0.3 or world.thrusting:
			_spin = 0.0
	if heading_dot < -0.92 and speed > 150.0 and not world.thrusting:
		_reverse_time += dt
		if _reverse_time > 2.5 and _reverse_cooldown <= 0.0:
			_reverse_cooldown = 25.0
			_award("REVERSING", 60.0, "beep  beep  beep")
	else:
		_reverse_time = 0.0
	if not _cruised and world.coast_time > 8.0 and speed > 150.0:
		_cruised = true
		_award("CRUISE CONTROL", 80.0, "Coasting is free. For now.")
	if not _top_speed and speed >= FlightWorld.MAX_SPEED - 2.0:
		_top_speed = true
		_award("TERMINAL VELOCITY", 100.0, "Engineering said 440 was plenty.")
	_observe_gravity(world, dt, speed)

func _observe_gravity(world: FlightWorld, dt: float, speed: float) -> void:
	var inside := -1
	for i in range(world.level.gravity.size()):
		var well: Dictionary = world.level.gravity[i]
		if world.position.distance_to(well.position) < float(well.get("range", 600.0)) * 0.8:
			inside = i
			break
	if inside >= 0 and _well < 0 and speed > 60.0:
		_well = inside
		_well_entry = world.velocity / speed
		_well_time = 0.0
		_well_thrust = 0.0
	elif inside < 0 and _well >= 0:
		if speed > 100.0 and _well_time > 0.8 and _well_thrust / _well_time < 0.35 \
				and absf(_well_entry.angle_to(world.velocity)) > 1.2:
			_award("GRAVITY ASSIST", 150.0, "Thanks, Kepler.")
		_well = -1
	if _well >= 0:
		_well_time += dt
		if world.thrusting:
			_well_thrust += dt

func on_event(world: FlightWorld, event: Dictionary) -> void:
	match str(event.type):
		"near":
			_near_chain = _near_chain + 1 if _near_clock < 5.0 else 1
			_near_clock = 0.0
			var name: String = NEAR_NAMES[mini(_near_chain, NEAR_NAMES.size()) - 1]
			_award(name, 40.0 + 20.0 * mini(_near_chain, 6), "x%d" % _near_chain if _near_chain > 1 else "")
		"star":
			if drifting:
				_award("DRIVE-THRU", 90.0, "Star collected sideways.")
		"complete":
			var speed := world.velocity.length()
			if speed > 60.0 and Vector2.from_angle(world.angle).dot(world.velocity / speed) < -0.7:
				_award("REVERSE PARKED", 150.0, "Show-off.")
			elif speed > 300.0 and not world.level.get("precision", false):
				_award("HOT EXIT", 80.0, "The door was open anyway.")

func grade() -> Dictionary:
	for row: Array in GRADES:
		if total >= float(row[0]):
			return {"letter": row[1], "remark": row[2], "points": roundi(total)}
	return {"letter": "D", "remark": GRADES[-1][2], "points": 0}

func summary() -> Dictionary:
	var result := grade()
	var moves: Array[String] = []
	for label: String in tally:
		moves.append("%s x%d" % [label, int(tally[label])] if int(tally[label]) > 1 else label)
	result.moves = moves
	return result
