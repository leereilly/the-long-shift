class_name FlightReentry
extends Control

# The campaign finale: dock with the rocket, ride it to orbit, then land it on the tower.
# Presentation and input only; the landing itself is simulated by ReentryDescent.

signal finished()

const DOCK_SECONDS := 6.4
const ORBIT_SECONDS := 8.5
const OUTCOME_MIN := 2.0
const OUTCOME_SECONDS := 16.0
const LANDED_OUTCOME_SECONDS := 5.0
const BROADCAST_SECONDS := 10.0
const RETURN_ANCHOR := preload("res://assets/story/good-news.png")
const CRASH_ANCHOR := preload("res://assets/story/bad-news.png")
const RETURN_HEADLINE := "STARMAN RETURNS HOME AND IS FINALLY UNMASKED"
const CRASH_HEADLINE := "STARMAN'S RETURN ENDS IN A ROCKET CRASH"
const RETURN_STOCKS := "TESLOP $342 +12%   SPACEFLEX $277 +8%   STARLEAK $198 +6%"
const CRASH_STOCKS := "TESLOP $342 -12%   SPACEFLEX $277 -8%   STARLEAK $198 -6%"
const SKIP_HOLD := 0.8
const SCALE := 2.2
const AXIS := Vector2(720, 470)
const GROUND := 800.0
const ROCKET_SIZE := 0.87
const GRIP_STAGGER := 0.13
const GRIP_CONTACT := 0.90 # First fingertip seats; the others follow in order.
const BURN_ALTITUDE := 1200.0
const HULL := [Vector2(0, -92), Vector2(8, -89), Vector2(15, -82), Vector2(19, -72), Vector2(19, -62),
	Vector2(17, -58), Vector2(17, -42),
	Vector2(17, 84), Vector2(14, 90)]
const FORE_FLAP := [Vector2(17, -52), Vector2(29, -40), Vector2(29, -22), Vector2(17, -18)]
const AFT_FLAP := [Vector2(17, 38), Vector2(33, 56), Vector2(33, 86), Vector2(17, 86)]
const WIND_WORDS := ["RIGHT", "DOWN-RIGHT", "DOWN", "DOWN-LEFT", "LEFT", "UP-LEFT", "UP", "UP-RIGHT"]

var INK := Color("#120b08")
var AMBER := Color("#ffb32e")
var TEXT := Color("#ffe1a3")
var MUTED := Color("#c6945d")
var ORANGE := Color("#ff8c24")
var palette := FlightPalette.new()
var audio: FlightSynth
var reduced_motion := false
var touch_controls := false
var shake_scale := 1.0
var course_seed := 0
var pilot_login := ""
var pilot_avatar: Texture2D
var broadcast_crt_enabled := true
var themes_newly_unlocked := false
var boost_settings := BoostBindings.DEFAULTS.duplicate()
var sim: ReentryDescent
var stage := "dock"
var clock := 0.0
var visual_time := 0.0
var suspended := false
var _left := false
var _right := false
var _held := 0.0
var _skip_latched := false
var _space_down := false
var _escape_down := false
var _escape_held := 0.0
var _cues: Dictionary = {}
var _stars: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _wind_scroll := Vector2.ZERO
var _shake := 0.0
var _burning := false
var _burn_age := 99.0
var _rng := RandomNumberGenerator.new()
var _broadcast: FlightBroadcast
var _landing_logo: TextureRect
var _broadcast_page: Control
var _helmet: PilotHelmet
var _theme_notice: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	prepare()
	_landing_logo = FlightBroadcast.make_news_logo(palette)
	_landing_logo.position = Vector2(52, 819)
	_landing_logo.size = Vector2(182, 62)
	_landing_logo.hide()
	add_child(_landing_logo)

# Builds the landing for course_seed. Runs once; _ready calls it when the tree does.
func prepare() -> void:
	if sim != null:
		return
	_rng.seed = course_seed + 77
	sim = ReentryDescent.new(course_seed)
	for i in range(150):
		_stars.append({"position": Vector2(_rng.randf_range(0, 1440), _rng.randf_range(0, 900)),
			"depth": _rng.randf_range(0.04, 0.3), "size": _rng.randf_range(0.6, 1.9),
			"alpha": _rng.randf_range(0.2, 0.9), "phase": _rng.randf() * TAU})

func apply_palette(value: FlightPalette) -> void:
	palette = value
	INK = palette.background
	AMBER = palette.primary
	TEXT = palette.color("#ffe1a3")
	MUTED = palette.color("#c6945d")
	ORANGE = palette.hazard
	if is_instance_valid(_landing_logo):
		_landing_logo.material = palette.artwork_material()

func _process(dt: float) -> void:
	advance(minf(dt, 0.05))
	queue_redraw()

func _physics_process(dt: float) -> void:
	tick(dt)

# --- Input ---

func space_changed(down: bool) -> void:
	var pressed := down and not _space_down
	_space_down = down
	if not pressed:
		return
	if stage in ["dock", "orbit"]:
		_next()
	elif stage == "outcome":
		_continue_outcome()
	elif stage == "theme_notice":
		_acknowledge_theme_notice()
	elif stage == "broadcast":
		_finish_broadcast()

func navigate_scene(direction: int) -> void:
	if direction < 0:
		match stage:
			"orbit":
				stage = "dock"
				clock = 0.0
				_cues.clear()
				_sparks.clear()
			"theme_notice":
				_remove_theme_notice()
				_show_broadcast()
			"broadcast":
				_remove_broadcast()
				stage = "outcome"
				_landing_logo.show()
				clock = 0.0
				if OS.has_feature("web"):
					JavaScriptBridge.eval("window.shiftHappensSetScreen?.('finale');")
	elif direction > 0:
		match stage:
			"dock", "orbit": _next()
			"outcome": _continue_outcome()
			"theme_notice": _acknowledge_theme_notice()
			"broadcast": _finish_broadcast()
	queue_redraw()

func escape_changed(down: bool) -> void:
	_escape_down = down
	if not down:
		_escape_held = 0.0

func skip_to_end() -> void:
	release_keys()
	_complete()

func _cutscene_hint() -> String:
	if _escape_held > 0.0:
		return "HOLD ESC: SKIP FINALE / %d%%" % mini(100, roundi(_escape_held / SKIP_HOLD * 100.0))
	if touch_controls:
		var next := "HOLD BOTH HALVES" if stage in ["dock", "orbit"] else "TAP EITHER HALF" if stage == "outcome" else "TAP OK" if stage == "theme_notice" else "TAP CONTINUE"
		return "%s: NEXT SCENE / TAP SKIP: SKIP FINALE" % next
	return "LEFT / RIGHT: SCENES / SPACE: NEXT SCENE / HOLD ESC: SKIP FINALE"

