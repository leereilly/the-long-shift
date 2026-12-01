class_name FlightDepth
extends RefCounted

const OPTIONS := {
	"thrust_recoil": ["THRUST RECOIL", "A small, eased camera kick at ignition. Reduced Motion disables it."],
	"turn_lean": ["CAMERA TURN LEAN", "Half a degree of camera roll while steering. The HUD stays upright. Reduced Motion disables it."],
	"extruded_girders": ["EXTRUDED GIRDERS", "Dim back edges give walls and shutters thickness. Bright front edges remain the collision boundary."],
	"obstacle_relief": ["OBSTACLE RELIEF", "Camera-relative bevels and inset faces. Collision outlines never move. Reduced Motion keeps relief static."],
	"distant_structures": ["DISTANT STRUCTURES", "Faint parallax station scaffolding behind the course. Static with Reduced Motion; hidden in High Contrast."],
	"space_haze": ["LAYERED SPACE HAZE", "Soft dust clouds between the star layers. Static with Reduced Motion; hidden in High Contrast."]
}
const MAX_ROLL := PI / 360.0
const RECOIL_PIXELS := 3.5
var recoil := Vector2.ZERO
var roll := 0.0

static func defaults() -> Dictionary:
	var values := {}
	for key: String in OPTIONS:
		values[key] = true
	return values

func reset() -> void:
	recoil = Vector2.ZERO
	roll = 0.0

func apply_settings(settings: Dictionary) -> void:
	if settings.get("reduced_motion", false) or not settings.get("thrust_recoil", false):
		recoil = Vector2.ZERO
	if settings.get("reduced_motion", false) or not settings.get("turn_lean", false):
		roll = 0.0

func ignition(heading: float, settings: Dictionary) -> void:
	if settings.get("thrust_recoil", false) and not settings.get("reduced_motion", false):
		recoil = -Vector2.from_angle(heading) * RECOIL_PIXELS

func update(world: FlightWorld, settings: Dictionary, dt: float) -> void:
	apply_settings(settings)
	if settings.get("reduced_motion", false):
		return
	recoil *= exp(-16.0 * dt)
	if settings.get("turn_lean", false):
		var target := world.turning * MAX_ROLL if world.state == FlightWorld.State.FLYING else 0.0
		roll = lerpf(roll, target, 1.0 - exp(-10.0 * dt))

static func relief_offset(p: Vector2, camera: Vector2, settings: Dictionary, limit := 3.0) -> Vector2:
	if not settings.get("obstacle_relief", false):
		return Vector2.ZERO
	if settings.get("reduced_motion", false):
		return Vector2(1, -1).limit_length(limit)
	return ((p - camera) * 0.012).limit_length(limit)

static func draw_extrusion(canvas: CanvasItem, rect: Rect2, colors: Dictionary, relief := Vector2.ZERO) -> void:
	var offset := Vector2(6, 8) + relief
	var front := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y), rect.position])
	var back := PackedVector2Array()
	for point: Vector2 in front:
		back.append(point + offset)
	canvas.draw_polyline(back, Color(colors.accent, 0.16), 1.0, true)
	for i in range(4):
		canvas.draw_line(front[i], back[i], Color(colors.accent, 0.2), 1.0, true)

static func draw_background(canvas: CanvasItem, camera: Vector2, settings: Dictionary,
		color: Color, in_flight: bool) -> void:
	if settings.get("contrast", false):
		return
	var drift := camera if in_flight and not settings.get("reduced_motion", false) else Vector2.ZERO
	if settings.get("space_haze", false):
		_draw_haze(canvas, drift, color)
	if settings.get("distant_structures", false):
		_draw_structures(canvas, drift, color)

static func _draw_haze(canvas: CanvasItem, drift: Vector2, color: Color) -> void:
	var tile := Vector2(2100, 1600)
	for band in range(3):
		var base := Vector2(240 + band * 570, 210 + band * 380) - drift * (0.025 + band * 0.03)
		base = Vector2(fposmod(base.x, tile.x), fposmod(base.y, tile.y))
		for x in range(-1, 1):
			for y in range(-1, 1):
				var center := base + Vector2(x, y) * tile
				for lobe in range(3):
					var p := center + Vector2(lobe * 100, sin(band + lobe * 1.7) * 70)
					if not Rect2(-420, -420, 2280, 1740).has_point(p):
						continue
					for ring in range(16):
						var radius := 280.0 * (1.0 - ring / 18.0)
						canvas.draw_circle(p, radius, Color(color, 0.0012))

static func _draw_structures(canvas: CanvasItem, drift: Vector2, color: Color) -> void:
	var tile := Vector2(2200, 1600)
	for station in range(3):
		var base := Vector2(340 + station * 690, 260 + station * 390) - drift * (0.09 + station * 0.018)
		base = Vector2(fposmod(base.x, tile.x), fposmod(base.y, tile.y))
		for x in range(-1, 1):
			for y in range(-1, 1):
				var p := base + Vector2(x, y) * tile
				if not Rect2(-380, -220, 2200, 1340).has_point(p):
					continue
				var frame := Transform2D(-0.25 + station * 0.2, p)
				for depth in range(2):
					var offset := Vector2(18, -24) * depth
					var outline := PackedVector2Array()
					for v: Vector2 in [Vector2(-260, -45), Vector2(260, -45), Vector2(260, 45), Vector2(-260, 45), Vector2(-260, -45)]:
						outline.append(frame * (v + offset))
					canvas.draw_polyline(outline, Color(color, 0.065 - depth * 0.03), 1.0, true)
				for cell in range(8):
					var a := Vector2(-260 + cell * 65, -45)
					var b := a + Vector2(65, 90)
					canvas.draw_line(frame * a, frame * b, Color(color, 0.045), 1.0, true)
					canvas.draw_line(frame * (a + Vector2(0, 90)), frame * (b - Vector2(0, 90)), Color(color, 0.045), 1.0, true)
				for v: Vector2 in [Vector2(-260, -45), Vector2(260, -45), Vector2(260, 45), Vector2(-260, 45)]:
					canvas.draw_line(frame * v, frame * (v + Vector2(18, -24)), Color(color, 0.055), 1.0, true)
