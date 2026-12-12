extends RefCounted

const ACTOR_META := &"field_click_walk_motion"

var route := PackedVector2Array()
var _step := 0
var _stalled_seconds := 0.0
var _previous_distance := INF


static func follow(actor: CharacterBody2D, points: PackedVector2Array) -> void:
	var motion := new()
	motion.route = points
	actor.set_meta(ACTOR_META, motion)


static func cancel(actor: CharacterBody2D) -> void:
	actor.remove_meta(ACTOR_META)


static func requested_velocity(actor: CharacterBody2D, manual: Vector2, speed: float, delta: float) -> Vector2:
	var motion: RefCounted = actor.get_meta(ACTOR_META) if actor.has_meta(ACTOR_META) else null
	if motion == null:
		return manual * speed
	if manual != Vector2.ZERO:
		cancel(actor)
		return manual * speed
	var result: Vector2 = motion._advance(actor.global_position, speed, delta)
	if result == Vector2.ZERO:
		cancel(actor)
	return result


func _advance(position: Vector2, speed: float, delta: float) -> Vector2:
	while _step < route.size() and position.distance_to(route[_step]) <= 3.0:
		_step += 1
		_previous_distance = INF
		_stalled_seconds = 0.0
	if _step >= route.size():
		return Vector2.ZERO
	var offset := route[_step] - position
	var distance := offset.length()
	# Dynamic actors can move into the route after it was computed.
	if distance < _previous_distance - 0.1:
		_stalled_seconds = 0.0
	else:
		_stalled_seconds += delta
		if _stalled_seconds >= 0.25:
			return Vector2.ZERO
	_previous_distance = distance
	return offset.limit_length(speed * delta) / delta