func shift_changed(side: int, down: bool) -> void:
	var pressed := down and not (_left if side == 0 else _right)
	if side == 0:
		_left = down
	else:
		_right = down
	if not _left and not _right:
		_skip_latched = false
	if not (_left and _right):
		_held = 0.0
	if down:
		suspended = false
		if stage == "outcome" and clock >= OUTCOME_MIN:
			_continue_outcome()
		elif stage == "theme_notice" and pressed:
			_acknowledge_theme_notice()
		elif stage == "broadcast" and clock >= OUTCOME_MIN:
			_finish_broadcast()

func release_keys() -> void:
	_left = false
	_right = false
	_held = 0.0
	_skip_latched = false
	_space_down = false
	_escape_down = false
	_escape_held = 0.0
	suspended = true

# Left jet, right jet, and engine intensity for the cabinet's thruster voices.
func thrusters() -> Array:
	if suspended:
		return [false, false, 0.0]
	match stage:
		"dock":
			var lit := clock >= 5.2
			return [lit, lit, 0.8]
		"orbit":
			var lit := clock < 3.4 or clock >= 6.8
			return [lit, lit, 1.0]
		"descent":
			return [_burning or _left, _burning or _right, clampf(sim.descent_rate / 160.0, 0.2, 1.0)]
	return [false, false, 0.0]

func verdict() -> String:
	if sim == null or sim.falling():
		return ""
	match sim.state:
		ReentryDescent.State.PERFECT:
			return "TOWER CATCH / DEAD STRAIGHT / %.1f DEG" % absf(sim.tilt_degrees())
		ReentryDescent.State.CAUGHT:
			return "TOWER CATCH / LEANING %.1f DEG / %d M OFF AXIS" % [absf(sim.tilt_degrees()), roundi(absf(sim.offset))]
	return "RAPID UNSCHEDULED DISASSEMBLY / HOME ANYWAY"

# --- Sequence ---

func advance(dt: float) -> void:
	if stage == "complete":
		return
	if _escape_down:
		_escape_held += dt
		if _escape_held >= SKIP_HOLD:
			skip_to_end()
			return
	visual_time += dt
	_shake = maxf(0.0, _shake - dt * 1.8)
	_update_sparks(dt)
	if suspended and stage == "descent":
		return
	clock += dt
	_burn_age += dt
	match stage:
		"dock":
			_cue("dock", 4.3, "cargo")
			_cue("lit", 5.2, "ignition")
			if clock >= 5.2:
				_shake = maxf(_shake, 0.3)
			_cinematic(dt, DOCK_SECONDS)
		"orbit":
			_cue("orbit", 3.4, "checkpoint")
			_cue("deorbit", 6.8, "ignition")
			if clock < 3.4 or clock >= 6.8:
				_shake = maxf(_shake, 0.22)
			_cinematic(dt, ORBIT_SECONDS)
		"descent":
			_wind_scroll += Vector2(sim.wind.x, -sim.wind.y) * dt * 9.0
			_descent_effects(dt)
		"outcome":
			var lock_time := GRIP_CONTACT + 3 * GRIP_STAGGER
			if sim.landed() and clock - dt < lock_time and clock >= lock_time:
				_sound("impact_small", 0.65, 0.8)
			if sim.state == ReentryDescent.State.PERFECT:
				_cue("fanfare", 0.9, "record")
			if clock >= (LANDED_OUTCOME_SECONDS if sim.landed() else OUTCOME_SECONDS):
				_continue_outcome()
		"broadcast":
			_broadcast.set_elapsed(clock)
			if clock >= BROADCAST_SECONDS:
				_finish_broadcast()

func _cinematic(dt: float, seconds: float) -> void:
	if _left and _right and not _skip_latched:
		_held += dt
		if _held >= SKIP_HOLD:
			_skip_latched = true
			_held = 0.0
			_next()
			return
	if clock >= seconds:
		_next()

func _next() -> void:
	clock = 0.0
	_cues.clear()
	_sparks.clear()
	if stage == "dock":
		stage = "orbit"
	elif stage == "orbit":
		stage = "descent"
		_landing_logo.show()
		_sound("level_start")

func _complete() -> void:
	if stage == "complete":
		return
	stage = "complete"
	_landing_logo.hide()
	set_process(false)
	set_physics_process(false)
	finished.emit()

func _continue_outcome() -> void:
	if stage != "outcome":
		return
	_show_broadcast()

func _finish_broadcast() -> void:
	if stage != "broadcast":
		return
	_remove_broadcast()
	if not themes_newly_unlocked:
		_complete()
		return
	stage = "theme_notice"
	_landing_logo.hide()
	clock = 0.0
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.shiftHappensSetScreen?.('finale');")
	_theme_notice = CenterContainer.new()
	_theme_notice.name = "ThemeNotice"
	_theme_notice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_theme_notice)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 860
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = INK
	panel_style.border_color = AMBER
	panel_style.set_border_width_all(2)
	for edge: String in ["left", "right", "top", "bottom"]:
		panel_style.set("content_margin_" + edge, 30)
	panel.add_theme_stylebox_override("panel", panel_style)
	_theme_notice.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 24)
	panel.add_child(column)
	var message := Label.new()
	message.name = "ThemeNoticeMessage"
	message.text = "New themes unlocked. Change them in the main menu's settings."
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 28)
	column.add_child(message)
	var ok := Button.new()
	ok.name = "ThemeNoticeOK"
	ok.text = "OK"
	ok.custom_minimum_size = Vector2(180, 56)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(_acknowledge_theme_notice)
	column.add_child(ok)
	var hint := Label.new()
	hint.text = "TAP OK" if touch_controls else "LEFT / RIGHT: SCENES    /    SHIFT / SPACE: OK    /    HOLD ESC: SKIP FINALE"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 15)
	column.add_child(hint)

func _remove_theme_notice() -> void:
	if is_instance_valid(_theme_notice):
		remove_child(_theme_notice)
		_theme_notice.queue_free()
		_theme_notice = null

func _acknowledge_theme_notice() -> void:
	if stage != "theme_notice":
		return
	_remove_theme_notice()
	themes_newly_unlocked = false
	_complete()

func _remove_broadcast() -> void:
	if is_instance_valid(_broadcast_page):
		remove_child(_broadcast_page)
		_broadcast_page.queue_free()
		_broadcast_page = null
	_broadcast = null
	_helmet = null

