extends SceneTree

const BASE := "res://data/dialogs/"
const FINAL := &"ch8_linxi_final_return"
const COUNCIL := &"ch8_alliance_seal"
const PLATFORM := &"ch8_s5_alliance_ceremonial_platform"
const CHOICE := &"alliance_seal"
var _checks := 0
var _failures := 0
var _dialog: Node
var _state: Node
var _investigation: Node
var _router: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	_checks += 1
	if not ok:
		_failures += 1
	print("PASS " if ok else "FAIL ", label)
	return ok


func _fixture(witness_plan: String, reputation: int, faction_id: StringName) -> void:
	if _dialog.is_playing():
		_dialog.call("_end_dialog")
	_state.reset_for_new_game()
	root.get_node("QuestManager").reset_for_new_game()
	_investigation.reset_for_new_game()
	_router.reset_for_new_game()
	_router.set("_current_field_id", PLATFORM)
	_state.current_chapter = 8
	_state.reputation = reputation
	_state.player_faction = faction_id
	_state.set_flag(&"chapter7_complete", true)
	_state.set_flag(&"seen_ch8_platform_intro", true)
	_investigation.set_method_flag(&"ch7_witness_protection_method", witness_plan)


func _run() -> void:
	if not OS.get_user_data_dir().contains("alliance-seal-proof"):
		push_error("Refusing to run against a real user profile")
		quit(2)
		return
	_dialog = root.get_node("DialogPlayer")
	_state = root.get_node("GameState")
	_investigation = root.get_node("InvestigationState")
	_router = root.get_node("SceneRouter")
	if "portals" in OS.get_cmdline_user_args():
		await _portals()
		_finish()
		return
	if "cold" in OS.get_cmdline_user_args():
		var saves := root.get_node("SaveManager")
		for slot in range(2):
			if _check(saves.load_from_slot(slot), "cold load through SaveManager, slot %d" % slot):
				_check(_outcome(CHOICE) == ("accept" if slot == 0 else "decline"), "cold save keeps chosen role")
				_check(_outcome(&"alliance_seal_endorsers").size() >= 2, "cold save has the signatories")
				root.get_node("EventBus").scene_entered.emit(PLATFORM)
				await process_frame
				_check(not _dialog.is_playing(), "no council on cold return after decision")
		_finish()
		return
	_matrix()
	_check_companion_cards()
	await _route(&"wanderer", 0, "split_network", "staged", 0, "independent",
		["行义帮代表", "赵思颖", "悦无姮"], &"alliance_leader_independent")
	await _route(&"wudang", 640, "public_lieyun", "full", 1, "shen_qinghe",
		["戚云笙", "悦无姮", "洛阳脚夫"], &"inquest_shen_qinghe")
	await _legacy()
	await _together_routes()
	_finish()


func _finish() -> void:
	print("ALLIANCE_SEAL checks=", _checks, " failed=", _failures)
	quit(int(_failures > 0))


func _matrix() -> void:
	var seal := load("res://scripts/story/alliance_seal.gd")
	var witnesses := {
		"split_network": "行义帮代表", "public_lieyun": "戚云笙", "luoyang_custody": "洛阳府衙代表",
	}
	var archives := {
		"full_verified_record": "悦无姮", "staged_with_deadlines": "赵思颖", "joint_split_archive": "洛阳府衙代表",
	}
	for plan: String in witnesses:
		for archive: String in archives:
			var rows: Array = seal.endorsements({}, {
				"ch7_witness_protection_method": plan, "ch8_truth_disclosure_method": archive,
			})
			var names: Array = rows.map(func(row: Dictionary) -> String: return row.speaker)
			_check(names.size() >= 2 and names[0] == witnesses[plan] and archives[archive] in names,
				"witness and archive sponsors: %s / %s" % [plan, archive])
	_check(not seal.is_pending({"ch8_truth_disclosure_settled": true}, ""), "cannot take seal without multi-copy record")


