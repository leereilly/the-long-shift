class_name FlightHazards
extends RefCounted

const INTRODUCTIONS := {"asteroid": 3, "debris": 6, "patrol": 9, "rival": 12, "interceptor": 15}
const LABELS := {"asteroid": "DRIFTING ASTEROIDS", "debris": "TUMBLING DEBRIS",
	"patrol": "PATROL DRONES", "rival": "SALVAGE RIVAL", "interceptor": "INTERCEPTOR"}
const SPEEDS := {"asteroid": 55.0, "debris": 38.0, "patrol": 65.0, "rival": 45.0, "interceptor": 190.0}
const ENCOUNTERS := {
	3: ["asteroid"], 4: ["asteroid"], 5: ["asteroid"], 6: ["asteroid", "debris"],
	7: ["asteroid", "debris"], 8: ["debris"], 9: ["patrol"], 10: ["asteroid", "patrol"],
	11: ["asteroid", "patrol"], 12: ["patrol", "rival"], 13: [], 14: ["asteroid", "debris"],
	15: ["asteroid", "interceptor"], 16: ["debris", "patrol"], 17: ["asteroid", "debris", "patrol"],
	18: ["asteroid", "patrol", "interceptor"], 19: ["debris", "interceptor"],
	20: ["asteroid", "debris", "patrol", "rival", "interceptor"]}
static var _campaign_layouts: Dictionary = {}

static func populate(level: Dictionary, number: int) -> void:
	if not _campaign_layouts.has(number):
		var layout: Array[Dictionary] = []
		for kind: String in INTRODUCTIONS:
			if kind not in ENCOUNTERS.get(number, []):
				continue
			# Introductions cross open space; recurring encounters leave authored routes clear.
			var crossing := number == int(INTRODUCTIONS[kind]) and kind != "rival"
			var lane := _find_lane(level, layout, kind, crossing)
			if lane.size == Vector2.ZERO and crossing:
				lane = _find_lane(level, layout, kind, false)
			if lane.size == Vector2.ZERO:
				push_error("No safe campaign hazard lane for flight %d / %s" % [number, kind])
				continue
			layout.append({"kind": kind, "lane": lane, "radius": 22.0 if kind == "asteroid" else 18.0,
				"speed": SPEEDS[kind], "phase": 120.0 if kind == "asteroid" else float(layout.size()) * 17.0})
		_campaign_layouts[number] = layout
	level.hazards = _campaign_layouts[number].duplicate(true)
	for kind: String in INTRODUCTIONS:
		if number == int(INTRODUCTIONS[kind]):
			level.hazard_lesson = "%s / %s" % [LABELS[kind], _lesson(kind)]
			level.hint = level.hazard_lesson + "\n" + level.hint
	if number == 18:
		level.hazard_lesson = "STAGED TRAFFIC / Gravity, crossing, then a locked charge."
		level.hint = level.hazard_lesson + "\n" + level.hint

static func _lesson(kind: String) -> String:
	match kind:
		"asteroid": return "Watch the drift lanes. Coast past moving rocks."
		"debris": return "Give tumbling wreckage and your tether room."
		"patrol": return "Drones repeat a fixed patrol. Watch, then commit."
		"rival": return "Optional salvage restores 8% fuel. Your stars stay safe."
		_: return "Dashed aim line: dodge before the locked charge."

static func _find_lane(level: Dictionary, placed: Array[Dictionary], kind: String, crossing: bool) -> Rect2:
	var bounds: Rect2 = level.bounds
	var best := Rect2()
	var best_score := INF
	var fraction := float(placed.size() + 1) / 6.0
	var desired: Vector2 = level.start.lerp(level.exit, fraction)
	for x in range(550, int(bounds.end.x) - 300, 180):
		for y in range(150, int(bounds.end.y) - 100, 140):
			var center := Vector2(x, y)
			var size := Vector2(60, 240) if crossing and kind == "asteroid" else Vector2(160, 80)
			var lane := Rect2(center - size * 0.5, size)
			var area := lane.grow(45)
			var route_gap := _route_gap(center, level.start, level.route)
			if not bounds.encloses(area):
				continue
			if not crossing and (route_gap < 220 or _route_gap(center, level.start, level.star_route) < 200):
				continue
			if crossing and route_gap > 100:
				continue
			if center.distance_to(level.start) < 400 or center.distance_to(level.exit) < 280:
				continue
			var blocked := false
			for other: Dictionary in placed:
				if area.intersects(other.lane.grow(65)):
					blocked = true
			for wall: Rect2 in level.walls:
				if area.intersects(wall):
					blocked = true
			for circle: Dictionary in level.circles:
				var closest := Vector2(clampf(circle.position.x, area.position.x, area.end.x),
					clampf(circle.position.y, area.position.y, area.end.y))
				if closest.distance_to(circle.position) < float(circle.radius):
					blocked = true
			for mover: Dictionary in level.movers:
				var extent: Vector2
				if mover.get("kind") == "rotate":
					extent = Vector2.ONE * (float(mover.length) * 0.5 + 12)
				else:
					extent = mover.get("travel", Vector2.ZERO).abs() + Vector2.ONE * float(mover.radius)
				if area.intersects(Rect2(mover.position - extent, extent * 2)):
					blocked = true
			for pad: Vector2 in level.checkpoints:
				if area.grow(90).has_point(pad):
					blocked = true
			if level.has("cargo") and (area.grow(100).has_point(level.cargo) or area.grow(100).has_point(level.delivery)):
				blocked = true
			if blocked:
				continue
			if route_gap > 480:
				continue
			var score := center.distance_squared_to(desired)
			if score < best_score:
				best = lane
				best_score = score
	return best