func _show_broadcast() -> void:
	stage = "broadcast"
	_landing_logo.hide()
	clock = 0.0
	var page := Control.new()
	_broadcast_page = page
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_helmet = PilotHelmet.new()
	_helmet.name = "NewsFeature"
	_helmet.palette = palette
	_helmet.avatar = pilot_avatar
	_helmet.accessibility_name = "Starman in his astronaut helmet"
	_broadcast = FlightBroadcast.new()
	_broadcast.aspect_ratio = CRTDisplay.CONTENT_SIZE.aspect()
	_broadcast.palette = palette
	_broadcast.anchor_texture = RETURN_ANCHOR if sim.landed() else CRASH_ANCHOR
	_broadcast.feature = _helmet
	_broadcast.feature_on_left = true
	_broadcast.reserve_ticker_space = true
	_broadcast.headline = RETURN_HEADLINE if sim.landed() else CRASH_HEADLINE
	_broadcast.ticker_followup = RETURN_STOCKS if sim.landed() else CRASH_STOCKS
	_broadcast.ticker_followup_start = BROADCAST_SECONDS / 2.0
	_broadcast.reduced_motion = reduced_motion
	_broadcast.crt_enabled = broadcast_crt_enabled
	page.add_child(_broadcast)
	_broadcast.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.shiftHappensSetScreen?.('return_broadcast');")

func _request_pilot_avatar() -> void:
	if pilot_avatar != null or not GitHubPilot.valid_username(pilot_login):
		return
	# A public avatar lookup is independent of the player's name and score eligibility.
	var lookup := GitHubPilot.new()
	add_child(lookup)
	lookup.avatar_updated.connect(func() -> void:
		pilot_avatar = lookup.avatar
		if is_instance_valid(_helmet):
			_helmet.avatar = pilot_avatar, CONNECT_ONE_SHOT)
	lookup.lookup(pilot_login)

# One fixed step of the landing.
func tick(dt: float) -> void:
	if stage != "descent" or suspended:
		return
	sim.step(dt, _left, _right)
	if not _burning and sim.altitude <= BURN_ALTITUDE:
		_burning = true
		_burn_age = 0.0
		_shake = maxf(_shake, 0.5)
		_sound("ignition")
	if not sim.falling():
		_resolve()

func _resolve() -> void:
	stage = "outcome"
	clock = 0.0
	_cues.clear()
	_burning = false
	var p := _rocket_position()
	if sim.landed():
		_request_pilot_avatar()
		_shake = 0.35
		_sound("complete" if sim.state == ReentryDescent.State.PERFECT else "delivery")
		for i in range(26):
			_spark(Vector2(p.x + _rng.randf_range(-30, 30), GROUND - 4.0),
				Vector2(_rng.randf_range(-260, 260), _rng.randf_range(-70, -10)), MUTED, _rng.randf_range(0.7, 1.6), 7.0, "smoke")
	else:
		_shake = 1.0
		_sound("destruction")
		_sound("impact_heavy")
		_spark(p, Vector2.ZERO, TEXT, 0.35, 60.0, "flash")
		for i in range(40 if reduced_motion else 130):
			_spark(p + Vector2(_rng.randf_range(-12, 12), _rng.randf_range(-70, 70)),
				Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(60, 620),
				ORANGE.lerp(TEXT, _rng.randf() * 0.6), _rng.randf_range(0.5, 1.9), _rng.randf_range(1.0, 2.6), "streak")
		for i in range(9):
			_spark(p + Vector2(0, _rng.randf_range(-60, 60)),
				Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(80, 320) + Vector2(0, -160),
				TEXT, _rng.randf_range(1.6, 3.2), _rng.randf_range(6.0, 13.0), "panel")
		# One wheel always has somewhere to be.
		_spark(p, Vector2(250, -330), AMBER, 7.0, 5.0, "wheel")

func _descent_effects(dt: float) -> void:
	if reduced_motion:
		return
	var p := _rocket_position()
	var down := Vector2.DOWN.rotated(sim.tilt)
	if _burning:
		_shake = maxf(_shake, 0.14)
		if _rng.randf() < dt * 70.0:
			_spark(p + down * 96.0 * ROCKET_SIZE, down.rotated(_rng.randf_range(-0.2, 0.2)) * _rng.randf_range(260, 520),
				ORANGE if _rng.randf() < 0.5 else AMBER, _rng.randf_range(0.2, 0.5), _rng.randf_range(1.0, 2.2), "streak")
		var ground_y := _ground_y()
		if ground_y < 900.0 and sim.altitude < 90.0 and _rng.randf() < dt * 40.0:
			_spark(Vector2(p.x + _rng.randf_range(-14, 14), ground_y - 3.0),
				Vector2(_rng.randf_range(-330, 330), _rng.randf_range(-50, 0)), MUTED, _rng.randf_range(0.6, 1.3), 6.0, "smoke")
	elif sim.progress < 0.42:
		_shake = maxf(_shake, 0.2 * (1.0 - sim.progress / 0.42))
		if _rng.randf() < dt * 45.0:
			_spark(p + down * 80.0 * ROCKET_SIZE + Vector2(_rng.randf_range(-16, 16), 0),
				Vector2(_rng.randf_range(-90, 90), -_rng.randf_range(280, 520)), ORANGE, _rng.randf_range(0.25, 0.6),
				_rng.randf_range(1.0, 2.0), "streak")

func _cue(key: String, at: float, sound: String) -> void:
	if clock >= at and not _cues.has(key):
		_cues[key] = true
		_sound(sound)

func _sound(effect: String, gain := 1.0, pitch := 1.0) -> void:
	if audio != null and is_instance_valid(audio):
		audio.play_event(effect, gain, pitch, 3)

func _spark(p: Vector2, v: Vector2, color: Color, life: float, radius: float, shape: String) -> void:
	if _sparks.size() < 420:
		_sparks.append({"position": p, "velocity": v, "color": color, "life": life, "span": life,
			"radius": radius, "shape": shape, "spin": _rng.randf_range(-7.0, 7.0)})

func _update_sparks(dt: float) -> void:
	var floor_y := _ground_y() if stage in ["descent", "outcome"] else 99999.0
	for i in range(_sparks.size() - 1, -1, -1):
		var spark: Dictionary = _sparks[i]
		spark.life = float(spark.life) - dt
		if float(spark.life) <= 0.0:
			_sparks.remove_at(i)
			continue
		var v: Vector2 = spark.velocity
		var p: Vector2 = spark.position
		if spark.shape in ["panel", "wheel"]:
			v.y += 420.0 * dt
		elif spark.shape == "smoke":
			v *= exp(-1.6 * dt)
			v.y -= 22.0 * dt
		else:
			v *= exp(-1.2 * dt)
		p += v * dt
		if spark.shape in ["panel", "wheel"] and p.y > floor_y - float(spark.radius):
			p.y = floor_y - float(spark.radius)
			v.y = -absf(v.y) * (0.45 if spark.shape == "wheel" else 0.25)
			v.x *= 0.995 if spark.shape == "wheel" else 0.6
		spark.velocity = v
		spark.position = p

