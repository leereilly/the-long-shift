class_name FlightWorld
extends RefCounted

enum State { FLYING, DEAD, COMPLETE }

const RADIUS := 11.0
const CARGO_RADIUS := 13.0
const THRUST := 310.0
const TURN_SPEED := 3.0
const MAX_SPEED := 440.0
const DRAG := 0.035
const FUEL_BURN := 5.5
const TETHER_LENGTH := 66.0
const LANDING_SPEED := 95.0
const CAMPAIGN_RULESET := "campaign-flow-v3"
const CAMPAIGN_MAX_TICKS := 216000

static func campaign_score(completion_ticks: int) -> int:
	return CAMPAIGN_MAX_TICKS + 1 - completion_ticks if completion_ticks >= 1 and completion_ticks <= CAMPAIGN_MAX_TICKS else 0

var level: Dictionary
var position := Vector2.ZERO
var previous_position := Vector2.ZERO
var velocity := Vector2.ZERO
var angle := 0.0
var fuel := 100.0
var elapsed := 0.0
var ticks := 0
var fixed_tick_run := true
var distance := 0.0
var furthest_x := 0.0
var _near_furthest_x := 0.0
var course_seed := 0
var points := 0.0
var streak := 1.0
var stars_taken: Array[bool] = []
var hazards: Array[Dictionary] = []
var near_misses := 0
var thrust_activations := 0
var thrusting := false
var turning := 0
var state := State.FLYING
var practice := false
var endless := false
var cargo_attached := false
var cargo_delivered := false
var cargo_position := Vector2.ZERO
var cargo_velocity := Vector2.ZERO
var trajectory: Array = []
var events: Array[Dictionary] = []
var breath := BreathRescue.new()
var checkpoint := -1
var checkpoint_snapshot: Dictionary = {}
var exhausted_time := 0.0
var coast_time := 0.0
var _near_cooldown := 0.0
var _record_clock := 0.0
var _record_interval := 0.05
var _chunk := 0
var _rng := RandomNumberGenerator.new()
var flow_awards: Dictionary = {}
var _braking_loss := 0.0
var _endless_bag: Array[int] = []

func reset(data: Dictionary, is_practice := false, is_endless := false, seed_value := 0) -> void:
	_rng.seed = seed_value
	level = ProceduralCourse.generate(data, _rng) if data.get("procedural", false) else data.duplicate(true)
	if data.get("procedural", false):
		level.course_seed = seed_value
		Campaign.set_medal_times(level, float(level.medal_reference))
	practice = is_practice
	endless = is_endless
	course_seed = seed_value
	position = level.start
	previous_position = position
	velocity = Vector2.ZERO
	angle = float(level.get("angle", 0.0))
	fuel = 100.0
	elapsed = 0.0
	ticks = 0
	fixed_tick_run = true
	distance = 0.0
	furthest_x = position.x
	_near_furthest_x = position.x
	points = 0.0
	streak = 1.0
	near_misses = 0
	thrust_activations = 0
	thrusting = false
	turning = 0
	state = State.FLYING
	cargo_attached = false
	cargo_delivered = not level.has("cargo")
	cargo_position = level.get("cargo", Vector2.ZERO)
	cargo_velocity = Vector2.ZERO
	hazards = FlightHazards.reset(level.get("hazards", []))
	stars_taken.clear()
	stars_taken.resize(level.stars.size())
	stars_taken.fill(false)
	trajectory.clear()
	events.clear()
	breath.reset()
	checkpoint = -1
	checkpoint_snapshot.clear()
	exhausted_time = 0.0
	coast_time = 0.0
	_near_cooldown = 0.0
	_record_clock = 0.0
	_record_interval = 0.05
	_chunk = 0
	flow_awards.clear()
	_braking_loss = 0.0
	_endless_bag.clear()
	if endless:
		for i in range(7):
			_add_endless_chunk()

