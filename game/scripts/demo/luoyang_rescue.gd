extends Node

const QUEST := &"q_ch4_side_demo_rescue"
const MARKET := &"ch4_s3_luoyang_market"
const ESTATE := &"luoyang_estate_riverside_20261021ai"
const MODE := &"demo_luoyang_rescue"
const SAW_INCIDENT := &"demo_luoyang_rescue_saw_incident"
const DEFEATS := &"demo_luoyang_rescue_defeats"
const WON := &"demo_luoyang_rescue_won"
const MARKET_FOOT := Vector2(1500, 3820)
const ESTATE_FOOT := Vector2(1536, 3630)
const RICH := "薛万贯"
const WOMAN := "陆绣娘"
const RICH_PORTRAIT := "res://art/characters/demo_luoyang_rescue_20261201/xue_wanguan_portrait.png"
const WOMAN_PORTRAIT := "res://art/characters/demo_luoyang_rescue_20261201/lu_xiuniang_portrait.png"
const HERO_PORTRAIT := "res://art/characters/protagonist_portrait.png"
const RICH_IDLE := preload("res://art/characters/demo_luoyang_rescue_20261201/xue_wanguan_field.png")
const WOMAN_IDLE := preload("res://art/characters/demo_luoyang_rescue_20261201/lu_xiuniang_field.png")
const GUARD_IDLE := preload("res://art/characters/street_expansion_v1/npc_escort_guard_idle_down_4f_v2_runtime.png")
const GUARD_WALK := preload("res://art/characters/street_expansion_v2/npc_escort_guard_walk_right_8f_v1_runtime.png")

var _stage: Node2D
var _cast: Array[Sprite2D] = []
var _field: Node
var _market_portal_named := false
var _scene_id: StringName
var _playing := false
var _await_exit := false
var _pending_outcome := ""


func _process(_delta: float) -> void:
	var field := get_tree().current_scene
	var scene_id := SceneRouter.get_current_field_id()
	if field != _field or scene_id != _scene_id:
		_clear_stage()
		_field = field
		_scene_id = scene_id
		_await_exit = false
		_market_portal_named = false
	if scene_id not in [MARKET, ESTATE] or field == null or not field.has_method("region_physical_scene"):
		return
	var state: Dictionary = field.call("get_field_loading_state")
	if not state.get("complete", false) or state.get("failed", false):
		return
	if scene_id == MARKET and not _market_portal_named:
		_market_portal_named = true
		for door: ExitZone in field.get("_exit_nodes"):
			if door.target_scene_id == String(ESTATE):
				door.exit_label = "前往河畔薛宅"
				door.destination_name = "河畔薛宅"
	var player := field.get("_player") as Player
	if not is_instance_valid(player) or DialogPlayer.is_playing() or _playing:
		return
	if LoadingManager._transition_active or LoadingManager._external_active:
		return
	if not _pending_outcome.is_empty():
		var outcome := _pending_outcome
		_pending_outcome = ""
		if outcome == "mock":
			_show_mockery()
		else:
			_finish_rescue()
		return
	if GameState.get_flag(WON) and QuestManager.is_active(QUEST):
		_finish_rescue()
		return
	if QuestManager.is_completed(QUEST):
		return
	var seen: bool = GameState.get_flag(SAW_INCIDENT)
	var street := scene_id == MARKET and not seen
	var courtyard := scene_id == ESTATE and seen
	if not street and not courtyard:
		return
	var anchor := MARKET_FOOT if street else ESTATE_FOOT
	var distance := player.position.distance_to(anchor)
	if distance > 230.0:
		_await_exit = false
	if distance < 560.0 and not is_instance_valid(_stage):
		_place_cast(anchor)
	if distance < 166.0 and not _await_exit and player.can_move and is_instance_valid(_stage):
		_await_exit = true
		if street:
			_street_scene(player)
		else:
			_estate_dialogue()


func take_action(action: String) -> void:
	var scene_id := SceneRouter.get_current_field_id()
	if scene_id not in [MARKET, ESTATE]:
		return
	match action:
		"ignore":
			GameState.set_flag(SAW_INCIDENT, true)
			_lead_away()
		"street_fight":
			GameState.set_flag(SAW_INCIDENT, true)
			QuestManager.accept(QUEST)
			SceneRouter.call("start_rescue_battle")
		"estate_fight":
			if not QuestManager.is_active(QUEST):
				QuestManager.accept(QUEST)
			SceneRouter.call("start_rescue_battle")
		"mock", "liberate":
			_pending_outcome = action
		"ignore_walk":
			leave_after_mockery()


