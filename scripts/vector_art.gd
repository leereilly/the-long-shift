class_name VectorArt
extends RefCounted

# Procedural vector artwork. Decorative only: collision shapes live in FlightWorld.

const BODY := [Vector2(18, 0), Vector2(17.4, 3.6), Vector2(15, 6.6), Vector2(10, 8.2), Vector2(4, 7.6),
	Vector2(-3, 7.6), Vector2(-9, 8.6), Vector2(-14.5, 8.4), Vector2(-17, 6.2), Vector2(-17.6, 0)]
const COCKPIT := [Vector2(5.5, 5.6), Vector2(8.2, 3.2), Vector2(9, 0), Vector2(8.2, -3.2), Vector2(5.5, -5.6),
	Vector2(-6, -5.4), Vector2(-7, 0), Vector2(-6, 5.4)]
const WHEELS := [Vector2(10.5, 9.0), Vector2(10.5, -9.0), Vector2(-11, 9.5), Vector2(-11, -9.5)]
const NOZZLES := [3.7, -3.7]
# The drawn car is larger than its collision circle (FlightWorld.RADIUS) so it reads from across a room.
const CAR_SCALE := 1.45

static var _rocks: Dictionary = {}

# Colors: ink, line, body, accent. State: turn, brake, hazard, beams, time, alpha.
static func roadster(canvas: CanvasItem, p: Vector2, heading: float, s: float,
		colors: Dictionary, state: Dictionary = {}) -> void:
	var forward := Vector2.from_angle(heading)
	var side := forward.orthogonal()
	var alpha := float(state.get("alpha", 1.0))
	var turn := int(state.get("turn", 0))
	var time := float(state.get("time", 0.0))
	var line := Color(colors.line, alpha)
	var body := Color(colors.body, alpha)
	var at := func(v: Vector2) -> Vector2: return p + (forward * v.x + side * v.y) * s
	if state.get("beams", false):
		for y: float in [4.6, -4.6]:
			var lamp: Vector2 = at.call(Vector2(16.6, y))
			canvas.draw_colored_polygon(PackedVector2Array([lamp, at.call(Vector2(78, y * 4.2)),
				at.call(Vector2(78, y * 0.2))]), Color(colors.line, alpha * 0.045))
	for i in range(WHEELS.size()):
		var steer := heading + (turn * 0.42 if i < 2 else 0.0)
		wheel(canvas, at.call(WHEELS[i]), steer, s, colors, alpha)
	var hull := PackedVector2Array()
	for v: Vector2 in BODY:
		hull.append(at.call(v))
	for i in range(BODY.size() - 2, 0, -1):
		hull.append(at.call(Vector2(BODY[i].x, -BODY[i].y)))
	canvas.draw_colored_polygon(hull, Color(colors.ink, alpha))
	hull.append(hull[0])
	canvas.draw_polyline(hull, Color(colors.body, alpha * 0.07), 7.0 * s, true)
	canvas.draw_polyline(hull, line, 1.25 * s, true)
	var cabin := PackedVector2Array()
	for v: Vector2 in COCKPIT:
		cabin.append(at.call(v))
	canvas.draw_colored_polygon(cabin, Color(colors.body, alpha * 0.1))
	canvas.draw_polyline(PackedVector2Array([cabin[0], cabin[1], cabin[2], cabin[3], cabin[4]]), body, 1.1 * s, true)
	canvas.draw_polyline(PackedVector2Array([cabin[4], cabin[5], cabin[6], cabin[7], cabin[0]]),
		Color(colors.body, alpha * 0.4), 0.7 * s, true)
	canvas.draw_line(at.call(Vector2(11.0, 0)), at.call(Vector2(16.2, 0)), Color(colors.body, alpha * 0.35), 0.7 * s, true)
	canvas.draw_line(at.call(Vector2(-15.2, 6.8)), at.call(Vector2(-15.2, -6.8)), Color(colors.body, alpha * 0.8), 1.2 * s, true)
	canvas.draw_line(at.call(Vector2(-4.5, 0)), at.call(Vector2(4.5, 0)), body, 1.6 * s, true)
	# Starman keeps his elbow on the door. Obviously.
	canvas.draw_circle(at.call(Vector2(0.3, 2.7)), 2.0 * s, line)
	canvas.draw_line(at.call(Vector2(0.6, 4.4)), at.call(Vector2(2.6, 7.2)), line, 0.9 * s, true)
	for y: float in NOZZLES:
		canvas.draw_polyline(PackedVector2Array([at.call(Vector2(-17.2, y - 1.5)), at.call(Vector2(-20.2, y - 2.1)),
			at.call(Vector2(-20.2, y + 2.1)), at.call(Vector2(-17.2, y + 1.5))]), body, 0.9 * s, true)
	for y: float in [4.6, -4.6]:
		canvas.draw_circle(at.call(Vector2(16.2, y)), 1.0 * s, line)
	var braking: bool = state.get("brake", false)
	for y: float in [1.0, -1.0]:
		var a: Vector2 = at.call(Vector2(-17.3, y * 6.0))
		var b: Vector2 = at.call(Vector2(-17.5, y * 7.6))
		if braking:
			canvas.draw_line(a, b, Color(colors.accent, alpha * 0.25), 7.0 * s, true)
		canvas.draw_line(a, b, Color(colors.line if braking else colors.accent, alpha * (1.0 if braking else 0.7)),
			(2.6 if braking else 1.6) * s, true)
	var blink := fmod(time, 0.36) < 0.2
	var hazard: bool = state.get("hazard", false)
	if blink and (turn != 0 or hazard):
		for y: float in [1.0, -1.0]:
			if hazard or y == -float(turn):
				for corner: Vector2 in [Vector2(14.6, 7.1 * y), Vector2(-15.6, 8.3 * y)]:
					var lamp: Vector2 = at.call(corner)
					canvas.draw_circle(lamp, 4.5 * s, Color(colors.body, alpha * 0.18))
					canvas.draw_circle(lamp, 1.7 * s, line)

