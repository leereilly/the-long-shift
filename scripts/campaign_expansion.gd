class_name CampaignExpansion
extends RefCounted

# Coordinates are relative to the old map's right edge and the arrival lane.
# Each entry can be removed independently without changing flight/save IDs.
const COURSES := {
	5: {"par": 36.0, "lesson": "PRECISION / Align early. Coast through the opening, then correct.",
		"path": [Vector2(250, 0), Vector2(750, -160), Vector2(1450, 160), Vector2(2000, 160)],
		"gates": [Vector3(750, -160, 400), Vector3(1550, 160, 340)]},
	6: {"par": 42.0, "lesson": "TWIST / Climb first, then turn back across the gantry.",
		"path": [Vector2(250, 0), Vector2(850, 0), Vector2(1450, -420),
			Vector2(2100, -420), Vector2(2100, 380), Vector2(1350, 380)],
		"walls": [Rect2(1100, 40, 750, 100)],
		"rocks": [Vector3(1750, -70, 95)]},
	7: {"par": 42.0, "lesson": "TIMED SHUTTERS / Dashed is open. Watch the countdown; the lower lane always bypasses.",
		"path": [Vector2(250, 0), Vector2(550, 0), Vector2(650, 460),
			Vector2(1350, 460), Vector2(1650, 0), Vector2(2200, 0)],
		"shortcut": [Vector2(550, 0), Vector2(1200, 0), Vector2(1650, 0)],
		"shutter": Vector2(1000, 0)},
	8: {"par": 60.0, "lesson": "FINALE / Time the machinery, coast through recovery, then choose your line.",
		"path": [Vector2(250, 0), Vector2(850, -320), Vector2(1500, -320),
			Vector2(2000, 300), Vector2(2700, 300), Vector2(3300, 0)],
		"gates": [Vector3(850, -320, 420), Vector3(2350, 300, 440)],
		"bars": [Vector3(1250, -180, 340), Vector3(2700, 450, 340)]},
	9: {"par": 40.0, "lesson": "DEVELOP / Take the outer orbit; the inner star asks for counter-thrust.",
		"path": [Vector2(250, 0), Vector2(800, 200), Vector2(1400, 200), Vector2(2100, 0)],
		"rocks": [Vector3(1100, -300, 120)], "wells": [Vector3(1100, -300, 1600000)]},
	10: {"par": 46.0, "lesson": "TWIST / Climb around the well, or time the inner shutter.",
		"path": [Vector2(250, 0), Vector2(550, 0), Vector2(650, 460),
			Vector2(1350, 460), Vector2(1650, 0), Vector2(2400, -300)],
		"shortcut": [Vector2(550, 0), Vector2(1200, 0), Vector2(1650, 0)],
		"shutter": Vector2(1000, 0),
		"rocks": [Vector3(2050, 280, 100)], "wells": [Vector3(2050, 280, 1300000)]},
	11: {"par": 48.0, "lesson": "TWIST / A rising S-curve joins opposing pulls. Recover between them.",
		"path": [Vector2(250, 0), Vector2(800, -320), Vector2(1450, -320),
			Vector2(2050, 300), Vector2(2650, 300)],
		"rocks": [Vector3(1050, 260, 110), Vector3(2200, -300, 110)],
		"wells": [Vector3(1050, 260, 1500000), Vector3(2200, -300, 1500000)],
		"gates": [Vector3(1700, -80, 650)]},
	12: {"par": 66.0, "lesson": "FINALE / An orbital loop, a quiet coast, then the timed inner line.",
		"path": [Vector2(250, 0), Vector2(750, -350), Vector2(1450, -350),
			Vector2(2050, 200), Vector2(2450, 200), Vector2(2550, 650),
			Vector2(3150, 650), Vector2(3450, 200), Vector2(4000, 200)],
		"rocks": [Vector3(1300, 230, 160)], "wells": [Vector3(1300, 230, 1900000)],
		"shortcut": [Vector2(2450, 200), Vector2(3000, 200), Vector2(3450, 200)],
		"shutter": Vector2(2800, 200)},
	13: {"par": 42.0, "lesson": "DEVELOP / Carry the load through broad bends; settle before delivery.",
		"path": [Vector2(250, 0), Vector2(800, -240), Vector2(1450, 240), Vector2(2200, 240)],
		"gates": [Vector3(850, -240, 650), Vector3(1600, 240, 650)]},
	14: {"par": 48.0, "lesson": "TWIST / A cargo chicane. Leave room for the crate to swing.",
		"path": [Vector2(250, 0), Vector2(850, -300), Vector2(1500, -300),
			Vector2(2100, 300), Vector2(2750, 300)],
		"gates": [Vector3(850, -300, 580), Vector3(2100, 300, 580)],
		"rocks": [Vector3(1500, 310, 120)]},
	15: {"par": 52.0, "lesson": "TWIST / Take the lower cargo lane, or carry the whole tether through the shutter.",
		"path": [Vector2(250, 0), Vector2(550, 0), Vector2(650, 500),
			Vector2(1400, 500), Vector2(1750, 0), Vector2(2600, 0)],
		"shortcut": [Vector2(550, 0), Vector2(1250, 0), Vector2(1750, 0)],
		"shutter": Vector2(1000, 0)},
	16: {"par": 68.0, "lesson": "FINALE / Thread, coast, then negotiate the machinery with your cargo.",
		"path": [Vector2(250, 0), Vector2(850, -320), Vector2(1500, -320),
			Vector2(1900, -320), Vector2(2250, 320), Vector2(2750, 320), Vector2(3450, 0)],
		"gates": [Vector3(850, -320, 580), Vector3(2250, 320, 580)],
		"bars": [Vector3(1500, -120, 300), Vector3(2850, 70, 300)]},
	17: {"par": 48.0, "lesson": "DEVELOP / Traffic crosses the high-speed line. The outer lane gives you time.",
		"path": [Vector2(250, 0), Vector2(850, -300), Vector2(1500, -300),
			Vector2(2100, 300), Vector2(2800, 300)],
		"gates": [Vector3(850, -300, 440), Vector3(2100, 300, 440)],
		"crossing": Vector2(1500, -300)},
	18: {"par": 55.0, "lesson": "TWIST / Gravity, a timed shortcut, and crossing traffic. Rest between commits.",
		"path": [Vector2(250, 0), Vector2(550, 0), Vector2(650, 480),
			Vector2(1400, 480), Vector2(1750, 0), Vector2(2750, 0)],
		"shortcut": [Vector2(550, 0), Vector2(1250, 0), Vector2(1750, 0)],
		"shutter": Vector2(1000, 0), "crossing": Vector2(2250, 0),
		"rocks": [Vector3(2200, -500, 100)], "wells": [Vector3(2200, -500, 1300000)]},
	19: {"par": 60.0, "lesson": "TEST / A delivery switchback. Brake before the return leg, not inside it.",
		"path": [Vector2(250, 0), Vector2(850, -350), Vector2(1550, -350),
			Vector2(2250, -350), Vector2(2250, 450), Vector2(1450, 450)],
		"walls": [Rect2(1000, -40, 950, 100)],
		"bars": [Vector3(1550, -650, 300)]},
	20: {"par": 85.0, "lesson": "FINAL FLIGHT / Orbit, climb, recover, choose a shutter line, then land the delivery.",
		"path": [Vector2(250, 0), Vector2(850, -380), Vector2(1550, -380),
			Vector2(2200, 200), Vector2(2550, 200), Vector2(2650, 700),
			Vector2(3400, 700), Vector2(3750, 200), Vector2(4450, 200)],
		"rocks": [Vector3(1250, 230, 150)], "wells": [Vector3(1250, 230, 1700000)],
		"bars": [Vector3(1900, -650, 300)],
		"shortcut": [Vector2(2550, 200), Vector2(3250, 200), Vector2(3750, 200)],
		"shutter": Vector2(3000, 200)}
}

