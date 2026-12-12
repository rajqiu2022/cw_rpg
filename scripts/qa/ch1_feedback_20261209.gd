extends SceneTree
## Run against the desktop project with an isolated profile; pass OUTPUT and
## one of fields, battle, or assets. Add --mobile-preview to test touch UI.
var mode: String
var output: String
var mobile := false
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	print("QA ", "PASS " if value else "FAIL ", label)
	if not value:
		failures += 1

func run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0]
	mode = args[1]
	mobile = "--mobile-preview" in args
	root.get_node("PlatformBridge").set_checkpoint_saves_suspended(true)
	root.get_node("GameState").reset_for_new_game()
	match mode:
		"fields": await fields()
		"battle": await battle()
		"assets": await assets()
		"followup": await followup()
		"patrol": await patrol()
		"waterway": await waterway()
		"boss-data": boss_data()
		"boss-live": await boss_live(args[2])
		_: check(false, "known run mode")
	print("QA FAILURE COUNT ", failures)
	quit(1 if failures > 0 else 0)

func wait_field(id: String) -> Node:
	var deadline := Time.get_ticks_msec() + 45000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if is_instance_valid(current_scene) and current_scene.has_method("get_field_loading_state") and not root.get_node("LoadingManager").get("_transition_active"):
			var result: Dictionary = current_scene.get_field_loading_state()
			if result.get("complete", false) and str(result.get("scene_id", "")) == id:
				await process_frame
				return current_scene
	check(false, "field finished loading: " + id)
	return null

func field_at(id: String) -> Node:
	var router := root.get_node("SceneRouter")
	if not router.go_field_smart(StringName(id)):
		check(false, "field route admitted: " + id)
		return null
	var loaded := await wait_field(id)
	var dialog := root.get_node("DialogPlayer")
	if loaded != null and dialog.is_playing():
		dialog.call("_end_dialog")
	return loaded

func probe(field: Node, uv: Vector2) -> bool:
	var world: Node2D = field.get("world_container")
	return bool(field.call("_is_inside_walkable_screen", world.to_global(uv * Vector2(field.get("_screen_size")))))

func exit_at(field: Node, uv: Vector2) -> Node:
	for exit: Node2D in field.get("_exit_nodes"):
		if exit.position.distance_to(uv * Vector2(field.get("_screen_size"))) < 3.0:
			return exit
	return null

func activate_exit(field: Node, uv: Vector2) -> bool:
	var exit := exit_at(field, uv)
	if exit == null:
		return false
	var hero := field.get("_player") as Node2D
	var foot_offset := float(hero.call("_visual_foot_offset"))
	hero.global_position = (field.get("world_container") as Node2D).to_global(exit.position - Vector2(0, foot_offset))
	for k in 4:
		await physics_frame
	var fired := bool(exit.try_interact())
	if not fired:
		print("CHECK DOOR ", exit.exit_label, " pos=", exit.position, " feet=", field.call("_outskirts_source_player_foot"), " foot_offset=", foot_offset)
	return fired