func _street_scene(player: Player) -> void:
	_playing = true
	player.set_can_move(false)
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	var old_offset := camera.offset if camera != null else Vector2.ZERO
	var approach := _stage.create_tween().set_parallel(true)
	_step(_cast[0], approach, Vector2(-44, -9), 0.72)
	_walk(_cast[2], approach, Vector2(80, 22), 0.56, GUARD_WALK, 8)
	_walk(_cast[3], approach, Vector2(94, -29), 0.66, GUARD_WALK, 8)
	_walk(_cast[4], approach, Vector2(-107, 19), 0.60, GUARD_WALK, 8)
	_walk(_cast[5], approach, Vector2(-96, -34), 0.68, GUARD_WALK, 8)
	_walk(_cast[6], approach, Vector2(36, -50), 0.65, GUARD_WALK, 8)
	_step(_cast[1], approach, Vector2(46, 10), 0.64)
	if camera != null:
		approach.tween_property(camera, "offset", old_offset + (_stage.global_position - player.global_position) * 0.39, 0.62)
	await approach.finished
	await get_tree().create_timer(0.25).timeout
	if not is_instance_valid(player) or not is_instance_valid(_stage):
		return
	if camera != null:
		camera.create_tween().tween_property(camera, "offset", old_offset, 0.45)
	_playing = false
	_play(&"demo_luoyang_rescue_street", [
		_line(&"refuse", WOMAN, "薛员外，欠据上的银子我早已还清。放开我！", WOMAN_PORTRAIT, "next:order"),
		_line(&"order", RICH, "还没还清，我说了才算。把她带回我河畔的薛宅，别让她在南市嚷嚷。", RICH_PORTRAIT, "next:choose"),
		_line(&"choose", "冷孤云", "五个人把路都堵死了。现在出手，未必能带她走。", HERO_PORTRAIT, "end", [
			{"text": "出手相救", "action": "demo_rescue:street_fight"},
			{"text": "装作没看见，先离开", "action": "demo_rescue:ignore"},
		]),
	])


func _estate_dialogue() -> void:
	var defeated := int(GameState.get_flag(DEFEATS, 0))
	var greeting := "哟，你还真来了。上回在南市跌的那一跤，看来还没摔疼。" if defeated > 0 else "街上那点闲事，你也追到我家门口来了？"
	_play(&"demo_luoyang_rescue_estate", [
		_line(&"challenge", RICH, greeting + " 还是这五个人。想领人走，先问问他们。", RICH_PORTRAIT, "end", [
			{"text": "闯进薛宅，救陆绣娘", "action": "demo_rescue:estate_fight"},
			{"text": "先回去练功备药", "action": "end"},
		]),
	])


func _show_mockery() -> void:
	var street := SceneRouter.get_current_field_id() == MARKET
	_field = get_tree().current_scene
	_scene_id = SceneRouter.get_current_field_id()
	_await_exit = true
	if not is_instance_valid(_stage):
		_place_cast(MARKET_FOOT if street else ESTATE_FOOT)
	var address := "记好了，南市东南沿河那条巷子，里面就是我薛家的宅子。练明白你的剑，再到河畔薛宅来找我。我等着看。" if street else "河畔薛宅的大门给你留着。什么时候练明白了，什么时候再来。"
	_play(&"demo_luoyang_rescue_mockery", [
		_line(&"laugh", RICH, "哈哈，我还当是哪路大侠。五个人都没拦住，你倒先趴下了。", RICH_PORTRAIT, "next:address"),
		_line(&"address", RICH, address, RICH_PORTRAIT, "next:recover"),
		_line(&"recover", "冷孤云", "硬闯只会再栽一回。先找机会练熟新招，备足药，再来带她走。", HERO_PORTRAIT, "demo_rescue:ignore_walk"),
	])


func leave_after_mockery() -> void:
	if SceneRouter.get_current_field_id() == MARKET:
		_lead_away()
	else:
		_await_exit = true


func _lead_away() -> void:
	if not is_instance_valid(_stage):
		return
	_playing = true
	var walk := _stage.create_tween().set_parallel(true)
	for i in _cast.size():
		var actor := _cast[i]
		var destination := actor.position + Vector2(120, -65)
		if i < 2:
			_step(actor, walk, destination, 0.62)
		else:
			_walk(actor, walk, destination, 0.62, GUARD_WALK, 8)
		walk.tween_property(actor, "modulate:a", 0.0, 0.30).set_delay(0.38)
	await walk.finished
	_clear_stage()


