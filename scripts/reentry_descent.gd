class_name ReentryDescent
extends RefCounted

# The finale's landing: a rocket falling toward a catch tower in shifting wind.
# Deterministic for a seed and input trace. Tilt is radians from vertical, positive leaning right.

enum State { FALLING, PERFECT, CAUGHT, WRECKED }

const START_ALTITUDE := 4000.0
const DURATION := 38.0
const TIME_LIMIT := 45.0
const MAX_WIND := 30.0
const TOPPLE := 0.35
const WIND_TORQUE := 0.5
const CONTROL := 1.2
const DAMPING := 0.8
const HOLD_DAMPING := 2.6
const LEAN_THRUST := 40.0
const WIND_PUSH := 6.0
const SIDE_DRAG := 1.2
const MAX_OFFSET := 220.0
const TUMBLE_TILT := deg_to_rad(75.0)
const PERFECT_TILT := deg_to_rad(2.0)
const CATCH_TILT := deg_to_rad(12.0)
const PERFECT_OFFSET := 12.0
const CATCH_OFFSET := 30.0

var course_seed := 0
var state := State.FALLING
var reason := ""
var time := 0.0
var progress := 0.0
var altitude := START_ALTITUDE
var descent_rate := 0.0
var tilt := 0.0
var spin := 0.0
var offset := 0.0
var drift := 0.0
var wind := Vector2.ZERO
var worst_tilt := 0.0
var _phases := PackedFloat32Array()
var _turn := 1.0

func _init(seed_value := 0) -> void:
	reset(seed_value)

func reset(seed_value := 0) -> void:
	course_seed = seed_value
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_phases = PackedFloat32Array()
	for i in range(4):
		_phases.append(rng.randf() * TAU)
	_turn = 1.0 if rng.randf() < 0.5 else -1.0
	state = State.FALLING
	reason = ""
	time = 0.0
	progress = 0.0
	altitude = START_ALTITUDE
	descent_rate = 0.0
	tilt = 0.0
	spin = 0.0
	offset = 0.0
	drift = 0.0
	worst_tilt = 0.0
	wind = wind_at(0.0, START_ALTITUDE)

# Metres per second. x pushes right; y is an updraft. The heading sweeps the whole compass
# during one descent, and the tower's lee takes the edge off near the ground.
func wind_at(at_time: float, at_altitude: float) -> Vector2:
	var heading := _phases[0] + _turn * at_time * TAU / 27.0 + 1.1 * sin(at_time * 0.37 + _phases[1])
	var speed := 16.0 + 9.0 * sin(at_time * 0.61 + _phases[2]) + 5.0 * sin(at_time * 1.9 + _phases[3])
	var lee := lerpf(0.35, 1.0, clampf(at_altitude / 350.0, 0.0, 1.0))
	return Vector2.from_angle(heading) * clampf(speed, 3.0, MAX_WIND) * lee

func falling() -> bool:
	return state == State.FALLING

func landed() -> bool:
	return state == State.PERFECT or state == State.CAUGHT

func step(dt: float, left: bool, right: bool) -> void:
	if state != State.FALLING:
		return
	time += dt
	wind = wind_at(time, altitude)
	var push := wind.x / MAX_WIND
	var holding := left and right
	var input := 0.0 if holding else float(right) - float(left)
	spin += (TOPPLE * sin(tilt) + WIND_TORQUE * push + CONTROL * input
		- (HOLD_DAMPING if holding else DAMPING) * spin) * dt
	tilt += spin * dt
	worst_tilt = maxf(worst_tilt, absf(tilt))
	drift += (LEAN_THRUST * sin(tilt) + WIND_PUSH * push - SIDE_DRAG * drift) * dt
	offset += drift * dt
	if absf(offset) > MAX_OFFSET:
		offset = signf(offset) * MAX_OFFSET
		drift = 0.0
	# Updrafts hold the rocket up a little; downdrafts hurry it along.
	var previous := altitude
	progress = minf(1.0, progress + dt / DURATION * (1.0 - 0.12 * wind.y / MAX_WIND))
	altitude = START_ALTITUDE * pow(1.0 - progress, 1.5)
	descent_rate = (previous - altitude) / dt
	if absf(tilt) > TUMBLE_TILT:
		_finish(State.WRECKED, "tumble")
	elif progress >= 1.0 or time >= TIME_LIMIT:
		altitude = 0.0
		_land()

func _land() -> void:
	if absf(tilt) > CATCH_TILT:
		_finish(State.WRECKED, "sideways")
	elif offset < -CATCH_OFFSET:
		_finish(State.WRECKED, "tower")
	elif offset > CATCH_OFFSET:
		_finish(State.WRECKED, "missed")
	elif absf(tilt) <= PERFECT_TILT and absf(offset) <= PERFECT_OFFSET:
		_finish(State.PERFECT, "perfect")
	else:
		_finish(State.CAUGHT, "crooked" if absf(tilt) > PERFECT_TILT else "wide")

func _finish(next: State, why: String) -> void:
	state = next
	reason = why
	spin = 0.0
	drift = 0.0

func tilt_degrees() -> float:
	return rad_to_deg(tilt)