static func _route_gap(point: Vector2, start: Vector2, route: Array) -> float:
	var gap := INF
	var previous := start
	for target: Vector2 in route:
		gap = minf(gap, point.distance_to(Geometry2D.get_closest_point_to_segment(point, previous, target)))
		previous = target
	return gap

static func reset(configurations: Array) -> Array[Dictionary]:
	var actors: Array[Dictionary] = []
	for config: Dictionary in configurations:
		var actor := config.duplicate(true)
		var lane: Rect2 = actor.lane
		actor.time = 0.0
		actor.state = "idle"
		actor.timer = 0.0
		actor.position = Vector2(lane.position.x, lane.get_center().y)
		if actor.kind in ["asteroid", "debris", "patrol"]:
			actor.position = _periodic_position(actor)
		actor.previous = actor.position
		actor.target = actor.position
		actor.bonus_position = Vector2(lane.end.x, lane.get_center().y)
		actor.bonus_owner = ""
		actors.append(actor)
	return actors

static func step(actors: Array[Dictionary], dt: float, player: Vector2) -> void:
	for actor: Dictionary in actors:
		actor.previous = actor.position
		actor.time += dt
		match actor.kind:
			"asteroid", "debris", "patrol":
				actor.position = _periodic_position(actor)
			"rival":
				if actor.state == "idle" and player.distance_to(actor.position) < 420:
					actor.state = "waiting"
					actor.timer = 2.5
				elif actor.state == "waiting":
					actor.timer -= dt
					if actor.timer <= 0:
						actor.state = "racing"
				elif actor.state == "racing":
					actor.position = actor.position.move_toward(actor.bonus_position, actor.speed * dt)
			"interceptor":
				_step_interceptor(actor, dt, player)

static func _periodic_position(actor: Dictionary) -> Vector2:
	var lane: Rect2 = actor.lane
	if actor.kind != "patrol":
		var position := Vector2(lane.position.x + pingpong(actor.time * actor.speed + actor.phase, lane.size.x),
			lane.get_center().y)
		if actor.kind == "asteroid":
			position = Vector2(lane.get_center().x,
				lane.position.y + pingpong(actor.time * actor.speed + actor.phase, lane.size.y))
		if actor.kind == "debris":
			position.y += sin(actor.time * 0.7 + actor.phase) * lane.size.y * 0.35
		return position
	var travel := fposmod(actor.time * actor.speed + actor.phase, 2.0 * (lane.size.x + lane.size.y))
	var corners := [lane.position, Vector2(lane.end.x, lane.position.y), lane.end,
		Vector2(lane.position.x, lane.end.y), lane.position]
	for i in range(4):
		var length: float = corners[i].distance_to(corners[i + 1])
		if travel <= length:
			return corners[i].lerp(corners[i + 1], travel / length)
		travel -= length
	return lane.position

static func _step_interceptor(actor: Dictionary, dt: float, player: Vector2) -> void:
	match actor.state:
		"idle":
			if player.distance_to(actor.position) < 420:
				var lane: Rect2 = actor.get("arena", actor.lane)
				actor.target = Vector2(clampf(player.x, lane.position.x, lane.end.x),
					clampf(player.y, lane.position.y, lane.end.y))
				actor.state = "warning"
				actor.timer = 1.2
		"warning":
			actor.timer -= dt
			if actor.timer <= 0:
				actor.state = "charge"
		"charge":
			actor.position = actor.position.move_toward(actor.target, actor.speed * dt)
			if actor.position == actor.target:
				actor.state = "cooldown"
				actor.timer = 2.0
		"cooldown":
			actor.timer -= dt
			if actor.timer <= 0:
				actor.state = "idle"

static func resolve_salvage(actors: Array[Dictionary], player: Vector2) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for actor: Dictionary in actors:
		if actor.kind != "rival" or not actor.bonus_owner.is_empty():
			continue
		if player.distance_to(actor.bonus_position) < 27:
			actor.bonus_owner = "player"
			events.append({"type": "salvage", "position": actor.bonus_position, "points": 400.0})
		elif actor.position == actor.bonus_position:
			actor.bonus_owner = "rival"
			events.append({"type": "salvage_lost", "position": actor.bonus_position})
	return events

static func clearance(actors: Array[Dictionary], point: Vector2, radius: float) -> float:
	var gap := INF
	for actor: Dictionary in actors:
		gap = minf(gap, point.distance_to(actor.position) - float(actor.radius) - radius)
	return gap

static func swept_collision(actors: Array[Dictionary], from: Vector2, to: Vector2, radius: float,
		start := 0.0, end := 1.0) -> bool:
	return swept_contact(actors, from, to, radius, start, end) >= 0

static func swept_contact(actors: Array[Dictionary], from: Vector2, to: Vector2, radius: float,
		start := 0.0, end := 1.0) -> int:
	# Relative motion catches a fast hazard crossing even a stationary rocket or crate.
	for i in range(actors.size()):
		var actor: Dictionary = actors[i]
		var relative_from: Vector2 = from - actor.previous.lerp(actor.position, start)
		var relative_to: Vector2 = to - actor.previous.lerp(actor.position, end)
		var closest := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, relative_from, relative_to)
		if closest.length() <= radius + float(actor.radius):
			return i
	return -1
