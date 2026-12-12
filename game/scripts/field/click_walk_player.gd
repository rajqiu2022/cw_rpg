extends Player

const CLICK_MOTION := preload("res://scripts/field/click_walk_motion.gd")


func set_can_move(enabled: bool) -> void:
	if not enabled:
		CLICK_MOTION.cancel(self)
	super.set_can_move(enabled)


func _physics_process(delta: float) -> void:
	if not has_meta(CLICK_MOTION.ACTOR_META):
		super._physics_process(delta)
		return
	var manual := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if not can_move or manual != Vector2.ZERO:
		CLICK_MOTION.cancel(self)
		super._physics_process(delta)
		return
	var requested := CLICK_MOTION.requested_velocity(self, Vector2.ZERO, get_movement_speed(), delta)
	if requested == Vector2.ZERO:
		super._physics_process(delta)
		return
	velocity = _constrain_velocity(requested, delta)
	var before := global_position
	move_and_slide()
	var moved := global_position.distance_squared_to(before) > 0.0001
	set_walk_direction(requested, moved)
	if moved:
		_advance_walk_frame(delta)
		emit_signal("moved", global_position)
	else:
		_advance_idle_frame(delta)

