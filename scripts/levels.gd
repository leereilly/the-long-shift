class_name Campaign
extends RefCounted

const LEVEL_COUNT := 23
const LAYOUT_REVISION := "flow-1"
# Three-star completion times replayed with real two-key physics in tests/run.gd.
const CLEAN_TIMES := [19.88, 30.13, 22.68, 20.36, 46.11, 73.68, 67.03, 63.34,
	49.48, 64.87, 60.91, 75.24, 50.94, 56.12, 63.96, 67.47, 59.65, 69.66,
	68.16, 90.62, 123.76, 146.71]
const WORLDS := ["LEARNING TO SHIFT", "TIGHT SQUEEZE", "GRAVITY SUCKS", "SPECIAL DELIVERY", "SHIFT GETS REAL"]
const WORLD_COLORS := ["54f1d2", "ec80bf", "ac9aff", "ffae70", "ff6c81"]

static func _base(name: String, world: int, size: Vector2, start: Vector2, exit: Vector2, par: float, route: Array) -> Dictionary:
	return {"name": name, "world": world, "bounds": Rect2(Vector2.ZERO, size),
		"start": start, "exit": exit, "angle": 0.0, "par": par,
		"walls": [], "circles": [], "movers": [], "gravity": [], "hazards": [],
		"stars": [], "checkpoints": [], "route": route,
		"hint": "", "precision": false, "burn_target": 3 + world * 2,
		"layout_revision": LAYOUT_REVISION, "guides": []}

static func _circle(x: float, y: float, radius: float) -> Dictionary:
	return {"position": Vector2(x, y), "radius": radius}

static func _slide(x: float, y: float, dx: float, dy: float, radius: float, speed: float, phase := 0.0) -> Dictionary:
	return {"position": Vector2(x, y), "travel": Vector2(dx, dy), "radius": radius,
		"speed": speed, "phase": phase}

static func _bar(x: float, y: float, length: float, speed: float, phase := 0.0) -> Dictionary:
	return {"kind": "rotate", "position": Vector2(x, y), "length": length,
		"width": 8.0, "speed": speed, "phase": phase}

static func _well(x: float, y: float, strength := 1600000.0, influence := 580.0) -> Dictionary:
	return {"position": Vector2(x, y), "strength": strength, "range": influence}