func _finish_rescue() -> void:
	if _playing or not QuestManager.is_active(QUEST) or DialogPlayer.is_playing():
		return
	_clear_stage()
	_playing = true
	_await_exit = true
	_field = get_tree().current_scene
	_scene_id = SceneRouter.get_current_field_id()
	var anchor := MARKET_FOOT if _scene_id == MARKET else ESTATE_FOOT
	var player := _field.get("_player") as Player
	var world := _field.get("world_container") as Node2D
	if is_instance_valid(player) and is_instance_valid(world):
		player.set_can_move(false)
		_stage = Node2D.new()
		_stage.name = "LuoyangRescueCast"
		_stage.position = anchor
		world.add_child(_stage)
		_actor(WOMAN_IDLE, 1, Vector2(98, 8))
		var release := _stage.create_tween()
		_step(_cast[0], release, Vector2(18, 32), 0.65)
		await release.finished
		if not is_instance_valid(_stage):
			return
	var awarded := QuestManager.complete(QUEST)
	if awarded:
		GameState.add_reputation(30)
	_play(&"demo_luoyang_rescue_thanks", [
		_line(&"safe", WOMAN, "门终于开了。我娘还在南市等我……少侠，多谢你真回来。", WOMAN_PORTRAIT, "next:reward"),
		_line(&"reward", WOMAN, "这是我这些年攒下的银子和两件首饰。请你收下。街坊都见着了，往后谁再提薛宅的事，我会告诉他们是谁救了我。", WOMAN_PORTRAIT),
	])
	await DialogPlayer.dialog_ended
	if awarded:
		EventBus.toast_requested.emit("江湖声望 +30")
	_clear_stage()


func _place_cast(anchor: Vector2) -> void:
	var world := _field.get("world_container") as Node2D
	if not is_instance_valid(world):
		return
	_stage = Node2D.new()
	_stage.name = "LuoyangRescueCast"
	_stage.position = anchor
	world.add_child(_stage)
	_actor(RICH_IDLE, 1, Vector2(-127, -13))
	_actor(WOMAN_IDLE, 1, Vector2(-5, 5))
	_actor(GUARD_IDLE, 4, Vector2(130, 24))
	_actor(GUARD_IDLE, 4, Vector2(152, -28))
	_actor(GUARD_IDLE, 4, Vector2(-151, 19))
	_actor(GUARD_IDLE, 4, Vector2(-164, -35))
	_actor(GUARD_IDLE, 4, Vector2(134, -54))


func _actor(texture: Texture2D, frames: int, foot: Vector2) -> void:
	var actor := Sprite2D.new()
	actor.texture = texture
	actor.hframes = frames
	actor.position = foot
	actor.scale = Vector2.ONE * (162.0 / texture.get_height())
	actor.offset.y = -texture.get_height() * 0.5
	actor.z_as_relative = false
	actor.z_index = floori((_stage.position.y + foot.y) / 8.0)
	_stage.add_child(actor)
	_cast.append(actor)


func _walk(actor: Sprite2D, tween: Tween, to: Vector2, duration: float, texture: Texture2D, frames: int) -> void:
	var idle := actor.texture
	var idle_frames := actor.hframes
	var from := actor.position
	var face_left := to.x < from.x
	tween.tween_method(func(t: float) -> void:
		actor.texture = texture
		actor.hframes = frames
		actor.offset.y = -texture.get_height() * 0.5
		actor.scale = Vector2.ONE * (162.0 / texture.get_height())
		actor.frame = mini(frames - 1, int(t * frames))
		actor.flip_h = face_left
		actor.position = from.lerp(to, t)
		actor.z_index = floori((_stage.position.y + actor.position.y) / 8.0)
		if t >= 1.0:
			actor.texture = idle
			actor.hframes = idle_frames
			actor.frame = 0
			actor.offset.y = -idle.get_height() * 0.5
			actor.scale = Vector2.ONE * (162.0 / idle.get_height())
	, 0.0, 1.0, duration)


func _step(actor: Sprite2D, tween: Tween, to: Vector2, duration: float) -> void:
	var from := actor.position
	var rest_y := actor.offset.y
	actor.flip_h = to.x < from.x
	tween.tween_method(func(t: float) -> void:
		actor.position = from.lerp(to, t)
		actor.offset.y = rest_y - absf(sin(t * TAU * 2.0)) * 3.0
		actor.z_index = floori((_stage.position.y + actor.position.y) / 8.0)
	, 0.0, 1.0, duration)


func _clear_stage() -> void:
	if is_instance_valid(_stage):
		_stage.queue_free()
	_stage = null
	_cast.clear()
	_playing = false


func _line(id: StringName, speaker: String, text: String, portrait: String, next := "end", choices: Array[Dictionary] = []) -> DialogNode:
	var node := DialogNode.new()
	node.node_id = id
	node.speaker = speaker
	node.text = text
	node.portrait_path = portrait
	node.on_end = next
	node.choices = choices
	return node


func _play(id: StringName, lines: Array[DialogNode]) -> void:
	var script := DialogScript.new()
	script.dialog_id = id
	script.entry_node_id = lines[0].node_id
	script.nodes = lines
	DialogPlayer.play(script)