func fields() -> void:
	var dialogue := root.get_node("DialogPlayer")
	var state := root.get_node("GameState")
	state.set_flag(&"seen_ch1_road_intro", true)
	state.set_flag(&"entered_zhuwei_forest", true)
	for pair: Array in [
		["ch1_s1_road", Vector2(2420.0/4608.0,1530.0/3456.0), "rumour_bandit_cave", "interior_bandit_cave"],
		["ch1_s3_zhuwei_forest", Vector2(.764,.164), "defeated_linxi_wild_beast", "ch1_s4_zhuwei_beast_cave"]
	]:
		var field := await field_at(pair[0])
		if field == null:
			return
		var exit := exit_at(field, pair[1])
		check(exit != null and exit.is_locked and exit.exit_label == "查看洞口", str(pair[0]) + " visible and non-spoiling while locked")
		if exit != null:
			# Trigger the runtime signal through the zone, not through the dialog script.
			check(await activate_exit(field, pair[1]), str(pair[0]) + " locked portal interaction")
			var line: Variant = dialogue.get("_current_node")
			var playing: Variant = dialogue.get("_current_script")
			print("LOCKED LINE ", str(playing.dialog_id) if playing != null else "<no script>", " / ", line.text if line != null else "<no line>")
			check(line != null and line.speaker == "冷孤云" and "贸然" in line.text and "再入洞" not in line.text, str(pair[0]) + " protagonist speaks")
			if dialogue.is_playing():
				dialogue.call("_end_dialog")
		state.set_flag(StringName(pair[2]), true)
		if await field_at("linxi_south_scholar_house") == null:
			return
		field = await field_at(pair[0])
		if field == null:
			return
		exit = exit_at(field, pair[1])
		check(exit != null and not exit.is_locked and str(exit.target_scene_id) == pair[3], str(pair[0]) + " original entry after gate")
	var water := await field_at("ch1_s4_cave_waterway")
	if water == null:
		return
	for i in 31:
		var u := lerpf(.340,.540, i / 30.0)
		if not probe(water, Vector2(u,.372)):
			check(false, "continuous bridge deck at %.3f" % u)
			return
	check(true, "31 uninterrupted deck samples")
	var hero: Node2D = water.get("_player")
	var field_size: Vector2 = water.get("_world_size")
	hero.position = Vector2(.539,.372) * field_size
	Input.action_press(&"move_left")
	for k in 110:
		await physics_frame
		if hero.position.x <= .345 * field_size.x:
			break
	Input.action_release(&"move_left")
	check(hero.position.x <= .350 * field_size.x, "movement input crosses deck from east to west")
	for p: Vector2 in [Vector2(.441,.328),Vector2(.441,.410),Vector2(.242,.406),Vector2(.635,.589)]:
		check(not probe(water, p), "river/rock blocks " + str(p))
	check(await activate_exit(water, Vector2(.126,.247)), "waterway exit to den")
	var den := await wait_field("ch1_s4_cave_deep_den")
	if den == null:
		return
	for p: Vector2 in [Vector2(.275,.492),Vector2(.780,.530),Vector2(.516,.875)]:
		check(not probe(den, p), "den rock blocks " + str(p))
	check(probe(den, Vector2(.500,.565)) and probe(den, Vector2(.677,.365)), "den combat floor and main clue remain reachable")
	check(await activate_exit(den, Vector2(.790,.866)), "den return to waterway")
	water = await wait_field("ch1_s4_cave_waterway")
	if water == null:
		return
	check(await activate_exit(water, Vector2(.890,.805)), "waterway return to camp")
	if await wait_field("ch1_s4_zhuwei_beast_cave") == null:
		return
	var school := await field_at("linxi_south_scholar_house")
	if school == null:
		return
	check(probe(school, Vector2(.50,.60)) and not probe(school, Vector2(.345,.534)) and not probe(school, Vector2(.50,.32)), "classroom aisle open; desk and wall block")
	var player: Node = school.get("_player")
	check(is_equal_approx(player.get_movement_speed(), 600.0 if mobile else 480.0), "platform movement default")
	check(await activate_exit(school, Vector2(.50,.805)), "classroom return doorway")
	if await wait_field("linxi_village_scrollmap") != null:
		check(true, "return to Linxi with new room bound")