static func all() -> Array[Dictionary]:
	var levels: Array[Dictionary] = []
	var l: Dictionary
	l = _base("A little push", 0, Vector2(2850, 1100), Vector2(220, 550), Vector2(2580, 350), 22,
		[Vector2(750, 550), Vector2(1450, 550), Vector2(2200, 350), Vector2(2580, 350)])
	l.stars = [Vector2(750, 550), Vector2(1450, 550), Vector2(2200, 350)]
	l.star_route = l.route.duplicate()
	l.circles = [_circle(1200, 170, 95), _circle(1920, 930, 100)]
	l.checkpoints = [Vector2(1450, 550)]
	l.hint = "Burn, then coast through the first two stars. Turn toward the third star and exit above."
	levels.append(l)

	l = _base("The long way round", 0, Vector2(3050, 1650), Vector2(220, 1100), Vector2(2750, 950), 30,
		[Vector2(600, 1000), Vector2(850, 500), Vector2(1450, 500),
			Vector2(1750, 1100), Vector2(2300, 1100), Vector2(2750, 950)])
	l.walls = [Rect2(1100, 850, 80, 800), Rect2(2000, 0, 80, 750)]
	l.stars = [Vector2(900, 500), Vector2(1580, 650), Vector2(2300, 1100)]
	l.star_route = [Vector2(600, 1000), Vector2(900, 500), Vector2(1450, 500), Vector2(1580, 650),
		Vector2(1750, 1100), Vector2(2300, 1100), Vector2(2750, 950)]
	l.checkpoints = [Vector2(1450, 500)]
	l.hint = "Coast, turn with either Shift, then burn onto a new heading. Take the wide gaps."
	levels.append(l)

	l = _base("Room to brake", 0, Vector2(3150, 1550), Vector2(220, 650), Vector2(2640, 1000), 27,
		[Vector2(850, 650), Vector2(1500, 650), Vector2(1900, 650),
			Vector2(2180, 1000), Vector2(2640, 1000)])
	l.walls = [Rect2(2460, 0, 70, 730), Rect2(2460, 1270, 70, 280),
		Rect2(2910, 730, 60, 540)]
	l.stars = [Vector2(850, 650), Vector2(1700, 650), Vector2(2360, 1000)]
	l.star_route = [Vector2(850, 650), Vector2(1700, 650), Vector2(2180, 1000),
		Vector2(2360, 1000), Vector2(2640, 1000)]
	l.hint = "Brake before the offset bay: coast, face back along your travel, then burn to slow down."
	l.checkpoints = [Vector2(1500, 650)]
	levels.append(l)

	l = _base("Actually, some brakes", 0, Vector2(2300, 1200), Vector2(220, 600), Vector2(2010, 600), 25,
		[Vector2(800, 600), Vector2(1450, 600), Vector2(2010, 600)])
	l.precision = true
	l.circles = [_circle(1000, 240, 140), _circle(1520, 970, 130)]
	l.stars = [Vector2(700, 600), Vector2(1200, 780), Vector2(1600, 600)]
	l.walls = [Rect2(1910, 0, 260, 430), Rect2(1910, 770, 260, 430),
		Rect2(2180, 430, 35, 340)]
	l.checkpoints = [Vector2(1430, 600)]
	l.hint = "Turn 180 degrees while coasting. Both Shifts fire the brakes."
	levels.append(l)

	l = _base("Thread the needle", 1, Vector2(2400, 1200), Vector2(200, 600), Vector2(2150, 600), 25,
		[Vector2(700, 600), Vector2(1250, 600), Vector2(1800, 600), Vector2(2150, 600)])
	l.walls = [Rect2(700, 0, 65, 450), Rect2(700, 750, 65, 450),
		Rect2(1420, 0, 65, 470), Rect2(1420, 730, 65, 470)]
	l.circles = [_circle(1070, 290, 95), _circle(1780, 930, 90)]
	l.stars = [Vector2(730, 600), Vector2(1450, 600), Vector2(1860, 600)]
	l.checkpoints = [Vector2(1100, 600)]
	l.hint = "Small corrections. Big commitment."
	levels.append(l)

	l = _base("Dogleg days", 1, Vector2(2400, 1500), Vector2(200, 1050), Vector2(2140, 400), 30,
		[Vector2(600, 1050), Vector2(900, 700), Vector2(1000, 350), Vector2(1600, 400), Vector2(2140, 400)])
	l.walls = [Rect2(690, 0, 110, 700), Rect2(1330, 700, 110, 800)]
	l.stars = [Vector2(600, 910), Vector2(1030, 470), Vector2(1780, 400)]
	l.circles = [_circle(1800, 1100, 170)]
	l.checkpoints = [Vector2(1100, 470)]
	l.hint = "Point somewhere new before you get there."
	levels.append(l)

	l = _base("Mind the gap", 1, Vector2(2500, 1200), Vector2(200, 600), Vector2(2240, 600), 27,
		[Vector2(650, 600), Vector2(1250, 600), Vector2(1770, 600), Vector2(2240, 600)])
	l.movers = [_slide(900, 340, 0, 210, 55, 0.95), _slide(1570, 840, 0, 220, 65, 1.1)]
	l.walls = [Rect2(1180, 0, 50, 380), Rect2(1180, 820, 50, 380)]
	l.stars = [Vector2(620, 600), Vector2(1300, 600), Vector2(1940, 600)]
	l.checkpoints = [Vector2(1310, 600)]
	l.hint = "Moving hazards have a rhythm. You have no brakes. Technically."
	levels.append(l)

	l = _base("Turnstile", 1, Vector2(2500, 1300), Vector2(200, 650), Vector2(2230, 650), 28,
		[Vector2(600, 650), Vector2(1000, 650), Vector2(1450, 650), Vector2(1900, 650), Vector2(2230, 650)])
	l.movers = [_bar(950, 480, 300, 0.35, -2.0), _bar(1650, 850, 340, -0.4, -0.4)]
	l.walls = [Rect2(1280, 0, 55, 440), Rect2(1280, 860, 55, 440)]
	l.stars = [Vector2(950, 620), Vector2(1650, 700), Vector2(1960, 650)]
	l.checkpoints = [Vector2(1460, 650)]
	l.hint = "Orange bars rotate. Your best opening is often the quiet one."
	levels.append(l)

	l = _base("Attractive nuisance", 2, Vector2(2600, 1500), Vector2(220, 900), Vector2(2330, 900), 28,
		[Vector2(700, 900), Vector2(1200, 980), Vector2(1700, 1000), Vector2(2330, 900)])
	l.circles = [_circle(1250, 420, 115)]
	l.gravity = [_well(1250, 420)]
	l.stars = [Vector2(720, 880), Vector2(1320, 900), Vector2(1910, 920)]
	l.checkpoints = [Vector2(1770, 980)]
	l.hint = "Gravity bends your path, not your nose."
	levels.append(l)

	l = _base("Orbital etiquette", 2, Vector2(2650, 1700), Vector2(220, 1000), Vector2(2370, 470), 30,
		[Vector2(650, 1100), Vector2(1200, 1250), Vector2(1760, 1100), Vector2(2180, 800), Vector2(2370, 470)])
	l.circles = [_circle(1300, 700, 200)]
	l.gravity = [_well(1300, 700, 2300000.0, 730)]
	l.stars = [Vector2(770, 1110), Vector2(1380, 1190), Vector2(2010, 930)]
	l.checkpoints = [Vector2(1820, 1040)]
	l.hint = "Borrow the curve. Pay it back with a little counter-thrust."
	levels.append(l)

	l = _base("Between two worlds", 2, Vector2(2850, 1600), Vector2(210, 800), Vector2(2580, 800), 30,
		[Vector2(700, 800), Vector2(1300, 800), Vector2(1900, 800), Vector2(2580, 800)])
	l.circles = [_circle(1030, 360, 140), _circle(1790, 1240, 140)]
	l.gravity = [_well(1030, 360, 1800000), _well(1790, 1240, 1800000)]
	l.stars = [Vector2(800, 780), Vector2(1420, 800), Vector2(2130, 820)]
	l.checkpoints = [Vector2(1480, 800)]
	l.hint = "Two gravity wells. One very delicate middle ground."
	levels.append(l)

	l = _base("Slingshot express", 2, Vector2(2900, 1750), Vector2(210, 1050), Vector2(2610, 550), 30,
		[Vector2(750, 1100), Vector2(1350, 1200), Vector2(1900, 1000), Vector2(2300, 750), Vector2(2610, 550)])
	l.circles = [_circle(1400, 690, 180), _circle(2360, 1370, 130)]
	l.gravity = [_well(1400, 690, 2600000, 780)]
	l.movers = [_bar(2140, 330, 250, 0.6)]
	l.stars = [Vector2(1100, 980), Vector2(1530, 960), Vector2(2220, 820)]
	l.star_route = [Vector2(800, 1050), Vector2(1100, 980), Vector2(1530, 960),
		Vector2(1900, 900), Vector2(2220, 820), Vector2(2610, 550)]
	l.checkpoints = [Vector2(1950, 1020)]
	l.hint = "The inner orbit is faster. The outer orbit is kinder."
	levels.append(l)

	l = _base("Precious cargo", 3, Vector2(2450, 1350), Vector2(210, 700), Vector2(2200, 700), 30,
		[Vector2(560, 700), Vector2(1100, 700), Vector2(1660, 700), Vector2(1870, 700), Vector2(2200, 700)])
	l.cargo = Vector2(550, 720)
	l.delivery = Vector2(1850, 700)
	l.stars = [Vector2(800, 700), Vector2(1200, 700), Vector2(1510, 700)]
	l.circles = [_circle(1190, 280, 130), _circle(1490, 1130, 130)]
	l.checkpoints = [Vector2(1140, 700)]
	l.hint = "Fly near the crate to tether it. Slow down at the dashed delivery bay."
	levels.append(l)

	l = _base("Wide load", 3, Vector2(2700, 1450), Vector2(200, 725), Vector2(2430, 725), 30,
		[Vector2(520, 725), Vector2(900, 725), Vector2(1400, 725), Vector2(2050, 725), Vector2(2430, 725)])
	l.cargo = Vector2(520, 745)
	l.delivery = Vector2(2100, 725)
	l.walls = [Rect2(1030, 0, 65, 490), Rect2(1030, 860, 65, 590),
		Rect2(1650, 0, 65, 590), Rect2(1650, 960, 65, 490)]
	l.stars = [Vector2(870, 725), Vector2(1350, 725), Vector2(1830, 725)]
	l.checkpoints = [Vector2(1410, 725)]
	l.hint = "You fit. Does the thing behind you fit?"
	levels.append(l)

	l = _base("Handle with flair", 3, Vector2(2800, 1700), Vector2(210, 1100), Vector2(2530, 650), 30,
		[Vector2(550, 1100), Vector2(950, 1150), Vector2(1480, 1050), Vector2(1900, 750), Vector2(2180, 650), Vector2(2530, 650)])
	l.cargo = Vector2(530, 1120)
	l.delivery = Vector2(2180, 650)
	l.circles = [_circle(1240, 650, 220), _circle(1900, 1370, 150)]
	l.stars = [Vector2(820, 1150), Vector2(1450, 1080), Vector2(1930, 740)]
	l.checkpoints = [Vector2(1550, 1050)]
	l.hint = "Take the outside line. Your cargo cuts corners."
	levels.append(l)

	l = _base("Fragile, not timid", 3, Vector2(2850, 1550), Vector2(220, 800), Vector2(2580, 800), 30,
		[Vector2(530, 800), Vector2(1050, 800), Vector2(1600, 800), Vector2(2230, 800), Vector2(2580, 800)])
	l.cargo = Vector2(530, 820)
	l.delivery = Vector2(2250, 800)
	l.movers = [_slide(1050, 330, 0, 220, 60, 0.8), _bar(1710, 1150, 340, -0.7)]
	l.walls = [Rect2(1390, 0, 60, 560), Rect2(1390, 1040, 60, 510)]
	l.walls.append(Rect2(1900, 0, 60, 650))
	l.walls.append(Rect2(1900, 950, 60, 600))
	l.stars = [Vector2(850, 800), Vector2(1450, 800), Vector2(1900, 800)]
	l.checkpoints = [Vector2(1540, 800)]
	l.hint = "Wait for the opening. Keep the tether out of trouble."
	levels.append(l)

	l = _base("Rush hour", 4, Vector2(2900, 1550), Vector2(200, 775), Vector2(2630, 775), 28,
		[Vector2(700, 775), Vector2(1200, 775), Vector2(1800, 775), Vector2(2300, 775), Vector2(2630, 775)])
	l.walls = [Rect2(760, 0, 60, 590), Rect2(760, 960, 60, 590),
		Rect2(1970, 0, 60, 610), Rect2(1970, 940, 60, 610)]
	l.movers = [_slide(1360, 430, 0, 240, 65, 1.4), _bar(2200, 1120, 360, -1.0)]
	l.stars = [Vector2(790, 775), Vector2(1550, 775), Vector2(2000, 775)]
	l.checkpoints = [Vector2(1650, 775)]
	l.hint = "Everything moves. Including your personal best."
	levels.append(l)

	l = _base("Heavy traffic", 4, Vector2(3000, 1750), Vector2(220, 1000), Vector2(2720, 1000), 30,
		[Vector2(650, 1000), Vector2(1200, 1120), Vector2(1700, 1120), Vector2(2200, 1000), Vector2(2720, 1000)])
	l.circles = [_circle(1400, 560, 160)]
	l.gravity = [_well(1400, 560, 2400000, 700)]
	l.movers = [_bar(2160, 650, 370, 0.9)]
	l.walls = [Rect2(850, 1260, 70, 490), Rect2(2000, 0, 70, 660)]
	l.stars = [Vector2(780, 1030), Vector2(1450, 1100), Vector2(2300, 1000)]
	l.checkpoints = [Vector2(1770, 1120)]
	l.hint = "Fight the pull, not the controls."
	levels.append(l)

	l = _base("Signed, sealed, shifted", 4, Vector2(3050, 1650), Vector2(220, 825), Vector2(2780, 825), 30,
		[Vector2(520, 825), Vector2(1000, 825), Vector2(1550, 825), Vector2(2100, 825), Vector2(2430, 825), Vector2(2780, 825)])
	l.cargo = Vector2(530, 845)
	l.delivery = Vector2(2440, 825)
	l.walls = [Rect2(1000, 0, 60, 620), Rect2(1000, 1030, 60, 620),
		Rect2(1820, 0, 60, 610), Rect2(1820, 1040, 60, 610)]
	l.movers = [_slide(1460, 360, 0, 260, 65, 1.0), _bar(2160, 1200, 380, -0.9)]
	l.stars = [Vector2(1030, 825), Vector2(1560, 825), Vector2(2110, 825)]
	l.checkpoints = [Vector2(1610, 825)]
	l.hint = "An express delivery. No pressure. Except all the pressure."
	levels.append(l)

	l = _base("Shift happens", 4, Vector2(3400, 1850), Vector2(210, 1150), Vector2(3110, 850), 30,
		[Vector2(510, 1150), Vector2(950, 1250), Vector2(1500, 1300), Vector2(2020, 1150),
			Vector2(2420, 900), Vector2(2740, 850), Vector2(3110, 850)])
	l.cargo = Vector2(510, 1170)
	l.delivery = Vector2(2740, 850)
	l.circles = [_circle(1400, 700, 220), _circle(2300, 1520, 150)]
	l.gravity = [_well(1400, 700, 2400000, 730)]
	l.walls = [Rect2(2070, 0, 70, 770), Rect2(2070, 1390, 70, 460)]
	l.movers = [_bar(2490, 470, 390, 0.85), _slide(1000, 1540, 160, 0, 55, 0.8)]
	l.stars = [Vector2(900, 1210), Vector2(1620, 1280), Vector2(2390, 980)]
	l.checkpoints = [Vector2(1720, 1250), Vector2(2480, 920)]
	l.precision = true
	l.fuel_burn = 4.5
	l.hint = "Two keys. One last delivery. You know what to do."
	levels.append(l)
	# Keep the authored safe routes; one collectible asks for a deliberate side trip.
	var detours := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO,
		Vector2.ZERO, Vector2(1080, 700), Vector2(1030, 350), Vector2(1300, 700),
		Vector2.ZERO, Vector2(1320, 800), Vector2(1380, 1260), Vector2(1420, 900),
		Vector2.ZERO, Vector2(1200, 740), Vector2(1350, 800), Vector2(1450, 1180),
		Vector2(1550, 850), Vector2(1550, 920), Vector2(1450, 1180),
		Vector2(1560, 900), Vector2(1620, 1180)]
	for i in range(levels.size()):
		levels[i].number = i + 1
		if detours[i] != Vector2.ZERO:
			levels[i].stars[1] = detours[i]
		if not levels[i].has("star_route"):
			var collection_route: Array = levels[i].route.duplicate()
			for star: Vector2 in levels[i].stars:
				if not collection_route.has(star):
					collection_route.append(star)
			collection_route.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
			levels[i].star_route = collection_route
		if i >= 3:
			levels[i].hint += " Collect all three stars to unlock the exit."
		FlightHazards.populate(levels[i], i + 1)
		CampaignExpansion.apply(levels[i], i + 1)
		CampaignExpansion.add_crossing(levels[i])
		_add_flow_guidance(levels[i], i + 1)
	levels.append(_vertical_station())
	levels.append(_spiral_maze())
	var procedural := _base("Uncharted shift", 4, Vector2(7800, 6000),
		Vector2(650, 600), Vector2(7150, 5400), 200, [])
	procedural.procedural = true
	procedural.fuel_burn = 1.0
	procedural.burn_target = 40
	procedural.hint = "Thirty rooms, marked roles, and connecting loops. Collect three stars, then find the exit.\nCrash or RETRY keeps this seed. NEW MAZE charts another; ranked mazes stay fixed."
	var rng := RandomNumberGenerator.new()
	rng.seed = 0
	levels.append(ProceduralCourse.generate(procedural, rng))
	for index in range(levels.size()):
		var level: Dictionary = levels[index]
		level.number = index + 1
		_add_star_orbits(level)
		set_medal_times(level, float(level.medal_reference) if level.get("procedural", false) else CLEAN_TIMES[index])
	return levels

