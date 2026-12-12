extends RefCounted

const SU_STANDARD_LEVEL := 48
const SU_EARLY_LEVEL := 40
enum FinalPhase { NONE, RETINUE, FULL, LAST_STAND }
var final_phase := FinalPhase.NONE
var _guards: Array[BattleCombatant] = []

# [主角等级，招式与运转心法的显示重数]。不按队伍平均等级或背包秘籍判定。
const PRESSURE := {
	&"boss_zhao_wuji": [5, 3],
	&"masked_killer_ambush": [7, 4],
	&"mingwu_shadow": [9, 5],
	&"fake_liuyun_assassin": [11, 5],
	&"ch5_false_banner_captain": [14, 6],
	&"ch6_archive_reclaimer": [16, 7],
	&"ch6_convoy_pursuer": [17, 7],
	&"ch7_mingwu_record_guard": [19, 8],
	&"ch8_xueying_last_guard": [36, 8],
	&"ch8_su_wusheng_final": [SU_STANDARD_LEVEL, 9],
}

# 这两个敌人还用于早期支线和单人门派试炼，不能直接增强共用模板。
const GROUP_LEADS := {
	&"masked_killer_ambush": &"zhuwei_bandit",
	&"mingwu_shadow": &"mingwu_spy",
}

var leader: BattleCombatant
var minimum := 0
var rank_required := 0
var advanced_move_required := false
var gaps := PackedStringArray()
var hero_struck := false
var assisted := false
var opened: bool:
	get: return hero_struck and assisted


static func formation_lead(base: EnemyDef, ids: Array) -> EnemyDef:
	if not GROUP_LEADS.has(base.enemy_id) or ids.size() < 2 or ids[0] != base.enemy_id or ids[1] != GROUP_LEADS[base.enemy_id]:
		return base
	var copy := base.duplicate() as EnemyDef
	var mine := base.enemy_id == &"masked_killer_ambush"
	copy.level = 8 if mine else 10
	copy.max_hp = 510 if mine else 670
	copy.max_mp = 90
	copy.attack = 73 if mine else 78
	copy.defense = 21 if mine else 26
	copy.speed = 21 if mine else 24
	return copy


func prepare(foes: Array[BattleCombatant], party: Array[BattleCombatant], hero: CharacterStats, payload: Dictionary) -> void:
	if foes.is_empty() or hero == null or payload.get("solo_player", false) or payload.get("overworld_random", false) or payload.get("battle_mode", &"") == &"sparring":
		return
	var id := foes[0].definition_id
	if not PRESSURE.has(id):
		return
	if GROUP_LEADS.has(id) and (foes.size() < 2 or foes[1].definition_id != GROUP_LEADS[id]):
		return
	leader = foes[0]
	if id == &"ch8_su_wusheng_final":
		for foe in foes:
			if foe.definition_id in [&"ch8_su_left_guard", &"ch8_su_right_guard"]:
				_guards.append(foe)
		final_phase = FinalPhase.FULL if _guards.is_empty() else FinalPhase.RETINUE
	minimum = PRESSURE[id][0]
	rank_required = PRESSURE[id][1]
	advanced_move_required = id == &"ch8_su_wusheng_final" and hero.level < minimum
	if advanced_move_required:
		minimum = SU_EARLY_LEVEL
	if hero.level < minimum:
		gaps.append("需%d级" % minimum)
	if not party.any(func(u: BattleCombatant) -> bool: return u.unit_id != &"player" and not u.stats.is_dead()):
		gaps.append("需同伴出战")
	var art := GameState.get_equipped_internal_art(hero)
	if art == null or not art.is_internal_art or art.skill_id not in hero.skills or GameState.get_skill_mastery(art.skill_id) + 1 < rank_required:
		gaps.append("心法需%d重" % rank_required)
	if not hero.skills.any(func(sid: StringName) -> bool: return qualifies(GameState._load_skill(sid))):
		gaps.append("需%d重%s招式" % [rank_required, "紫色或橙色" if advanced_move_required else ""])


func su_power(source: BattleCombatant) -> float:
	if source == leader:
		if final_phase == FinalPhase.RETINUE:
			return 0.30
		if final_phase == FinalPhase.LAST_STAND:
			return 1.18
	return 1.0