func battle() -> void:
	var state := root.get_node("GameState")
	state.player.max_hp = 1200
	state.player.hp = 1200
	state.player.speed = 60
	root.get_node("SceneRouter").go_battle({"enemy_ids":["zhuwei_cave_wolf","zhuwei_pack_wolf"],"return_scene":"ch1_s4_cave_deep_den"})
	var b: Node
	var deadline := Time.get_ticks_msec() + 45000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.has_method("_on_basic_attack_pressed") and current_scene.get("_state") == 1:
			b = current_scene
			break
	if b == null:
		check(false, "actual player turn")
		return
	var formation: Control = b.formation_view
	var ids: Array = b._living_enemy_unit_ids()
	var active: Variant = b.get("_team_active_unit")
	var before := int(active.action_points)
	var before_mp := int(active.stats.mp)
	b.btn_attack.pressed.emit()
	check(b.get("_team_pending_skill_index") >= 0 and not b.action_panel.visible and formation.target_buttons.size() == 2, "attack opens target mode without committing")
	if mobile:
		var cancel: Button = b.get("_cancel_target_button")
		check(is_instance_valid(cancel) and cancel.visible and cancel.get_global_rect().size.y >= 58 and root.get_visible_rect().encloses(cancel.get_global_rect()), "mobile cancel visible, on screen and touch-sized")
		if is_instance_valid(cancel):
			await screenshot("mobile-target.png")
			mouse(MOUSE_BUTTON_LEFT, true, cancel.get_global_rect().get_center())
			await process_frame
			mouse(MOUSE_BUTTON_LEFT, false, cancel.get_global_rect().get_center())
			await process_frame
	else:
		var pos: Vector2 = formation.get_global_transform_with_canvas() * formation.get_enemy_hitbox_rect(ids[0]).get_center()
		var move := InputEventMouseMotion.new()
		move.position = pos
		Input.parse_input_event(move)
		await process_frame
		check(formation.get("_press_highlight_unit_id") == ids[0], "desktop hovering over enemy body lights that enemy")
		await screenshot("pc-target-hover.png")
		mouse(MOUSE_BUTTON_RIGHT, true, pos)
		await process_frame
	check(b.get("_team_pending_skill_index") < 0 and b.action_panel.visible and formation.target_buttons.is_empty() and int(active.action_points) == before and int(active.stats.mp) == before_mp and str(formation.get("_press_highlight_unit_id")).is_empty(), "cancel returns without points, MP or stale highlight")
	if mobile:
		return
	b.btn_attack.pressed.emit()
	var body: Vector2 = formation.get_global_transform_with_canvas() * formation.get_enemy_hitbox_rect(ids[0]).get_center()
	mouse(MOUSE_BUTTON_LEFT, true, body)
	await process_frame
	mouse(MOUSE_BUTTON_LEFT, false, body)
	await process_frame
	check(b.get("_team_pending_skill_index") < 0 and b.get("_state") != 1, "clicking enemy body commits attack")
	var finisher_seen := false
	deadline = Time.get_ticks_msec() + 35000
	while Time.get_ticks_msec() < deadline and is_instance_valid(b):
		await process_frame
		var log_text: String = b.battle_log.get_parsed_text()
		if "施展「狼王飞扑」" in log_text:
			finisher_seen = true
			break
		if b.get("_state") == 1 and b.action_panel.visible:
			b.btn_defend.pressed.emit()
	check(finisher_seen and not "蓄力" in b.battle_log.get_parsed_text(), "wolf pounce still executes without a separate charge")

func mouse(button: int, pressed: bool, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = at
	root.push_input(event, true)

func screenshot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(name))