static func set_medal_times(level: Dictionary, reference: float) -> void:
	level.medal_times = {"gold": ceilf(reference * 1.05 / 5.0) * 5.0,
		"silver": ceilf(reference * 1.35 / 5.0) * 5.0,
		"bronze": ceilf(reference * 2.0 / 5.0) * 5.0}
	level.par = level.medal_times.gold

static func _add_flow_guidance(level: Dictionary, number: int) -> void:
	var lessons := [
		"ONE BURN, TWO STARS / Coast first; curve toward home.",
		"PLAN THE BEND / Turn your nose before changing your travel.",
		"BRAKE EARLY / Clear the drift lane, then reverse and counter-thrust.",
		"SOFT DOCK / Line up the final star and arrive below 95 m/s.",
		"PRECISION / Broad, offset, then tighter. Correct between gates.",
		"THE RETURN / Preview the gantry. Leave space before turning back.",
		"YOUR CHOICE / Time the fast shutter or take the always-open lower lane.",
		"FIND THE RHYTHM / Rotor, recovery, then the paired machinery.",
		"BORROW THE CURVE / Learn the pull before meeting the patrol.",
		"INTERCEPT, DON'T CHASE / Meet the orbiting star ahead of its path.",
		"THE HANDOFF / Recover between opposing gravity wells.",
		"SLINGSHOT / Take the inner curve; optional salvage restores 8% fuel.",
		"LEARN THE TOW / Broad bends first. Settle the crate before delivery.",
		"OUTSIDE LINE / Offset gates need room for the trailing crate.",
		"LOCKED CHARGE / Dodge the aim line, then choose your towing route.",
		"FULL TETHER / Machinery, a quiet straight, then one final tow.",
		"READ THE CROSSING / Watch both lanes before you commit.",
		"STAGED TRAFFIC / Gravity, a crossing, then a locked charge.",
		"EXPRESS RETURN / Preview the bay. Brake before the switchback.",
		"THE FINAL DELIVERY / Orbit, machinery, recovery, route choice, soft dock."
	]
	level.flow_goal = lessons[number - 1]
	level.hint += "\n" + str(level.flow_goal)
	if number <= 4:
		var positions := [Vector2(1740, 550), Vector2(700, 830),
			Vector2(1400, 650), Vector2(1420, 600)]
		level.guides.append({"position": positions[number - 1],
			"direction": Vector2.LEFT if number >= 3 else Vector2(1, -0.5).normalized(),
			"kind": "brake" if number >= 3 else "turn",
			"label": ["COAST / THEN CURVE UP", "PREPARE THE NEXT HEADING",
				"TURN BACK / THEN BURN", "BRAKE / SOFT DOCK AHEAD"][number - 1]})
	else:
		var origin: Vector2 = level.course_origin
		level.guides.append({"position": origin + Vector2(250, 0),
			"direction": Vector2.RIGHT, "kind": "recovery", "label": "RECOVER / PLAN THE NEXT LINE"})
		var finish: Vector2 = level.delivery if level.has("cargo") else level.exit
		var return_leg := number in [6, 19]
		level.guides.append({"position": finish + Vector2(450 if return_leg else -550, 0),
			"direction": Vector2.RIGHT if return_leg else Vector2.LEFT,
			"kind": "brake", "label": "SETTLE THE TOW / BAY AHEAD" if level.has("cargo") else "PREPARE FINAL APPROACH"})
	if number == 3:
		level.hazards = [{"kind": "asteroid", "lane": Rect2(590, 480, 60, 300),
			"radius": 22.0, "speed": 55.0, "phase": 120.0}]
	if number == 9:
		for actor: Dictionary in level.hazards:
			if actor.kind == "patrol":
				actor.lane = Rect2(level.course_origin + Vector2(1250, 80), Vector2(220, 240))
	if number == 15:
		for actor: Dictionary in level.hazards:
			if actor.kind == "interceptor":
				actor.lane = Rect2(level.course_origin + Vector2(550, -370), Vector2(160, 80))
				actor.arena = Rect2(level.course_origin + Vector2(350, -450), Vector2(600, 650))
	if number in [6, 19]:
		level.guides.append({"position": level.course_origin + Vector2(1900, -320),
			"direction": Vector2.LEFT, "kind": "brake", "label": "RETURN LEG BELOW / BRAKE BEFORE TURN"})
	if number in [11, 12, 16, 20]:
		level.guides.append({"position": level.course_origin + Vector2(2050, 200),
			"direction": Vector2.RIGHT, "kind": "recovery", "label": "QUIET COAST / STRAIGHTEN UP"})
	if number in [17, 18]:
		level.guides.append({"position": level.encounter_crossing - Vector2(400, 0),
			"direction": Vector2.DOWN, "kind": "turn", "label": "TRAFFIC AHEAD / OUTER LANE BELOW"})