static func apply(level: Dictionary, number: int) -> void:
	if not COURSES.has(number):
		return
	var course: Dictionary = COURSES[number]
	var height := maxf(level.bounds.size.y, 2400.0 if number == 20 else 2100.0)
	var origin := Vector2(level.bounds.end.x, clampf(level.exit.y, 750.0, height - 1000.0))
	level.course_origin = origin
	var path: Array = []
	for point: Vector2 in course.path:
		path.append(origin + point)
	var right_edge := origin.x
	for point: Vector2 in path:
		right_edge = maxf(right_edge, point.x)
	level.bounds.size = Vector2(right_edge + 400, height)
	level.par = course.par
	level.burn_target += 4 if number % 4 != 0 else 7
	level.hint += "\n" + str(course.lesson)
	level.sections = [
		{"position": level.start, "label": "INTRODUCE / " + str(level.name).to_upper()},
		{"position": path[0], "label": "", "recovery": true},
		{"position": path[1], "label": "" if str(course.lesson).begins_with("TIMED") else str(course.lesson).split(" / ")[0]}]
	level.checkpoints.append(path[0])
	if number % 4 == 0:
		level.sections.append({"position": path[-3], "label": "FINAL APPROACH"})
		level.checkpoints.append(path[-3])
	for gate: Vector3 in course.get("gates", []):
		var center := origin + Vector2(gate.x, gate.y)
		level.walls.append(Rect2(center.x - 25, 0, 50, center.y - gate.z * 0.5))
		level.walls.append(Rect2(center.x - 25, center.y + gate.z * 0.5,
			50, height - center.y - gate.z * 0.5))
	for wall: Rect2 in course.get("walls", []):
		level.walls.append(Rect2(origin + wall.position, wall.size))
	for rock: Vector3 in course.get("rocks", []):
		level.circles.append({"position": origin + Vector2(rock.x, rock.y), "radius": rock.z})
	for well: Vector3 in course.get("wells", []):
		level.gravity.append({"position": origin + Vector2(well.x, well.y),
			"strength": well.z, "range": 650.0})
	for bar: Vector3 in course.get("bars", []):
		level.movers.append({"kind": "rotate", "position": origin + Vector2(bar.x, bar.y),
			"length": bar.z, "width": 8.0, "speed": 0.45, "phase": -0.5})
	var old_star: Vector2 = level.stars[2]
	var mastery_path: Array = path.duplicate()
	if course.has("shortcut"):
		var shortcut: Array = []
		for point: Vector2 in course.shortcut:
			shortcut.append(origin + point)
		var branch := path.find(shortcut.front())
		var rejoin := path.find(shortcut.back())
		mastery_path = path.slice(0, branch)
		mastery_path.append_array(shortcut)
		mastery_path.append_array(path.slice(rejoin + 1))
		level.shortcut_route = shortcut
		level.stars[2] = shortcut.back()
		level.fixed_stars = [2]
		var center: Vector2 = origin + course.shutter
		level.shutters = [{"position": center, "gap": 340.0 if not level.has("cargo") else 420.0,
			"width": 32.0, "period": 9.0, "open_time": 6.0,
			"travel_time": 0.6, "warning": 1.5, "phase": 0.0}]
		var half_gap := float(level.shutters[0].gap) * 0.5
		level.walls.append(Rect2(center.x - 16, 0, 32, center.y - half_gap))
		level.walls.append(Rect2(center.x - 16, center.y + half_gap, 32, 90))
	else:
		level.stars[2] = path[2]
	level.star_route.erase(old_star)
	var collection_prefix: Array = level.star_route.duplicate()
	level.route.append_array(path)
	level.star_route.append_array(mastery_path)
	var finish: Vector2 = path.back()
	level.exit = finish + Vector2(280, 0)
	if level.has("cargo"):
		level.delivery = finish
		level.route[-1] = finish
		level.star_route[-1] = finish
	level.route.append(level.exit)
	level.star_route.append(level.exit)
	if course.has("shortcut"):
		level.fast_star_route = level.star_route.duplicate()
		level.bypass_star_route = collection_prefix + path + [level.exit]
		level.star_route = level.bypass_star_route.duplicate()
		level.guides.append({"position": origin + course.shortcut[0],
			"direction": Vector2.RIGHT, "label": "FAST / WATCH SHUTTER", "kind": "turn"})
		level.guides.append({"position": path[2], "direction": Vector2.RIGHT,
			"label": "SAFE / ALL STARS THIS WAY", "kind": "recovery"})
	if course.has("crossing"):
		level.encounter_crossing = origin + course.crossing

static func add_crossing(level: Dictionary) -> void:
	if not level.has("encounter_crossing"):
		return
	var center: Vector2 = level.encounter_crossing
	level.hazards.append({"kind": "asteroid", "lane": Rect2(center - Vector2(30, 210), Vector2(60, 420)),
		"radius": 22.0, "speed": 55.0, "phase": 0.0})
	if level.number == 17:
		level.hazards.append({"kind": "debris",
			"lane": Rect2(center + Vector2(450, -100), Vector2(220, 200)),
			"radius": 18.0, "speed": 38.0, "phase": 40.0})
	if level.number == 18:
		level.hazards.append({"kind": "interceptor",
			"lane": Rect2(center + Vector2(220, 200), Vector2(160, 80)),
			"arena": Rect2(center + Vector2(-60, -100), Vector2(500, 450)),
			"radius": 18.0, "speed": 190.0, "phase": 0.0})
