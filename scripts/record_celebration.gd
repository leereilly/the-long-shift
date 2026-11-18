class_name RecordCelebration
extends Control

const DURATION := 4.8

var banner: Label
var palette := FlightPalette.new()
var reduced_motion := false
var glow_enabled := true
var elapsed := 0.0
var particles: Array[Dictionary] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.item_rect_changed.connect(queue_redraw)
	(banner.get_parent() as Control).item_rect_changed.connect(queue_redraw)
	if not reduced_motion:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1982
		var colors := [palette.primary, palette.reward, palette.hazard, palette.color("#ffe1a3")]
		for index in range(84):
			var left := index % 2 == 0
			particles.append({
				"origin": Vector2(0.16 if left else 0.84, 0.3),
				"velocity": Vector2(rng.randf_range(70, 340) * (1 if left else -1),
					rng.randf_range(-500, -180)),
				"delay": rng.randf_range(0, 0.35), "life": rng.randf_range(2.6, 4.1),
				"size": Vector2(rng.randf_range(5, 11), rng.randf_range(2, 4)),
				"angle": rng.randf_range(-PI, PI), "spin": rng.randf_range(-7, 7),
				"color": colors[rng.randi_range(0, colors.size() - 1)]
			})
	set_process(not reduced_motion)
	queue_redraw()

func _process(dt: float) -> void:
	elapsed = minf(elapsed + dt, DURATION)
	banner.pivot_offset = banner.size * 0.5
	if elapsed >= DURATION:
		banner.modulate = Color.WHITE
		banner.scale = Vector2.ONE
		particles.clear()
		set_process(false)
	else:
		banner.modulate.a = 0.78 + 0.22 * (0.5 + 0.5 * cos(elapsed * TAU * 1.25))
		banner.scale = Vector2.ONE * (1.0 + 0.14 * exp(-elapsed * 9.0) * cos(elapsed * 18.0))
	queue_redraw()

func _draw() -> void:
	var area := banner.get_global_rect()
	area.position -= global_position
	area = area.grow_individual(18, 8, 18, 8)
	var fade := 1.0 - smoothstep(DURATION - 0.6, DURATION, elapsed)
	if glow_enabled:
		for radius: float in [22.0, 12.0, 4.0]:
			draw_rect(area.grow(radius), Color(palette.primary, 0.025 * fade))
		if not reduced_motion and elapsed < DURATION:
			var sweep := lerpf(area.position.x - 60, area.end.x + 60, fmod(elapsed * 0.6, 1.0))
			for strip in range(10):
				var x := sweep - float(strip) * 9.0
				var start := maxf(x, area.position.x)
				var end := minf(x + 9.0, area.end.x)
				if end > start:
					draw_rect(Rect2(Vector2(start, area.position.y), Vector2(end - start, area.size.y)),
						Color(palette.primary, 0.14 * (1.0 - float(strip) / 10.0) * fade))
	draw_rect(area, Color(palette.primary, 0.06))
	draw_rect(area, Color(palette.primary, 0.65), false, 1.0)
	for particle: Dictionary in particles:
		var age := elapsed - float(particle.delay)
		if age < 0.0 or age >= float(particle.life):
			continue
		var point: Vector2 = particle.origin * size + particle.velocity * age + Vector2(0, 160 * age * age)
		var color: Color = particle.color
		color.a = 0.9 * (1.0 - smoothstep(float(particle.life) - 0.6, float(particle.life), age))
		draw_set_transform(point, float(particle.angle) + float(particle.spin) * age)
		draw_rect(Rect2(-particle.size * 0.5, particle.size), color)
	draw_set_transform(Vector2.ZERO)
