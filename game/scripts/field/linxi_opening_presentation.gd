extends Node

const BEDROOM := &"linxi_hero_bedroom"
const COURTYARD := &"linxi_tutorial"
const OPENING_SCENES := [BEDROOM, COURTYARD]
const OPENING_ACTION := "dialog:ch1_opening_find_master"
const OPENING_VOICE := "res://art/audio/voices/ch1/ch1_opening_find_master/冷孤云_wake.mp3"
const OPENING_ID := &"ch1_opening_find_master"
const CONTROLS_GUIDE := preload("res://scripts/ui/linxi_controls_guide.gd")
const LESSON := &"ch1_tutorial_xingfantian"
const RETURN_LESSON := "res://data/dialogs/ch1_return_to_master.tres"
const SECOND_FORM_ART := "res://art/characters/linxi_master_second_form.png"
const SECOND_FORM_CELL := Vector2(512, 512)
const BREATHING_ART := preload("res://art/characters/linxi_breathing_lesson.png")
const BREATHING_CELL := Vector2(627, 627)
const BREATHING_FEET := [
	Vector2(345, 574), Vector2(322, 558),
	Vector2(346, 573), Vector2(320, 558),
]
const QINGHE_APPROACH := preload("res://scripts/field/linxi_qinghe_approach.gd")
const PRACTICE_ART := "res://art/characters/linxi_wooden_sword_practice.png"
const CELL := Vector2(384, 384)
const SPRITE_FOOT := Vector2(192, 356)
const PAINTED_HEIGHT := 306.0

@onready var _field: Node = get_parent()
var _opening_pending := false
var _waiting_for_draw := false
var _practice_hero: Sprite2D
var _practice_master: Sprite2D
var _hidden_actor_art: Array[CanvasItem] = []
var _practice_tween: Tween
var _second_form_active := false
var _meditation_active := false
var _held_dialog_layer: CanvasLayer
var _held_dialog_box: Control


func _ready() -> void:
	set_process(false)
	set_process_input(false)
	EventBus.scene_entered.connect(_on_scene_entered)
	DialogPlayer.text_displayed.connect(_on_text_displayed)
	EventBus.dialog_ended.connect(_on_dialog_ended)
	EventBus.field_cutscene_requested.connect(_on_field_cutscene_requested)


func _on_scene_entered(id: StringName) -> void:
	if id == QINGHE_APPROACH.VILLAGE and _field == get_tree().current_scene and not has_node("QingheApproach"):
		var approach := QINGHE_APPROACH.new()
		approach.name = "QingheApproach"
		add_child(approach)
	if id not in OPENING_SCENES or _field != get_tree().current_scene:
		return
	if SceneRouter.get_field_payload().get("pending_action") == OPENING_ACTION:
		SceneRouter.take_pending_field_action()
		# Read the short take while preparing the courtyard. Resolving the
		# dialogue after the first uncovered frame still owns playback.
		AudioManager.preload_audio(OPENING_VOICE)
		_opening_pending = true
		set_process(true)


func _process(_delta: float) -> void:
	if not _opening_pending or _waiting_for_draw or not _can_present_opening():
		return
	_waiting_for_draw = true
	# Let the first unobscured view of the courtyard reach the screen.
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	_waiting_for_draw = false
	if not _can_present_opening():
		return
	_opening_pending = false
	set_process(false)
	await _present_opening_dialogue()


func _present_opening_dialogue() -> void:
	var layer := DialogPlayer.get("_box") as CanvasLayer
	var voice := AudioManager.get("_voice_player") as AudioStreamPlayer
	if DisplayServer.get_name() == "headless" or layer == null or voice == null:
		SceneRouter.resolve_action(OPENING_ACTION)
		return
	# The regular dialog player still owns the line and sound. Wait for the
	# device's first mixed block before revealing the already prepared UI.
	_held_dialog_layer = layer
	_held_dialog_box = layer.get_node("DialogBox") as Control
	_held_dialog_box.set_process_input(false)
	layer.hide()
	SceneRouter.resolve_action(OPENING_ACTION)
	var deadline := Time.get_ticks_msec() + 750
	while DialogPlayer.is_playing() and voice.playing and voice.stream != null and voice.stream.resource_path == OPENING_VOICE:
		if voice.get_playback_position() >= 0.004:
			break
		if Time.get_ticks_msec() >= deadline:
			AudioManager.stop_dialog_audio()
			break
		await get_tree().process_frame
	_release_dialog_layer()


