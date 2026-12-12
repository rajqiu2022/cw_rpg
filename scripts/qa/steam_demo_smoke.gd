extends SceneTree
## Run against the built PCK under a disposable APPDATA, never a player profile.

const FOREST := &"ch2_s3_forest_ambush"
const RESCUE := &"q_ch2_main_02_rescue_yue"
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	_checks += 1
	if not ok:
		_failures += 1
	print("PASS " if ok else "FAIL ", label)
	return ok


func _arrive(id: StringName) -> bool:
	var loading := root.get_node("LoadingManager")
	var limit := Time.get_ticks_msec() + 35000
	while Time.get_ticks_msec() < limit:
		var field := current_scene
		if field != null and field.get("_field_loading_complete") == true and not loading.get("_transition_active") \
				and field.get("_current_scene") != null and field.get("_current_scene").scene_id == id \
				and root.get_node("SceneRouter").get_current_field_id() == id:
			return true
		await create_timer(0.05).timeout
	return false


func _await_scene(path: String) -> bool:
	var loading := root.get_node("LoadingManager")
	var limit := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < limit:
		if current_scene != null and current_scene.scene_file_path == path and not loading.get("_transition_active"):
			return true
		await create_timer(0.05).timeout
	return false


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var branch := int(args[0]) if not args.is_empty() else 0
	var cold := "cold" in args
	var router := root.get_node("SceneRouter")
	var state := root.get_node("GameState")
	var quest := root.get_node("QuestManager")
	var dialog := root.get_node("DialogPlayer")
	var saves := root.get_node("SaveManager")
	print("DEMO user_dir=", OS.get_user_data_dir())
	if not _check(OS.get_user_data_dir().contains("YunYingSteamDemo") and OS.get_user_data_dir().contains("demo-proof"), "isolated trial profile"):
		quit(2)
		return
	_check(root.get_node_or_null("GMConsole") == null, "GM omitted")
	_check(not ResourceLoader.exists("res://data/scenes/ch3_s1_wulin_assembly.tres"), "later scene not in pack")
	_check(not ResourceLoader.exists("res://data/dialogs/ch2_hideout_intro.tres"), "post-trial conversation not in pack")
	if cold:
		if _check(await saves.load_from_menu(4), "reload trial save"):
			router.resume_current_field()
		if _check(await _arrive(FOREST), "cold-loaded trial forest"):
			_check(state.get_flag(&"steam_demo_finished") and state.current_chapter == 2, "persisted completion without advancing chapter")
			_check(current_scene.get_node_or_null("SteamDemoEnding") == null, "no repeated ending on reload")
			_check(root.get_node("Inventory").count_of(&"zhuwei_bamboo_sleeve_crossbow") == 1, "one saved bamboo crossbow")
		_finish()
		return

	if not _check(change_scene_to_file("res://scenes/main_menu.tscn") == OK, "menu resource loaded"):
		_finish()
		return
	await scene_changed
	current_scene.get_node("%BtnNewGame").pressed.emit()
	if not _check(await _arrive(&"linxi_tutorial"), "new game button enters Linxi"):
		_finish()
		return
	_check(not router.go_field_smart(&"openworld_bianzhou_city"), "city outside demo rejected")
	router.go_world_map()
	_check(router.get_current_field_id() == &"linxi_tutorial", "world gate keeps existing field")
	_check(not router.go_chapter(3), "chapter 3 rejected")

	# This is a scope/ending test, not a claim to have won the intervening fights.
	if branch == 0:
		for destination: StringName in [
			&"linxi_village_center", &"ch1_s1_road", &"ch1_s2_qingfeng",
			&"ch1_s3_zhuwei_forest", &"ch1_s4_zhuwei_beast_cave", &"ch1_s3_ruin_inner",
		]:
			router.go_field_from_portal(destination)
			if not _check(await _arrive(destination), "mapped trial stop " + String(destination)):
				_finish()
				return
	router.go_chapter_end(1)
	if not _check(await _await_scene("res://scenes/chapter_end.tscn"), "first chapter still uses ordinary summary"):
		_finish()
		return
	var next := current_scene.get_node("%BtnNextChapter") as Button
	_check(next.visible, "chapter two button enabled")
	next.pressed.emit()
	state.set_flag(&"defeated_masked_killer_minion", true)
	state.set_flag(&"defeated_masked_killer_elite", true)
	state.set_flag(&"forest_route_open", true)
	if not _check(await _arrive(&"ch2_s1_zhuwei_market"), "chapter 2 market loads"):
		_finish()
		return
	router.go_field_from_portal(&"ch2_s2_forest_edge")
	if not _check(await _arrive(&"ch2_s2_forest_edge"), "market to forest edge"):
		_finish()
		return
	router.resolve_action("scene:ch2_s3_forest_ambush")
	if not _check(await _arrive(FOREST), "forest edge to ambush"):
		_finish()
		return
	var field := current_scene
	if dialog.is_playing():
		dialog.call("_end_dialog")
	saves.active_slot = 4
	quest.accept(RESCUE)
	router.resolve_action("dialog:ch2_rescue_victory")
	for i in range(3):
		dialog.advance()
	dialog.choose(branch)
	for i in range(3):
		dialog.advance()
	var panel := field.get_node_or_null("SteamDemoEnding")
	if _check(panel != null and paused, "chosen rescue branch displays ending once after dialogue"):
		_check(panel.checkpoint_saved and saves.has_save(4), "checkpoint saved to active trial slot")
		_check(quest.get_status(RESCUE) == 2 and state.current_chapter == 2, "quest complete, chapter unchanged")
		_check(not state.get_flag(&"chapter2_complete"), "no fabricated chapter complete flag")
		_check(root.get_node("Inventory").count_of(&"zhuwei_bamboo_sleeve_crossbow") == 1, "one bamboo crossbow granted")
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_root().get_texture().get_image().save_png(OS.get_user_data_dir().path_join("ending.png"))
		panel.get("_explore").pressed.emit()
		await process_frame
		_check(not paused and current_scene == field, "return to same active map")
	router.resolve_action("dialog:ch2_hideout_intro")
	_check(not dialog.is_playing() and router.get_current_field_id() == FOREST, "old mine follow-up blocked")
	router.go_field_from_portal(&"ch2_s2_forest_edge")
	_check(await _arrive(&"ch2_s2_forest_edge"), "return to forest edge after ending")
	_finish()


func _finish() -> void:
	print("STEAM_DEMO checks=", _checks, " failed=", _failures)
	quit(int(_failures > 0))