func step(dt: float, left: bool, right: bool) -> void:
	events.clear()
	if state != State.FLYING:
		return
	if breath.state == BreathRescue.State.FAILED:
		_die("OUT OF FUEL")
		return
	if breath.consider(self):
		events.append({"type": "breath_offer", "position": position})
	if breath.waiting():
		return
	ticks += 1
	fixed_tick_run = fixed_tick_run and absf(dt - 1.0 / 120.0) < 0.0000001
	previous_position = position
	FlightHazards.step(hazards, dt, position)
	elapsed += dt
	_near_cooldown = maxf(0.0, _near_cooldown - dt)
	var powered := left and right and breath.state != BreathRescue.State.ACTIVE \
		and (fuel > 0.0 or practice or endless)
	var previous_speed := velocity.length()
	if powered and not thrusting:
		thrust_activations += 1
		events.append({"type": "ignition", "position": position})
	thrusting = powered
	turning = int(right) - int(left) if not (left and right) else 0
	angle = wrapf(angle + turning * TURN_SPEED * dt, -PI, PI)
	if powered:
		velocity += Vector2.from_angle(angle) * THRUST * dt
		if not practice and not endless:
			fuel = maxf(0.0, fuel - float(level.get("fuel_burn", FUEL_BURN)) * dt)
		coast_time = 0.0
	else:
		coast_time += dt
		if velocity.length() > 100.0:
			streak = minf(5.0, streak + dt * 0.025)
	if breath.state == BreathRescue.State.ACTIVE:
		breath.remaining = maxf(0, breath.remaining - dt)
		velocity += Vector2.from_angle(angle) * breath.config.maximum_force * clampf(breath.strength, 0, 1) * dt
	for well: Dictionary in level.gravity:
		var to_well: Vector2 = well.position - position
		var r2 := maxf(to_well.length_squared(), 6400.0)
		if to_well.length() < float(well.get("range", 600.0)):
			velocity += to_well.normalized() * float(well.strength) / r2 * dt
	var speed_limit := MAX_SPEED + minf(maxf(0.0, furthest_x - level.start.x) / 180.0, 180.0) if endless else MAX_SPEED
	velocity = (velocity * exp(-DRAG * dt)).limit_length(speed_limit)
	if powered and previous_speed > 30.0 and Vector2.from_angle(angle).dot(velocity.normalized()) < -0.75:
		_braking_loss += maxf(0.0, previous_speed - velocity.length())
		if level.get("number", 0) == 3 and _braking_loss >= 60.0:
			_award_flow("brake", "COUNTER-THRUST / BRAKING MASTERED")
	else:
		_braking_loss = 0.0
	var motion := velocity * dt
	var subdivisions := maxi(1, ceili(motion.length() / 3.0))
	for i in range(subdivisions):
		position += motion / subdivisions
		if clearance(position, RADIUS, elapsed, false) <= 0.0:
			_die("HULL BREACH")
			return
	var hazard_hit := FlightHazards.swept_contact(hazards, previous_position, position, RADIUS)
	if hazard_hit >= 0:
		var actor: Dictionary = hazards[hazard_hit]
		_die("HULL BREACH", {"obstacle_kind": actor.kind,
			"obstacle_id": "%s:%s" % [actor.kind, actor.lane]})
		return
	distance += motion.length()
	var forward_gain := maxf(0.0, position.x - furthest_x)
	furthest_x = maxf(furthest_x, position.x)
	if endless:
		points += forward_gain * 0.1 * streak
		if position.x < storm_front() + RADIUS:
			_die("THE STORM CAUGHT UP")
			return
		while position.x + 3400.0 > _chunk * 640.0:
			_add_endless_chunk()
		_trim_endless()
	var gap := clearance(position, RADIUS, elapsed)
	if gap < 23.0 and velocity.length() > 155.0:
		streak = minf(5.0, streak + dt * 0.45)
		if _near_cooldown <= 0.0 and (not endless or position.x > _near_furthest_x + 160.0):
			_near_cooldown = 1.6
			_near_furthest_x = furthest_x
			near_misses += 1
			if endless:
				points += 75.0 * streak
			events.append({"type": "near", "position": position})
	for i in range(level.stars.size()):
		var pickup := star_position(i)
		if not stars_taken[i] and position.distance_to(pickup) < 27.0:
			stars_taken[i] = true
			var value := float(level.get("star_values", [])[i]) if level.has("star_values") else 200.0
			var award := value * streak if endless else 0.0
			points += award
			streak = minf(5.0, streak + 0.25)
			events.append({"type": "star", "position": pickup, "points": award})
			if level.get("number", 0) == 1 and i == 1 and stars_taken[0] and thrust_activations == 1 and coast_time > 0.3:
				_award_flow("coast", "ONE BURN / TWO STARS / NICE COAST")
	for event: Dictionary in FlightHazards.resolve_salvage(hazards, position):
		if endless:
			points += float(event.get("points", 0.0))
		elif event.type == "salvage":
			fuel = minf(100.0, fuel + 8.0)
			exhausted_time = 0.0
			flow_awards.salvage = true
		events.append(event)
	_update_cargo(dt)
	if state != State.FLYING:
		return
	_update_checkpoint()
	if not endless:
		var exit_distance := position.distance_to(level.exit)
		var slow_enough: bool = velocity.length() <= LANDING_SPEED or not level.get("precision", false)
		if exit_distance < float(level.get("exit_radius", 43.0)) and slow_enough and cargo_delivered and collected_count() >= 3:
			state = State.COMPLETE
			thrusting = false
			points = float(campaign_score(ticks))
			if breath.state == BreathRescue.State.ACTIVE:
				breath.state = BreathRescue.State.WON
				breath.strength = 0.0
			if level.get("precision", false) and velocity.length() <= 45.0:
				_award_flow("smooth", "SOFT DOCK / CLEAN ARRIVAL")
			if level.get("number", 0) == 1 and thrust_activations <= 3:
				_award_flow("burns", "CLEAN FLIGHT / THREE BURNS OR FEWER")
			events.append({"type": "complete", "position": position})
	if breath.state == BreathRescue.State.ACTIVE and breath.remaining <= 0 and state == State.FLYING:
		breath.fail("Time is up.")
		_die("OUT OF FUEL")
	if fuel <= 0.0 and not practice and not endless and breath.state != BreathRescue.State.ACTIVE:
		exhausted_time += dt
		if exhausted_time > 5.0:
			_die("OUT OF FUEL")
	_record_clock += dt
	if _record_clock >= _record_interval and not endless:
		_record_clock -= _record_interval
		trajectory.append([snappedf(elapsed, 0.001), snappedf(position.x, 0.1),
			snappedf(position.y, 0.1), snappedf(angle, 0.01)])
		if trajectory.size() >= 2400:
			var compact: Array = []
			for i in range(0, trajectory.size(), 2):
				compact.append(trajectory[i])
			trajectory = compact
			_record_interval *= 2.0