func _release_dialog_layer() -> void:
	if is_instance_valid(_held_dialog_box):
		_held_dialog_box.set_process_input(true)
	if is_instance_valid(_held_dialog_layer):
		_held_dialog_layer.show()
	_held_dialog_box = null
	_held_dialog_layer = null


func _exit_tree() -> void:
	_release_dialog_layer()


func _can_present_opening() -> bool:
	if _field != get_tree().current_scene or SceneRouter.get_current_field_id() not in OPENING_SCENES:
		return false
	if not _field.get_field_loading_state().get("complete", false) or DialogPlayer.is_playing():
		return false
	var screen := LoadingManager.get("_screen") as LoadingScreen
	return not LoadingManager.get("_transition_active") and not LoadingManager.get("_external_active") and (screen == null or not screen.is_showing())


func _on_text_displayed(_speaker: String, _text: String, _choices: bool, _portrait: String) -> void:
	var conversation: DialogScript = DialogPlayer.get("_current_script")
	var line: DialogNode = DialogPlayer.get("_current_node")
	if _field != get_tree().current_scene or SceneRouter.get_current_field_id() != COURTYARD or conversation == null or line == null:
		return
	if conversation.dialog_id == &"ch1_return_to_master":
		match line.node_id:
			&"n8", &"n9":
				if not _meditation_active:
					_start_meditation()
			&"n10":
				_end_meditation()
			_:
				if _meditation_active:
					_clear_practice()
		return
	if conversation.dialog_id != LESSON:
		return
	match line.node_id:
		&"n2", &"train":
			_play_practice(line.node_id == &"train")
		_:
			_clear_practice()


func _on_dialog_ended(id: StringName) -> void:
	if id == LESSON or (id == &"ch1_return_to_master" and _meditation_active):
		_clear_practice()
	elif id == OPENING_ID:
		_show_controls.call_deferred()


func _on_field_cutscene_requested(id: StringName) -> void:
	if id != &"linxi_second_form" or _second_form_active or _field != get_tree().current_scene or SceneRouter.get_current_field_id() != COURTYARD:
		return
	var player := _field.get("_player") as Player
	var master: NPCNode
	for npc: NPCNode in _field.get("_npc_nodes"):
		if is_instance_valid(npc) and npc.npc_id.begins_with("xingfantian") and npc.is_visible_in_tree():
			if master == null or npc.npc_id == "xingfantian_return":
				master = npc
	var sheet := load(SECOND_FORM_ART) as Texture2D
	if player != null and master != null and sheet != null:
		player.set_can_move(false)
		_second_form_active = true
		get_tree().node_added.connect(_hide_master_during_demo)
		set_process_input(true)
		await _present_second_form(player, master, sheet)
		get_tree().node_added.disconnect(_hide_master_during_demo)
		_second_form_active = false
		set_process_input(false)
	if _field == get_tree().current_scene and not DialogPlayer.is_playing():
		DialogPlayer.play_at(load(RETURN_LESSON) as DialogScript, &"n7")


func _hide_master_during_demo(node: Node) -> void:
	if is_instance_valid(node) and node is NPCNode and node.npc_id.begins_with("xingfantian") and _field.is_ancestor_of(node):
		_hide_art(node)


