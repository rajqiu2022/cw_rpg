extends Node

const VILLAGE := &"linxi_village_center"
const PRESENTED := &"shen_qinghe_village_approach_seen"
const DIALOGUE := preload("res://data/dialogs/linxi_companion_shen_qinghe.tres")
const CLICK_MOTION := preload("res://scripts/field/click_walk_motion.gd")
const WALK_ART := "res://art/characters/companions/shen_qinghe_village_walk.png"
const SOUTH_PATH := Rect2(2260, 1474, 900, 325)
const NORTH_PATH := Rect2(2570, 1130, 590, 244)
const FENCE_GAP_X := 2795.0
const SOUTH_CLEARANCE := 1474.0
const SPEAKING_DISTANCE := 64.0
const SPEED := 236.0
const FRAME_STEP := 32.0
const CELL := Vector2(352, 352)
const FOOT := Vector2(176, 338)
const DRAWN_HEIGHT := 300.0

@onready var _field: Node = get_parent().get_parent()
var _walking := false
var _stride := 0.0


func _physics_process(_delta: float) -> void:
	if _walking or _field != get_tree().current_scene or SceneRouter.get_current_field_id() != VILLAGE:
		return
	if GameState.current_chapter != 1 or GameState.get_flag(PRESENTED) or GameState.get_flag(&"shen_qinghe_reunion_spoken") or GameState.get_flag(&"companion_shen_qinghe_joined"):
		set_physics_process(false)
		return
	if not GameState.get_flag(&"master_training_done") or not _field.get_node("FieldPointerPlay").call("_can_walk"):
		return
	var player: Player = _field.get("_player")
	var south := SOUTH_PATH.has_point(player.global_position)
	if not south and not NORTH_PATH.has_point(player.global_position):
		return
	for candidate: NPCNode in _field.get("_npc_nodes"):
		if is_instance_valid(candidate) and candidate.npc_id == &"shen_qinghe_recruit":
			_walking = true
			player.set_can_move(false)
			CLICK_MOTION.cancel(player)
			_approach.call_deferred(player, candidate, south)
			set_physics_process(false)
			return


func _input(event: InputEvent) -> void:
	if _walking and event.is_pressed():
		get_viewport().set_input_as_handled()


func _approach(player: Player, qinghe: NPCNode, south: bool) -> void:
	if not is_instance_valid(player) or not is_instance_valid(qinghe) or _field != get_tree().current_scene:
		_walking = false
		if is_instance_valid(player) and _field == get_tree().current_scene and not DialogPlayer.is_playing():
			player.set_can_move(true)
		set_physics_process(true)
		return
	var route := PackedVector2Array()
	var approach_from := qinghe.global_position
	if south:
		# Cross through the opening between the two split-rail fences.
		route.append(Vector2(FENCE_GAP_X, approach_from.y))
		approach_from = Vector2(FENCE_GAP_X, SOUTH_CLEARANCE)
		route.append(approach_from)
	# Keep both feet near the same screen row and above the dialogue frame.
	var side := 1.0 if player.global_position.x < approach_from.x else -1.0
	var stop := player.global_position + Vector2(side * SPEAKING_DISTANCE, -10.0)
	if south:
		stop.y = maxf(stop.y, SOUTH_CLEARANCE)
	route.append(stop)
	player.set_walk_direction(qinghe.global_position - player.global_position, false)
	var art := load(WALK_ART) as Texture2D
	if art != null:
		var visual := Sprite2D.new()
		visual.name = "QingheWalkingSprite"
		visual.texture = art
		visual.hframes = 4
		visual.vframes = 2
		visual.offset = CELL * 0.5 - FOOT
		var height := qinghe.get_depth_sort_y() - qinghe.global_position.y - qinghe.sprite.position.y + qinghe.sprite.texture.get_height() * qinghe.sprite.scale.y * 0.5
		visual.scale = Vector2.ONE * height / DRAWN_HEIGHT
		qinghe.add_child(visual)
		qinghe.sprite.hide()
		var movement := create_tween()
		var start := qinghe.global_position
		for target: Vector2 in route:
			var length := start.distance_to(target)
			if length > 2.0:
				movement.tween_method(_step.bind(start, target, qinghe, visual, player), 0.0, length, length / SPEED)
			start = target
		if movement.is_valid():
			await movement.finished
		if not is_instance_valid(qinghe) or not is_instance_valid(player):
			_walking = false
			return
		visual.queue_free()
		visual.hide()
		qinghe.sprite.show()
	qinghe.global_position = stop
	qinghe.refresh_depth_sort()
	# This is a presentation checkpoint. A flag event would rebuild the village
	# NPCs while Qinghe is at her conversation mark.
	GameState.flags[String(PRESENTED)] = true
	_field.call("_remember_interaction_spawn")
	_field.set("_active_dialog_npc", qinghe)
	qinghe.begin_conversation(player.global_position)
	player.set_walk_direction(qinghe.global_position - player.global_position, false)
	await get_tree().create_timer(0.15).timeout
	if not is_instance_valid(player) or not is_instance_valid(qinghe) or _field != get_tree().current_scene:
		_walking = false
		return
	DialogPlayer.set_default_portrait(qinghe.portrait_path)
	DialogPlayer.set_default_speaker(qinghe.npc_name)
	DialogPlayer.play(DIALOGUE)
	_walking = false
	EventBus.npc_talked_to.emit(StringName(qinghe.npc_id))


func _step(distance: float, start: Vector2, target: Vector2, qinghe: NPCNode, visual: Sprite2D, player: Player) -> void:
	var direction := target - start
	var position := start.move_toward(target, distance)
	_stride += qinghe.global_position.distance_to(position)
	qinghe.global_position = position
	qinghe.refresh_depth_sort()
	var side := absf(direction.x) >= absf(direction.y) * 0.55 or direction.y < 0.0
	visual.flip_h = side and direction.x > 0.0
	visual.frame = (0 if side else 4) + posmod(int(_stride / FRAME_STEP), 4)
	player.set_walk_direction(position - player.global_position, false)