func _check_companion_cards() -> void:
	var script: GDScript = load("res://scripts/ui/alliance_ending_reel.gd")
	var single := {"shen_qinghe": "01_qinghe.png", "yuewuheng": "02_yue.png", "zhao_siying": "03_zhao.png", "qi_yunsheng": "04_yunsheng.png"}
	for decision in ["accept", "decline"]:
		var prefix := "leader" if decision == "accept" else "wanderer"
		for partner: String in single:
			var reel: Control = script.new()
			var ready: bool = reel.prepare(decision, [partner])
			var names := _reel_filenames(reel)
			_check(ready and names == [prefix + "_01.png", prefix + "_02.png", single[partner]], "selected partner in " + decision + ": " + partner)
			reel.free()
		var group_reel: Control = script.new()
		var group_ready: bool = group_reel.prepare(decision, ["qi_yunsheng", "shen_qinghe"])
		_check(group_ready and _reel_filenames(group_reel) == [prefix + "_01.png", prefix + "_02.png", "07_qinghe_yunsheng.png"],
			"confirmed pair selects its art but not the laundry scene: " + decision)
		group_reel.free()
		var legacy_reel: Control = script.new()
		var legacy_ready: bool = legacy_reel.prepare(decision, ["unrecognized-legacy-partner"])
		_check(legacy_ready and _reel_filenames(legacy_reel) == [prefix + "_01.png", prefix + "_02.png"], "unknown partner preserves original two shots")
		legacy_reel.free()
		var together_reel: Control = script.new()
		var together_ready: bool = together_reel.prepare(decision, ["shen_qinghe", "yuewuheng", "zhao_siying"])
		_check(together_ready and _reel_filenames(together_reel) == [prefix + "_01.png", "11_qinghe_yue_zhao.png", "four_home.png", "four_postscript.png"],
			"the romantic group reel ends with a distinct comedy postscript: " + decision)
		together_reel.free()


func _reel_filenames(reel: Control) -> Array:
	var cards: Array = reel.get("_cards")
	return cards.map(func(card: Dictionary) -> String: return card.texture.resource_path.get_file())


func _together_choice() -> int:
	return _choice_action("ch8_together:invite")


func _choice_action(action: String) -> int:
	var node: Resource = _dialog.get("_current_node")
	if node == null:
		return -1
	for index: int in range(node.choices.size()):
		if node.choices[index].get("action", "") == action:
			return index
	return -1