# 只截断跨阶段的一击，护钟使在场时保留七成气血。最后一次回气不复活护卫。
func apply_damage(unit: BattleCombatant, damage: int) -> int:
	if unit == leader and final_phase == FinalPhase.RETINUE:
		damage = mini(damage, maxi(0, unit.stats.hp - ceili(unit.stats.max_hp * 0.70)))
	var dealt := unit.stats.take_damage(damage)
	if final_phase == FinalPhase.RETINUE and unit in _guards:
		if _guards.all(func(guard: BattleCombatant) -> bool: return guard.stats.is_dead()):
			final_phase = FinalPhase.FULL
	elif final_phase == FinalPhase.FULL and unit == leader and unit.stats.hp * 10 <= unit.stats.max_hp * 3:
		final_phase = FinalPhase.LAST_STAND
		unit.stats.hp = ceili(unit.stats.max_hp * 0.5)
		unit.stats.mp = unit.stats.max_mp
		# 逆脉归元当即生效。下次出手改用壶雨，不插队，也不额外蓄力。
		_turns[leader.unit_id] = {"since_finisher": 2, "opening_index": 0, "pressed_index": 0, "pressed": true}
	return dealt


func qualifies(move: Skill) -> bool:
	return move != null and move.skill_id != &"basic_attack" and not move.is_passive and not move.is_internal_art \
		and (not advanced_move_required or move.quality >= Skill.Quality.EPIC) \
		and move.target in [Skill.Target.ENEMY_SINGLE, Skill.Target.ENEMY_ALL] \
		and GameState.get_skill_mastery(move.skill_id) + 1 >= rank_required


func hint() -> String:
	if leader == null or opened or not leader.alive:
		return ""
	if not gaps.is_empty():
		return "未破势则濒死回气 · " + "、".join(gaps)
	if hero_struck:
		return "破势 · 同伴攻击或施展辅助招式"
	var help := "" if assisted else "，同伴出招配合"
	if advanced_move_required:
		return "破势 · 用%d重以上紫色或橙色招式攻首领%s" % [rank_required, help]
	return "破势 · 主角以%d重以上招式攻击首领%s" % [rank_required, help]


func record_move(source: BattleCombatant, target: BattleCombatant, move: Skill) -> bool:
	if leader == null or opened or not gaps.is_empty() or not leader.alive:
		return false
	if source.unit_id == &"player":
		if hero_struck or target != leader or not qualifies(move):
			return false
		hero_struck = true
	elif source.team == BattleCombatant.Team.ALLY and not assisted:
		assisted = true
	else:
		return false
	return true


func apply_pressure(stack: DamageModifierStack, source: BattleCombatant, target: BattleCombatant) -> void:
	if leader == null or opened:
		return
	if target == leader:
		stack.add_outgoing_penalty("首领压制", 0.75)
	elif source == leader:
		stack.add_outgoing_bonus("首领压制", 0.70)


# 在判定退场之前统一处理直伤、反伤和持续伤害；不在胜利结算时翻转结果。
func recover_if_unbroken(unit: BattleCombatant) -> int:
	if leader == null or unit != leader or opened or not leader.alive or not leader.stats.is_dead():
		return 0
	leader.stats.heal(ceili(leader.stats.max_hp * 0.5))
	return leader.stats.hp


