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
const MAX_BANK := deg_to_rad(24.0)
const DECK_HEIGHT := 5.5
const COCKPIT_HEIGHT := 9.0
const BOOSTER_HEIGHT := 2.0
# Turning jets sit ahead of the front wheels so they lever the nose around the car's center.
const TURN_JET_AHEAD := 15.0
const ROCK_LIGHT := Vector2(-0.6, -0.8)

static var _rocks: Dictionary = {}

# Orthographic projection of a plane rolled about the car's forward axis.
static func roadster_plane(p: Vector2, heading: float, s: float, bank: float, height: float) -> Transform2D:
	var forward := Vector2.from_angle(heading) * s
	var side := forward.orthogonal()
	return Transform2D(forward, side * cos(bank), p - side * (sin(bank) * height))

# Colors: ink, line, body, accent. State: turn, bank, brake, hazard, beams, time, alpha.
static func roadster(canvas: CanvasItem, p: Vector2, heading: float, s: float,
		colors: Dictionary, state: Dictionary = {}) -> void:
	var alpha := float(state.get("alpha", 1.0))
	var turn := int(state.get("turn", 0))
	var bank := float(state.get("bank", 0.0))
	var roll := minf(absf(bank) / MAX_BANK, 1.0)
	var time := float(state.get("time", 0.0))
	var line := Color(colors.line, alpha)
	var body := Color(colors.body, alpha)
	var chassis := roadster_plane(p, heading, s, bank, 0.0)
	var deck := roadster_plane(p, heading, s, bank, DECK_HEIGHT)
	var cockpit := roadster_plane(p, heading, s, bank, COCKPIT_HEIGHT)
	var boosters := roadster_plane(p, heading, s, bank, BOOSTER_HEIGHT)
	if state.get("beams", false):
		for y: float in [4.6, -4.6]:
			var lamp := deck * Vector2(16.6, y)
			canvas.draw_polygon(PackedVector2Array([lamp, deck * Vector2(78, y * 4.2),
				deck * Vector2(78, y * 0.2)]), PackedColorArray([
				Color(colors.line, alpha * 0.045), Color(colors.line, 0.0), Color(colors.line, 0.0)]))
	for i in range(WHEELS.size()):
		# The car's local positive Y points left, so local steering reverses the world sign.
		var steer := -turn * 0.42 if i < 2 else 0.0
		_draw_wheel(canvas, chassis * Transform2D(steer, WHEELS[i]), s, colors, alpha)
	if absf(bank) > 0.015:
		# The outer flank comes into view as the deck rolls toward the inside wheel.
		var sill := PackedVector2Array()
		var panel := PackedVector2Array()
		var shading := PackedColorArray()
		var side := signf(bank)
		var upper := Color(colors.ink.lerp(colors.body, 0.45 * roll), alpha)
		var lower := Color(colors.ink.lerp(colors.body, 0.15 * roll), alpha)
		for v: Vector2 in BODY:
			var edge := Vector2(v.x, v.y * side)
			sill.append(chassis * edge)
			panel.append(deck * edge)
			shading.append(upper)
		for i in range(sill.size() - 1, -1, -1):
			panel.append(sill[i])
			shading.append(lower)
		canvas.draw_polygon(panel, shading)
		canvas.draw_polyline(sill, Color(colors.body, alpha * roll * 0.55), 0.8 * s, true)
	var hull := PackedVector2Array()
	for v: Vector2 in BODY:
		hull.append(deck * v)
	for i in range(BODY.size() - 2, 0, -1):
		hull.append(deck * Vector2(BODY[i].x, -BODY[i].y))
	canvas.draw_colored_polygon(hull, Color(colors.ink, alpha))
	hull.append(hull[0])
	canvas.draw_polyline(hull, Color(colors.body, alpha * 0.07), 7.0 * s, true)
	canvas.draw_polyline(hull, line, 1.25 * s, true)
	var cabin := PackedVector2Array()
	for v: Vector2 in COCKPIT:
		cabin.append(cockpit * v)
	if absf(bank) > 0.015:
		# Only the outer half of the sloping windshield is visible from above.
		var corner := 0 if bank > 0.0 else 2
		# Convex facets avoid thin-polygon triangulation at large world coordinates.
		for edge in range(corner, corner + 2):
			var glass := PackedVector2Array([cabin[edge], cabin[edge + 1],
				deck * COCKPIT[edge + 1], deck * COCKPIT[edge]])
			canvas.draw_primitive(glass, PackedColorArray([Color(colors.body, alpha * roll * 0.26)]),
				PackedVector2Array())
	canvas.draw_colored_polygon(cabin, Color(colors.body, alpha * 0.1))
	canvas.draw_polyline(PackedVector2Array([cabin[0], cabin[1], cabin[2], cabin[3], cabin[4]]), body, 1.1 * s, true)
	canvas.draw_polyline(PackedVector2Array([cabin[4], cabin[5], cabin[6], cabin[7], cabin[0]]),
		Color(colors.body, alpha * 0.4), 0.7 * s, true)
	canvas.draw_line(deck * Vector2(11.0, 0), deck * Vector2(16.2, 0), Color(colors.body, alpha * 0.35), 0.7 * s, true)
	canvas.draw_line(deck * Vector2(-15.2, 6.8), deck * Vector2(-15.2, -6.8), Color(colors.body, alpha * 0.8), 1.2 * s, true)
	canvas.draw_line(cockpit * Vector2(-4.5, 0), cockpit * Vector2(4.5, 0), body, 1.6 * s, true)
	# Starman keeps his elbow on the door. Obviously.
	canvas.draw_circle(cockpit * Vector2(0.3, 2.7), 2.0 * s, line)
	canvas.draw_line(cockpit * Vector2(0.6, 4.4), deck * Vector2(2.6, 7.2), line, 0.9 * s, true)
	for y: float in NOZZLES:
		canvas.draw_polyline(PackedVector2Array([boosters * Vector2(-17.2, y - 1.5), boosters * Vector2(-20.2, y - 2.1),
			boosters * Vector2(-20.2, y + 2.1), boosters * Vector2(-17.2, y + 1.5)]), body, 0.9 * s, true)
	for y: float in [4.6, -4.6]:
		canvas.draw_circle(deck * Vector2(16.2, y), 1.0 * s, line)
	var braking: bool = state.get("brake", false)
	for y: float in [1.0, -1.0]:
		var a := deck * Vector2(-17.3, y * 6.0)
		var b := deck * Vector2(-17.5, y * 7.6)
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
					var lamp := deck * corner
					canvas.draw_circle(lamp, 4.5 * s, Color(colors.body, alpha * 0.18))
					canvas.draw_circle(lamp, 1.7 * s, line)