static func _add_star_orbits(level: Dictionary) -> void:
	var orbits := {}
	for index in range(level.stars.size()):
		if index in level.get("fixed_stars", []):
			continue
		var star: Vector2 = level.stars[index]
		var nearest: Dictionary = {}
		var distance := INF
		for well: Dictionary in level.gravity:
			var separation := star.distance_to(well.position)
			if separation < float(well.get("range", 600.0)) and separation < distance:
				nearest = well
				distance = separation
		if nearest.is_empty():
			continue
		var center: Vector2 = nearest.position
		var bounds: Rect2 = level.bounds
		var edge := minf(minf(center.x - bounds.position.x, bounds.end.x - center.x),
			minf(center.y - bounds.position.y, bounds.end.y - center.y))
		var radius := minf(distance, edge - 50.0)
		while radius >= 80.0:
			if _clear_orbit(level, center, radius):
				var offset := (star - center).normalized() * radius
				orbits[index] = {"center": center, "offset": offset, "speed": -0.025}
				level.stars[index] = center + offset
				for key: String in ["route", "star_route", "fast_star_route", "bypass_star_route"]:
					if not level.has(key):
						continue
					for waypoint in range(level[key].size()):
						if level[key][waypoint] == star:
							level[key][waypoint] = level.stars[index]
				break
			radius -= 20.0
	if not orbits.is_empty():
		level.star_orbits = orbits