func star_position(index: int, at_time := -1.0) -> Vector2:
	var orbit: Dictionary = level.get("star_orbits", {}).get(index, {})
	if orbit.is_empty():
		return level.stars[index]
	var time := elapsed if at_time < 0.0 else at_time
	return orbit.center + (orbit.offset as Vector2).rotated(time * float(orbit.speed))

func _award_flow(key: String, text: String) -> void:
	if flow_awards.has(key):
		return
	flow_awards[key] = true
	events.append({"type": "flow", "position": position, "text": text})

func _update_cargo(dt: float) -> void:
	if not level.has("cargo") or cargo_delivered:
		return
	if not cargo_attached:
		if position.distance_to(cargo_position) < 65.0:
			cargo_attached = true
			cargo_velocity = velocity
			events.append({"type": "cargo", "position": cargo_position})
		return
	for i in range(2):
		var previous_cargo := cargo_position
		var sub_dt := dt * 0.5
		cargo_velocity *= exp(-0.8 * sub_dt)
		cargo_position += cargo_velocity * sub_dt
		var tether := cargo_position - position
		if tether.length() > TETHER_LENGTH:
			var correction := tether.normalized() * (tether.length() - TETHER_LENGTH)
			cargo_position -= correction
			cargo_velocity -= correction / sub_dt * 0.65
		if clearance(cargo_position, CARGO_RADIUS, elapsed, false) <= 0.0 or FlightHazards.swept_collision(
				hazards, previous_cargo, cargo_position, CARGO_RADIUS, float(i) * 0.5, float(i + 1) * 0.5):
			_die("CARGO LOST")
			return
	if cargo_position.distance_to(level.delivery) < 58.0 and cargo_velocity.length() < LANDING_SPEED:
		if cargo_velocity.length() <= 45.0:
			_award_flow("smooth", "SMOOTH DELIVERY / CRATE SETTLED")
		cargo_delivered = true
		cargo_attached = false
		if endless:
			points += 800.0
		events.append({"type": "delivery", "position": cargo_position})