const PROFILES := {
	&"zhuwei_cave_wolf": {
		"opening": [&"wolf_rending_bite", &"basic_attack"], "pressed": [&"wolf_rending_bite", &"basic_attack"],
		"finisher": &"wolf_king_pounce",
	},
	&"boss_zhao_wuji": {
		"opening": [&"zhao_wrist_cut", &"zhao_broken_gate_strike"], "pressed": [&"zhao_returning_edge", &"zhao_broken_gate_strike"],
		"finisher": &"zhao_black_wind_sweep",
	},
	&"masked_killer_ambush": {
		"opening": [&"toxic_needle", &"basic_attack"], "pressed": [&"heavy_swing", &"toxic_needle"],
		"finisher": &"masked_crosscut",
	},
	&"wulin_examiner": {
		"opening": [&"basic_attack", &"examiner_staff_sweep"], "pressed": [&"examiner_staff_sweep"],
		"finisher": &"examiner_staff_press",
	},
	&"fake_liuyun_assassin": {
		"opening": [&"fake_liuyun_ambush_slash", &"basic_attack"], "pressed": [&"toxic_needle", &"fake_liuyun_ambush_slash"],
		"finisher": &"fake_liuyun_return_cut",
	},
	&"ch5_false_banner_captain": {
		"opening": [&"zhao_broken_gate_strike", &"basic_attack"], "pressed": [&"zhao_broken_gate_strike"],
		"finisher": &"ch5_false_banner_signal",
	},
	&"ch6_archive_reclaimer": {
		"opening": [&"mingwu_wuyin_sanshi", &"basic_attack"], "pressed": [&"mingwu_saofeng", &"mingwu_wuyin_sanshi"],
		"finisher": &"mingwu_yinying_duoming",
	},
	&"ch7_mingwu_record_guard": {
		"opening": [&"mingwu_wuyin_sanshi", &"basic_attack"], "pressed": [&"toxic_needle", &"mingwu_wuyin_sanshi"],
		"finisher": &"mingwu_counterseal_needles",
	},
	&"ch8_su_wusheng_final": {
		"opening": [&"mingwu_wuyin_sanshi", &"basic_attack"], "pressed": [&"mingwu_yinying_duoming", &"mingwu_wuyin_sanshi"],
		"finisher": &"ch8_su_teapot_meridian_rain",
	},
	&"ch8_xueying_last_guard": {
		"opening": [&"mingwu_wuyin_sanshi", &"basic_attack"], "pressed": [&"toxic_needle", &"mingwu_wuyin_sanshi"],
		"finisher": &"ch8_xueying_shadow_fan",
	},
}

var _turns: Dictionary = {}


func rain_is_next() -> bool:
	if final_phase not in [FinalPhase.FULL, FinalPhase.LAST_STAND]:
		return false
	var state: Dictionary = _turns.get(leader.unit_id, {})
	var pressed := bool(state.get("pressed", false)) or leader.stats.hp * 100 <= leader.stats.max_hp * 65
	var rain := GameState._load_skill(&"ch8_su_teapot_meridian_rain")
	return int(state.get("since_finisher", 0)) >= (2 if pressed else 3) and leader.stats.mp >= rain.mp_cost \
		and int(leader.status_effects.get("internal_lock", 0)) <= 0


func decide(enemy: BattleCombatant, available: Array[StringName]) -> Dictionary:
	if enemy == leader and final_phase == FinalPhase.RETINUE:
		return {"skill": &"basic_attack", "phase_changed": false}
	var profile: Dictionary = PROFILES[enemy.definition_id]
	if not _turns.has(enemy.unit_id):
		_turns[enemy.unit_id] = {"since_finisher": 0, "opening_index": 0, "pressed_index": 0, "pressed": false}
	var state: Dictionary = _turns[enemy.unit_id]
	var finisher: StringName = profile.finisher
	var phase_changed: bool = not state.pressed and enemy.stats.hp * 100 <= enemy.stats.max_hp * 65
	if phase_changed:
		state.pressed = true

	# Preserve the old finisher frequency (every fourth/third action), but
	# replace the idle charge action with a basic attack. All skills use the
	# current target and resolve on the action they are selected.
	var interval := 3 if state.pressed else 4
	var elapsed := int(state.since_finisher)
	if elapsed >= interval - 1 and finisher in available:
		state.since_finisher = 0
		return {"skill": finisher, "phase_changed": phase_changed}
	state.since_finisher = mini(elapsed + 1, interval - 1)
	if elapsed == interval - 2 and finisher in available:
		return {"skill": &"basic_attack", "phase_changed": phase_changed}
	var rotation: Array = profile.pressed if state.pressed else profile.opening
	var index_key := "pressed_index" if state.pressed else "opening_index"
	var selected: StringName = rotation[int(state[index_key]) % rotation.size()]
	state[index_key] += 1
	return {"skill": selected if selected in available else &"basic_attack", "phase_changed": phase_changed}