# --- Geometry ---

func _rocket_position() -> Vector2:
	return Vector2(AXIS.x + sim.offset * SCALE, AXIS.y - minf(sim.altitude * SCALE, 110.0))

func _ground_y() -> float:
	if sim == null:
		return 99999.0
	return _rocket_position().y + sim.altitude * SCALE + (GROUND - AXIS.y)

func _points(p: Vector2, shape: Array, angle: float, s: float, mirror := 1.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for v: Vector2 in shape:
		points.append(p + Vector2(v.x * mirror, v.y).rotated(angle) * s)
	return points

func _text(p: Vector2, value: String, font_size: int, color: Color, width := -1.0,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(VectorFont.font(), p, value, align, width, font_size, color)

func _centered(y: float, value: String, font_size: int, color: Color) -> void:
	_text(Vector2(0, y), value, font_size, color, 1440.0, HORIZONTAL_ALIGNMENT_CENTER)

func _car_colors() -> Dictionary:
	return {"ink": palette.color("#302010"), "line": TEXT, "body": AMBER, "accent": ORANGE}

# --- Drawing ---

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1440, 900), INK)
	if sim == null or stage in ["theme_notice", "broadcast"]:
		return
	var jolt := Vector2.ZERO
	if not reduced_motion:
		jolt = Vector2(sin(visual_time * 61.0), cos(visual_time * 83.0)) * _shake * _shake * 10.0 * shake_scale
	draw_set_transform(jolt)
	match stage:
		"dock": _draw_dock()
		"orbit": _draw_orbit()
		_: _draw_descent()
	draw_set_transform(Vector2.ZERO)
	if stage in ["dock", "orbit"]:
		_draw_letterbox()
	else:
		_draw_hud()
		if stage == "outcome":
			_draw_outcome()
		if stage in ["descent", "outcome"]:
			_draw_landing_feed()
	if stage in ["dock", "orbit"] and clock < 0.4:
		draw_rect(Rect2(0, 0, 1440, 900), Color(INK, 1.0 - clock / 0.4))

func _draw_space(drift: Vector2, intensity := 1.0) -> void:
	for star: Dictionary in _stars:
		var p: Vector2 = star.position - drift * float(star.depth)
		p = Vector2(fposmod(p.x, 1440.0), fposmod(p.y, 900.0))
		var twinkle := 1.0 if reduced_motion else 0.8 + 0.2 * sin(visual_time * 2.0 + float(star.phase))
		draw_circle(p, float(star.size), Color(TEXT, float(star.alpha) * twinkle * intensity))

func _draw_rocket(p: Vector2, angle: float, s: float, flame: float, car := true, alpha := 1.0) -> void:
	var line := Color(TEXT, alpha)
	var trim := Color(AMBER, alpha)
	if flame > 0.02:
		var flutter := 0.85 + 0.15 * sin(visual_time * 71.0)
		var reach := (70.0 + 60.0 * flame) * flutter
		draw_colored_polygon(_points(p, [Vector2(-11, 94), Vector2(0, 94 + reach), Vector2(11, 94)], angle, s),
			Color(ORANGE, alpha * 0.65))
		draw_colored_polygon(_points(p, [Vector2(-5, 94), Vector2(0, 94 + reach * 0.55), Vector2(5, 94)], angle, s),
			Color(TEXT, alpha * 0.9))
		draw_line(p + Vector2(0, 94 + reach).rotated(angle) * s, p + Vector2(0, 94 + reach * 1.35).rotated(angle) * s,
			Color(ORANGE, alpha * 0.35), 1.5 * s, true)
	for mirror: float in [1.0, -1.0]:
		for flap: Array in [FORE_FLAP, AFT_FLAP]:
			var fin := _points(p, flap, angle, s, mirror)
			draw_colored_polygon(fin, Color(INK, alpha))
			fin.append(fin[0])
			draw_polyline(fin, trim, 1.2 * s, true)
	var hull := _points(p, HULL, angle, s)
	for i in range(HULL.size() - 1, 0, -1):
		hull.append(p + Vector2(-HULL[i].x, HULL[i].y).rotated(angle) * s)
	draw_colored_polygon(hull, Color(INK, alpha))
	hull.append(hull[0])
	draw_polyline(hull, Color(AMBER, alpha * 0.07), 8.0 * s, true)
	draw_polyline(hull, line, 1.5 * s, true)
	for y: float in [-42.0, 24.0, 62.0]:
		draw_line(p + Vector2(-17, y).rotated(angle) * s, p + Vector2(17, y).rotated(angle) * s,
			Color(AMBER, alpha * 0.4), 1.0 * s, true)
	# Heat tiles on the windward side.
	for row in range(7):
		var y := -34.0 + row * 8.0
		draw_line(p + Vector2(-16, y).rotated(angle) * s, p + Vector2(-7, y).rotated(angle) * s,
			Color(MUTED, alpha * 0.4), 0.8 * s, true)
	for x: float in [-9.0, 0.0, 9.0]:
		draw_polyline(_points(p, [Vector2(x - 3, 90), Vector2(x - 4.5, 95), Vector2(x + 4.5, 95), Vector2(x + 3, 90)],
			angle, s), trim, 1.0 * s, true)
	draw_circle(p + Vector2(0, -62).rotated(angle) * s, 2.6 * s, trim)
	if car:
		# The roadster rides on the hull, held by clamps and optimism.
		var seat := p + Vector2(3, -8).rotated(angle) * s
		VectorArt.roadster(self, seat, angle - PI * 0.5, 0.5 * s, _car_colors(), {"alpha": alpha, "time": visual_time})
		for y: float in [-17.0, 1.0]:
			draw_line(p + Vector2(-5, y).rotated(angle) * s, p + Vector2(11, y).rotated(angle) * s,
				Color(MUTED, alpha * 0.8), 1.0 * s, true)

func _dock_pose() -> Array:
	var away := maxf(0.0, clock - 5.2)
	return [Vector2(830, 420) + Vector2(260.0 * away * away, -20.0 * away * away), PI * 0.5, 1.7]