func _update_checkpoint() -> void:
	if not practice:
		return
	var pads: Array = level.get("checkpoints", [])
	for i in range(checkpoint + 1, pads.size()):
		if position.distance_to(pads[i]) < 60.0:
			checkpoint = i
			checkpoint_snapshot = {
				"position": position, "angle": angle,
				"stars": stars_taken.duplicate(), "cargo_position": cargo_position,
				"cargo_attached": cargo_attached, "cargo_delivered": cargo_delivered,
				"points": points, "hazards": hazards.duplicate(true), "elapsed": elapsed,
				"flow_awards": flow_awards.duplicate()
			}
			events.append({"type": "checkpoint", "position": position})

func respawn_checkpoint() -> void:
	if checkpoint_snapshot.is_empty():
		return
	position = checkpoint_snapshot.position
	previous_position = position
	angle = checkpoint_snapshot.angle
	velocity = Vector2.ZERO
	fuel = 100.0
	stars_taken.assign(checkpoint_snapshot.stars)
	cargo_position = checkpoint_snapshot.cargo_position
	cargo_velocity = Vector2.ZERO
	cargo_attached = checkpoint_snapshot.cargo_attached
	cargo_delivered = checkpoint_snapshot.cargo_delivered
	points = checkpoint_snapshot.points
	hazards.assign(checkpoint_snapshot.get("hazards", []))
	hazards = hazards.duplicate(true)
	elapsed = float(checkpoint_snapshot.get("elapsed", elapsed))
	flow_awards = checkpoint_snapshot.get("flow_awards", {}).duplicate()
	_braking_loss = 0.0
	exhausted_time = 0.0
	streak = 1.0
	thrusting = false
	state = State.FLYING
	events.clear()

func _die(reason: String, contact: Dictionary = {}) -> void:
	if reason == "HULL BREACH" and contact.is_empty():
		contact = _obstacle_contact(position, RADIUS)
	state = State.DEAD
	streak = 1.0
	thrusting = false
	var event := {"type": "death", "position": position, "reason": reason,
		"impact_speed": cargo_velocity.length() if reason == "CARGO LOST" else velocity.length(),
		"sideways": velocity.length() > LANDING_SPEED
			and absf(Vector2.from_angle(angle).dot(velocity.normalized())) <= 0.5}
	event.merge(contact)
	events.append(event)

func _obstacle_contact(p: Vector2, radius: float) -> Dictionary:
	var bounds: Rect2 = level.bounds
	var edges := [p.x - bounds.position.x, bounds.end.x - p.x,
		p.y - bounds.position.y, bounds.end.y - p.y]
	for i in range(edges.size()):
		if edges[i] <= radius:
			return {"obstacle_kind": "wall", "obstacle_id": "boundary:%d" % i}
	for wall: Rect2 in level.walls:
		if rect_distance(p, wall) <= radius:
			return {"obstacle_kind": "wall", "obstacle_id": "wall:%s" % wall,
				"narrow_edge": _narrow_edge(p, wall, radius)}
	for circle: Dictionary in level.circles:
		if p.distance_to(circle.position) <= radius + float(circle.radius):
			return {"obstacle_kind": "asteroid", "obstacle_id": "circle:%s" % circle.position}
	for shutter: Dictionary in level.get("shutters", []):
		for panel: Rect2 in shutter_panels(shutter, elapsed):
			if rect_distance(p, panel) <= radius:
				return {"obstacle_kind": "wall", "obstacle_id": "shutter:%s" % shutter.position}
	for mover: Dictionary in level.movers:
		var gap: float
		if mover.get("kind", "slide") == "rotate":
			var ends := barrier_ends(mover, elapsed)
			gap = p.distance_to(Geometry2D.get_closest_point_to_segment(p, ends[0], ends[1])) - float(mover.get("width", 9.0))
		else:
			gap = p.distance_to(mover_position(mover, elapsed)) - float(mover.radius)
		if gap <= radius:
			return {"obstacle_kind": "debris" if mover.get("kind") == "rotate" else "asteroid",
				"obstacle_id": "mover:%s:%s" % [mover.get("kind", "slide"), mover.position]}
	return {}

