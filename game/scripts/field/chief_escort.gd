extends Sprite2D

# Follow the player's travelled ground, including the turn around a wall.
const IDLE := preload("res://art/characters/street_expansion_v1/npc_escort_guard_idle_down_4f_v2_runtime.png")
const WALK := preload("res://art/characters/street_expansion_v2/npc_escort_guard_walk_right_8f_v1_runtime.png")
const GAP := 88.0
var trail := PackedVector2Array()
var player: Node2D
var length_walked := 0.0
var phase := 0.0

func start(actor: Node2D, start_position: Vector2) -> void:
	player = actor
	name = "ChiefWoundedEscort"
	actor.get_parent().add_child(self)
	global_position = start_position
	trail.append(start_position)
	trail.append(actor.global_position)
	length_walked = start_position.distance_to(actor.global_position)
	texture = IDLE
	hframes = 4
	offset = Vector2(0, -70)
	scale = Vector2.ONE * 1.08

func _process(delta: float) -> void:
	if not is_instance_valid(player) or not GameState.get_flag(&"chief_gufeng_escorting") or GameState.get_flag(&"chief_gufeng_resolved"):
		queue_free()
		return
	var foot := player.global_position
	var distance := trail[-1].distance_to(foot)
	if distance >= 3.0:
		trail.append(foot)
		length_walked += distance
	var budget := minf(maxf(length_walked - GAP, 0.0), maxf(220.0 * delta, distance * 1.25))
	var before := global_position
	while budget > 0.01 and trail.size() > 1:
		var step := minf(budget, trail[0].distance_to(trail[1]))
		trail[0] = trail[0].move_toward(trail[1], step)
		budget -= step
		length_walked -= step
		if trail[0].distance_to(trail[1]) < 0.01:
			trail.remove_at(0)
	global_position = trail[0]
	visible = global_position.distance_to(foot) > 16.0
	var motion := global_position - before
	if motion.length() > 0.01:
		texture = WALK
		hframes = 8
		if absf(motion.x) > 0.05:
			flip_h = motion.x < 0
		phase += motion.length() / 14.0
	else:
		texture = IDLE
		hframes = 4
		flip_h = false
		phase += delta * 2
	frame = floori(phase) % hframes
	z_index = player.z_index + (-1 if global_position.y < foot.y else 1)
