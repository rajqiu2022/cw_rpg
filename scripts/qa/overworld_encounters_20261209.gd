extends SceneTree

const RULES = preload("res://scripts/world/overworld_encounters.gd")
const NOTICE := &"linxi_world_risk_notice_seen"
const SOUND := "res://art/audio/free/sfx_hit_metal_wuxia_v2.wav"
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	print("OVERWORLD ", "PASS " if ok else "FAIL ", what)
	if not ok:
		failures += 1

func run() -> void:
	var state := root.get_node("GameState")
	var router := root.get_node("SceneRouter")
	root.get_node("PlatformBridge").set_checkpoint_saves_suspended(true)
	state.reset_for_new_game()
	if "live" in OS.get_cmdline_user_args():
		await test_live(state, router)
	else:
		test_profiles()
	print("OVERWORLD FAILED ", failures)
	quit(1 if failures > 0 else 0)

func test_profiles() -> void:
	var source: SceneScript = load("res://data/scenes/world_map_jianghu.tres")
	var travel := RULES.new()
	var size := Vector2(source.map_layout.design_size)
	travel.configure(source.map_layout.portals, size, Vector2.ZERO)
	var feet := {}
	for portal: Dictionary in source.map_layout.portals:
		feet[portal.id] = Vector2(portal.pos) * size
		check(travel.risk_at(feet[portal.id]).chance == 0.0, "gate safe %s" % portal.id)
	var linxi := travel.risk_at(feet.linxi_village + Vector2(510, 0))
	var city := travel.risk_at(feet.luoyang + Vector2(660, 0))
	var snow := travel.risk_at(feet.yanmen_pass + Vector2(390, 0))
	check(city.chance < linxi.chance and linxi.chance < snow.chance, "city / village / remote roll rates %s" % [Vector3(city.chance, linxi.chance, snow.chance)])
	for key: StringName in RULES.AREAS:
		for id: StringName in RULES.AREAS[key][1]:
			var def: EnemyDef = load("res://data/enemies/%s.tres" % id)
			if def == null or def.is_chapter_boss:
				check(false, "invalid roaming enemy: " + String(id))
	check((load("res://data/enemies/%s.tres" % linxi.pool[0]) as EnemyDef).level < (load("res://data/enemies/%s.tres" % snow.pool[0]) as EnemyDef).level, "regional levels are not tied to hero level")
	var origin := Vector2(3000, 1000)
	travel.configure([], size, origin)
	check(not travel.walk(origin + Vector2(600, 0)), "teleport rejected for encounter distance")
	var first_check := -1
	for i in 40:
		if travel.walk(origin + Vector2(600 + (i + 1) * 60, 0)):
			first_check = (i + 1) * 60
			break
	check(first_check >= RULES.ARRIVAL_GRACE + RULES.STEP_DISTANCE, "arrival grace plus step interval")
	var east: SceneScript = load("res://data/scenes/east_mainland_overworld.tres")
	travel.configure(east.map_layout.portals, Vector2(east.map_layout.design_size), Vector2.ZERO)
	check(travel._anchors.size() == 4, "all east mainland settlements have independent coverage")
	check(ResourceLoader.exists(SOUND), "random encounter cue imported")

func test_live(state: Node, router: Node) -> void:
	state.set_flag(&"got_sword", true)
	state.set_flag(&"master_training_done", true)
	router.go_field_smart(&"linxi_village_scrollmap")
	if not await wait_at("linxi_village_scrollmap"):
		return
	if not await take_world_exit() or not await wait_at("world_map_jianghu"):
		check(false, "Linxi real world exit")
		return
	var deadline := Time.get_ticks_msec() + 16000
	var notice: Control
	while Time.get_ticks_msec() < deadline:
		await process_frame
		notice = current_scene.get("_first_world_notice")
		if is_instance_valid(notice) and notice.visible:
			break
	var player: Node2D = current_scene.get("_player")
	check(is_instance_valid(notice) and notice.visible and not player.can_move and not state.get_flag(NOTICE), "first Linxi arrival displays modal and freezes movement")
	if not is_instance_valid(notice) or not notice.visible:
		return
	var button := notice.get_node("%ConfirmAction") as Button
	check(not (notice.get_node("%CancelAction") as Button).visible, "notice only has an acknowledgement")
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() != "headless" and args.size() > 1:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[1].path_join("first-world-risk.png"))
	button.pressed.emit()
	await process_frame
	check(state.get_flag(NOTICE) and player.can_move, "confirmation dismisses, resumes movement and sets save flag")
	var saves := root.get_node("SaveManager")
	check(saves.save_to_slot(4), "store confirmed notice in isolated slot")
	state.set_flag(NOTICE, false)
	check(saves.load_from_slot(4) and state.get_flag(NOTICE), "confirmed flag restored from disk")
	if not await wait_at("world_map_jianghu"):
		return
	router.return_from_world_map()
	if not await wait_at("linxi_village_scrollmap") or not await take_world_exit() or not await wait_at("world_map_jianghu"):
		check(false, "same Linxi exit can be used again")
		return
	await create_timer(0.35).timeout
	check(not current_scene.get("_first_world_notice_pending"), "second departure does not show the notice")
	await fight_and_flee(router)