static func wheel(canvas: CanvasItem, p: Vector2, heading: float, s: float, colors: Dictionary, alpha := 1.0) -> void:
	_draw_wheel(canvas, roadster_plane(p, heading, s, 0.0, 0.0), s, colors, alpha)

static func _draw_wheel(canvas: CanvasItem, pose: Transform2D, s: float, colors: Dictionary, alpha: float) -> void:
	var quad := PackedVector2Array([pose * Vector2(3.3, 1.7), pose * Vector2(3.3, -1.7),
		pose * Vector2(-3.3, -1.7), pose * Vector2(-3.3, 1.7)])
	canvas.draw_colored_polygon(quad, Color(colors.ink, alpha))
	quad.append(quad[0])
	canvas.draw_polyline(quad, Color(colors.body, alpha), 0.9 * s, true)

# Rear wheel contact points in world space, for skid marks.
static func rear_wheels(p: Vector2, heading: float, s := 1.0, bank := 0.0) -> PackedVector2Array:
	var chassis := roadster_plane(p, heading, s, bank, 0.0)
	return PackedVector2Array([chassis * WHEELS[2], chassis * WHEELS[3]])

static func nozzles(p: Vector2, heading: float, s := 1.0, bank := 0.0) -> PackedVector2Array:
	var boosters := roadster_plane(p, heading, s, bank, BOOSTER_HEIGHT)
	return PackedVector2Array([boosters * Vector2(-20.2, NOZZLES[0]), boosters * Vector2(-20.2, NOZZLES[1])])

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
		key: int, time: float, relief := Vector2.ZERO) -> void:
	var rock := _rock(key)
	var turn := Transform2D(time * float(rock.spin), p)
	var face_radius := radius * 0.89 - relief.length()
	var face_transform := Transform2D(turn.get_rotation(), p + ROCK_LIGHT * (0.056 * radius) + relief)
	var polygon := PackedVector2Array()
	var bevel := PackedColorArray()
	var face := PackedVector2Array()
	for v: Vector2 in rock.outline:
		var edge := turn * (v * radius)
		polygon.append(edge)
		face.append(face_transform * (v * face_radius))
		var facing := (edge - p).normalized().dot(ROCK_LIGHT)
		bevel.append(colors.ink.lerp(colors.accent, 0.06 + 0.23 * maxf(0.0, facing)))
	canvas.draw_polygon(polygon, bevel)
	canvas.draw_colored_polygon(face, colors.ink)
	var outline := polygon.duplicate()
	outline.append(polygon[0])
	canvas.draw_polyline(outline, Color(colors.accent, 0.08), 12, true)
	for crack: PackedVector2Array in rock.cracks:
		var points := PackedVector2Array()
		for v: Vector2 in crack:
			points.append(face_transform * (v * face_radius))
		canvas.draw_polyline(points, Color(colors.accent, 0.3), 1, true)
	# Light catches the inner rim farthest from the source as the craters tumble.
	var light_angle := ROCK_LIGHT.angle()
	for crater: Vector3 in rock.craters:
		var c := face_transform * (Vector2(crater.x, crater.y) * face_radius)
		var rim := crater.z * face_radius
		canvas.draw_arc(c, rim, light_angle - PI * 0.45, light_angle + PI * 0.45,
			12, Color(colors.accent, 0.17), 1.0, true)
		canvas.draw_arc(c, rim, light_angle + PI * 0.55, light_angle + PI * 1.45,
			12, Color(colors.accent, 0.42), 1.1, true)
	# Fixed light from the upper left: hatch the shadowed limb.
	for i in range(4):
		var inset := radius * (0.86 - i * 0.07)
		canvas.draw_arc(p, inset, 0.15 + i * 0.09, 1.45 - i * 0.09, 14, Color(colors.accent, 0.16 - i * 0.03), 1, true)
	canvas.draw_polyline(outline, Color(colors.accent, 0.85), 1.6, true)

static func girder(canvas: CanvasItem, rect: Rect2, colors: Dictionary, relief := Vector2.ZERO) -> void:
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
	if not relief.is_zero_approx() and thickness >= 10.0:
		var inset := rect.grow(-minf(5.0, thickness * 0.2))
		inset.position += relief
		canvas.draw_rect(inset, Color(colors.accent, 0.2), false, 1.0)
	canvas.draw_rect(rect, Color(colors.accent, 0.75), false, 1.6)
	if thickness >= 16.0:
		canvas.draw_rect(rect.grow(-3), Color(colors.accent, 0.22), false, 1)
