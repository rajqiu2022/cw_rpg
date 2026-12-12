extends SceneTree
## Isolated real battle controller runs with earned-level and obtainable-gear fixtures.

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := args[0]
	seed(int(args[1]) if args.size() > 1 else 1)
	var state := root.get_node("GameState")
	var inv := root.get_node("Inventory")
	var router := root.get_node("SceneRouter")
	root.get_node("PlatformBridge").set_checkpoint_saves_suspended(true)
	state.reset_for_new_game()
	inv.reset_for_new_game()
	if mode != "road":
		state.set_flag(&"master_training_done", true)
	if mode == "routes":
		await routes()
		return
	var trained := mode in ["trained", "trained-basic", "trained-party", "explored"]
	var stage := mode in ["road", "forest", "wolf", "guard", "dog", "ridge", "cave"]
	var encounters := {
		"road": [&"thug_lone"], "forest": [&"linxi_wild_beast", &"zhuwei_pack_wolf"],
		"wolf": [&"zhuwei_cave_wolf"], "guard": [&"zhuwei_bandit", &"zhuwei_bandit"],
		"dog": [&"bamboo_feral_dog"], "ridge": [&"wild_elite_wolf"], "cave": [&"bandit_cave_guard", &"bandit_mountain"]
	}
	var ranges := {"road": 1, "forest": 3, "wolf": 4, "guard": 5, "dog": 3, "ridge": 4, "cave": 5, "explored": 7}
	var level: int = ranges.get(mode, 6 if trained else 5)
	state.player.set_recruitment_level(level)
	var equipment: Array[StringName] = [&"linxi_iron_sword", &"leather_armor", &"deer_leather_boots", &"master_linxi_jade"]
	if mode == "road":
		equipment = [&"linxi_iron_sword"]
	if trained:
		equipment.append(&"ch1_wayfarer_bracers")
		inv.add_item(&"healing_pill_minor", 2)
	for item: StringName in equipment:
		inv.add_item(item, 1)
		if not inv.equip(item):
			print("FIXTURE GEAR FAILURE: ", item)
			quit(2)
			return
	if trained or mode in ["cave", "guard"]:
		state.add_training_points(350 if mode == "explored" else 260)
		for i in (6 if mode == "explored" else (5 if trained else 2)):
			if not state.practice_skill(&"linxi_basic_sword_two") or not state.practice_skill(&"linxi_inner_breath"):
				print("FIXTURE PRACTICE FAILURE rank=", i)
				quit(2)
				return
	state.equip_internal_art(&"linxi_inner_breath")
	state.player.refresh_derived_stats(true)
	if mode == "trained-party":
		state.add_companion(&"shen_qinghe")
	print("CH1 MODE=", mode, " Lv=", state.player.level, " HP=", state.player.hp, " MP=", state.player.mp, " ATK=", state.player.attack, " DEF=", state.player.defense, " sword=", state.get_skill_mastery(&"linxi_basic_sword_two"), " breath=", state.get_skill_mastery(&"linxi_inner_breath"))
	var ids: Array = encounters.get(mode, [&"boss_zhao_wuji"])
	var payload := {"enemy_ids":ids, "return_scene": "ch1_s3_ruin_inner"}
	router.go_battle(payload)
	var deadline := Time.get_ticks_msec() + 70000
	var acted := 0
	var moves: Dictionary = {}
	var meds := 0
	var min_hp := 99999
	var event := {"ended":false, "won":false}
	root.get_node("EventBus").battle_ended.connect(func(victory: bool, _fled: bool) -> void: event.ended = true; event.won = victory)
	var remaining := 0
	var status := ""
	var boss_log := ""
	while Time.get_ticks_msec() < deadline:
		await process_frame
		var b := current_scene
		if not is_instance_valid(b) or not b.has_method("_on_basic_attack_pressed"):
			if event.ended:
				break
			continue
		var allies: Array = b.get("_team_allies")
		if not stage:
			boss_log = b.battle_log.get_parsed_text()
		var enemies: Array = b.get("_team_enemies")
		if allies.is_empty() or enemies.is_empty():
			continue
		min_hp = mini(min_hp, allies[0].stats.hp)
		remaining = enemies[0].stats.hp
		if b.get("_state") != 1 or not b.action_panel.visible:
			continue
		var actor: BattleCombatant = b.get("_team_active_unit")
		if (trained or mode in ["road", "wolf", "cave", "guard"]) and actor.stats.character_id == "protagonist" and actor.stats.hp * 100 < actor.stats.max_hp * (48 if stage else 34) and inv.has_item(&"healing_pill_minor", 1):
			b.call("_open_battle_inventory")
			var panel: Node = b.get("_battle_inventory_panel")
			if panel.call("_use_item_now", &"healing_pill_minor"):
				meds += 1
				acted += 1
				continue
		var target: BattleCombatant
		for unit: BattleCombatant in enemies:
			if unit.alive and (target == null or unit.stats.hp < target.stats.hp):
				target = unit
		if target == null:
			continue
		var choice: StringName = &"basic_attack"
		if mode == "road":
			choice = &"linxi_basic_sword_one"
		elif mode not in ["rush", "trained-basic"]:
			if actor.stats.character_id == "protagonist":
				choice = &"linxi_basic_sword_two" if int(target.status_effects.get("armor_break", 0)) <= 0 else &"linxi_basic_sword_one"
			elif allies[0].stats.hp * 5 < allies[0].stats.max_hp * 3:
				choice = &"qinghe_returning_breath"
		var skills: Array[Skill] = b.call("_skills_for_stats", actor.stats)
		for i in skills.size():
			var skill := skills[i]
			if skill.skill_id != choice or not b.call("_can_use_skill", skill, actor.stats):
				continue
			acted += 1
			moves[choice] = int(moves.get(choice,0)) + 1
			b.call("_team_player_action_skill_use", i, allies[0].unit_id if skill.kind == Skill.Kind.HEAL else target.unit_id)
			choice = &""
			break
		if choice != &"":
			for i in skills.size():
				if skills[i].skill_id == &"basic_attack":
					acted += 1
					moves[&"basic_attack"] = int(moves.get(&"basic_attack",0)) + 1
					b.call("_team_player_action_skill_use", i, target.unit_id)
					break
		status = "start"
	print("CH1 RESULT ", mode, " ended=", event.ended, " win=", event.won, " actions=", acted, " remaining=", remaining, " min_hp=", min_hp, " meds=", meds, " moves=", moves, " start_seen=", status, " stage=", stage)
	if not stage:
		for beat: String in ["掠锋截腕", "回锋裂甲", "黑风卷地", "断门绝刃"]:
			var start := boss_log.find("施展「" + beat + "」")
			if start >= 0:
				print("CH1 BOSS ", boss_log.substr(start, 100))
	quit(0 if event.ended else 1)