static func _clear_orbit(level: Dictionary, center: Vector2, radius: float) -> bool:
	for wall: Rect2 in level.walls:
		var nearest := center.distance_to(center.clamp(wall.position, wall.end))
		var farthest := 0.0
		for corner: Vector2 in [wall.position, wall.end,
			Vector2(wall.position.x, wall.end.y), Vector2(wall.end.x, wall.position.y)]:
			farthest = maxf(farthest, center.distance_to(corner))
		if radius + 45.0 >= nearest and radius - 45.0 <= farthest:
			return false
	for circle: Dictionary in level.circles:
		if absf(center.distance_to(circle.position) - radius) <= float(circle.radius) + 45.0:
			return false
	return true

static func _vertical_station() -> Dictionary:
	var l := _base("Down is the long way up", 4, Vector2(3900, 6000),
		Vector2(450, 400), Vector2(1600, 4300), 105,
		[Vector2(450, 4800), Vector2(450, 5500), Vector2(3350, 5500),
			Vector2(3350, 1400), Vector2(3350, 550), Vector2(2450, 550),
			Vector2(2450, 1700), Vector2(1350, 1900), Vector2(1350, 2800),
			Vector2(2450, 3100), Vector2(2450, 4050), Vector2(1600, 4300)])
	l.angle = PI * 0.5
	l.fuel_burn = 2.0
	l.burn_target = 24
	l.walls = [
		Rect2(900, 0, 80, 5200), Rect2(2820, 1050, 80, 4150),
		Rect2(980, 1200, 1100, 80), Rect2(1640, 2400, 1180, 80),
		Rect2(980, 3600, 1100, 80), Rect2(980, 4800, 1840, 80),
		Rect2(1750, 1280, 80, 370), Rect2(1920, 2480, 80, 350),
		Rect2(1750, 3680, 80, 300)]
	l.stars = [Vector2(1300, 1850), Vector2(2450, 2940), Vector2(1250, 4200)]
	l.star_route = [
		Vector2(450, 4800), Vector2(450, 5500), Vector2(3350, 5500),
		Vector2(3350, 1400), Vector2(3350, 550), Vector2(2450, 550),
		Vector2(2450, 1850), Vector2(1300, 1850), Vector2(1350, 2940),
		Vector2(2450, 2940), Vector2(2450, 4200), Vector2(1250, 4200), l.exit]
	l.checkpoints = [Vector2(450, 4800), Vector2(3350, 5500), Vector2(3350, 1400),
		Vector2(2450, 550), Vector2(1350, 2800), Vector2(2450, 4050)]
	l.sections = [
		{"position": l.start, "label": "THE DROP / POINT DOWN, BURN, THEN COAST"},
		{"position": Vector2(450, 4600), "label": "BRAKE BEFORE THE SUMP"},
		{"position": Vector2(1900, 5500), "label": "THE SUMP / TURN RIGHT, THEN CLIMB", "recovery": true},
		{"position": Vector2(3350, 3000), "label": "THE LONG WAY UP / COAST UP THE SHAFT"},
		{"position": Vector2(2450, 550), "label": "CROW'S NEST / ENTER THE CHAMBERS", "recovery": true},
		{"position": Vector2(2450, 1700), "label": "THE DIVIDED ROOM / EXPLORE LEFT"},
		{"position": Vector2(1350, 2800), "label": "THE RETURN ROOM / EXPLORE RIGHT"},
		{"position": Vector2(2450, 4050), "label": "HOME BELOW / EXIT LEFT"}]
	l.hint = "A VVVVVV-inspired station: descend the left shaft, climb the right, then explore the rooms.\nCollect all three stars. Counter-thrust before each turn."
	l.guides = [
		{"position": Vector2(450, 4400), "direction": Vector2.UP, "kind": "brake", "label": "SUMP BELOW / REVERSE EARLY"},
		{"position": Vector2(3350, 3100), "direction": Vector2.UP, "kind": "recovery", "label": "COAST CLIMB / SAVE YOUR BURNS"},
		{"position": Vector2(2450, 550), "direction": Vector2.DOWN, "kind": "turn", "label": "CROW'S NEST / THREE CHAMBERS BELOW"}]
	_scale_course(l, Vector2(1.0, 0.78))
	l.shafts = [{"x": 450.0, "top": 312.0, "bottom": 4290.0},
		{"x": 3350.0, "top": 429.0, "bottom": 4290.0}]
	l.flow_goal = "DESCEND / COAST CLIMB / EXPLORE THE CHAMBERS"
	return l