func _narrow_edge(p: Vector2, wall: Rect2, radius: float) -> bool:
	# Paired wall tips define a passage, unlike an isolated rectangle's corners.
	for other: Rect2 in level.walls:
		if other == wall:
			continue
		if wall.position.x < other.end.x and other.position.x < wall.end.x:
			var gap := other.position.y - wall.end.y
			if gap >= radius * 2.0 and gap <= 160.0 and absf(p.y - wall.end.y) <= radius + 3.0:
				return true
			gap = wall.position.y - other.end.y
			if gap >= radius * 2.0 and gap <= 160.0 and absf(p.y - wall.position.y) <= radius + 3.0:
				return true
		if wall.position.y < other.end.y and other.position.y < wall.end.y:
			var gap := other.position.x - wall.end.x
			if gap >= radius * 2.0 and gap <= 160.0 and absf(p.x - wall.end.x) <= radius + 3.0:
				return true
			gap = wall.position.x - other.end.x
			if gap >= radius * 2.0 and gap <= 160.0 and absf(p.x - wall.position.x) <= radius + 3.0:
				return true
	return false

func clearance(p: Vector2, radius: float, at_time: float, include_hazards := true) -> float:
	var bounds: Rect2 = level.bounds
	var gap := minf(minf(p.x - bounds.position.x, bounds.end.x - p.x),
		minf(p.y - bounds.position.y, bounds.end.y - p.y)) - radius
	for wall: Rect2 in level.walls:
		gap = minf(gap, rect_distance(p, wall) - radius)
	for circle: Dictionary in level.circles:
		gap = minf(gap, p.distance_to(circle.position) - float(circle.radius) - radius)
	for shutter: Dictionary in level.get("shutters", []):
		for panel: Rect2 in shutter_panels(shutter, at_time):
			gap = minf(gap, rect_distance(p, panel) - radius)
	for mover: Dictionary in level.movers:
		if mover.get("kind", "slide") == "rotate":
			var ends := barrier_ends(mover, at_time)
			gap = minf(gap, p.distance_to(Geometry2D.get_closest_point_to_segment(p, ends[0], ends[1]))
				- float(mover.get("width", 9.0)) - radius)
		else:
			var center := mover_position(mover, at_time)
			gap = minf(gap, p.distance_to(center) - float(mover.radius) - radius)
	if include_hazards:
		gap = minf(gap, FlightHazards.clearance(hazards, p, radius))
	return gap

static func rect_distance(p: Vector2, rect: Rect2) -> float:
	var q := (p - rect.get_center()).abs() - rect.size * 0.5
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0)

static func shutter_status(shutter: Dictionary, at_time: float) -> Dictionary:
	var cycle := fposmod(at_time + float(shutter.get("phase", 0.0)), float(shutter.period))
	var open_time := float(shutter.open_time)
	var travel := float(shutter.travel_time)
	var opening := 1.0
	var label := "OPEN"
	var remaining := open_time - cycle
	if cycle >= float(shutter.period) - travel:
		opening = (cycle - (float(shutter.period) - travel)) / travel
		label = "OPENING"
		remaining = float(shutter.period) - cycle
	elif cycle >= open_time:
		opening = clampf(1.0 - (cycle - open_time) / travel, 0.0, 1.0)
		label = "CLOSING" if opening > 0 else "CLOSED"
		remaining = float(shutter.period) - travel - cycle
	elif remaining <= float(shutter.warning):
		label = "WARNING"
	return {"opening": opening, "label": label, "remaining": maxf(0.0, remaining)}