static func wheel(canvas: CanvasItem, p: Vector2, heading: float, s: float, colors: Dictionary, alpha := 1.0) -> void:
	var f := Vector2.from_angle(heading) * 3.3 * s
	var w := f.orthogonal().normalized() * 1.7 * s
	var quad := PackedVector2Array([p + f + w, p + f - w, p - f - w, p - f + w])
	canvas.draw_colored_polygon(quad, Color(colors.ink, alpha))
	quad.append(quad[0])
	canvas.draw_polyline(quad, Color(colors.body, alpha), 0.9 * s, true)

# Rear wheel contact points in world space, for skid marks.
static func rear_wheels(p: Vector2, heading: float, s := 1.0) -> PackedVector2Array:
	var forward := Vector2.from_angle(heading)
	var side := forward.orthogonal()
	return PackedVector2Array([p + (forward * WHEELS[2].x + side * WHEELS[2].y) * s,
		p + (forward * WHEELS[3].x + side * WHEELS[3].y) * s])

static func nozzles(p: Vector2, heading: float, s := 1.0) -> PackedVector2Array:
	var forward := Vector2.from_angle(heading)
	var side := forward.orthogonal()
	return PackedVector2Array([p + (-forward * 20.2 + side * NOZZLES[0]) * s,
		p + (-forward * 20.2 + side * NOZZLES[1]) * s])

static func _rock(key: int) -> Dictionary:
	if _rocks.has(key):
		return _rocks[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = key * 7919 + 17
	var count := rng.randi_range(13, 18)
	var outline := PackedVector2Array()
	var radii: Array[float] = []
	for i in range(count):
		radii.append(rng.randf_range(0.9, 1.0))
	# A couple of flat facets keep each silhouette distinct without leaving the lethal circle.
	for facet in range(2):
		var start := rng.randi_range(0, count - 1)
		radii[start] = 0.88
		radii[(start + 1) % count] = 0.9
	for i in range(count):
		var angle := (i + rng.randf_range(-0.22, 0.22)) * TAU / count
		outline.append(Vector2.from_angle(angle) * radii[i])
	var craters: Array[Vector3] = []
	for i in range(rng.randi_range(2, 4)):
		var c := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.15, 0.55)
		craters.append(Vector3(c.x, c.y, rng.randf_range(0.1, 0.22)))
	var cracks: Array[PackedVector2Array] = []
	for i in range(rng.randi_range(2, 3)):
		var start := outline[rng.randi_range(0, count - 1)]
		var bend := start * rng.randf_range(0.45, 0.7) + Vector2.from_angle(rng.randf() * TAU) * 0.12
		cracks.append(PackedVector2Array([start, bend, bend * rng.randf_range(0.3, 0.6)
			+ Vector2.from_angle(rng.randf() * TAU) * 0.15]))
	_rocks[key] = {"outline": outline, "craters": craters, "cracks": cracks,
		"spin": rng.randf_range(0.04, 0.16) * (1.0 if rng.randf() < 0.5 else -1.0)}
	return _rocks[key]