func assets() -> void:
	var dialog := root.get_node("DialogPlayer")
	var count := 0
	for file: String in ResourceLoader.list_directory("res://art/audio/voices/dry_v20261209"):
		if not file.ends_with("/"):
			continue
		var id := file.trim_suffix("/")
		var story: Resource = load("res://data/dialogs/%s.tres" % id)
		for line in story.nodes:
			var path: String = dialog.call("_dry_voice_path", id, line.speaker, str(line.node_id))
			if path.is_empty():
				continue
			var stream := load(path) as AudioStream
			check(stream != null and stream.get_length() > 0.3, "dry read " + id + "/" + str(line.node_id))
			count += 1
	check(count == 11, "11 replacement lines resolved before fallback")
	for id in ["linxi_center_granny", "interior_inn_traveler_chatter", "ch1_s2_vegetable_vendor", "ch1_s2_crying_woman"]:
		var dialogue_resource: Resource = load("res://data/dialogs/%s.tres" % id)
		dialog.play_at(dialogue_resource, &"start")
		var voice: AudioStreamPlayer = root.get_node("AudioManager").get("_voice_player")
		check(voice.stream != null and "/dry_v20261209/" in voice.stream.resource_path, "dialogue actually selects replacement audio for " + id)
		dialog.call("_end_dialog")
	var b: Node = load("res://scripts/battle/battle_controller.gd").new()
	var source := "res://art/sprites/battle/companions_v4/shen_qinghe"
	for sample: Array in [["move",0],["attack",2]]:
		var current: Array = b._load_standard_frames(source,"shen_qinghe",sample[0])
		var n: int = sample[1]
		var texture: Texture2D = current[n]
		check(texture is ImageTexture, "Qinghe repaired frame " + sample[0])
		texture.get_image().save_png(output.path_join("qinghe-" + str(sample[0]) + ".png"))
	b.free()
	var release_cache: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/chapter1_exploration.json"))
	check(release_cache.field_points.ch1_s4_zhuwei_beast_cave[0].item_id == "iron_ore", "camp cache gives forging material")
	check(load("res://data/items/ch1_lamplit_fragment.tres").quality == 2, "cave clue page remains blue")
	check(&"ch1_mine_ward_blade" in load("res://data/enemies/mingwu_infiltrator.tres").drop_items, "purple equipment earned in chapter three fight")
	var coach: Resource = load("res://data/enemies/linxi_south_militia_coach.tres")
	check(coach.level == 8, "southern sparring coach level 8")
	var heals: Array[int] = []
	for id in ["healing_salve","healing_pill_minor","golden_wound_medicine","healing_pill_major"]:
		heals.append(load("res://data/items/%s.tres" % id).heal_hp)
	check(heals == [40,100,165,260], "four distinct healing tiers")
	var skill_panel: Node = load("res://scripts/ui/skill_panel.gd").new()
	var ordinary: Resource = load("res://data/skills/linxi_inner_breath.tres")
	check(skill_panel._visible_mastery_cap(ordinary, 8) == 8 and not "返回师门" in skill_panel._practice_lock_text(ordinary), "Linxi breathing shows level nine as current cap")
	var actual_breakthrough: Resource = load("res://data/skills/linxi_inner_breath.tres").duplicate()
	actual_breakthrough.breakthrough_quest = &"test_quest"
	check(skill_panel._visible_mastery_cap(actual_breakthrough, 8) == 9, "authored breakthroughs retain an explicit next stage")
	skill_panel.free()
	var state := root.get_node("GameState")
	state.add_companion(&"shen_qinghe")
	var party: Node = load("res://scenes/ui/character_panel.tscn").instantiate()
	root.add_child(party)
	party.open()
	party.call("_select_character", &"shen_qinghe")
	var deploy: Button = party.get("_deploy_button")
	var first_text := deploy.text
	var first_tint: Color = deploy.get_theme_stylebox("normal").modulate_color
	party.call("_toggle_deployment")
	check(deploy.text != first_text and deploy.get_theme_stylebox("normal").modulate_color != first_tint, "battle and standby buttons have visibly different styles")
	party.queue_free()

func followup() -> void:
	var story: Resource = load("res://data/dialogs/ch1_s3_ruin_boss.tres")
	check(story.nodes.size() == 7 and story.find_node_by_id(&"hesitation") != null and story.find_node_by_id(&"n5").on_end == "battle_then:boss_zhao_wuji:ch1_s3_ruin_after_boss", "full new confrontation and same fight trigger")
	var qm := root.get_node("QuestManager")
	var quest := &"q_ch1_side_08_mountain_patrol"
	var state := root.get_node("GameState")
	qm.accept(quest)
	state.set_flag(&"mountain_patrol_bandits_repelled", true)
	check(qm.is_active(quest) and not qm.complete(quest), "old/random road victory cannot settle new waypoint")
	var field := await field_at("ch1_s1_road")
	if field == null:
		return
	var has_bandit := false
	for npc: Node in field.get("_npc_nodes"):
		if npc.npc_id == "road_rockbend_bandit":
			has_bandit = true
			check(npc.dialog_id == &"ch1_road_rockbend_bandit", "live marked bend bandit speaks its own challenge")
	check(has_bandit, "accepted quest spawns specific roadside bandit")
	state.set_flag(&"entered_west_ruin", true)
	state.set_flag(&"defeated_zhuwei_bandit", true)
	field = await field_at("ch1_s3_west_ruin")
	if field == null:
		return
	for prop in ["ruin_crate_clue", "ruin_watch_roster_on_ground", "ruin_snagged_cloth"]:
		var art: Node = field.world_container.find_child("SceneObject_" + prop, true, false)
		check(is_instance_valid(art) and art.visible, "physical outer court detail " + prop)
	var dialog := root.get_node("DialogPlayer")
	for target: Array in [[Vector2(.50,.55), "ch1_s3_ruin_shipping_marks"], [Vector2(.690,.422), "ch1_s3_ruin_watch_roster"]]:
		var hero: Node2D = field.get("_player")
		hero.position = target[0] * Vector2(field.get("_world_size"))
		for i in 4:
			await physics_frame
		field.call("_on_player_interacted")
		var reading: Variant = dialog.get("_current_script")
		check(reading != null and str(reading.dialog_id) == target[1], "proximity activates " + target[1])
		for i in 6:
			if not dialog.is_playing():
				break
			dialog.advance()
			await process_frame
		for i in 8:
			await physics_frame
	check(state.get_flag(&"zhao_wuji_identified") == true, "both outer clues still open the main hall")
	field = await field_at("ch1_s3_ruin_inner")
	if field == null:
		return
	check(probe(field, Vector2(.766,.343)) and not probe(field, Vector2(.500,.300)), "rear alley threshold beside solid back wall")
	state.set_flag(&"seen_ch2_zhuwei_intro", true)
	field = await field_at("ch2_s1_zhuwei_market")
	if field == null:
		return
	check(field.get("_npc_nodes").size() <= 7, "riverbank no longer has indoor roles standing in the crowd")
	for npc: Node2D in field.get("_npc_nodes"):
		var uv: Vector2 = field.world_container.to_local(npc.global_position) / Vector2(field.get("_screen_size"))
		check(probe(field,uv), "riverside role on land " + str(npc.npc_id))
	var inv := root.get_node("Inventory")
	if not inv.has_item(&"ch1_woodland_fragment",1):
		inv.add_item(&"ch1_woodland_fragment",1)
	root.get_node("SceneRouter").resolve_action("read_item:ch1_woodland_fragment")
	await process_frame
	var current_panel: Node = field.get("_equipment_panel")
	var legacy: Node = field.get("_inventory_panel")
	check(current_panel.visible and current_panel.get("_reading_panel").visible and not legacy.visible, "fragment opens modern satchel and paper reader, not legacy inventory")
	await screenshot("readable-modern.png")