static func shutter_panels(shutter: Dictionary, at_time: float) -> Array[Rect2]:
	var opening: float = shutter_status(shutter, at_time).opening
	var depth := float(shutter.gap) * 0.5 * (1.0 - opening)
	var panels: Array[Rect2] = []
	if depth <= 0.0:
		return panels
	var center: Vector2 = shutter.position
	var width := float(shutter.width)
	panels.append(Rect2(center - Vector2(width * 0.5, float(shutter.gap) * 0.5), Vector2(width, depth)))
	panels.append(Rect2(center + Vector2(-width * 0.5, float(shutter.gap) * 0.5 - depth), Vector2(width, depth)))
	return panels

static func mover_position(mover: Dictionary, at_time: float) -> Vector2:
	return mover.position + mover.get("travel", Vector2.ZERO) * sin(
		at_time * float(mover.get("speed", 1.0)) + float(mover.get("phase", 0.0)))

static func barrier_ends(mover: Dictionary, at_time: float) -> PackedVector2Array:
	var arm := Vector2.from_angle(at_time * float(mover.speed) + float(mover.get("phase", 0.0))) * float(mover.length) * 0.5
	return PackedVector2Array([mover.position - arm, mover.position + arm])

func collected_count() -> int:
	return stars_taken.count(true)

func medal() -> String:
	if state != State.COMPLETE or collected_count() < 3 or not level.has("medal_times"):
		return "NO MEDAL"
	for tier: String in ["gold", "silver", "bronze"]:
		if elapsed <= float(level.medal_times[tier]):
			return tier.to_upper()
	return "NO MEDAL"

func efficient_medal() -> bool:
	return fuel >= 90.0 and state == State.COMPLETE

func goals() -> Dictionary:
	return {"finish": state == State.COMPLETE,
		"stars": collected_count() == level.stars.size(),
		"time": elapsed <= float(level.par),
		"fuel": fuel >= 90.0 and cargo_delivered,
		"burns": thrust_activations <= int(level.get("burn_target", 3)),
		"coast": flow_awards.get("coast", false), "salvage": flow_awards.get("salvage", false),
		"smooth": flow_awards.get("smooth", false), "brake": flow_awards.get("brake", false)}

func goal_summary() -> String:
	var targets := goals()
	return "%s FINISH  /  %s STARS %d/%d  /  %s PAR %.0fs  /  %s FUEL 90%%  /  %s BURNS %d/%d" % [
		"+" if targets.finish else "-", "+" if targets.stars else "-", collected_count(), level.stars.size(),
		"+" if targets.time else "-", float(level.par), "+" if targets.fuel else "-",
		"+" if targets.burns else "-", thrust_activations, int(level.get("burn_target", 3))]

static func failure_advice(reason: String, impact_speed: float, near_speed_limited_dock := false) -> String:
	if near_speed_limited_dock and impact_speed > LANDING_SPEED and reason in ["HULL BREACH", "CARGO LOST"]:
		return "Whoah! Slow down there, cowboy!"
	match reason:
		"CARGO LOST": return "CARGO LOST / Take wider turns; slow before threading the tether."
		"OUT OF FUEL": return "OUT OF FUEL / Use shorter burns, then coast. Rotation is free."
		"THE STORM CAUGHT UP": return "STORM / Keep moving right; skip the bonus pocket if it costs time."
		_: return "HULL / Turn opposite your travel direction and counter-thrust earlier." if impact_speed >= 220.0 else "HULL / Aim through the opening; your nose is not your velocity."

func storm_front() -> float:
	return -600.0 + 250.0 * elapsed - 14400.0 * (1.0 - exp(-elapsed / 90.0))

