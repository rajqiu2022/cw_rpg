extends Node
## External Windows Release probe. Load via override.cfg in a test-only copy.
## The player package contains neither this script nor the override.

const COURT := &"ch8_s5_alliance_ceremonial_platform"
const GALLERY := &"ch8_s4_alliance_mechanism_gallery"
const HALL := &"ch8_s6_mingwu_main_hall"
const COUNCIL := &"ch8_alliance_seal"
const AFTERMATH := &"q_ch8_main_13_aftermath_returns"
const CHOICE := &"alliance_seal"
const TITLE := "res://scenes/main_menu.tscn"
const SUMMARY := "res://scenes/chapter_end.tscn"
const IDS := ["shen_qinghe", "yuewuheng", "zhao_siying", "qi_yunsheng"]
const FILES := [
	"", "01_qinghe.png", "02_yue.png", "05_qinghe_yue.png", "03_zhao.png", "06_qinghe_zhao.png",
	"08_yue_zhao.png", "11_qinghe_yue_zhao.png", "04_yunsheng.png", "07_qinghe_yunsheng.png",
	"09_yue_yunsheng.png", "12_qinghe_yue_yunsheng.png", "10_zhao_yunsheng.png",
	"13_qinghe_zhao_yunsheng.png", "14_yue_zhao_yunsheng.png", "15_all_four.png",
]
const LAUNDRY := "16_laundry_bonus.png"

@onready var root := get_tree().root
@onready var router := root.get_node("SceneRouter")
@onready var loading := root.get_node("LoadingManager")
@onready var dialog := root.get_node("DialogPlayer")
@onready var state := root.get_node("GameState")
@onready var investigation := root.get_node("InvestigationState")
@onready var quests := root.get_node("QuestManager")
@onready var saves := root.get_node("SaveManager")
var stage := "boot"
var checks := 0
var scene: Node:
	get:
		return get_tree().current_scene


func _ready() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	if not ok:
		printerr("QA_FAIL ", stage, ": ", label, " field=", router.get_current_field_id(), " dialog=", dialog_node())
		get_tree().quit(1)
		return false
	checks += 1
	print("QA_PASS ", label)
	return true