func _draw_dock() -> void:
	_draw_space(Vector2(visual_time * 9.0, visual_time * 2.0))
	var pose := _dock_pose()
	var rocket: Vector2 = pose[0]
	var s: float = pose[2]
	var seat := rocket + Vector2(3, -8).rotated(pose[1]) * s
	var docked := clock >= 4.3
	if not docked:
		for i in range(9):
			var a := float(i) / 9.0 * TAU + visual_time * 0.6
			draw_arc(seat, 34.0, a, a + 0.3, 6, Color(AMBER, 0.55), 1.5, true)
		_text(rocket + Vector2(-130, -92), "TESLOP STARSLIP", 15, MUTED)
		_text(rocket + Vector2(-130, -72), "THE RIDE HOME", 12, Color(MUTED, 0.7))
	_draw_rocket(rocket, pose[1], s, clampf((clock - 5.2) * 2.5, 0.0, 1.0), docked)
	if docked:
		var pulse := (clock - 4.3) / 0.7
		if pulse < 1.0:
			draw_arc(seat, 30.0 + 70.0 * pulse, 0, TAU, 48, Color(AMBER, 1.0 - pulse), 2.0, true)
			draw_arc(seat, 20.0 + 40.0 * pulse, 0, TAU, 48, Color(TEXT, 1.0 - pulse), 1.5, true)
		if clock < 5.4:
			_text(seat + Vector2(-34, -64), "HARD DOCK", 17, TEXT)
		return
	var u := smoothstep(0.0, 1.0, clampf(clock / 4.3, 0.0, 1.0))
	var from := Vector2(-80, 700)
	var bend := Vector2(520, 800)
	var car := from.lerp(bend, u).lerp(bend.lerp(seat, u), u)
	var ahead := from.lerp(bend, u + 0.02).lerp(bend.lerp(seat, u + 0.02), u + 0.02)
	var heading := lerp_angle((ahead - car).angle(), 0.0, smoothstep(0.55, 1.0, u))
	var size := lerpf(1.6, 0.5 * s, smoothstep(0.3, 1.0, u))
	var guide := PackedVector2Array()
	for i in range(13):
		var t := lerpf(u, 1.0, float(i) / 12.0)
		guide.append(from.lerp(bend, t).lerp(bend.lerp(seat, t), t))
	for i in range(0, guide.size() - 1, 2):
		draw_line(guide[i], guide[i + 1], Color(AMBER, 0.25), 1.0, true)
	if u < 0.62:
		var back := car - Vector2.from_angle(heading) * 19.0 * size
		var flutter := 0.8 + 0.2 * sin(visual_time * 83.0)
		draw_colored_polygon(PackedVector2Array([back + Vector2.from_angle(heading).orthogonal() * 5.5 * size,
			back - Vector2.from_angle(heading) * 26.0 * flutter * size,
			back - Vector2.from_angle(heading).orthogonal() * 5.5 * size]), Color(ORANGE, 0.7))
	VectorArt.roadster(self, car, heading, size, _car_colors(), {"time": visual_time, "beams": true,
		"brake": u >= 0.62 and u < 0.95})

func _orbit_point(t: float) -> Vector2:
	var around := -PI * 0.5 - 0.44 + 0.88 * (t / ORBIT_SECONDS)
	var height := lerpf(1625.0, 1830.0, smoothstep(0.0, 3.6, t))
	if t > 6.8:
		height -= 26.0 * (t - 6.8) * (t - 6.8)
	return Vector2(720, 2250) + Vector2.from_angle(around) * height

func _draw_orbit() -> void:
	_draw_space(Vector2(visual_time * 30.0, 0.0))
	var earth := Vector2(720, 2250)
	draw_circle(earth, 1600.0, INK.lerp(AMBER, 0.06))
	for i in range(4):
		draw_arc(earth, 1600.0 + i * 13.0, -PI * 0.5 - 0.6, -PI * 0.5 + 0.6, 120,
			Color(TEXT if i == 0 else AMBER, 0.9 if i == 0 else 0.22 - i * 0.05), 2.0 if i == 0 else 1.0, true)
	# Surface hatching slides by to sell the speed.
	for i in range(64):
		var a := -PI * 0.5 - 0.62 + fposmod(i * 0.02 - visual_time * 0.012, 1.24)
		var out := Vector2.from_angle(a)
		var depth := 14.0 + 46.0 * fposmod(i * 0.618, 1.0)
		draw_line(earth + out * (1594.0 - depth), earth + out * 1594.0, Color(AMBER, 0.16), 1.0, true)
	var now := _orbit_point(clock)
	var trail := PackedVector2Array()
	for i in range(34):
		var t := clock - i * 0.09
		if t < 0.0:
			break
		trail.append(_orbit_point(t))
	if trail.size() >= 2:
		draw_polyline(trail, Color(AMBER, 0.3), 1.5, true)
	var travel := (_orbit_point(clock + 0.02) - now).angle() + PI * 0.5
	var flip := PI * smoothstep(5.4, 6.6, clock)
	var burning := clock < 3.4 or clock >= 6.8
	_draw_rocket(now, travel + flip, 0.72, 1.0 if burning else 0.0)
	if clock >= 3.4 and clock < 5.4:
		draw_arc(earth, 1830.0, -PI * 0.5 - 0.6, -PI * 0.5 + 0.6, 120, Color(MUTED, 0.2), 1.0, true)

func _draw_letterbox() -> void:
	draw_rect(Rect2(0, 0, 1440, 96), INK)
	draw_rect(Rect2(0, 804, 1440, 96), INK)
	draw_line(Vector2(0, 96), Vector2(1440, 96), Color(AMBER, 0.3), 1.0)
	draw_line(Vector2(0, 804), Vector2(1440, 804), Color(AMBER, 0.3), 1.0)
	var caption := ""
	var title := "THE RIDE HOME" if stage == "dock" else "ONE LAP OF HONOUR"
	if stage == "dock":
		caption = "FINAL FLIGHT COMPLETE. ONE THING LEFT TO PARK." if clock < 2.2 \
			else "APPROACHING TESLOP STARSLIP. PLEASE DOCK RESPONSIBLY." if clock < 4.3 \
			else "ROADSTER SECURED WITH ONE (1) BUNGEE CORD." if clock < 5.2 else "IGNITION."
	else:
		caption = "MAIN ENGINES: ALL OF THEM. PROBABLY." if clock < 3.4 \
			else "ORBIT ACHIEVED. ADMIRE THE VIEW. THAT IS ENOUGH VIEW." if clock < 5.4 \
			else "TURNING AROUND. HOME IS THE BIG ROUND THING." if clock < 6.8 else "DEORBIT BURN. HOLD ON TO YOUR HELMET."
	_centered(60, title, 20, MUTED)
	_centered(852, caption, 21, TEXT)
	var hint := "SKIPPING... %d%%" % mini(100, int(_held / SKIP_HOLD * 100)) if _held > 0.0 \
		else _cutscene_hint()
	_centered(884, hint, 12, Color(MUTED, 0.7))