func routes() -> void:
	var state := root.get_node("GameState")
	var router := root.get_node("SceneRouter")
	var quests := root.get_node("QuestManager")
	state.set_flag(&"seen_ch1_road_intro", true)
	state.set_flag(&"entered_zhuwei_village", true)
	state.set_flag(&"zhuwei_village_inquiry_done", true)
	state.set_flag(&"rumour_bandit_cave", true)
	quests.accept(&"q_ch1_side_10_bandit_cave")
	router.go_field_smart(&"ch1_s1_road")
	var ok := await wait_at("ch1_s1_road") and await portal("interior_bandit_cave") and await wait_at("interior_bandit_cave")
	print("CH1 ROUTE cave before boss: ", ok)
	if not ok:
		quit(1)
		return
	router.go_field_smart(&"ch1_s2_qingfeng")
	ok = await wait_at("ch1_s2_qingfeng") and await portal("world_map_jianghu") and await wait_at("world_map_jianghu")
	print("CH1 ROUTE world before boss: ", ok)
	if ok:
		router.return_from_world_map()
		ok = await wait_at("ch1_s2_qingfeng") and state.current_chapter == 1 and not state.get_flag(&"defeated_boss_zhao_wuji")
		print("CH1 ROUTE return to Zhuwei, still chapter 1: ", ok)
	if ok:
		ok = await portal("world_map_jianghu") and await wait_at("world_map_jianghu") and await portal("adventure_zhuwei_hunting_ground") and await wait_at("adventure_zhuwei_hunting_ground")
		print("CH1 ROUTE hunting trail from world before boss: ", ok)
	quit(0 if ok else 1)


func wait_at(wanted: String) -> bool:
	var router := root.get_node("SceneRouter")
	var loader := root.get_node("LoadingManager")
	var deadline := Time.get_ticks_msec() + 35000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene == null or bool(loader.get("_transition_active")) or bool(loader.get("_external_active")):
			continue
		if current_scene.has_method("get_field_loading_state") and str(router.get_current_field_id()).begins_with(wanted):
			if current_scene.get_field_loading_state().get("complete", false):
				return true
	return false


func portal(wanted: String) -> bool:
	for zone: Node2D in current_scene.get("_exit_nodes"):
		if not zone.target_scene_id.begins_with(wanted) and not (wanted == "world_map_jianghu" and zone.action == "world_map"):
			continue
		var player: Node2D = current_scene.get("_player")
		player.global_position = zone.global_position - Vector2(0, float(player.call("_visual_foot_offset")))
		for i in 4:
			await physics_frame
		return zone.try_interact()
	return false