func _add_endless_chunk() -> void:
	var x := _chunk * 640.0
	if not level.has("markers"):
		level.markers = []
		level.star_values = []
		level.safe_route = []
	if _chunk > 0 and _chunk % 2 == 0:
		var difficulty := minf(1.0, _chunk / 40.0)
		var opening := lerpf(340.0, 260.0, difficulty)
		var center := _rng.randf_range(340.0, 360.0) if _rng.randi() % 2 == 0 else _rng.randf_range(640.0, 660.0)
		var gate_x := x + 340.0
		if _endless_bag.is_empty():
			_endless_bag.assign([0, 1, 2, 3])
			for index in range(_endless_bag.size() - 1, 0, -1):
				var other := _rng.randi_range(0, index)
				var swap := _endless_bag[index]
				_endless_bag[index] = _endless_bag[other]
				_endless_bag[other] = swap
		var pattern: int = _endless_bag.pop_back()
		var mirrored := _rng.randf() < 0.5
		var names := ["SLALOM", "ROTATING BARS", "ASTEROID FIELD", "GRAVITY"]
		level.markers.append({"position": Vector2(x + 30, 500), "label": names[pattern],
			"variant": "LOW LINE" if mirrored else "HIGH LINE"})
		match pattern:
			0:
				level.walls.append(Rect2(gate_x, 0.0, 34.0, center - opening * 0.5))
				level.walls.append(Rect2(gate_x, center + opening * 0.5, 34.0, 1000.0 - center - opening * 0.5))
				level.safe_route.append(Vector2(x + 160, center))
				level.safe_route.append(Vector2(x + 410, center))
			1:
				var spacing := _rng.randf_range(230.0, 260.0)
				for y: float in [spacing, 1000.0 - spacing]:
					level.movers.append({"kind": "rotate", "position": Vector2(gate_x, y),
						"length": _rng.randf_range(240.0, 280.0), "width": 9.0,
						"speed": (0.7 + difficulty) * (-1.0 if mirrored else 1.0),
						"phase": _rng.randf_range(-PI, PI)})
			2:
				for offset: float in [0.0, 150.0, 300.0]:
					var y := 280.0 if offset == 150 else 720.0
					level.circles.append({"position": Vector2(x + 180 + offset, 1000.0 - y if mirrored else y),
						"radius": _rng.randf_range(55, 85)})
			3:
				var y := 820.0 if mirrored else 180.0
				level.circles.append({"position": Vector2(gate_x, y), "radius": 65.0})
				level.gravity.append({"position": Vector2(gate_x, y), "range": 290.0, "strength": 900000.0})
		var bonus_y := 770.0 if mirrored else 230.0
		level.stars.append(Vector2(x + 100, bonus_y))
		level.star_values.append(600.0)
		stars_taken.append(false)
		level.markers.append({"position": Vector2(x + 100, bonus_y), "label": "RISK / 600  -  REJOIN CENTER"})
		level.stars.append(Vector2(x + 500, 500))
		level.star_values.append(200.0)
		stars_taken.append(false)
		level.safe_route.append(Vector2(x + 580, 500))
	else:
		level.markers.append({"position": Vector2(x + 80, 500), "label": "", "recovery": true})
		level.safe_route.append(Vector2(x + 320, 500))
	_chunk += 1
	level.bounds.size.x = maxf(level.bounds.size.x, _chunk * 640.0 + 2000.0)

func _trim_endless() -> void:
	var behind := position.x - 1800.0
	level.walls = level.walls.filter(func(w: Rect2) -> bool: return w.end.x > behind)
	level.movers = level.movers.filter(func(m: Dictionary) -> bool: return m.position.x > behind)
	level.circles = level.circles.filter(func(c: Dictionary) -> bool: return c.position.x + c.radius > behind)
	level.gravity = level.gravity.filter(func(g: Dictionary) -> bool: return g.position.x + g.range > behind)
	level.markers = level.markers.filter(func(m: Dictionary) -> bool: return m.position.x > behind)
	level.safe_route = level.safe_route.filter(func(p: Vector2) -> bool: return p.x > behind)
	while not level.stars.is_empty() and level.stars[0].x < behind:
		level.stars.pop_front()
		stars_taken.pop_front()
		level.star_values.pop_front()