func _draw_descent() -> void:
	var p := _rocket_position()
	var ground_y := _ground_y()
	var fallen := ReentryDescent.START_ALTITUDE - sim.altitude
	var height := clampf(sim.altitude / ReentryDescent.START_ALTITUDE, 0.0, 1.0)
	_draw_space(Vector2(0, -fallen * 2.0), height)
	# Air rushing past, then whatever the wind is doing.
	if stage == "descent" and not reduced_motion:
		for i in range(28):
			var x := fposmod(i * 197.3 + 60.0, 1440.0)
			var y := 900.0 - fposmod(i * 131.7 + fallen * SCALE * (0.5 + fposmod(i * 0.37, 0.6)), 960.0)
			draw_line(Vector2(x, y), Vector2(x, y - 12.0 - sim.descent_rate * 0.3), Color(MUTED, 0.14), 1.0, true)
	var gust := Vector2(sim.wind.x, -sim.wind.y)
	var blow := gust.normalized()
	for i in range(22):
		var base := Vector2(fposmod(i * 311.7, 1440.0), fposmod(i * 173.3, 900.0)) + _wind_scroll * (0.6 + fposmod(i * 0.29, 0.8))
		var w := Vector2(fposmod(base.x, 1440.0), fposmod(base.y, 900.0))
		draw_line(w, w - blow * (8.0 + gust.length() * 2.2), Color(TEXT, 0.2), 1.2, true)
	# Cloud decks to fall through.
	for deck: float in [3300.0, 2500.0, 1750.0, 1050.0, 520.0]:
		var y := ground_y - deck * SCALE
		if y < -40.0 or y > 940.0:
			continue
		for band in range(3):
			var cloud := PackedVector2Array()
			for step in range(37):
				var x := step * 40.0
				cloud.append(Vector2(x, y + band * 13.0 + 7.0 * sin(x * 0.011 + deck + band * 1.7)
					+ 4.0 * sin(x * 0.037 + deck * 0.5)))
			draw_polyline(cloud, Color(MUTED, 0.22 - band * 0.05), 1.3, true)
	for y in range(0, int(minf(ground_y, 900.0)), 26):
		draw_line(Vector2(AXIS.x, y), Vector2(AXIS.x, y + 11), Color(MUTED, 0.2), 1.0)
	if ground_y < 1700.0:
		_draw_tower(ground_y, p)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(AXIS.x - 9, 796), Vector2(AXIS.x + 9, 796),
			Vector2(AXIS.x, 810)]), Color(AMBER, 0.7))
		_text(Vector2(AXIS.x + 18, 808), "TOWER / %d m DOWN" % roundi(sim.altitude), 12, Color(AMBER, 0.75))
	var wrecked := sim.state == ReentryDescent.State.WRECKED
	if not wrecked:
		if stage == "descent" and not _burning and sim.progress < 0.42:
			var heat := 1.0 - sim.progress / 0.42
			var base := p + Vector2(0, 98).rotated(sim.tilt) * ROCKET_SIZE
			for i in range(3):
				draw_arc(base - Vector2(0, 26.0 + i * 4.0).rotated(sim.tilt), 42.0 + i * 15.0,
					sim.tilt + PI * 0.5 - 0.95, sim.tilt + PI * 0.5 + 0.95, 24, Color(ORANGE, heat * (0.75 - i * 0.2)), 2.5 - i * 0.6, true)
		var flame := 0.0
		if _burning:
			flame = lerpf(0.35, 1.0, clampf(sim.altitude / BURN_ALTITUDE, 0.0, 1.0))
		_draw_rocket(p, sim.tilt, ROCKET_SIZE, flame)
		if stage == "descent" and not suspended:
			for side: float in [-1.0, 1.0]:
				if (side < 0.0 and _right and not _left) or (side > 0.0 and _left and not _right):
					var port := p + Vector2(side * 12.0, -70.0).rotated(sim.tilt) * ROCKET_SIZE
					var puff := Vector2(side, -0.15).rotated(sim.tilt)
					draw_line(port, port + puff * (20.0 + 5.0 * sin(visual_time * 60.0)), Color(TEXT, 0.9), 2.5, true)
					draw_line(port + puff * 20.0, port + puff * 34.0, Color(TEXT, 0.35), 5.0, true)
		if ground_y < 1700.0:
			_draw_arms(ground_y, p, true)
	_draw_sparks()

func _arm_reach(p: Vector2) -> float:
	var ready := 1.0 - clampf(sim.altitude / 260.0, 0.0, 1.0)
	return AXIS.x + clampf(p.x - AXIS.x, -ReentryDescent.CATCH_OFFSET * SCALE, ReentryDescent.CATCH_OFFSET * SCALE) * ready

func _draw_tower(ground_y: float, p: Vector2) -> void:
	draw_line(Vector2(0, ground_y), Vector2(1440, ground_y), Color(AMBER, 0.6), 2.0)
	for x in range(-20, 1460, 34):
		draw_line(Vector2(x, ground_y + 4), Vector2(x - 16, ground_y + 22), Color(MUTED, 0.25), 1.0)
	var top := ground_y - 600.0
	var left := AXIS.x - 150.0
	var right := AXIS.x - 90.0
	draw_rect(Rect2(left, top, right - left, 600.0), Color(INK, 0.85))
	draw_line(Vector2(left, top), Vector2(left, ground_y), TEXT, 1.6)
	draw_line(Vector2(right, top), Vector2(right, ground_y), TEXT, 1.6)
	for i in range(12):
		var y := top + i * 50.0
		draw_line(Vector2(left, y), Vector2(right, y), Color(AMBER, 0.7), 1.2)
		draw_line(Vector2(left, y), Vector2(right, y + 50.0), Color(AMBER, 0.35), 1.0, true)
		draw_line(Vector2(right, y), Vector2(left, y + 50.0), Color(AMBER, 0.35), 1.0, true)
	draw_rect(Rect2(left - 8, top - 16, right - left + 16, 16), TEXT, false, 1.5)
	draw_line(Vector2(left + 30, top - 16), Vector2(left + 30, top - 66), TEXT, 1.2)
	if fmod(visual_time, 1.2) < 0.6:
		draw_circle(Vector2(left + 30, top - 70), 3.0, ORANGE)
	draw_rect(Rect2(left - 150, ground_y - 46, 110, 46), Color(MUTED, 0.6), false, 1.2)
	_text(Vector2(left - 142, ground_y - 18), "GIFT SHOP", 12, Color(MUTED, 0.8))
	_draw_arms(ground_y, p, false)