func patrol() -> void:
	var state := root.get_node("GameState")
	var router := root.get_node("SceneRouter")
	var dialogue := root.get_node("DialogPlayer")
	var quests := root.get_node("QuestManager")
	var quest := &"q_ch1_side_08_mountain_patrol"
	state.set_flag(&"seen_ch1_road_intro", true)
	state.set_flag(&"zhuwei_scout_clue", true)
	state.player.attack = 600
	state.player.speed = 75
	quests.accept(quest)
	var road := await field_at("ch1_s1_road")
	if road == null:
		return
	var bandit: Node
	for npc: Node in road.get("_npc_nodes"):
		if npc.npc_id == "road_rockbend_bandit":
			bandit = npc
			break
	check(is_instance_valid(bandit), "roadside challenger spawned after acceptance")
	if bandit == null:
		return
	router.resolve_action("dialog:" + String(bandit.dialog_id))
	check(dialogue.is_playing() and dialogue.get_current_raw_speaker() == "截道山匪", "roadside challenger opens its formal dialog")
	dialogue.choose(0)
	var deadline := Time.get_ticks_msec() + 40000
	var returned := false
	var prepared := false
	var last_scene := ""
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene == null or root.get_node("LoadingManager").get("_transition_active"):
			continue
		if current_scene.scene_file_path != last_scene:
			last_scene = current_scene.scene_file_path
			print("PATROL SCENE ", last_scene)
		if current_scene.has_method("_on_basic_attack_pressed") and current_scene.get("_state") == 1:
			if not prepared:
				prepared = true
				for enemy: Variant in current_scene.get("_team_enemies"):
					enemy.stats.hp = 1
				print("PATROL QA prepared a low-HP enemy; actual attack and settlement follow.")
			current_scene.btn_attack.pressed.emit()
		elif current_scene.has_method("_on_continue_pressed"):
			current_scene.call("_on_continue_pressed")
			returned = true
			break
	check(returned, "actual roadside victory and continue button")
	if not returned or await wait_field("ch1_s1_road") == null:
		return
	for i in 40:
		if dialogue.is_playing() and dialogue.get_current_raw_speaker() == "冷孤云":
			break
		await process_frame
	check(state.get_flag(&"mountain_patrol_rockbend_cleared") == true and quests.is_active(quest), "the right victory advances but does not auto-complete")
	if dialogue.is_playing():
		dialogue.advance()
	var village := await field_at("ch1_s2_qingfeng")
	if village == null:
		return
	for npc: Node in village.get("_npc_nodes"):
		if npc.npc_id == "patrol_scout":
			var returned_dialog: String = npc.call("_resolve_dialog_id")
			check(returned_dialog == "ch1_s2_patrol_scout_turnin", "escort NPC offers only the correct turn-in")
			router.resolve_action("dialog:" + returned_dialog)
			break
	check(quests.is_completed(quest), "report to scout completes quest")


