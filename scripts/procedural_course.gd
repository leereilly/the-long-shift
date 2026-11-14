class_name ProceduralCourse
extends RefCounted

const COLUMNS := 6
const ROWS := 5
const CELL := Vector2(1100, 1000)
const DOOR := 650.0
const WALL := 80.0

static func generate(template: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var level := template.duplicate(true)
	level.bounds = Rect2(Vector2.ZERO, Vector2(COLUMNS, ROWS) * CELL)
	for key: String in ["walls", "circles", "route", "star_route", "stars", "checkpoints", "sections"]:
		level[key] = []
	var parents: Array[int] = []
	parents.resize(COLUMNS * ROWS)
	parents.fill(-1)
	parents[0] = 0
	var depths: Array[int] = []
	depths.resize(parents.size())
	depths.fill(0)
	var stack: Array[int] = [0]
	var finish := 0
	var links: Array[Vector2i] = []
	while not stack.is_empty():
		var current: int = stack.back()
		var cell := Vector2i(current % COLUMNS, current / COLUMNS)
		var choices: Array[int] = []
		for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var neighbor := cell + direction
			if neighbor.x >= 0 and neighbor.x < COLUMNS and neighbor.y >= 0 and neighbor.y < ROWS:
				var index := neighbor.y * COLUMNS + neighbor.x
				if parents[index] < 0:
					choices.append(index)
		if choices.is_empty():
			stack.pop_back()
			continue
		var next := choices[rng.randi_range(0, choices.size() - 1)]
		parents[next] = current
		depths[next] = depths[current] + 1
		links.append(Vector2i(current, next))
		stack.append(next)
		if depths[next] > depths[finish]:
			finish = next
	var candidates: Array[Vector2i] = []
	for cell in range(parents.size()):
		for neighbor: int in [cell + 1 if cell % COLUMNS < COLUMNS - 1 else -1, cell + COLUMNS]:
			if neighbor >= 0 and neighbor < parents.size() and parents[neighbor] != cell and parents[cell] != neighbor:
				candidates.append(Vector2i(cell, neighbor))
	for _loop in range(3):
		var choice := rng.randi_range(0, candidates.size() - 1)
		links.append(candidates[choice])
		candidates.remove_at(choice)
	parents.fill(-1)
	parents[0] = 0
	var frontier: Array[int] = [0]
	var cursor := 0
	while cursor < frontier.size():
		var current := frontier[cursor]
		for link: Vector2i in links:
			var neighbor := link.y if link.x == current else link.x if link.y == current else -1
			if neighbor >= 0 and parents[neighbor] == -1:
				parents[neighbor] = current
				frontier.append(neighbor)
		cursor += 1
	finish = frontier.back()
	var path: Array[int] = [finish]
	while path.back() != 0:
		path.append(parents[path.back()])
	path.reverse()
	var star_rooms: Array[int] = [path[path.size() / 4], path[path.size() / 2], path[path.size() * 3 / 4]]
	var rooms: Array[Vector2] = []
	var roles: Array[String] = []
	for index in range(parents.size()):
		var cell := Vector2(index % COLUMNS, index / COLUMNS)
		var center := (cell + Vector2(0.5, 0.5)) * CELL
		rooms.append(center)
		if int(cell.x) < COLUMNS - 1:
			var right := index + 1
			_divider(level, Vector2((cell.x + 1) * CELL.x, cell.y * CELL.y),
				CELL.y, false, _linked(links, index, right))
		if int(cell.y) < ROWS - 1:
			var below := index + COLUMNS
			_divider(level, Vector2(cell.x * CELL.x, (cell.y + 1) * CELL.y),
				CELL.x, true, _linked(links, index, below))
		var exits := ""
		for link: Vector2i in links:
			var neighbor := link.y if link.x == index else link.x if link.y == index else -1
			if neighbor >= 0:
				var delta := neighbor - index
				exits += " E" if delta == 1 else " W" if delta == -1 else " S" if delta == COLUMNS else " N"
		var role := "RECOVERY" if index % 4 == 0 else "RUNWAY"
		var path_index := path.find(index)
		if star_rooms.has(index):
			role = "STAR ROOM"
		elif path_index > 0 and path_index < path.size() - 1:
			var incoming := index - path[path_index - 1]
			var outgoing := path[path_index + 1] - index
			role = "CHICANE" if incoming == outgoing else "TURN BAY"
		elif path_index < 0 and index % 3 == 0:
			role = "CHICANE"
		roles.append(role)
		level.sections.append({"position": center,
			"label": "%s %02d /%s" % [role, index + 1, exits], "recovery": role == "RECOVERY"})
		if role == "RUNWAY" and index != 0 and index != finish:
			level.circles.append({"position": center + Vector2(
				370 if rng.randf() < 0.5 else -370, 340 if rng.randf() < 0.5 else -340),
				"radius": rng.randf_range(55, 80)})
	level.start = rooms[0]
	level.exit = rooms[finish]
	level.angle = (rooms[path[1]] - level.start).angle()
	for index in range(1, path.size()):
		var center := rooms[path[index]]
		var course: Array[Vector2] = [center]
		if roles[path[index]] == "CHICANE":
			var direction := (center - rooms[path[index - 1]]).normalized()
			course = _chicane(level, center, direction)
		level.route.append_array(course)
		level.star_route.append_array(course)
		if path[index] in star_rooms:
			var star := center + Vector2(160, 160)
			level.stars.append(star)
			level.star_route.append(star)
			level.star_route.append(center)
		if index % 3 == 0 and index < path.size() - 1:
			level.checkpoints.append(center)
	level.rooms = rooms
	level.room_links = links
	level.room_roles = roles
	for index in range(rooms.size()):
		if roles[index] == "CHICANE" and not path.has(index):
			_chicane(level, rooms[index], Vector2.RIGHT)
	level.sections[0].label = "NEW SHIFT / ROOM 01 /" + str(level.sections[0].label).split("/")[1]
	level.sections[finish].label = "THE EXIT ROOM / YOU FOUND IT"
	var route_length := 0.0
	var previous: Vector2 = level.start
	for point: Vector2 in level.star_route:
		route_length += previous.distance_to(point)
		previous = point
	level.medal_reference = route_length / 120.0
	return level

static func _linked(links: Array[Vector2i], a: int, b: int) -> bool:
	return links.has(Vector2i(a, b)) or links.has(Vector2i(b, a))

static func _chicane(level: Dictionary, center: Vector2, direction: Vector2) -> Array[Vector2]:
	var side := direction.orthogonal()
	for sign_value: float in [-1.0, 1.0]:
		var midpoint := center + direction * 200.0 * sign_value + side * 200.0 * sign_value
		var size := Vector2(40, 300) if absf(direction.x) > 0.5 else Vector2(300, 40)
		level.walls.append(Rect2(midpoint - size * 0.5, size))
	return [center - direction * 330.0 + side * 180.0,
		center + direction * 330.0 - side * 180.0]

static func _divider(level: Dictionary, origin: Vector2, length: float, horizontal: bool, open: bool) -> void:
	var spans := [Vector2(0, length)]
	if open:
		spans = [Vector2(0, (length - DOOR) * 0.5), Vector2((length + DOOR) * 0.5, length)]
	for span: Vector2 in spans:
		level.walls.append(Rect2(origin + Vector2(span.x, -WALL * 0.5),
			Vector2(span.y - span.x, WALL)) if horizontal else Rect2(
			origin + Vector2(-WALL * 0.5, span.x), Vector2(WALL, span.y - span.x)))