func until(test: Callable, seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < deadline:
		if test.call():
			return true
		await get_tree().process_frame
	return false


func field_is(id: StringName) -> bool:
	if scene == null or router.get_current_field_id() != id or loading.get("_transition_active"):
		return false
	if not "_field_loading_complete" in scene or not scene.get("_field_loading_complete"):
		return false
	return scene.get("_current_scene").scene_id == id


func tap(key: int) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await get_tree().process_frame


func move_to(goal: Vector2, tolerance: float = 16.0) -> bool:
	var actor: CharacterBody2D = scene.get("_player")
	var deadline := Time.get_ticks_msec() + 14000
	while is_instance_valid(actor) and actor.global_position.distance_to(goal) > tolerance and Time.get_ticks_msec() < deadline:
		if dialog.is_playing():
			break
		var delta := goal - actor.global_position
		for row in [["move_left", delta.x < -7], ["move_right", delta.x > 7], ["move_up", delta.y < -7], ["move_down", delta.y > 7]]:
			if bool(row[1]):
				Input.action_press(row[0])
			else:
				Input.action_release(row[0])
		await get_tree().physics_frame
	for action in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(action)
	var reached := is_instance_valid(actor) and actor.global_position.distance_to(goal) <= tolerance
	if not reached and is_instance_valid(actor):
		print("WALK_STOP foot=", actor.global_position, " goal=", goal)
	return reached


func use_door(id: StringName) -> bool:
	stage = "%s -> %s" % [router.get_current_field_id(), id]
	var actor: CharacterBody2D = scene.get("_player")
	for zone: Node2D in scene.get("_exit_nodes"):
		if zone.get("target_scene_id") != String(id):
			continue
		if not zone.get("_in_range"):
			var center: Vector2 = zone.global_position
			var body_offset: Vector2 = actor.get_node("CollisionShape2D").global_position - actor.global_position
			await move_to(center - body_offset * 0.6)
		if not check(await until(func(): return zone.get("_in_range"), 1.25), "walked into door interaction range"):
			return false
		print("DOOR ", stage, " foot=", actor.global_position)
		await tap(KEY_SPACE)
		return check(await until(func(): return field_is(id), 40.0), "Space arrived at " + String(id))
	return check(false, "missing or locked exit to " + String(id))


func dialog_node() -> String:
	var script: Resource = dialog.get("_current_script")
	var node: Resource = dialog.get("_current_node")
	return "%s/%s" % [script.dialog_id, node.node_id] if script != null and node != null else "-"


func drive_dialog(stop: String = "", choices: Dictionary = {}) -> bool:
	for step in range(80):
		var current := dialog_node()
		if current == stop:
			return true
		if current == "-":
			return stop.is_empty()
		var node: Resource = dialog.get("_current_node")
		var key := int(choices.get(current, KEY_SPACE))
		if current == "ch8_letters_home/start" and not node.choices.is_empty():
			key = KEY_1 + node.choices.size() - 1
		if not node.choices.is_empty() and key == KEY_SPACE:
			return check(false, "unexpected choice " + current)
		await tap(key)
		await get_tree().create_timer(0.14).timeout
	return check(false, "dialog did not reach " + stop)


func talk(id: String, first: String) -> bool:
	for npc: Node2D in scene.get("_npc_nodes"):
		if npc.get("npc_id") != id:
			continue
		var actor: CharacterBody2D = scene.get("_player")
		for offset: Vector2 in [Vector2(0, 48), Vector2(-40, 26), Vector2(40, 26)]:
			if not npc.get("_in_range"):
				# Kept out of the court tests: skip the remainder of the off-map
				# journey and position near the master only for the farewell.
				actor.global_position = npc.global_position + offset
				print("QA_POSITION farewell foot=", actor.global_position)
			await get_tree().create_timer(0.20).timeout
			if npc.get("_in_range"):
				await tap(KEY_SPACE)
				return check(await until(func(): return dialog_node().begins_with(first + "/"), 3), "Space spoke with " + id)
	return check(false, "could not approach " + id)


func screenshot(label: String) -> bool:
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	return check(shot != null and shot.save_jpg("user://" + label + ".jpg", 0.92) == OK, "capture " + label)


func members_for(mask: int) -> Array[String]:
	var ids: Array[String] = []
	for i in IDS.size():
		if mask & (1 << i):
			ids.append(IDS[i])
	return ids


func expected_reel(accept: bool, mask: int) -> Array[String]:
	var prefix := "leader" if accept else "wanderer"
	if mask == 7:
		return [prefix + "_01.png", FILES[7], "four_home.png", "four_postscript.png"]
	var expected: Array[String] = [prefix + "_01.png", prefix + "_02.png"]
	if mask:
		expected.append(FILES[mask])
	if mask == 15:
		expected.append(LAUNDRY)
	return expected


func reel_names(reel: Control) -> Array[String]:
	var names: Array[String] = []
	for card: Dictionary in reel.get("_cards"):
		names.append(card.texture.resource_path.get_file())
	return names


func run_matrix() -> void:
	stage = "PCK matrix"
	var script: GDScript = load("res://scripts/ui/alliance_ending_reel.gd")
	var reel: Control = script.new()
	for accept: bool in [true, false]:
		var decision := "accept" if accept else "decline"
		for mask in range(16):
			var expected_members := members_for(mask)
			var input_members := expected_members.duplicate()
			input_members.reverse()
			var mark: String = "together" if input_members.size() >= 2 else ("independent" if input_members.is_empty() else input_members[0])
			investigation.set_city_outcome(&"jianghu", &"relationship_epilogue_members", input_members)
			investigation.set_city_outcome(&"jianghu", &"relationship_epilogue", mark)
			var members: Array = investigation.epilogue_members()
			if not check(members == expected_members and reel.prepare(decision, members) and reel_names(reel) == expected_reel(accept, mask),
				"%s mask=%02d %s" % [decision, mask, reel_names(reel)]):
				reel.free()
				return
	var data: Dictionary = investigation.to_dict()
	data.city_outcomes.jianghu.erase("relationship_epilogue_members")
	investigation.from_dict(data)
	var members: Array = investigation.epilogue_members()
	if not check(members == members_for(7) and reel.prepare("accept", members) and reel_names(reel) == expected_reel(true, 7),
		"legacy together without member array keeps exactly the original three and never shows laundry"):
		reel.free()
		return
	reel.free()
	print("ROSTER_MATRIX checks=", checks)
	get_tree().quit()


func verify_ending_reel(accept: bool, mask: int) -> bool:
	var summary := scene
	var reel: Control = summary.get("_ending_reel")
	if not check(is_instance_valid(reel) and not summary.get_node("Frame").visible, "full-screen ending precedes the summary"):
		return false
	var cards: Array = reel.get("_cards")
	if not check(reel_names(reel) == expected_reel(accept, mask), "correct role and relationship artwork came from the PCK: %s" % [reel_names(reel)]):
		return false
	if mask == 15 and not check(is_equal_approx(float(cards.back().seconds), 4.5), "laundry lasts 4.5 seconds after the main ending"):
		return false
	var image_frame: TextureRect = reel.get("_front")
	var caption: Label = reel.get("_caption")
	if not check(image_frame.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		and image_frame.get_global_rect().end.y < caption.get_global_rect().position.y, "image is neither cropped nor covered by the captions"):
		return false
	for i in cards.size():
		if i > 0 and not check(await until(func(): return is_instance_valid(reel) and reel.get("_index") == i, 9),
			"played " + String(cards[i].texture.resource_path.get_file())):
			return false
		await get_tree().create_timer(0.8).timeout
		if not await screenshot("reel-%d-%s" % [i + 1, cards[i].texture.resource_path.get_file().get_basename()]):
			return false
		if accept:
			await tap(KEY_ESCAPE if i == cards.size() - 1 else KEY_SPACE)
	var returned := func() -> bool:
		return scene == summary and summary.get("_ending_reel") == null and summary.get_node("Frame").visible
	return check(await until(returned, 8), "ending " + ("skip" if accept else "automatic playback") + " returned to the same summary")


func outcome(key: StringName) -> Variant:
	return investigation.get_city_outcome(&"jianghu", key, null)


func choose_action(action: String) -> bool:
	var node: Resource = dialog.get("_current_node")
	if node == null:
		return check(false, "no choices available for " + action)
	for i in range(node.choices.size()):
		if node.choices[i].get("action", "") == action:
			await tap(KEY_1 + i)
			return true
	return check(false, "missing action " + action)


func invite_together(mask: int) -> bool:
	if not await choose_action("ch8_together:invite"):
		return false
	var members := members_for(mask)
	if mask == 9:
		var picker: Resource = dialog.get("_current_node")
		var actions: Array = picker.choices.map(func(choice: Dictionary): return choice.get("action", ""))
		if not check(not actions.has("ch8_together:toggle:zhao_siying"), "an otherwise eligible friend cannot be added by the group picker"):
			return false
	var inverse := members.duplicate()
	inverse.reverse()
	for who: String in inverse:
		if not await choose_action("ch8_together:toggle:" + who):
			return false
	if not await screenshot("roster-picker") or not await choose_action("ch8_together:meet"):
		return false
	# Back out after hearing every reply. The selected list stays editable.
	if not await drive_dialog("ch8_relationship_together/answer"):
		return false
	if not await choose_action("ch8_together:back") or not check(outcome(&"relationship_epilogue") == null
		and not state.get_flag(&"ch8_linxi_final_return_open"), "back did not commit the group"):
		return false
	if not await choose_action("ch8_together:meet"):
		return false
	for who: String in members:
		if not await drive_dialog("ch8_relationship_together/" + who):
			return false
	if not await drive_dialog("ch8_relationship_together/answer") or not await screenshot("roster-confirm"):
		return false
	if not await choose_action("ch8_together:confirm"):
		return false
	return check(await drive_dialog() and outcome(&"relationship_epilogue") == "together"
		and outcome(&"relationship_epilogue_members") == members and state.get_flag(&"ch8_linxi_final_return_open"),
		"normal invitation UI committed exactly the selected names: %s" % [members])


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := args[0] if not args.is_empty() else ""
	var is_resume := mode.begins_with("resume-")
	var mask := int(args[1]) if args.size() > 1 else 15
	var accept := mode.ends_with("accept")
	var decision := "accept" if accept else "decline"
	var role := "alliance_leader" if accept else "inquest"
	var role_title := "武林盟主" if accept else "江湖游侠"
	var source := FileAccess.open("F:/Code/RPG_GAME/game/project.godot", FileAccess.READ)
	print("QA_NATIVE exe=", OS.get_executable_path(), " release=", not OS.is_debug_build(),
		" source_readable=", source != null, " display=", DisplayServer.get_name(), " profile=", OS.get_user_data_dir())
	if not check(source == null and not OS.is_debug_build() and DisplayServer.get_name() != "headless"
		and "/profiles/alliance-release-" in OS.get_user_data_dir(), "native Windows Release isolated from the source and real saves"):
		return
	if not check(["matrix", decision, "resume-" + decision].has(mode), "expected run mode"):
		return
	if not check(await until(func(): return scene != null and scene.scene_file_path == TITLE and not loading.get("_transition_active"), 120), "main menu ready"):
		return
	if mode == "matrix":
		run_matrix()
		return
	var from: StringName = saves.get_save_field_id(0)
	scene.get_node("%BtnContinue").pressed.emit()
	var panel: Node = scene.get("_load_panel")
	panel.get("_slot_container").get_child(0).pressed.emit()
	panel.get("_btn_confirm").pressed.emit()
	if panel.get("_formal_dialog").is_open():
		panel.get("_formal_dialog").call("_accept")
	stage = "read old chapter-eight checkpoint"
	if not check(await until(func(): return field_is(from), 50), "Continue loaded " + String(from)):
		return
	if is_resume:
		if not check(state.current_chapter == 8 and state.get_flag(&"chapter8_complete")
			and outcome(CHOICE) == decision and outcome(&"life_path") == role, "fresh process loaded the automatic ending save: " + role_title):
			return
		if not check(investigation.epilogue_members() == members_for(mask), "fresh process kept the exact committed members"):
			return
		print("ALLIANCE_RELEASE checks=", checks, " decision=", decision, " mode=resume")
		get_tree().quit()
		return
	if not check(state.current_chapter == 8 and outcome(CHOICE) == null
		and quests.is_completed(&"q_ch8_main_12_truth_disclosure") and quests.is_active(AFTERMATH)
		and state.get_flag(&"ch8_linxi_final_return_open"),
			"old QA checkpoint is after return visits and before the final farewell and seal choice"):
		return
	# Isolated save only: give the normal candidate prerequisites, not the ending.
	for flag in state.flags.keys():
		if String(flag).begins_with("ch8_relationship_") or flag == "ch8_linxi_final_return_open":
			state.flags.erase(flag)
	investigation.set_city_outcome(&"jianghu", &"relationship_epilogue", null)
	for who: String in IDS:
		investigation.adjust_companion_trust(StringName(who), 20)
		investigation.set_method_flag(StringName("welcome_invitation_" + who), who != "zhao_siying" or mask != 9)
	# The test copy moves only the checkpoint's foot to the gallery.
	if not check(field_is(GALLERY), "checkpoint starts inside the mechanism gallery"):
		return
	if not await use_door(COURT):
		return
	var resource: Resource = scene.get("_current_scene")
	var layers: Array = resource.map_layout.visual_objects
	if not check(resource.background_path == "" and resource.map_layout.resource_path.ends_with("_layout_v3.tres")
		and layers.map(func(row: Dictionary): return row.id) == ["courtyard_ground", "north_court", "seal_station"],
			"the installed map is the three-layer v3 court"):
		return
	for row: Dictionary in layers:
		if not check(load(row.texture) is Texture2D, "loaded from the PCK: " + String(row.id)):
			return
	stage = "seal choice"
	if not check(await until(func(): return dialog_node().begins_with(String(COUNCIL) + "/"), 6),
		"entering the court recovered the choice for a pre-change save"):
		return
	if not await drive_dialog(String(COUNCIL) + "/choice"):
		return
	if not await screenshot("01-seal-choice"):
		return
	await tap(KEY_1 if accept else KEY_2)
	if not check(await until(func(): return dialog_node() == String(COUNCIL) + "/reply", 4)
		and outcome(CHOICE) == decision and outcome(&"life_path") == role, "recorded " + role_title):
		return
	if not await drive_dialog("ch8_letters_home/start") or not await invite_together(mask):
		return
	if not await screenshot("02-south-stair") or not await use_door(GALLERY) or not await use_door(COURT):
		return
	stage = "court traversal"
	if not check(not dialog.is_playing(), "choice does not reopen on returning to the court"):
		return
	var actor: CharacterBody2D = scene.get("_player")
	var entry := actor.global_position
	if not check(await move_to(Vector2(1024, 790)) and entry.distance_to(actor.global_position) > 300, "walked the real stairs and central court"):
		return
	if not await screenshot("03-central-court") or not await use_door(HALL) or not await use_door(COURT):
		return
	actor = scene.get("_player")
	if not check(actor.position.y > 490 and actor.position.y < 565, "return from the hall lands on the north steps"):
		return
	if not await screenshot("04-north-steps"):
		return
	stage = "Linxi farewell"
	# Return visits already happened in the source checkpoint; skip only the
	# long trip back to Linxi and actually talk to the master there.
	router.go_field_smart(&"linxi_tutorial", Vector2(0.250, 0.381))
	if not check(await until(func(): return field_is(&"linxi_tutorial"), 45), "returned to the Linxi courtyard"):
		return
	if not await talk("xingfantian_epilogue", "ch8_linxi_final_return") or not await drive_dialog():
		return
	stage = "chapter-eight settlement"
	if not check(await until(func(): return scene != null and scene.scene_file_path == SUMMARY and not loading.get("_transition_active"), 35),
		"reached the production settlement screen"):
		return
	var title: String = scene.get_node("%NextStatsValue").text
	if not check(title.begins_with(role_title) and state.get_flag(&"chapter8_complete") and quests.is_completed(AFTERMATH),
		"settlement confirms " + title):
		return
	if not check(members_for(mask) == investigation.epilogue_members() and title.contains("五人相守" if mask == 15 else "三人相守"),
		"settlement has the right group size and members"):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(saves.slot_path(0)))
	if not check(data is Dictionary and int(data.get("chapter", 0)) == 8 and data.flags.get("chapter8_complete", false),
		"automatic save exists before the ending finishes"):
		return
	if not await verify_ending_reel(accept, mask):
		return
	if not await screenshot("08-settlement"):
		return
	print("ALLIANCE_RELEASE checks=", checks, " decision=", decision, " mode=complete")
	get_tree().quit()