func walk_to(field: Node, uv: Vector2) -> bool:
	var hero: Node2D = field.get("_player")
	var dest: Vector2 = uv * Vector2(field.get("_world_size"))
	var actions: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]
	for k in 230:
		var offset := dest - hero.position
		if offset.length() < 12.0:
			for key: StringName in actions:
				Input.action_release(key)
			return true
		var axes := offset.normalized()
		var strengths: Array[float] = [maxf(-axes.x, 0), maxf(axes.x, 0), maxf(-axes.y, 0), maxf(axes.y, 0)]
		for i in 4:
			if strengths[i] > 0.06:
				Input.action_press(actions[i], strengths[i])
			else:
				Input.action_release(actions[i])
		await physics_frame
	for key: StringName in actions:
		Input.action_release(key)
	print("QA WALK STOP ", uv, " current=", hero.position / Vector2(field.get("_world_size")))
	return false


func waterway() -> void:
	var camp := await field_at("ch1_s4_zhuwei_beast_cave")
	if camp == null:
		return
	check(await activate_exit(camp, Vector2(.800,.283)), "regular camp entrance opens waterway")
	var field := await wait_field("ch1_s4_cave_waterway")
	if field == null:
		return
	var world: Vector2 = field.get("_world_size")
	var hero: Node2D = field.get("_player")
	var hero_art: Sprite2D = hero.get("sprite")
	var frame: Image = hero_art.texture.get_image()
	if frame.is_compressed():
		frame.decompress()
	var cell := Vector2i(frame.get_width() / hero_art.hframes, frame.get_height() / hero_art.vframes)
	var hero_body_px := float(frame.get_region(Rect2i(Vector2i.ZERO, cell)).get_used_rect().size.y) * hero_art.scale.y
	var prop: Sprite2D = field.world_container.find_child("SceneObject_cave_water_parcel", true, false)
	var prop_w := prop.texture.get_width() * prop.scale.x
	print("QA SCALE ", world, " hero body=", hero_body_px, " parcel canvas=", prop_w)
	check(world == Vector2(2560,1664) and field.get("_camera_scroll_enabled"), "large native scrolling world, not a zoomed still")
	check(hero_body_px >= 105.0 and prop_w / hero_body_px <= 0.37, "small hand-carried parcel relative to hero")
	check((hero.position / world).distance_to(Vector2(.855,.837)) < 0.01 and probe(field, Vector2(.820,.750)), "new arrival visible in front of mouth, old arrival still on land")
	await screenshot("waterway-entrance.png")
	for point: Vector2 in [Vector2(.799,.812),Vector2(.770,.769),Vector2(.773,.723),Vector2(.721,.690)]:
		if not await walk_to(field, point):
			check(false, "walk from camp mouth to parcel")
			return
	check(true, "walk from camp mouth to parcel")
	await screenshot("waterway-parcel.png")
	field.call("_on_player_interacted")
	var dialogue := root.get_node("DialogPlayer")
	var active: Variant = dialogue.get("_current_script")
	check(active != null and active.dialog_id == &"ch1_zhuwei_cave_water_cache", "parcel can be investigated at close range")
	for i in 6:
		if dialogue.is_playing():
			dialogue.advance()
		await process_frame
	check(root.get_node("GameState").get_flag(&"looted_zhuwei_cave_water_cache") == true, "original parcel loot flag set")
	for point: Vector2 in [Vector2(.640,.650),Vector2(.580,.594),Vector2(.591,.510),Vector2(.641,.454),Vector2(.570,.391),Vector2(.530,.372),Vector2(.437,.372)]:
		if not await walk_to(field, point):
			check(false, "walk through enlarged east chamber onto deck")
			return
	check(true, "walk through enlarged east chamber onto deck")
	await screenshot("waterway-bridge.png")
	check(not probe(field, Vector2(.438,.330)) and not probe(field, Vector2(.438,.425)), "both sides of deck still block water")
	check(not probe(field, Vector2(.242,.406)) and not probe(field, Vector2(.635,.589)), "both resized rock footprints still block")
	for point: Vector2 in [Vector2(.351,.372),Vector2(.285,.346),Vector2(.215,.330),Vector2(.126,.257)]:
		if not await walk_to(field, point):
			check(false, "walk from deck to den doorway")
			return
	check(true, "walk from deck to den doorway")
	await screenshot("waterway-den-door.png")
	field.call("_on_player_interacted")
	var den := await wait_field("ch1_s4_cave_deep_den")
	if den == null:
		return
	check(await activate_exit(den, Vector2(.790,.866)), "den return doorway")
	field = await wait_field("ch1_s4_cave_waterway")
	if field == null:
		return
	hero = field.get("_player")
	check((hero.position / world).distance_to(Vector2(.215,.330)) < 0.01, "existing western arrival anchor preserved")
	check(await activate_exit(field, Vector2(.890,.805)), "waterway return to entrance camp")
	check(await wait_field("ch1_s4_zhuwei_beast_cave") != null, "entrance camp loads again")


