class_name ResultCard
extends Node2D

# A 1200x630 shareable PNG of one finished run: flight, completion time and pilot.
# Always Default Amber so shared cards keep the game's brand regardless of palette.

const SIZE := Vector2i(1200, 630)
const URL := "LEEREILLY.NET/THE-LONG-SHIFT"
const TAGLINE := "TWO KEYS. ONE ROCKET. ZERO BRAKES."
const INK := Color("#120b08")
const AMBER := Color("#ffb32e")
const CREAM := Color("#ffe1a3")
const ORANGE := Color("#ff8c24")
const MUTED := Color("#b7844f")
const EDGE := Color("#69431f")
const WORDMARK := preload("res://assets/title/wordmark.svg")
const AVATAR_RADIUS := 70.0
const AVATAR_GAP := 44.0
const FIGURE_SIZE := 132
const FIGURE_BASELINE := 432.0
# The skid spirals in from the avatar's lower left and leaves heading up, in screen angles (y down).
const SKID_FROM := deg_to_rad(128.0)
const SKID_TO := deg_to_rad(222.0)
const CAR_COLORS := {"ink": Color("#302010"), "line": CREAM, "body": AMBER, "accent": ORANGE}

# Overrides the desktop destination, for tests and capture tools.
static var output_dir := ""

var data: Dictionary = {}

static func details(world: FlightWorld, is_endless: bool, index: int, pilot := "",
		avatar: Texture2D = null) -> Dictionary:
	var card := {"pilot": "@" + pilot if not pilot.is_empty() else "", "practice": world.practice,
		"avatar": avatar}
	if is_endless:
		card.merge({"heading": "ENDLESS SURVIVAL", "subtitle": "SEED %d" % world.course_seed,
			"label": "SURVIVED", "figure": "%.2fs" % world.elapsed,
			"extra": "SCORE %06d" % roundi(world.points),
			"slug": "endless-%d-%.2fs" % [world.course_seed, world.elapsed]})
	else:
		var seconds := float(world.ticks) / 120.0
		card.merge({"heading": "FLIGHT %02d OF %02d" % [index + 1, Campaign.LEVEL_COUNT],
			"subtitle": str(world.level.get("name", "")).to_upper(),
			"label": "COMPLETED IN", "figure": "%.3fs" % seconds, "extra": "",
			"slug": "flight-%02d-%.3fs" % [index + 1, seconds]})
	if card.practice:
		card.label = "PRACTICE / " + str(card.label)
		card.slug = str(card.slug) + "-practice"
	card.filename = "the-long-shift-%s.png" % str(card.slug).replace(".", "-")
	return card

# Renders offscreen; returns null when the renderer cannot read back pixels (headless).
static func render(host: Node, card: Dictionary) -> Image:
	if DisplayServer.get_name() == "headless" or not host.is_inside_tree():
		return null
	var viewport := SubViewport.new()
	viewport.size = SIZE
	viewport.disable_3d = true
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var canvas := ResultCard.new()
	canvas.data = card
	viewport.add_child(canvas)
	host.add_child(viewport)
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	viewport.queue_free()
	if image == null or image.is_empty():
		return null
	image.convert(Image.FORMAT_RGB8)
	return image

# Web builds download the PNG; desktop builds write it to Pictures/The Long Shift.
static func save(image: Image, filename: String) -> String:
	if image == null:
		return "Share card needs a graphical renderer."
	if OS.has_feature("web") and output_dir.is_empty():
		JavaScriptBridge.download_buffer(image.save_png_to_buffer(), filename, "image/png")
		return "Share card downloaded: " + filename
	var directory := output_dir
	if directory.is_empty():
		var pictures := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
		directory = (pictures if not pictures.is_empty() else OS.get_user_data_dir()).path_join("The Long Shift")
	var error := DirAccess.make_dir_recursive_absolute(directory)
	var path := directory.path_join(filename)
	if error == OK:
		error = image.save_png(path)
	if error != OK:
		return "Share card could not be saved: " + error_string(error)
	return "Share card saved: " + path