func _start_meditation() -> void:
	var player := _field.get("_player") as Player
	var master: NPCNode
	for npc: NPCNode in _field.get("_npc_nodes"):
		if is_instance_valid(npc) and npc.npc_id == "xingfantian_return" and npc.is_visible_in_tree():
			master = npc
			break
	if player == null or master == null:
		return
	_clear_practice()
	_meditation_active = true
	get_tree().node_added.connect(_hide_master_during_demo)
	var layer: Node2D = _field.get("world_container")
	var hero_foot := Vector2(player.global_position.x, player.get_depth_sort_y())
	var master_foot := Vector2(master.global_position.x, master.get_depth_sort_y())
	var side := -1.0 if master_foot.x < hero_foot.x else 1.0
	var separation := maxf(0.0, 91.0 - absf(master_foot.x - hero_foot.x)) * 0.5
	var spread := Vector2(side * separation, 0)
	for actor: NPCNode in _field.get("_npc_nodes"):
		_hide_master_during_demo(actor)
	_hide_art(player.sprite)
	_practice_master = _add_actor(layer, "LinxiMeditatingMaster", master_foot, 112.0)
	_practice_master.scale = Vector2(-side * 0.22, 0.22)
	_practice_hero = _add_actor(layer, "LinxiMeditatingHero", hero_foot, 110.0)
	_practice_hero.scale = Vector2(side * 0.245, 0.245)
	_set_breathing_frame(_practice_master, 2)
	_set_breathing_frame(_practice_hero, 0)
	_practice_tween = create_tween()
	_practice_tween.tween_property(_practice_master, "global_position", master_foot + spread, 0.26).set_trans(Tween.TRANS_SINE)
	_practice_tween.parallel().tween_property(_practice_hero, "global_position", hero_foot - spread, 0.26).set_trans(Tween.TRANS_SINE)
	_practice_tween.tween_callback(_set_breathing_frame.bind(_practice_master, 3))
	_practice_tween.tween_interval(0.13)
	_practice_tween.tween_callback(_set_breathing_frame.bind(_practice_hero, 1))
	_practice_tween.finished.connect(_loop_meditation)


func _set_breathing_frame(actor: Sprite2D, frame: int) -> void:
	var pose := AtlasTexture.new()
	pose.atlas = BREATHING_ART
	pose.region = Rect2(Vector2(frame % 2, frame >> 1) * BREATHING_CELL, BREATHING_CELL)
	pose.filter_clip = true
	actor.texture = pose
	actor.offset = -BREATHING_FEET[frame]


func _loop_meditation() -> void:
	_practice_tween = create_tween().set_loops()
	for factor: float in [1.025, 1.0]:
		_practice_tween.tween_property(_practice_master, "scale:y", 0.22 * factor, 1.35).set_trans(Tween.TRANS_SINE)
		_practice_tween.parallel().tween_property(_practice_hero, "scale:y", 0.245 * factor, 1.35).set_trans(Tween.TRANS_SINE)


func _end_meditation() -> void:
	if not _meditation_active:
		return
	if _practice_tween != null:
		_practice_tween.kill()
	_set_breathing_frame(_practice_master, 2)
	_set_breathing_frame(_practice_hero, 0)
	_practice_tween = create_tween()
	_practice_tween.tween_interval(0.22)
	_practice_tween.tween_callback(_clear_practice)


func _input(event: InputEvent) -> void:
	if _second_form_active and event is InputEventKey and event.pressed:
		get_viewport().set_input_as_handled()


