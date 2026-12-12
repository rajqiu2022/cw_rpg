extends SceneTree

var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	var tactics = load("res://scripts/battle/story_boss_tactics.gd")
	var state = root.get_node("GameState")
	state.reset_for_new_game()
	var hero: CharacterStats = state.player
	state.learn_skill(&"linxi_inner_breath")
	state.learn_skill(&"linxi_basic_sword_two")
	hero.equipped_internal_art = &"linxi_inner_breath"
	var strike: Skill = state._load_skill(&"linxi_basic_sword_two")
	var heal: Skill = state._load_skill(&"qinghe_returning_breath")
	var basic: Skill = state._load_skill(&"basic_attack")
	var player := BattleCombatant.new()
	player.configure_from_stats(&"player", BattleCombatant.Team.ALLY, hero)
	var ally := BattleCombatant.new()
	ally.configure_from_stats(&"shen_qinghe", BattleCombatant.Team.ALLY, CharacterStats.new())
	ally.stats.hp = 100
	var party: Array[BattleCombatant] = [player, ally]
	var alone: Array[BattleCombatant] = [player]
	var boss := BattleCombatant.new()
	boss.configure_from_stats(&"boss", BattleCombatant.Team.ENEMY, CharacterStats.new())
	boss.stats.max_hp = 101
	var other := BattleCombatant.new()
	var foes: Array[BattleCombatant] = [boss, other]
	_check(tactics.PRESSURE.size() == 10, "expected ten key encounters")
	for id in tactics.PRESSURE:
		boss.definition_id = id
		other.definition_id = tactics.GROUP_LEADS.get(id, &"zhuwei_bandit")
		var level: int = tactics.PRESSURE[id][0]
		var mastery: int = tactics.PRESSURE[id][1] - 1
		state.skill_mastery = {"linxi_basic_sword_two": mastery, "linxi_inner_breath": mastery}
		hero.level = level
		var t = tactics.new()
		t.prepare(foes, party, hero, {})
		_check(t.leader == boss and t.gaps.is_empty(), str(id) + " threshold")
		_check(not t.record_move(player, boss, basic) and not t.record_move(player, other, strike), "wrong attack or target")
		_check(t.record_move(player, boss, strike) and not t.opened, "partner still required")
		var stack := DamageModifierStack.new()
		t.apply_pressure(stack, player, boss)
		_check(is_equal_approx(stack.get_outgoing_multiplier(), 0.25), "pressure pending")
		boss.stats.hp = 0
		_check(t.recover_if_unbroken(other) == 0 and t.recover_if_unbroken(boss) == 51, "only unbroken boss recovers")
		_check(t.recover_if_unbroken(boss) == 0, "no heal outside lethal damage")
		_check(t.record_move(ally, null, heal) and t.opened and t.hint().is_empty(), "support completes break")
		boss.stats.hp = 0
		_check(t.recover_if_unbroken(boss) == 0 and boss.stats.is_dead(), "no recovery after break")
		boss.stats.hp = 101
		stack.clear()
		t.apply_pressure(stack, boss, player)
		_check(is_equal_approx(stack.get_outgoing_multiplier(), 1.0), "pressure cleared")
		t = tactics.new()
		t.prepare(foes, party, hero, {})
		_check(t.record_move(ally, other, basic) and t.record_move(player, boss, strike) and t.opened, "reverse order")
		for payload in [{"solo_player":true}, {"battle_mode":&"sparring"}, {"overworld_random":true}]:
			t = tactics.new()
			t.prepare(foes, alone, hero, payload)
			_check(t.leader == null, "excluded battle")
		for gap in ["level", "reserve", "art", "move"]:
			hero.level = level - int(gap == "level")
			state.skill_mastery["linxi_basic_sword_two"] = mastery - int(gap == "move")
			state.skill_mastery["linxi_inner_breath"] = mastery - int(gap == "art")
			t = tactics.new()
			t.prepare(foes, alone if gap == "reserve" else party, hero, {})
			_check(t.gaps.size() == 1 and not t.record_move(player, boss, strike), str(id) + " missing " + gap)
			boss.stats.hp = 0
			_check(t.recover_if_unbroken(boss) == 51, "no brute force " + gap)
		if tactics.GROUP_LEADS.has(id):
			var original = load("res://data/enemies/%s.tres" % id)
			var hp: int = original.max_hp
			var upgraded = tactics.formation_lead(original, [id, other.definition_id])
			_check(upgraded != original and upgraded.max_hp > hp and original.max_hp == hp, "shared definition preserved")
			_check(tactics.formation_lead(original, [id]) == original, "single encounter unchanged")
			other.definition_id = &"other"
			t = tactics.new()
			t.prepare(foes, party, hero, {})
			_check(t.leader == null, "unrelated formation")
	boss.definition_id = &"ch8_su_wusheng_final"
	_check(load("res://data/enemies/ch8_su_wusheng_final.tres").level == 50, "final boss level")
	_check(load("res://data/enemies/ch8_xueying_last_guard.tres").level == 40, "guard level")
	_check(tactics.PRESSURE[&"ch8_xueying_last_guard"][0] <= 40, "early route reaches sanctuary")
	var epic: Skill = state._load_skill(&"snow_pass_returning_blade")
	var legendary: Skill = state._load_skill(&"gufeng_liedi")
	hero.insight = 40
	_check(state.learn_skill(epic.skill_id), "learn epic move")
	_check(state.learn_skill(legendary.skill_id), "learn legendary move")
	state.skill_mastery = {"linxi_inner_breath": 8, "linxi_basic_sword_two": 8, "snow_pass_returning_blade": 8, "gufeng_liedi": 8}
	for lv in [39, 40, 47, 48, 50]:
		hero.level = lv
		for move in [strike, epic, legendary]:
			var final = tactics.new()
			final.prepare(foes, party, hero, {})
			var eligible: bool = lv >= 48 or (lv >= 40 and move != strike)
			_check(final.gaps.is_empty() == (lv >= 40), "level %d preparation" % lv)
			final.record_move(ally, null, heal)
			final.record_move(player, boss, move)
			_check(final.opened == eligible, "level %d actual attack %s" % [lv, move.skill_id])
	hero.level = 40
	for gap in ["art", "move", "reserve"]:
		state.skill_mastery["linxi_inner_breath"] = 8 - int(gap == "art")
		state.skill_mastery["snow_pass_returning_blade"] = 8 - int(gap == "move")
		state.skill_mastery["gufeng_liedi"] = 8 - int(gap == "move")
		var final = tactics.new()
		final.prepare(foes, alone if gap == "reserve" else party, hero, {})
		_check(final.gaps.size() == 1 and not final.record_move(player, boss, epic), "early route missing " + gap)
	hero.level = 50
	state.skill_mastery["linxi_inner_breath"] = 8
	var guards: Array[BattleCombatant] = []
	for id in [&"ch8_su_left_guard", &"ch8_su_right_guard"]:
		var guard := BattleCombatant.new()
		var definition := load("res://data/enemies/%s.tres" % id) as EnemyDef
		guard.configure_from_stats(id, BattleCombatant.Team.ENEMY, definition.to_runtime_stats())
		guard.definition_id = id
		guards.append(guard)
	var group: Array[BattleCombatant] = [boss, guards[0], guards[1]]
	var skills: Array[StringName] = [&"basic_attack", &"ch8_su_teapot_meridian_rain"]
	for burst in [false, true]:
		var duel = tactics.new()
		boss.stats.max_hp = 1000
		boss.stats.hp = 1000
		boss.stats.max_mp = 750
		boss.stats.mp = 0
		for guard in guards:
			guard.stats.hp = guard.stats.max_hp
		duel.prepare(group, party, hero, {})
		duel.record_move(ally, null, heal)
		duel.record_move(player, boss, strike)
		_check(duel.opened and duel.su_power(boss) == 0.30 and duel.su_power(guards[0]) == 1.0, "three-tenths applies only to Su")
		_check(duel.apply_damage(boss, 2000) == 300 and boss.stats.hp == 700, "guard floor survives burst")
		duel.apply_damage(guards[int(burst)], 5000)
		_check(duel.su_power(boss) == 0.30 and duel.decide(boss, skills).skill == &"basic_attack", "one guard holds")
		duel.apply_damage(guards[int(not burst)], 5000)
		_check(duel.su_power(boss) == 1.0 and boss.stats.hp == 700, "both guards down, no HP reset")
		duel.apply_damage(boss, 399)
		_check(duel.su_power(boss) == 1.0 and boss.stats.hp == 301, "above 30 percent")
		duel.apply_damage(boss, 2000 if burst else 1)
		_check(boss.stats.hp == 500 and boss.stats.mp == 750 and duel.su_power(boss) > 1.0, "last stand on exact threshold or lethal")
		_check(duel.rain_is_next(), "show guard opportunity")
		boss.status_effects["internal_lock"] = 1
		_check(not duel.rain_is_next(), "no false warning during seal")
		boss.status_effects.erase("internal_lock")
		_check(duel.decide(boss, skills).skill == &"ch8_su_teapot_meridian_rain", "immediate rain on next action")
		_check(not duel.rain_is_next(), "clear warning after cast")
		duel.apply_damage(boss, 200)
		_check(boss.stats.hp == 300, "last stand once")
		duel.apply_damage(boss, 300)
		_check(duel.recover_if_unbroken(boss) == 0 and boss.stats.is_dead(), "can finish after last stand")
	print("Boss pressure checks: %d, failures: %d" % [checks, failures])
	quit(int(failures > 0))