func _draw() -> void:
	var font := VectorFont.font()
	var size := Vector2(SIZE)
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1982
	for i in range(110):
		var star := Vector2(rng.randf_range(30, size.x - 30), rng.randf_range(30, size.y - 30))
		draw_circle(star, rng.randf_range(0.6, 1.6), Color(CREAM, rng.randf_range(0.12, 0.5)))
	# Cabinet frame with phosphor glow and corner brackets.
	var frame := Rect2(Vector2(22, 22), size - Vector2(44, 44))
	for glow in range(4, 0, -1):
		draw_rect(frame.grow(glow * 2), Color(AMBER, 0.05), false, 2.0)
	draw_rect(frame, EDGE, false, 2.0)
	draw_rect(frame.grow(-10), Color(AMBER, 0.55), false, 1.0)
	for corner: Vector2 in [frame.position, Vector2(frame.end.x, frame.position.y), frame.end, Vector2(frame.position.x, frame.end.y)]:
		var direction := Vector2(signf(size.x * 0.5 - corner.x), signf(size.y * 0.5 - corner.y))
		draw_polyline([corner + Vector2(0, direction.y * 46), corner, corner + Vector2(direction.x * 46, 0)], AMBER, 5.0)
	var mark := Vector2(WORDMARK.get_size()) * 0.62
	draw_texture_rect(WORDMARK, Rect2(Vector2(70, 66), mark), false)
	_text(font, Vector2(size.x - 70, 92), str(data.get("heading", "")), 24, AMBER, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(font, Vector2(size.x - 70, 128), str(data.get("subtitle", "")), 20, CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
	var pilot := str(data.get("pilot", ""))
	if not pilot.is_empty():
		_text(font, Vector2(size.x - 70, 164), "PILOT " + pilot.to_upper(), 18, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(70, 230), Vector2(size.x - 70, 230), Color(AMBER, 0.35), 2.0)
	var layout := figure_layout(font, str(data.get("figure", "")))
	var figure_center: float = layout.figure_x + layout.figure_width * 0.5
	_text(font, Vector2(figure_center, 292), str(data.get("label", "")), 26, ORANGE, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_skid(layout.avatar_center)
	_draw_avatar(font, layout.avatar_center, pilot)
	_draw_drifting_car(layout.avatar_center)
	_text(font, Vector2(layout.figure_x, FIGURE_BASELINE), str(data.get("figure", "")), FIGURE_SIZE, AMBER,
		HORIZONTAL_ALIGNMENT_LEFT, true)
	var extra := str(data.get("extra", ""))
	if not extra.is_empty():
		_text(font, Vector2(figure_center, 482), extra, 26, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	draw_line(Vector2(70, 520), Vector2(size.x - 70, 520), Color(AMBER, 0.35), 2.0)
	_text(font, Vector2(70, 566), TAGLINE, 20, CREAM)
	_text(font, Vector2(size.x - 70, 566), URL, 20, AMBER, HORIZONTAL_ALIGNMENT_RIGHT)
	for y in range(0, SIZE.y, 4):
		draw_line(Vector2(0, y + 0.5), Vector2(size.x, y + 0.5), Color(0, 0, 0, 0.16), 1.0)

# Centres the avatar and the time together as one group.
static func figure_layout(font: Font, figure: String) -> Dictionary:
	var width := font.get_string_size(figure, HORIZONTAL_ALIGNMENT_LEFT, -1, FIGURE_SIZE).x
	var left := (SIZE.x - (AVATAR_RADIUS * 2.0 + AVATAR_GAP + width)) * 0.5
	return {"avatar_center": Vector2(left + AVATAR_RADIUS, FIGURE_BASELINE - FIGURE_SIZE * 0.36),
		"figure_x": left + AVATAR_RADIUS * 2.0 + AVATAR_GAP, "figure_width": width}

static func skid_point(center: Vector2, t: float, track := 0.0) -> Vector2:
	var angle := lerpf(SKID_FROM, SKID_TO, t)
	return center + Vector2.from_angle(angle) * (AVATAR_RADIUS + lerpf(74.0, 30.0, t) + track)

func _draw_avatar(font: Font, center: Vector2, pilot: String) -> void:
	draw_circle(center, AVATAR_RADIUS + 9.0, Color(AMBER, 0.12))
	var avatar := data.get("avatar") as Texture2D
	if avatar != null:
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in range(64):
			var direction := Vector2.from_angle(TAU * i / 64.0)
			points.append(center + direction * AVATAR_RADIUS)
			uvs.append(Vector2(0.5, 0.5) + direction * 0.5)
		draw_colored_polygon(points, Color.WHITE, uvs, avatar)
	else:
		draw_circle(center, AVATAR_RADIUS, Color("#2a190d"))
		var initials := pilot.trim_prefix("@").left(2).to_upper()
		_text(font, center + Vector2(0, 20), initials if not initials.is_empty() else "SM", 54, AMBER,
			HORIZONTAL_ALIGNMENT_CENTER)
	draw_arc(center, AVATAR_RADIUS, 0.0, TAU, 72, AMBER, 4.0, true)

func _draw_skid(center: Vector2) -> void:
	# Two rear-tyre tracks: faint where the slide began, fresh rubber nearest the car.
	for track: float in [-8.0, 8.0]:
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		for i in range(41):
			var t := i / 40.0
			points.append(skid_point(center, t * 0.93, track))
			colors.append(Color(ORANGE, 0.12 + 0.6 * t * t))
		draw_polyline_colors(points, colors, 5.0, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2018
	for i in range(9):
		var t := 0.62 + 0.3 * i / 8.0
		var puff := skid_point(center, t, rng.randf_range(-16.0, 16.0)) + Vector2(rng.randf_range(-6, 6), 0)
		draw_circle(puff, rng.randf_range(5.0, 11.0) * (1.0 - t * 0.5), Color(CREAM, 0.05 + 0.08 * t))

func _draw_drifting_car(center: Vector2) -> void:
	var p := skid_point(center, 1.0)
	var tangent := (p - skid_point(center, 0.97)).normalized()
	# Nose tucked toward the avatar: the rear steps out of the turn.
	VectorArt.roadster(self, p, tangent.angle() + 0.55, 2.3, CAR_COLORS, {"turn": -1, "time": 0.4})

func _text(font: Font, anchor: Vector2, value: String, font_size: int, color: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, glow := false) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var origin := anchor
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		origin.x -= width
	elif align == HORIZONTAL_ALIGNMENT_CENTER:
		origin.x -= width * 0.5
	if glow:
		for offset: Vector2 in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3)]:
			draw_string(font, origin + offset, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(ORANGE, 0.22))
	draw_string(font, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