func _present_second_form(player: Player, master: NPCNode, sheet: Texture2D) -> void:
	_clear_practice()
	var layer: Node2D = _field.get("world_container")
	var origin := Vector2(master.global_position.x, master.get_depth_sort_y())
	var hero := Vector2(player.global_position.x, player.get_depth_sort_y())
	var side := 1.0 if origin.x >= hero.x else -1.0
	var stance := origin + Vector2(side * 45.0, 0.0)
	var retreat := stance + Vector2(side * 22.0, 0.0)
	var lunge := stance - Vector2(side * 20.0, 0.0)
	player.set_walk_direction(stance - hero, false)
	for actor: NPCNode in _field.get("_npc_nodes"):
		_hide_master_during_demo(actor)
	_practice_master = _add_actor(layer, "LinxiSecondFormMaster", origin, 155.0)
	_practice_master.offset = Vector2(-256, -460)
	_practice_master.flip_h = side < 0.0
	_set_second_form_frame(sheet, 0)
	_practice_tween = create_tween()
	var camera := _field.get("_world_camera") as Camera2D
	var normal_offset := camera.offset if camera != null else Vector2.ZERO
	_practice_tween.tween_property(_practice_master, "global_position", stance, 0.52).set_trans(Tween.TRANS_SINE)
	if camera != null:
		var focus := stance.lerp(hero, 0.5) - Vector2(0, 85)
		_practice_tween.parallel().tween_property(camera, "offset", focus - camera.global_position, 0.52).set_trans(Tween.TRANS_SINE)
	_practice_tween.tween_interval(0.36)
	_practice_tween.tween_callback(_set_second_form_frame.bind(sheet, 1))
	_practice_tween.tween_property(_practice_master, "global_position", retreat, 0.40).set_trans(Tween.TRANS_SINE)
	_practice_tween.tween_interval(0.34)
	_practice_tween.tween_callback(_set_second_form_frame.bind(sheet, 2))
	_practice_tween.tween_property(_practice_master, "global_position", lunge, 0.38).set_trans(Tween.TRANS_SINE)
	_practice_tween.tween_interval(0.60)
	_practice_tween.tween_callback(_set_second_form_frame.bind(sheet, 3))
	_practice_tween.tween_property(_practice_master, "global_position", stance, 0.32).set_trans(Tween.TRANS_SINE)
	_practice_tween.tween_callback(_toss_practice_sword.bind(layer, stance + Vector2(-17 * side, -78), hero - Vector2(0, 70), side))
	_practice_tween.tween_interval(0.44)
	_practice_tween.tween_property(_practice_master, "global_position", origin, 0.32).set_trans(Tween.TRANS_SINE)
	if camera != null:
		_practice_tween.parallel().tween_property(camera, "offset", normal_offset, 0.32).set_trans(Tween.TRANS_SINE)
	await _practice_tween.finished
	_clear_practice()


func _set_second_form_frame(sheet: Texture2D, frame: int) -> void:
	var pose := AtlasTexture.new()
	pose.atlas = sheet
	pose.region = Rect2(Vector2(frame % 2, frame >> 1) * SECOND_FORM_CELL, SECOND_FORM_CELL)
	pose.filter_clip = true
	_practice_master.texture = pose


func _toss_practice_sword(layer: Node2D, start: Vector2, finish: Vector2, side: float) -> void:
	var sword := Line2D.new()
	sword.name = "LinxiPracticeSwordToss"
	sword.points = PackedVector2Array([Vector2(-22, 0), Vector2(22, 0)])
	sword.width = 4.0
	sword.default_color = Color("#b58b57")
	sword.z_index = _practice_master.z_index + 1
	layer.add_child(sword)
	sword.global_position = start
	var flight := sword.create_tween()
	flight.tween_method(func(progress: float) -> void:
		sword.global_position = start.lerp(finish, progress) - Vector2(0.0, sin(progress * PI) * 21.0)
		sword.rotation = -side * progress * PI
	, 0.0, 1.0, 0.39)
	flight.tween_callback(sword.queue_free)


func _show_controls() -> void:
	var player := _field.get("_player") as Player
	if _field != get_tree().current_scene or player == null or GameState.get_flag(&"linxi_controls_seen"):
		return
	player.set_can_move(false)
	var guide := CONTROLS_GUIDE.new()
	guide.name = "LinxiControlsGuide"
	add_child(guide)
	guide.dismissed.connect(func() -> void:
		GameState.flags["linxi_controls_seen"] = true
		if is_instance_valid(player) and not DialogPlayer.is_playing():
			player.set_can_move(true)
	)