func _together_routes() -> void:
	const PARTNER := &"relationship_epilogue"
	const TOGETHER := &"ch8_relationship_together"
	for decision in ["accept", "decline"]:
		_fixture("split_network", 0, &"wanderer")
		for marker in ["ch8_truth_disclosure_settled", "ch8_evidence_multi_copy", "ch8_aftermath_luoyang_done", "ch8_aftermath_lieyun_done", "ch8_aftermath_zhuwei_done"]:
			_state.set_flag(StringName(marker), true)
		_investigation.set_city_outcome(&"jianghu", CHOICE, decision)
		_investigation.adjust_companion_trust(&"shen_qinghe", 8)
		_investigation.adjust_companion_trust(&"yuewuheng", 8)
		_investigation.adjust_companion_trust(&"qi_yunsheng", 8)
		_dialog.call("_offer_invitations")
		_check(_together_choice() >= 0, "a different trio can be invited without the missing candidate")
		_dialog.call("_end_dialog")
		_investigation.adjust_companion_trust(&"zhao_siying", 8)
		_investigation.set_method_flag(&"welcome_invitation_zhao_siying", false)
		_dialog.call("_offer_invitations")
		_dialog.choose(_together_choice())
		_check(_choice_action("ch8_together:toggle:zhao_siying") == -1, "a heroine who chose friendship is absent from the picker")
		_dialog.call("_end_dialog")
		_investigation.set_method_flag(&"welcome_invitation_zhao_siying", true)
		_dialog.call("_offer_invitations")
		var together_index := _together_choice()
		if not _check(together_index >= 0 and _dialog.get("_current_node").choices.size() == 6,
			"the group option coexists with four single invitations and solo"):
			return
		_dialog.choose(together_index)
		for who in ["shen_qinghe", "yuewuheng", "zhao_siying"]:
			_dialog.choose(_choice_action("ch8_together:toggle:" + who))
		_dialog.choose(_choice_action("ch8_together:meet"))
		var voices: Array[String] = []
		for index in range(4):
			_dialog.advance()
			var line: Resource = _dialog.get("_current_node")
			if line == null:
				break
			voices.append(line.speaker)
		if not _check(voices == ["沈青禾", "悦无姮", "赵思颖", "冷孤云"] and _outcome(PARTNER) == null,
			"all three speak for themselves before any ending is saved"):
			return
		_dialog.choose(1)
		_check(_outcome(PARTNER) == null and _choice_action("ch8_together:meet") >= 0, "back returns to the editable list without locking a relationship")
		_dialog.choose(_choice_action("ch8_together:meet"))
		if not _check(_advance_to(TOGETHER, &"answer"), "group agreement can be reopened"):
			return
		_dialog.choose(0)
		_check(_outcome(PARTNER) == "together" and _investigation.epilogue_members() == ["shen_qinghe", "yuewuheng", "zhao_siying"] and _state.get_flag(&"ch8_linxi_final_return_open")
			and _outcome(CHOICE) == decision, "group agreement preserves the seal choice: " + decision)
		_dialog.advance()
		var raw: Dictionary = _investigation.to_dict()
		_investigation.reset_for_new_game()
		_investigation.from_dict(raw)
		_check(_outcome(PARTNER) == "together" and _outcome(CHOICE) == decision, "group agreement serializes with " + decision)
		_dialog.play(load(BASE + "ch8_linxi_final_return.tres"))
		var expected := &"alliance_leader_together" if decision == "accept" else &"inquest_together"
		_check(_advance_to(FINAL, expected), "Linxi farewell resolves to " + String(expected))
		_dialog.call("_end_dialog")