func boss_data() -> void:
	var tactics: GDScript = load("res://scripts/battle/story_boss_tactics.gd")
	var unit_script: GDScript = load("res://scripts/battle/battle_combatant.gd")
	check(tactics.PROFILES.size() == 10, "ten former two-action profiles")
	for id: StringName in tactics.PROFILES:
		var def: Resource = load("res://data/enemies/%s.tres" % id)
		var unit: Variant = unit_script.new()
		unit.definition_id = id
		unit.unit_id = id
		unit.stats = def.to_runtime_stats()
		var skills: Array[StringName] = def.skill_ids.duplicate()
		var finisher: StringName = tactics.PROFILES[id].finisher
		check(finisher in skills, "%s has its finisher equipped" % id)
		var pattern_ok := true
		for low_health in [false,true]:
			var ai: Variant = tactics.new()
			unit.stats.hp = unit.stats.max_hp / 2 if low_health else unit.stats.max_hp
			var step := 3 if low_health else 4
			for i in 12:
				var move: Dictionary = ai.decide(unit, skills)
				pattern_ok = pattern_ok and (move.skill in skills or move.skill == &"basic_attack") and not move.has("beat") and not move.has("target")
				pattern_ok = pattern_ok and (move.skill == finisher) == ((i + 1) % step == 0)
		check(pattern_ok, "%s only picks immediately usable actions; finisher intervals 4/3" % id)


func boss_live(id: String) -> void:
	seed(18731)
	var state := root.get_node("GameState")
	state.player.max_hp = 12000
	state.player.hp = 12000
	state.player.speed = 60
	var router := root.get_node("SceneRouter")
	router.go_battle({"enemy_ids":[id],"return_scene":"ch1_s4_cave_deep_den"})
	var definition: Resource = load("res://data/enemies/%s.tres" % id)
	var tactics: GDScript = load("res://scripts/battle/story_boss_tactics.gd")
	var skill: Resource = load("res://data/skills/%s.tres" % tactics.PROFILES[StringName(id)].finisher)
	var deadline := Time.get_ticks_msec() + 40000
	var full_attack := false
	var spent_turn := false
	while Time.get_ticks_msec() < deadline:
		await process_frame
		var b := current_scene
		if not is_instance_valid(b) or not b.has_method("_on_basic_attack_pressed"):
			continue
		var log: String = b.battle_log.get_parsed_text()
		var marker := "施展「%s」！" % skill.display_name
		var index := log.find(marker)
		if index >= 0:
			var tail := log.substr(index + marker.length())
			var turn := tail.find("行动 ——")
			var resolved := tail.find("伤害")
			var missed := tail.find("未命中")
			full_attack = (resolved >= 0 and (turn < 0 or resolved < turn)) or (missed >= 0 and (turn < 0 or missed < turn))
			spent_turn = not "蓄力" in log and b.find_child("BossWarningBadge", true, false) == null
			if full_attack:
				print("QA resolved: ", log.substr(index, 180))
				break
		if b.get("_state") == 1 and b.action_panel.visible:
			b.btn_defend.pressed.emit()
	check(full_attack and spent_turn, "%s executes and resolves %s in the same turn" % [definition.display_name, skill.display_name])