# The chopsticks: one rail behind the rocket, one in front.
func _draw_arms(ground_y: float, p: Vector2, front: bool) -> void:
	var y := ground_y - 388.0 + (9.0 if front else -9.0)
	var from := AXIS.x - 90.0
	var to := _arm_reach(p) + 74.0
	var closed := stage != "descent" and sim.landed()
	var color := TEXT if front else Color(AMBER, 0.75)
	draw_line(Vector2(from, y), Vector2(to, y), color, 3.0 if front else 2.0)
	draw_line(Vector2(from, y + 7), Vector2(to - 10, y + 7), Color(color, 0.5), 1.0)
	for x in range(int(from), int(to) - 12, 22):
		draw_line(Vector2(x, y), Vector2(x + 11, y + 7), Color(color, 0.4), 1.0)
	if front:
		draw_rect(Rect2(from - 10, y - 30, 14, 52), TEXT, false, 1.4)
		if closed:
			draw_circle(Vector2(p.x, y), 4.0, AMBER)
			_draw_catch_grip(p, Vector2(from, y + 15.0))

# Each finger telescopes from its own hinge on the vertical tower.
func _draw_catch_grip(p: Vector2, mount: Vector2) -> void:
	var t := 2.0 if reduced_motion else clock
	var down := Vector2.DOWN.rotated(sim.tilt)
	var across := Vector2.RIGHT.rotated(sim.tilt)
	for i in range(4):
		var age := t - i * GRIP_STAGGER
		var reach := smoothstep(0.06, GRIP_CONTACT - 0.12, age)
		var root := mount + Vector2.DOWN * (20.0 * i)
		draw_circle(root, 4.5, MUTED, true, -1.0, true)
		if reach <= 0.0:
			continue
		var contact := p + Vector2(-6.0, -34.0 + 20.0 * i).rotated(sim.tilt)
		var knuckle := root.lerp(contact, reach) + Vector2.DOWN * (6.0 * sin(PI * reach))
		# The folded pad swings out across the hull as the beam reaches it.
		var curl := lerpf(1.45, -0.32, smoothstep(0.40, GRIP_CONTACT, age))
		var squeeze := smoothstep(GRIP_CONTACT - 0.08, GRIP_CONTACT, age) - smoothstep(GRIP_CONTACT, GRIP_CONTACT + 0.18, age)
		var pad_length := 21.0 - absf(i - 1.0) * 3.0
		var tip := knuckle + (across * cos(curl) * (pad_length + squeeze * 2.0) + down * sin(curl) * 8.0) * reach
		var finger := PackedVector2Array([root, knuckle, tip])
		draw_polyline(finger, AMBER, 6.5, true)
		draw_polyline(finger, INK, 3.0, true)
		draw_circle(knuckle, 3.5, AMBER, true, -1.0, true)
		draw_circle(knuckle, 1.5, INK)
		draw_circle(tip, 3.5, TEXT, true, -1.0, true)

func _draw_sparks() -> void:
	for spark: Dictionary in _sparks:
		var p: Vector2 = spark.position
		var v: Vector2 = spark.velocity
		var fade := clampf(float(spark.life) / float(spark.span), 0.0, 1.0)
		var color := Color(spark.color, fade)
		var radius := float(spark.radius)
		match str(spark.shape):
			"streak":
				draw_line(p, p - v * 0.035, color, radius, true)
			"smoke":
				draw_arc(p, radius * (2.2 - fade), 0, TAU, 14, Color(spark.color, fade * 0.5), 1.2, true)
			"flash":
				draw_circle(p, radius * (2.0 - fade), Color(spark.color, fade * 0.8))
			"panel":
				var turn := float(spark.spin) * visual_time
				var edge := Vector2.from_angle(turn) * radius
				draw_polyline(PackedVector2Array([p - edge, p + edge.orthogonal() * 0.5, p + edge, p - edge]), color, 1.3, true)
			"wheel":
				draw_arc(p, radius, 0, TAU, 14, color, 2.0, true)
				draw_line(p, p + Vector2.from_angle(p.x / maxf(radius, 1.0)) * radius, color, 1.0, true)