func wait_at(wanted: String) -> bool:
	var router := root.get_node("SceneRouter")
	var loading := root.get_node("LoadingManager")
	var deadline := Time.get_ticks_msec() + 37000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene == null or bool(loading.get("_transition_active")) or bool(loading.get("_external_active")):
			continue
		if current_scene.has_method("get_field_loading_state") and str(router.get_current_field_id()).begins_with(wanted) and current_scene.get_field_loading_state().get("complete", false):
			return true
	check(false, "loaded scene " + wanted)
	return false

func take_world_exit() -> bool:
	for zone: Node2D in current_scene.get("_exit_nodes"):
		if not zone.target_scene_id.begins_with("world_map_jianghu") and zone.action != "world_map":
			continue
		var player: Node2D = current_scene.get("_player")
		player.global_position = zone.global_position - Vector2(0, float(player.call("_visual_foot_offset")))
		for n in 5:
			await physics_frame
		return zone.try_interact()
	return false

func find_lane(field: Node, travel: RefCounted, size: Vector2) -> PackedVector2Array:
	var scene: SceneScript = field.get("_current_scene")
	var contract: Variant = root.get_node("SceneRouter").layered_world_contract(scene)
	var origin: Vector2 = field.world_container.to_local(field.get("_player").global_position)
	for radius: float in [440.0, 580.0, 720.0, 900.0, 1100.0]:
		for i in 32:
			var point := origin + Vector2.from_angle(TAU * float(i) / 32.0) * radius
			if travel.risk_at(point).chance <= 0.0 or not contract.safe_foot(scene, point / size):
				continue
			for step: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
				var end := point + step * 136.0
				if not contract.safe_foot(scene, (point + step * 32) / size) or not contract.safe_foot(scene, (end - step * 32) / size) or not contract.safe_foot(scene, end / size):
					continue
				return PackedVector2Array([point, end])
	return PackedVector2Array()

func fight_and_flee(router: Node) -> void:
	var field := current_scene
	var travel: RefCounted = field.get("_overworld_encounters")
	var size: Vector2 = field.get("_world_size")
	var lane := find_lane(field, travel, size)
	check(lane.size() == 2, "found a genuine walkable wilderness lane")
	if lane.size() != 2:
		return
	var actor: Node2D = field.get("_player")
	actor.global_position = field.world_container.to_global(lane[0])
	# Only the start point and random seed are controlled. Live input still
	# has to travel the full arrival grace and sample distance to trigger.
	for i in 512:
		travel.rng.seed = i
		if not travel.roll_at(lane[0]).is_empty():
			travel.rng.seed = i
			break
	var along_x := lane[1].x > lane[0].x
	for n in 30:
		if not is_instance_valid(field) or field.get("_encounter_locked"):
			break
		var forward := n % 2 == 0
		var input: StringName = (&"move_right" if forward else &"move_left") if along_x else (&"move_down" if forward else &"move_up")
		var goal := lane[1] if forward else lane[0]
		Input.action_press(input)
		for i in 38:
			await physics_frame
			if not is_instance_valid(field) or field.get("_encounter_locked"):
				break
			var position: Vector2 = field.world_container.to_local(actor.global_position)
			var sign := 1.0 if forward else -1.0
			if sign * (position - goal).dot(Vector2.RIGHT if along_x else Vector2.DOWN) >= -28.0:
				break
		Input.action_release(input)
	var deadline := Time.get_ticks_msec() + 23000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.has_method("_request_player_flee") and current_scene.get("_state") == 1:
			break
	var battle := current_scene
	var payload: Dictionary = router.get_battle_payload().duplicate()
	check(battle != null and battle.has_method("_request_player_flee") and payload.get("overworld_random") and payload.get("allow_retreat"), "actual distance-triggered world battle allows retreat")
	if battle == null or not battle.has_method("_request_player_flee"):
		return
	check(root.get_node("AudioManager").get("_sfx_cache").has(SOUND), "random encounter queued its audio cue")
	battle.btn_flee.pressed.emit()
	var modal: Control = battle.get("_flee_confirm_dialog")
	check(modal.visible, "retreat confirmation uses normal battle control")
	(modal.get_node("%ConfirmAction") as Button).pressed.emit()
	if not await wait_at("world_map_jianghu"):
		return
	var restored: Vector2 = current_scene.world_container.to_local(current_scene.get("_player").global_position) / size
	check((restored - Vector2(payload.return_spawn)).length() < 0.0002, "retreat returns to the same position")
	check(is_equal_approx(float(current_scene.get("_overworld_encounters").get("_grace")), RULES.ARRIVAL_GRACE), "fresh encounter grace after retreat")