func _route(faction_id: StringName, reputation: int, plan: String, disclosure: String, choice_index: int, partner: String, endorsers: Array, life_node: StringName) -> void:
	_fixture(plan, reputation, faction_id)
	if choice_index == 0:
		_investigation.set_method_flag(&"ch2_rescue_first", true)
	else:
		_investigation.set_method_flag(&"ch4_rescue_witness_first", true)
	if DisplayServer.get_name() != "headless":
		_router.go_field_smart(PLATFORM)
		if not _check(await _arrive(PLATFORM), "rendered visit to council platform"):
			return
		if choice_index == 0:
			await _check_court()
	root.get_node("QuestManager").accept(&"q_ch8_main_12_truth_disclosure")
	_dialog.play(load(BASE + "ch8_truth_disclosure_%s.tres" % disclosure))
	if not _check(_advance_to(COUNCIL, &"choice"), "real disclosure flows into council: " + disclosure):
		return
	var choices: Array = _dialog.get("_current_node").choices
	if not _check(choices.size() == 2 and choices[0].action == "ch8_alliance_seal:accept" and choices[1].action == "ch8_alliance_seal:decline",
			"same two choices for %s / reputation %d" % [faction_id, reputation]):
		return
	if DisplayServer.get_name() == "headless":
		_dialog.choose(choice_index)
	else:
		await create_timer(3.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_user_data_dir().path_join("council-%d.png" % choice_index))
		var key := InputEventKey.new()
		key.keycode = KEY_1 if choice_index == 0 else KEY_2
		key.pressed = true
		Input.parse_input_event(key)
		await process_frame
	var decision := "accept" if choice_index == 0 else "decline"
	var role := "alliance_leader" if choice_index == 0 else "inquest"
	_check(_outcome(CHOICE) == decision and _outcome(&"life_path") == role, "chosen role stored: " + role)
	_check(_outcome(&"alliance_seal_endorsers") == endorsers, "the actual signatories reflect earlier decisions")
	_check(_dialog.get("_current_node").node_id == &"reply", "there is a role-specific reply")
	_dialog.advance()
	_check(not _dialog.is_playing(), "council returns to the player")
	_check(_state.reputation == reputation and _state.player_faction == faction_id, "choice changes neither reputation nor sect")
	var save := root.get_node("SaveManager")
	_check(save.save_to_slot(choice_index), "production writer saved the choice")
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(save.slot_path(choice_index)))
	if raw is Dictionary:
		_investigation.reset_for_new_game()
		_investigation.from_dict(raw.get("investigation", {}))
	_check(_outcome(CHOICE) == decision and _outcome(&"alliance_seal_endorsers") == endorsers, "serialized council and endorsements restore")
	root.get_node("EventBus").scene_entered.emit(PLATFORM)
	await process_frame
	_check(not _dialog.is_playing(), "returning to platform does not repeat the choice")
	_investigation.set_city_outcome(&"jianghu", &"relationship_epilogue", partner)
	if choice_index == 1:
		_state.restore_party([{"character_id": "shen_qinghe"}, {"character_id": "yuewuheng"}])
	_dialog.play(load(BASE + "ch8_linxi_final_return.tres"))
	_check(_advance_to(FINAL, life_node), "Linxi plays the chosen role and companion ending")
	_dialog.advance()
	_check(_dialog.get("_current_node").node_id == &"end" and _state.get_flag(&"ch8_linxi_final_return_done"),
		"existing quest-and-chapter closing node is retained")
	if DisplayServer.get_name() != "headless":
		set_meta("skip_chapter_end_autosave", true)
		_dialog.advance()
		var limit := Time.get_ticks_msec() + 15000
		var loading := root.get_node("LoadingManager")
		while Time.get_ticks_msec() < limit and (current_scene == null or current_scene.scene_file_path != "res://scenes/chapter_end.tscn" or loading.get("_transition_active")):
			await create_timer(0.1).timeout
		if _check(current_scene != null and current_scene.scene_file_path == "res://scenes/chapter_end.tscn", "chapter eight shows actual summary"):
			var title: String = current_scene.get_node("%NextStatsValue").text
			_check(title.begins_with("武林盟主" if choice_index == 0 else "江湖游侠"), "summary displays the chosen role")
			await _check_reel(choice_index, partner)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_user_data_dir().path_join("summary-%d.png" % choice_index))


func _check_reel(choice_index: int, partner: String) -> void:
	var summary := current_scene
	var reel: Control = summary.get("_ending_reel")
	if not _check(is_instance_valid(reel) and not summary.get_node("Frame").visible, "ending fills the screen before showing the summary"):
		return
	var deck_name := "leader" if choice_index == 0 else "wanderer"
	var expected := [deck_name + "_01.png", deck_name + "_02.png"]
	if partner == "shen_qinghe":
		expected.append("01_qinghe.png")
	elif partner == "yuewuheng":
		expected.append("02_yue.png")
	elif partner == "zhao_siying":
		expected.append("03_zhao.png")
	elif partner == "qi_yunsheng":
		expected.append("04_yunsheng.png")
	if not _check(_reel_filenames(reel) == expected, "the real settlement uses the selected pictures in order: " + deck_name):
		return
	await create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_user_data_dir().path_join(deck_name + "-scene-1.png"))
	if choice_index == 0:
		await _reel_key(KEY_SPACE)
	else:
		await create_timer(6.1).timeout
	if not _check(is_instance_valid(reel) and reel.get("_index") == 1, "advance to the second shot by " + ("Space" if choice_index == 0 else "timer")):
		return
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_user_data_dir().path_join(deck_name + "-scene-2.png"))
	if choice_index == 0:
		await _reel_key(KEY_ESCAPE)
	else:
		await create_timer(5.6).timeout
		if not _check(is_instance_valid(reel) and reel.get("_index") == 2, "only the confirmed partner appears, regardless of battle party"):
			return
		await create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_user_data_dir().path_join(deck_name + "-scene-3.png"))
		await create_timer(5.6).timeout
	_check(current_scene == summary and summary.get_node("Frame").visible and summary.get("_ending_reel") == null,
		"ending " + ("skips on Escape" if choice_index == 0 else "finishes automatically") + " without leaving the summary scene")