func _draw_hud() -> void:
	var falling := stage == "descent"
	_text(Vector2(52, 70), "ALTITUDE", 13, MUTED)
	_text(Vector2(52, 108), "%04d m" % roundi(sim.altitude), 34, TEXT)
	_text(Vector2(52, 136), "DESCENT  %03d m/s" % roundi(sim.descent_rate if falling else 0.0), 14, MUTED)
	_text(Vector2(52, 158), "CLOCK  %04.1f / %d s" % [sim.time, int(ReentryDescent.TIME_LIMIT)], 14, MUTED)
	var away := roundi(absf(sim.offset))
	var wide := absf(sim.offset) > ReentryDescent.CATCH_OFFSET
	_text(Vector2(52, 180), "ON AXIS" if away == 0 else "OFF AXIS  %d m %s" % [away, "LEFT" if sim.offset < 0.0 else "RIGHT"],
		14, ORANGE if wide else MUTED)
	# Tilt gauge: 30 degrees either side, with the catch and perfect bands marked.
	var hub := Vector2(720, 150)
	var sweep := 0.95
	var degrees := sim.tilt_degrees()
	draw_arc(hub, 96.0, -PI * 0.5 - sweep, -PI * 0.5 + sweep, 48, Color(MUTED, 0.5), 1.2, true)
	var catch_span := sweep * 12.0 / 30.0
	draw_arc(hub, 96.0, -PI * 0.5 - catch_span, -PI * 0.5 + catch_span, 24, Color(AMBER, 0.7), 2.5, true)
	var perfect_span := sweep * 2.0 / 30.0
	draw_arc(hub, 96.0, -PI * 0.5 - perfect_span, -PI * 0.5 + perfect_span, 8, TEXT, 7.0, true)
	for mark: float in [-30.0, -12.0, 12.0, 30.0]:
		var out := Vector2.from_angle(-PI * 0.5 + sweep * mark / 30.0)
		draw_line(hub + out * 90.0, hub + out * 104.0, Color(MUTED, 0.8), 1.2, true)
	var bad := absf(degrees) > 12.0
	var needle := Vector2.from_angle(-PI * 0.5 + sweep * clampf(degrees, -30.0, 30.0) / 30.0)
	draw_line(hub + needle * 34.0, hub + needle * 108.0, ORANGE if bad else TEXT, 2.5, true)
	var reading := "DEAD STRAIGHT" if absf(degrees) < 0.5 else "TILT %04.1f %s" % [absf(degrees), "LEFT" if degrees < 0.0 else "RIGHT"]
	_text(Vector2(520, 150), reading, 17, ORANGE if bad else (TEXT if absf(degrees) <= 2.0 else AMBER), 400.0,
		HORIZONTAL_ALIGNMENT_CENTER)
	# Wind: where it is pushing, and how hard.
	var dial := Vector2(1310, 120)
	var gust := Vector2(sim.wind.x, -sim.wind.y)
	draw_arc(dial, 56.0, 0, TAU, 48, Color(MUTED, 0.6), 1.2, true)
	for i in range(8):
		var out := Vector2.from_angle(i * TAU / 8.0)
		draw_line(dial + out * 50.0, dial + out * 56.0, Color(MUTED, 0.8), 1.0, true)
	if gust.length() > 0.1:
		var along := gust.normalized()
		var tip := dial + along * lerpf(18.0, 50.0, clampf(gust.length() / ReentryDescent.MAX_WIND, 0.0, 1.0))
		draw_line(dial - along * 16.0, tip, TEXT, 2.5, true)
		draw_colored_polygon(PackedVector2Array([tip + along * 9.0, tip + along.orthogonal() * 7.0,
			tip - along.orthogonal() * 7.0]), TEXT)
	_text(Vector2(1210, 50), "WIND", 13, MUTED, 200.0, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(1210, 204), "%02d m/s" % roundi(gust.length()), 20, TEXT, 200.0, HORIZONTAL_ALIGNMENT_CENTER)
	var sector := int(floor(fposmod(gust.angle() + TAU / 16.0, TAU) / (TAU / 8.0))) % 8
	_text(Vector2(1160, 226), "PUSHING %s" % WIND_WORDS[sector], 13, AMBER, 300.0, HORIZONTAL_ALIGNMENT_CENTER)
	if not falling:
		return
	if suspended:
		_centered(226, "LANDING PAUSED", 34, TEXT)
		_centered(256, FlightInterface.control_text(BoostBindings.describe("PRESS EITHER SHIFT TO KEEP FALLING", boost_settings) if not touch_controls else "PRESS EITHER HALF TO KEEP FALLING", touch_controls), 16, AMBER)
	elif clock < 3.0:
		var fade := clampf((3.0 - clock) / 0.6, 0.0, 1.0)
		_centered(226, "YOU HAVE THE ROCKET", 40, Color(TEXT, fade))
		_centered(256, "KEEP IT STRAIGHT. THE TOWER DOES THE REST.", 16, Color(AMBER, fade))
	elif _burn_age < 1.8:
		_centered(226, "LANDING BURN", 34, Color(TEXT, clampf((1.8 - _burn_age) / 0.5, 0.0, 1.0)))

func _draw_landing_feed() -> void:
	# Leave the tracking shot and gauges above the station's lower third.
	var strip := Rect2(40, 814, 1360, 72)
	draw_rect(strip, INK)
	draw_rect(strip, Color(AMBER, 0.65), false, 1.2)
	draw_line(Vector2(246, strip.position.y), Vector2(246, strip.end.y), Color(AMBER, 0.65), 1.2)
	var status := "ON HOLD" if suspended else "LIVE"
	var headline := "STARMAN'S RETURN / LANDING CAM"
	var hint := FlightInterface.control_text(
		BoostBindings.describe("LEFT SHIFT lean left   /   RIGHT SHIFT lean right   /   BOTH SHIFTS steady the spin", boost_settings) if not touch_controls else "LEFT HALF lean left   /   RIGHT HALF lean right   /   BOTH HALVES steady the spin", touch_controls)
	if stage == "outcome":
		status = "UPDATE"
		headline = "TOWER CATCH CONFIRMED" if sim.landed() else "TESLOP CALLS LANDING A DATA COLLECTION EVENT"
		hint = _cutscene_hint()
	draw_rect(Rect2(262, 824, 94, 26), AMBER)
	_text(Vector2(262, 843), status, 16, INK, 94.0, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(370, 844), headline, 22, TEXT)
	_text(Vector2(262, 873), hint, 16, MUTED)

func _draw_outcome() -> void:
	var appear := clampf((clock - 0.5) / 0.4, 0.0, 1.0)
	if appear <= 0.0:
		return
	var degrees := absf(sim.tilt_degrees())
	var headline := "RAPID UNSCHEDULED DISASSEMBLY"
	var detail := "The pointy end went sideways, then everywhere."
	match sim.reason:
		"perfect":
			headline = "CAUGHT. DEAD STRAIGHT."
			detail = "%.1f degrees off vertical. The tower is impressed. The tower is never impressed." % degrees
		"crooked":
			headline = "CAUGHT AT A JAUNTY %d DEGREES" % maxi(3, roundi(degrees))
			detail = "Technically a landing. The press photo will be that one."
		"wide":
			headline = "CAUGHT BY A FINGERTIP"
			detail = "Straight enough, but %d m off the mark. The arms had to lunge." % roundi(absf(sim.offset))
		"sideways":
			detail = "Arrived leaning %d degrees. The arms are chopsticks, not a hammock." % roundi(degrees)
		"tower":
			headline = "YOU CAUGHT THE TOWER"
			detail = "It was meant to be the other way round. Invoice to follow."
		"missed":
			headline = "MISSED THE ARMS"
			detail = "Landed in the car park. The gift shop sends its regards."
	var good := sim.landed()
	draw_rect(Rect2(0, 236, 1440, 150), Color(INK, 0.88 * appear))
	draw_line(Vector2(0, 236), Vector2(1440, 236), Color(AMBER, 0.5 * appear), 1.2)
	draw_line(Vector2(0, 386), Vector2(1440, 386), Color(AMBER, 0.5 * appear), 1.2)
	_centered(290, headline, 44, Color(TEXT if good else ORANGE, appear))
	_centered(326, detail, 17, Color(AMBER, appear))
	if clock > 1.6:
		_centered(362, "WELCOME HOME, STARMAN." if good else "STARMAN IS FINE. STARMAN IS A MANNEQUIN. WELCOME HOME.", 17,
			Color(TEXT, clampf((clock - 1.6) / 0.4, 0.0, 1.0)))