static func asteroid(canvas: CanvasItem, p: Vector2, radius: float, colors: Dictionary,
		key: int, time: float) -> void:
	var rock := _rock(key)
	var turn := Transform2D(time * float(rock.spin), p)
	var polygon := PackedVector2Array()
	for v: Vector2 in rock.outline:
		polygon.append(turn * (v * radius))
	canvas.draw_colored_polygon(polygon, colors.ink)
	var outline := polygon.duplicate()
	outline.append(polygon[0])
	canvas.draw_polyline(outline, Color(colors.accent, 0.08), 12, true)
	for crack: PackedVector2Array in rock.cracks:
		var points := PackedVector2Array()
		for v: Vector2 in crack:
			points.append(turn * (v * radius))
		canvas.draw_polyline(points, Color(colors.accent, 0.3), 1, true)
	for crater: Vector3 in rock.craters:
		var c: Vector2 = turn * (Vector2(crater.x, crater.y) * radius)
		var facing := time * float(rock.spin) + 0.8
		canvas.draw_arc(c, crater.z * radius, facing, facing + PI * 0.9, 12, Color(colors.accent, 0.42), 1.1, true)
		canvas.draw_arc(c, crater.z * radius * 0.55, facing + PI, facing + PI * 1.7, 8, Color(colors.accent, 0.2), 1, true)
	# Fixed light from the upper left: hatch the shadowed limb.
	for i in range(4):
		var inset := radius * (0.86 - i * 0.07)
		canvas.draw_arc(p, inset, 0.15 + i * 0.09, 1.45 - i * 0.09, 14, Color(colors.accent, 0.16 - i * 0.03), 1, true)
	canvas.draw_polyline(outline, Color(colors.accent, 0.85), 1.6, true)
	# The honest hitbox.
	canvas.draw_arc(p, radius, 0, TAU, maxi(24, int(radius * 0.6)), Color(colors.accent, 0.13), 1, true)

static func girder(canvas: CanvasItem, rect: Rect2, colors: Dictionary) -> void:
	canvas.draw_rect(rect, colors.ink)
	canvas.draw_rect(rect, Color(colors.accent, 0.08), false, 14)
	var vertical := rect.size.y >= rect.size.x
	var thickness := minf(rect.size.x, rect.size.y)
	var length := maxf(rect.size.x, rect.size.y)
	if thickness >= 10.0:
		var cells := maxi(1, roundi(length / clampf(thickness, 26.0, 90.0)))
		var step := length / cells
		var brace := Color(colors.accent, 0.3)
		for i in range(cells):
			var cell := Rect2(rect.position + (Vector2(0, i * step) if vertical else Vector2(i * step, 0)),
				Vector2(thickness, step) if vertical else Vector2(step, thickness)).grow(-3)
			if cell.size.x <= 2.0 or cell.size.y <= 2.0:
				continue
			canvas.draw_line(cell.position, cell.end, brace, 1, true)
			canvas.draw_line(Vector2(cell.end.x, cell.position.y), Vector2(cell.position.x, cell.end.y), brace, 1, true)
			if i > 0:
				if vertical:
					canvas.draw_line(Vector2(rect.position.x, cell.position.y - 3), Vector2(rect.end.x, cell.position.y - 3),
						Color(colors.accent, 0.5), 1.2, true)
				else:
					canvas.draw_line(Vector2(cell.position.x - 3, rect.position.y), Vector2(cell.position.x - 3, rect.end.y),
						Color(colors.accent, 0.5), 1.2, true)
			canvas.draw_circle(cell.get_center(), 1.6, Color(colors.line, 0.7))
	canvas.draw_rect(rect, Color(colors.accent, 0.75), false, 1.6)
	if thickness >= 16.0:
		canvas.draw_rect(rect.grow(-3), Color(colors.accent, 0.22), false, 1)
