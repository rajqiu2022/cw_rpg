extends RefCounted

const WEAPON_CARRY := preload("res://scripts/appearance/weapon_carry_data.gd")


static func draw_weapon_toward(player: Player, target: Vector2) -> Node2D:
	var foot := Vector2(player.global_position.x, player.get_depth_sort_y())
	var facing := -1 if target.x < foot.x else 1
	var weapon := Inventory.get_equipped(Equipment.Slot.WEAPON)
	var appearance := WEAPON_CARRY.equipment_appearance(weapon, &"sword")
	var style := Equipment.normalize_weapon_type(weapon.weapon_type) if weapon != null else &"sword"
	if appearance in ["unarmed", "immortal_gauntlets"] or style not in [&"sword", &"blade", &"staff"]:
		appearance = "plain_sword"
		style = &"sword"
	var clip := "fast_staff" if style == &"staff" else "fast_slash"
	var ready_clip := "ready_%s" % style
	var pose = LayeredAppearanceRuntime.create_field_weapon_pose(appearance, [clip, ready_clip])
	if pose == null:
		return null

	player.set_walk_direction(Vector2(facing, 0), false)
	var figure := Node2D.new()
	figure.name = "StoryDrawWeapon"
	player.add_child(figure)
	figure.global_position = foot
	figure.scale = Vector2.ONE * LayeredAppearanceRuntime.LOCAL_STANDING_HEIGHT / LayeredAppearanceRuntime.SOURCE_STANDING_HEIGHT
	figure.add_child(pose)
	player.sprite.hide()
	figure.tree_exiting.connect(func() -> void:
		if is_instance_valid(player.sprite):
			player.sprite.show()
	)

	pose.show_pose(appearance, clip, 0, facing, 0.0)
	await figure.get_tree().create_timer(0.19, false).timeout
	if not is_instance_valid(figure):
		return null
	pose.show_pose(appearance, ready_clip, 0, facing, 0.0)
	var grip: Vector2 = pose.socket.global_position
	var aim := (target - Vector2(0, 92) - grip) * Vector2(facing, 1)
	var pointing := aim.angle() + PI * 0.5
	var motion := figure.create_tween()
	if style == &"staff":
		motion.tween_interval(0.18)
	else:
		motion.tween_property(pose.socket, "rotation", pointing, 0.18).set_trans(Tween.TRANS_SINE)
	AudioManager.play_sfx("res://art/audio/battle/basic_sword_swing.wav", -7.0)
	await motion.finished
	return figure


static func walk_to(player: CharacterBody2D, destination: Vector2, safe_foot: Callable) -> void:
	var start := player.global_position
	var direction := destination - start
	var samples := maxi(1, ceili(direction.length() / 12.0))
	for index in range(1, samples + 1):
		if not safe_foot.call(start.lerp(destination, float(index) / samples)):
			return
	player.set_physics_process(false)
	var duration := clampf(direction.length() / 260.0, 0.18, 1.05)
	var tween := player.create_tween()
	tween.tween_method(func(progress: float) -> void:
		player.global_position = start.lerp(destination, progress)
		player.set_walk_direction(direction, true)
		player._advance_walk_frame(player.get_process_delta_time())
	, 0.0, 1.0, duration)
	await tween.finished
	player.set_walk_direction(direction, false)
	player.set_physics_process(true)


static func enter_actor(layer: Node2D, frames: Array[Texture2D], start: Vector2,
		destination: Vector2, height: float, face_right: bool, depth_limit: int,
		jump_height: float = 0.0) -> Sprite2D:
	var actor := Sprite2D.new()
	actor.name = "StoryActor"
	actor.texture = frames[0]
	actor.offset.y = -frames[0].get_height() * 0.5 + 14
	actor.scale = Vector2.ONE * height / (frames[0].get_height() - 20)
	actor.flip_h = destination.x > start.x
	actor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	layer.add_child(actor)
	actor.position = start
	actor.z_index = clampi(floori(start.y / 8.0), 0, depth_limit)
	var tween := actor.create_tween()
	tween.tween_method(func(progress: float) -> void:
		var foot := start.lerp(destination, progress)
		actor.position = foot - Vector2(0.0, sin(progress * PI) * jump_height)
		actor.z_index = clampi(floori(foot.y / 8.0), 0, depth_limit)
		if progress >= 0.76:
			actor.flip_h = face_right
		actor.texture = frames[2] if progress >= 0.76 else frames[int(progress * 8.0) % 2]
	, 0.0, 1.0, 0.56)
	await tween.finished
	actor.flip_h = face_right
	actor.texture = frames[3]
	return actor