static func _spiral_maze() -> Dictionary:
	var l := _base("Coil me maybe", 4, Vector2(4200, 4200),
		Vector2(325, 325), Vector2(1900, 2275), 145,
		[Vector2(3875, 325), Vector2(3875, 3875), Vector2(325, 3875),
			Vector2(325, 975), Vector2(3225, 975), Vector2(3225, 3225),
			Vector2(975, 3225), Vector2(975, 1625), Vector2(2575, 1625),
			Vector2(2575, 2575), Vector2(1625, 2575), Vector2(1625, 2275),
			Vector2(1900, 2275)])
	l.fuel_burn = 2.0
	l.burn_target = 28
	l.walls = [
		Rect2(0, 610, 3590, 80), Rect2(3510, 610, 80, 2980),
		Rect2(610, 3510, 2980, 80), Rect2(610, 1260, 80, 2330),
		Rect2(610, 1260, 2330, 80), Rect2(2860, 1260, 80, 1680),
		Rect2(1260, 2860, 1680, 80), Rect2(1260, 1910, 80, 1030),
		Rect2(1260, 1910, 1030, 80), Rect2(2210, 1910, 80, 500)]
	l.stars = [Vector2(3875, 2200), Vector2(3225, 2200), Vector2(2575, 2200)]
	l.star_route = [
		Vector2(3875, 325), l.stars[0], Vector2(3875, 3875), Vector2(325, 3875),
		Vector2(325, 975), Vector2(3225, 975), l.stars[1], Vector2(3225, 3225),
		Vector2(975, 3225), Vector2(975, 1625), Vector2(2575, 1625), l.stars[2],
		Vector2(2575, 2575), Vector2(1625, 2575), Vector2(1625, 2275), l.exit]
	l.checkpoints = [Vector2(325, 3875), Vector2(3225, 975), Vector2(975, 3225),
		Vector2(2575, 1625), Vector2(1625, 2575)]
	l.sections = [
		{"position": l.start, "label": "OUTER COIL / FOLLOW THE WALL CLOCKWISE"},
		{"position": Vector2(3875, 325), "label": "BRAKE / TURN DOWN"},
		{"position": Vector2(325, 3875), "label": "FIRST RETURN / CLIMB", "recovery": true},
		{"position": Vector2(3225, 975), "label": "SECOND WIND / FOLLOW THE COIL IN"},
		{"position": Vector2(975, 3225), "label": "INNER COIL / SHORTER LEGS", "recovery": true},
		{"position": Vector2(2575, 1625), "label": "LAST LOOP / BRAKE EARLY"},
		{"position": Vector2(1625, 2575), "label": "THE HEART / EXIT ABOVE"}]
	l.hint = "Wind clockwise through the spiral to its heart. Collect all three stars to unlock the exit.\nCoast on the long legs; counter-thrust before each corner. Inner turns arrive sooner."
	l.walls.remove_at(1)
	l.walls.append(Rect2(3510, 610, 80, 1390))
	l.walls.append(Rect2(3510, 2400, 80, 1190))
	l.walls.append(Rect2(2940, 1500, 110, 80))
	l.walls.append(Rect2(3400, 2500, 110, 80))
	l.walls.append(Rect2(2290, 2150, 100, 70))
	l.fast_star_route = l.star_route.slice(0, 2) + l.star_route.slice(6)
	l.bypass_star_route = l.star_route.duplicate()
	l.guides = [
		{"position": Vector2(3800, 2200), "direction": Vector2.LEFT, "kind": "turn", "label": "EXPERT CUT / NEXT STAR THROUGH THE WALL"},
		{"position": Vector2(3225, 1350), "direction": Vector2.DOWN, "kind": "turn", "label": "OFFSET BAFFLES / MAKE SMALL CORRECTIONS"},
		{"position": Vector2(2575, 1850), "direction": Vector2.UP, "kind": "brake", "label": "INNER COIL / SHORTER LEGS"}]
	_scale_course(l, Vector2(0.8, 0.8))
	l.flow_goal = "OUTER SPEED / MIDDLE CHICANE / INNER PRECISION"
	return l

static func _scale_course(level: Dictionary, scale: Vector2) -> void:
	level.bounds = Rect2(level.bounds.position * scale, level.bounds.size * scale)
	for key: String in ["start", "exit"]:
		level[key] *= scale
	for key: String in ["route", "star_route", "fast_star_route", "bypass_star_route", "stars", "checkpoints"]:
		if level.has(key):
			for index in range(level[key].size()):
				level[key][index] *= scale
	for index in range(level.walls.size()):
		var wall: Rect2 = level.walls[index]
		level.walls[index] = Rect2(wall.position * scale, wall.size * scale)
	for key: String in ["sections", "guides"]:
		for item: Dictionary in level.get(key, []):
			item.position *= scale

static func endless_level() -> Dictionary:
	var l := _base("The long shift", 0, Vector2(10000, 1000), Vector2(200, 500), Vector2(999999, 500), 0, [])
	l.hint = "Fly right. Stay alive. There is no final frontier."
	return l