func _reel_key(code: Key) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		await process_frame


func _arrive(scene_id: StringName) -> bool:
	var limit := Time.get_ticks_msec() + 25000
	var loading := root.get_node("LoadingManager")
	while Time.get_ticks_msec() < limit:
		if current_scene != null and current_scene.get("_field_loading_complete") == true \
				and current_scene.get("_current_scene").scene_id == scene_id and not loading.get("_transition_active"):
			return true
		await create_timer(0.05).timeout
	return false


func _check_court() -> void:
	var field := current_scene
	var scene: Resource = field.get("_current_scene")
	var layer_ids: Array = scene.map_layout.visual_objects.map(func(row: Dictionary) -> String: return row.id)
	_check(scene.background_path.is_empty() and layer_ids == ["courtyard_ground", "north_court", "seal_station"],
		"court floor, architecture and signing station render independently")
	for row: Dictionary in scene.map_layout.visual_objects:
		_check(ResourceLoader.exists(row.texture, "Texture2D"), "imported court texture: " + row.id)
	var loading_screen: Node = root.get_node("LoadingManager").get("_screen")
	_check(loading_screen.background.texture.resource_path.ends_with("bg_ch8_alliance_ceremonial_platform_gameplay_v1.png"),
		"the loading screen uses the old illustration")
	for probe: Dictionary in scene.map_layout.walkable_probes:
		_check(field.call("_is_normalized_spawn_walkable", scene, probe.pos), "walkable " + probe.id)
	for probe: Dictionary in scene.map_layout.blocked_probes:
		_check(not field.call("_is_normalized_spawn_walkable", scene, probe.pos), "blocked " + probe.id)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_user_data_dir().path_join("court-entrance.png"))
	var player: CharacterBody2D = field.get("_player")
	var from := player.position
	var court_height: float = scene.map_layout.design_size.y
	Input.action_press("move_up")
	var limit := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < limit and player.position.y > 0.54 * court_height:
		await physics_frame
	Input.action_release("move_up")
	_check(player.position.y <= 0.54 * court_height and from.y - player.position.y > 300, "walk up from the gallery stairs into the central court")
	await create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_user_data_dir().path_join("court-center.png"))


