class_name ProceduralCourse
extends RefCounted

const COLUMNS := 6
const ROWS := 5
const CELL := Vector2(1300, 1200)
const DOOR := 650.0
const WALL := 80.0

static func generate(template: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var level := template.duplicate(true)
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
	var rooms: Array[Vector2] = []
	for index in range(parents.size()):
		var cell := Vector2(index % COLUMNS, index / COLUMNS)
		var center := (cell + Vector2(0.5, 0.5)) * CELL
		rooms.append(center)
		if int(cell.x) < COLUMNS - 1:
			var right := index + 1
			_divider(level, Vector2((cell.x + 1) * CELL.x, cell.y * CELL.y),
				CELL.y, false, parents[right] == index or parents[index] == right)
		if int(cell.y) < ROWS - 1:
			var below := index + COLUMNS
			_divider(level, Vector2(cell.x * CELL.x, (cell.y + 1) * CELL.y),
				CELL.x, true, parents[below] == index or parents[index] == below)
		var exits := ""
		for link: Vector2i in links:
			var neighbor := link.y if link.x == index else link.x if link.y == index else -1
			if neighbor >= 0:
				var delta := neighbor - index
				exits += " E" if delta == 1 else " W" if delta == -1 else " S" if delta == COLUMNS else " N"
		level.sections.append({"position": center,
			"label": "ROOM %02d /%s" % [index + 1, exits], "recovery": true})
		if rng.randf() < 0.4 and index != 0 and index != finish:
			level.circles.append({"position": center + Vector2(
				400 if rng.randf() < 0.5 else -400, 360 if rng.randf() < 0.5 else -360),
				"radius": rng.randf_range(55, 80)})
	var path: Array[int] = [finish]
	while path.back() != 0:
		path.append(parents[path.back()])
	path.reverse()
	level.start = rooms[0]
	level.exit = rooms[finish]
	level.angle = (rooms[path[1]] - level.start).angle()
	for index in range(1, path.size()):
		var center := rooms[path[index]]
		level.route.append(center)
		level.star_route.append(center)
		if index in [path.size() / 4, path.size() / 2, path.size() * 3 / 4]:
			var star := center + Vector2(200, 200)
			level.stars.append(star)
			level.star_route.append(star)
			level.star_route.append(center)
		if index % 3 == 0 and index < path.size() - 1:
			level.checkpoints.append(center)
	level.rooms = rooms
	level.room_links = links
	level.sections[0].label = "NEW SHIFT / ROOM 01 /" + str(level.sections[0].label).split("/")[1]
	level.sections[finish].label = "THE EXIT ROOM / YOU FOUND IT"
	var route_length := 0.0
	var previous: Vector2 = level.start
	for point: Vector2 in level.star_route:
		route_length += previous.distance_to(point)
		previous = point
	level.medal_reference = route_length / 135.0
	return level

static func _divider(level: Dictionary, origin: Vector2, length: float, horizontal: bool, open: bool) -> void:
	var spans := [Vector2(0, length)]
	if open:
		spans = [Vector2(0, (length - DOOR) * 0.5), Vector2((length + DOOR) * 0.5, length)]
	for span: Vector2 in spans:
		level.walls.append(Rect2(origin + Vector2(span.x, -WALL * 0.5),
			Vector2(span.y - span.x, WALL)) if horizontal else Rect2(
			origin + Vector2(-WALL * 0.5, span.x), Vector2(WALL, span.y - span.x)))
