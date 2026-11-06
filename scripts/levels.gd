class_name Campaign
extends RefCounted

const WORLDS := ["LEARNING TO SHIFT", "TIGHT SQUEEZE", "GRAVITY SUCKS", "SPECIAL DELIVERY", "SHIFT GETS REAL"]
const WORLD_COLORS := ["54f1d2", "ec80bf", "ac9aff", "ffae70", "ff6c81"]

static func _base(name: String, world: int, size: Vector2, start: Vector2, exit: Vector2, par: float, route: Array) -> Dictionary:
	return {"name": name, "world": world, "bounds": Rect2(Vector2.ZERO, size),
		"start": start, "exit": exit, "angle": 0.0, "par": par,
		"walls": [], "circles": [], "movers": [], "gravity": [], "hazards": [],
		"stars": [], "checkpoints": [], "route": route,
		"hint": "", "precision": false, "burn_target": 3 + world * 2}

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
	l = _base("A little push", 0, Vector2(2850, 1100), Vector2(220, 550), Vector2(2580, 550), 18,
		[Vector2(750, 550), Vector2(1550, 550), Vector2(2580, 550)])
	l.stars = [Vector2(750, 550), Vector2(1450, 550), Vector2(2200, 550)]
	l.star_route = [Vector2(750, 550), Vector2(1450, 550), Vector2(2200, 550), Vector2(2580, 550)]
	l.circles = [_circle(1200, 170, 95), _circle(1920, 930, 100)]
	l.checkpoints = [Vector2(1450, 550)]
	l.hint = "Burn to build speed. Release both Shifts and ride the runway."
	levels.append(l)

	l = _base("The long way round", 0, Vector2(3050, 1650), Vector2(220, 1100), Vector2(2750, 950), 30,
		[Vector2(600, 1000), Vector2(850, 500), Vector2(1450, 500),
			Vector2(1750, 1100), Vector2(2300, 1100), Vector2(2750, 950)])
	l.walls = [Rect2(1100, 850, 80, 800), Rect2(2000, 0, 80, 750)]
	l.stars = [Vector2(850, 500), Vector2(1450, 500), Vector2(2300, 1100)]
	l.star_route = [Vector2(600, 1000), Vector2(850, 500), Vector2(1450, 500),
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
	l.stars = [Vector2(700, 600), Vector2(1200, 820), Vector2(1640, 600)]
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
	l.walls = [Rect2(1030, 0, 65, 540), Rect2(1030, 910, 65, 540),
		Rect2(1650, 0, 65, 550), Rect2(1650, 900, 65, 550)]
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
	l.hint = "Two keys. One last delivery. You know what to do."
	levels.append(l)
	# Keep the authored safe routes; one collectible asks for a deliberate side trip.
	var detours := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO,
		Vector2.ZERO, Vector2(1080, 800), Vector2(1030, 300), Vector2(1300, 760),
		Vector2.ZERO, Vector2(1320, 720), Vector2(1380, 1410), Vector2(1420, 1030),
		Vector2.ZERO, Vector2(1200, 920), Vector2(1350, 1000), Vector2(1450, 1280),
		Vector2(1550, 960), Vector2(1550, 1030), Vector2(1450, 1320),
		Vector2(1560, 1060), Vector2(1620, 1090)]
	for i in range(levels.size()):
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
			levels[i].hint += " Stars reward the risky line; the exit does not require them."
		FlightHazards.populate(levels[i], i + 1)
		CampaignExpansion.apply(levels[i], i + 1)
		CampaignExpansion.add_crossing(levels[i])
	return levels

static func endless_level() -> Dictionary:
	var l := _base("The long shift", 0, Vector2(10000, 1000), Vector2(200, 500), Vector2(999999, 500), 0, [])
	l.hint = "Fly right. Stay alive. There is no final frontier."
	return l