func _portals() -> void:
	const GALLERY := &"ch8_s4_alliance_mechanism_gallery"
	const HALL := &"ch8_s6_mingwu_main_hall"
	_fixture("split_network", 0, &"wanderer")
	_state.set_flag(&"seen_ch8_main_hall_intro", true)
	var quests := root.get_node("QuestManager")
	quests.accept(&"q_ch8_main_04_drum_mist_mechanisms")
	await create_timer(0.14).timeout
	quests.complete(&"q_ch8_main_04_drum_mist_mechanisms")
	_router.go_field_smart(GALLERY, Vector2(0.50, 0.253))
	if not _check(await _arrive(GALLERY), "start inside mechanism gallery"):
		return
	Input.action_press("move_up")
	await create_timer(0.08).timeout
	Input.action_release("move_up")
	await _press_interact()
	if not _check(await _arrive(PLATFORM), "gallery to council using the old door"):
		return
	var player: CharacterBody2D = current_scene.get("_player")
	var court_height: float = current_scene.get("_current_scene").map_layout.design_size.y
	_check(player.position.y > 0.82 * court_height, "gallery arrives at the south stair landing")
	Input.action_press("move_down")
	await create_timer(0.14).timeout
	Input.action_release("move_down")
	await _press_interact()
	if not _check(await _arrive(GALLERY), "walk down and return using the south stair"):
		return
	_router.go_field_smart(PLATFORM, Vector2(0.50, 0.350))
	if not _check(await _arrive(PLATFORM), "approach the north hall stair"):
		return
	await create_timer(0.25).timeout
	var north_door_ready := false
	for exit_node: Node in current_scene.get("_exit_nodes"):
		if exit_node.destination_name == "进入茗雾主厅":
			north_door_ready = exit_node.get("_in_range") and exit_node.is_locked
	_check(north_door_ready, "northern threshold is in range and locked")
	await _press_interact()
	_check(_router.get_current_field_id() == PLATFORM, "hall stair preserves story lock")
	if DisplayServer.get_name() != "headless":
		await create_timer(4.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_user_data_dir().path_join("court-north.png"))
	quests.accept(&"q_ch8_main_07_su_first_confrontation")
	await create_timer(0.14).timeout
	quests.complete(&"q_ch8_main_07_su_first_confrontation")
	await create_timer(0.4).timeout
	await _press_interact()
	if not _check(await _arrive(HALL), "the same hall stair opens after the story"):
		return
	Input.action_press("move_down")
	await create_timer(0.13).timeout
	Input.action_release("move_down")
	await _press_interact()
	if _check(await _arrive(PLATFORM), "main hall returns to council through the north stair"):
		player = current_scene.get("_player")
		print("NORTH RETURN foot=", player.position)
		_check(absf(player.position.x - 1024.0) < 2.0 and player.position.y >= 0.329 * court_height and player.position.y <= 0.38 * court_height,
			"hall returns to the north steps, not the south entrance")


func _press_interact() -> void:
	await create_timer(0.20).timeout
	var player: Node = current_scene.get("_player")
	for exit_node: Node in current_scene.get("_exit_nodes"):
		print("DOOR ", exit_node.exit_label, " range=", exit_node.get("_in_range"), " foot=", player.position, " center=", exit_node.position)
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	key.pressed = false
	Input.parse_input_event(key)


func _legacy() -> void:
	_fixture("luoyang_custody", 0, &"wanderer")
	_state.set_flag(&"ch8_truth_disclosure_settled", true)
	_state.set_flag(&"ch8_evidence_multi_copy", true)
	root.get_node("EventBus").scene_entered.emit(PLATFORM)
	await process_frame
	_check(_advance_to(COUNCIL, &"choice"), "reopening at the platform recovers an unanswered council")
	_dialog.call("_end_dialog")
	_router.set("_current_field_id", &"linxi_tutorial")
	_state.set_flag(&"ch8_relationship_epilogue_done", true)
	_dialog.play(load(BASE + "ch8_linxi_final_return.tres"))
	if _check(_advance_to(COUNCIL, &"choice"), "unfinished legacy save gets a signed proclamation in Linxi"):
		_dialog.choose(1)
		_dialog.advance()
		_check(_advance_to(FINAL, &"inquest_independent"), "legacy Linxi fallback goes straight to role epilogue")
	_dialog.call("_end_dialog")
	_investigation.reset_for_new_game()
	_investigation.set_city_outcome(&"jianghu", &"life_path", "school")
	_state.set_flag(&"chapter8_complete", true)
	root.get_node("EventBus").scene_entered.emit(PLATFORM)
	await process_frame
	_check(not _dialog.is_playing() and _outcome(&"life_path") == "school", "previously finished save keeps its ending")


func _advance_to(dialog_id: StringName, node_id: StringName) -> bool:
	for step in range(14):
		var script: Resource = _dialog.get("_current_script")
		var node: Resource = _dialog.get("_current_node")
		if script == null or node == null:
			return false
		if script.dialog_id == dialog_id and node.node_id == node_id:
			return true
		if not node.choices.is_empty():
			return false
		_dialog.advance()
	return false


func _outcome(key: StringName) -> Variant:
	return _investigation.get_city_outcome(&"jianghu", key, null)
