class_name BreathRescue
extends RefCounted

enum State { IDLE, OFFER, REQUESTING, CALIBRATING, ACTIVE, FAILED, WON }

var config: BreathConfig = preload("res://data/breath_rescue.tres").duplicate(true)
var state := State.IDLE
var triggered := false
var remaining := 0.0
var strength := 0.0
var reason := ""

func reset() -> void:
	state = State.IDLE
	triggered = false
	remaining = 0.0
	strength = 0.0
	reason = ""

func consider(w: RefCounted) -> bool:
	if w.fuel > 0 or triggered:
		return false
	if not config.enabled or w.practice or w.endless or w.collected_count() < 3 \
			or not w.cargo_delivered or w.position.distance_to(w.level.exit) > config.activation_distance:
		return false
	triggered = true
	state = State.OFFER
	return true

func waiting() -> bool:
	return state in [State.OFFER, State.REQUESTING, State.CALIBRATING]

func request() -> bool:
	if state != State.OFFER:
		return false
	state = State.REQUESTING
	return true

func activate() -> void:
	if state not in [State.REQUESTING, State.CALIBRATING]:
		return
	state = State.ACTIVE
	remaining = config.duration

func fail(message := "") -> void:
	if waiting() or state == State.ACTIVE:
		state = State.FAILED
		strength = 0.0
		reason = message