func _play_practice(full_form: bool) -> void:
	_clear_practice()
	var player := _field.get("_player") as Player
	var master: NPCNode
	for npc: NPCNode in _field.get("_npc_nodes"):
		if is_instance_valid(npc) and npc.npc_id == &"xingfantian":
			master = npc
			break
	var atlas := load(PRACTICE_ART) as Texture2D
	if player == null or master == null or atlas == null:
		return
	var layer: Node2D = _field.get("world_container")
	var master_foot := Vector2(master.global_position.x, master.get_depth_sort_y())
	var hero_foot := Vector2(player.global_position.x, player.get_depth_sort_y())
	var master_on_left := master_foot.x < hero_foot.x
	# Stage both overlays on the actors' current feet. Staying planted also
	# keeps a mid-swing skip aligned with the restored gameplay sprites.
	player.set_walk_direction(master_foot - hero_foot, false)
	_hide_art(player.sprite)
	_hide_art(master)
	_practice_hero = _add_actor(layer, "LinxiPracticeHero", hero_foot, 150.0)
	_practice_master = _add_actor(layer, "LinxiPracticeMaster", master_foot, 151.0)
	_practice_hero.flip_h = master_on_left
	_practice_master.flip_h = not master_on_left
	_set_frame(_practice_master, atlas, 5)
	_set_frame(_practice_hero, atlas, 2 if full_form else 0)
	_practice_tween = _practice_hero.create_tween()
	if full_form:
		_practice_tween.tween_interval(0.62)
		_practice_tween.tween_callback(_set_frame.bind(_practice_hero, atlas, 1))
		_practice_tween.tween_interval(0.24)
		_practice_tween.tween_callback(_set_frame.bind(_practice_hero, atlas, 3))
		_practice_tween.tween_interval(0.50)
		_practice_tween.tween_callback(_set_frame.bind(_practice_hero, atlas, 2))
		_practice_tween.tween_interval(0.81)
		_practice_tween.tween_callback(_set_frame.bind(_practice_hero, atlas, 3))
		_practice_tween.tween_interval(0.52)
		_practice_tween.tween_callback(_set_frame.bind(_practice_hero, atlas, 4))
	else:
		_practice_tween.tween_interval(0.55)
		_practice_tween.tween_callback(_set_frame.bind(_practice_hero, atlas, 1))
		_practice_tween.tween_interval(0.42)
		_practice_tween.tween_callback(_set_frame.bind(_practice_hero, atlas, 2))


func _add_actor(layer: Node2D, actor_name: String, foot: Vector2, height: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = actor_name
	sprite.centered = false
	sprite.offset = -SPRITE_FOOT
	sprite.scale = Vector2.ONE * height / PAINTED_HEIGHT
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	layer.add_child(sprite)
	sprite.global_position = foot
	sprite.z_index = clampi(floori(sprite.position.y / 8.0), 0, 255)
	return sprite


func _set_frame(actor: Sprite2D, atlas: Texture2D, frame: int) -> void:
	var pose := AtlasTexture.new()
	pose.atlas = atlas
	pose.region = Rect2(Vector2(frame % 3, floori(frame / 3.0)) * CELL, CELL)
	pose.filter_clip = true
	actor.texture = pose


func _hide_art(item: CanvasItem) -> void:
	if item.visible:
		item.hide()
		_hidden_actor_art.append(item)


func _clear_practice() -> void:
	if _meditation_active:
		_meditation_active = false
		get_tree().node_added.disconnect(_hide_master_during_demo)
	if _practice_tween != null and _practice_tween.is_valid():
		_practice_tween.kill()
	_practice_tween = null
	for actor: Sprite2D in [_practice_hero, _practice_master]:
		if is_instance_valid(actor):
			actor.get_parent().remove_child(actor)
			actor.queue_free()
	_practice_hero = null
	_practice_master = null
	for item in _hidden_actor_art:
		if is_instance_valid(item):
			item.show()
	_hidden_actor_art.clear()
