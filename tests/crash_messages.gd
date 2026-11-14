extends SceneTree

const Messages = preload("res://scripts/crash_messages.gd")
const DT := 1.0 / 120.0
var failed := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failed += 1
		push_error(message)

func room() -> Dictionary:
	var level := Campaign.endless_level()
	level.start = Vector2(500, 500)
	level.bounds = Rect2(0, 0, 2000, 2000)
	level.walls = []
	level.circles = []
	level.movers = []
	level.hazards = []
	return level

func _initialize() -> void:
	var messages = Messages.new()
	for scenario: Dictionary in [
		{"kind": "debris", "speed": 300.0, "text": "Join our growing community of space debris."},
		{"kind": "patrol", "speed": 300.0, "text": "Your complaint has been forwarded to the drone you hit."},
		{"kind": "wall", "speed": 20.0, "text": "A gentle reminder that walls remain solid at all speeds."},
		{"kind": "wall", "speed": 300.0, "text": "Closed casket. Open throttle."},
		{"kind": "wall", "speed": 160.0, "sideways": true, "text": "Your rocket was pointing somewhere very convincing."},
		{"kind": "wall", "speed": 160.0, "narrow_edge": true, "text": "Almost fits. That's our engineering guarantee."},
		{"reason": "CARGO LOST", "text": "Your package has been delivered in several convenient locations."},
		{"reason": "OUT OF FUEL", "text": "You died doing what you loved: ignoring the fuel gauge."},
		{"text": "Your emergency contact has unsubscribed."}]:
		var event := {"reason": scenario.get("reason", "HULL BREACH"),
			"impact_speed": scenario.get("speed", 160.0),
			"obstacle_kind": scenario.get("kind", ""),
			"sideways": scenario.get("sideways", false),
			"narrow_edge": scenario.get("narrow_edge", false)}
		check(messages.select(event) == scenario.text, "Wrong crash message: %s" % scenario)
	var repeat := {"reason": "HULL BREACH", "impact_speed": 300.0,
		"obstacle_kind": "asteroid", "obstacle_id": "rock-a"}
	messages.select(repeat)
	check(messages.select(repeat).contains("asteroid remembers you"), "Second hit remembers the same asteroid")
	check(not messages.select({"reason": "HULL BREACH", "impact_speed": 300.0,
		"obstacle_kind": "asteroid", "obstacle_id": "rock-b"}).contains("Returning customer"),
		"Different obstacles do not inherit repeat counts")
	messages.clear_history()
	check(not messages.select(repeat).contains("Returning customer"), "New flight clears repeat history")
	check(Messages.parse_yaml("generic:\n  - \"It's a # test: yes.\"\n  - \"Second line\"\n").generic.size() == 2,
		"YAML preserves punctuation and supports multiple alternatives")
	check(Messages.parse_yaml("generic:\n  - 'It''s fine'\n").generic[0] == "It's fine",
		"YAML single-quoted apostrophes are decoded")
	var fallback = Messages.new("res://missing-crash-messages.yaml")
	check(not fallback.select({"reason": "HULL BREACH", "impact_speed": 160.0}).is_empty(),
		"Missing catalog retains useful fallback advice")
	var w := FlightWorld.new()
	var level := room()
	level.walls = [Rect2(515, 400, 20, 200)]
	w.reset(level)
	w.velocity = Vector2(300, 0)
	for i in range(4):
		w.step(DT, false, false)
		if w.state == FlightWorld.State.DEAD:
			break
	var event: Dictionary = w.events.back()
	check(event.get("obstacle_kind") == "wall" and not str(event.get("obstacle_id", "")).is_empty(),
		"Real wall crash carries obstacle identity")
	var first_id: String = event.get("obstacle_id", "")
	w.reset(level)
	w.velocity = Vector2(300, 0)
	for i in range(4):
		w.step(DT, false, false)
		if w.state == FlightWorld.State.DEAD:
			break
	check(w.events.back().get("obstacle_id") == first_id, "Wall identity survives reset")
	level = room()
	level.hazards = [{"kind": "patrol", "lane": Rect2(490, 490, 100, 100),
		"radius": 18.0, "speed": 0.0, "phase": 0.0}]
	w.reset(level)
	w.step(DT, false, false)
	check(w.events.back().get("obstacle_kind") == "patrol", "Real swept drone hit identifies its type")
	level = room()
	level.walls = [Rect2(515, 0, 20, 500), Rect2(515, 600, 20, 1400)]
	w.reset(level)
	w.position = Vector2(505, 505)
	w.velocity = Vector2(160, 0)
	w.step(DT, false, false)
	check(w.events.back().get("narrow_edge", false), "Clipping a paired gate edge is recognized")
	level = room()
	level.walls = [Rect2(515, 400, 20, 200)]
	w.reset(level)
	w.angle = PI * 0.5
	w.velocity = Vector2(160, 0)
	for i in range(4):
		w.step(DT, false, false)
		if w.state == FlightWorld.State.DEAD:
			break
	check(w.events.back().get("sideways", false), "Actual sideways drift is distinguished from heading")
	print("Crash messages: %d failures" % failed)
	quit(1 if failed else 0)
