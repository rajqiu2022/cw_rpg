extends RefCounted
## Progress is local to a single attempt. Only a victorious story encounter
## persists the result, so an ordinary combat defeat can be retried.

const STORY := preload("res://scripts/story/imperial_canal_story.gd")
const LIMIT := 4

var route := ""
var target: BattleCombatant
var completed_turns := 0
var interrupted_hits := 0
var stopped := false
var _health_before_action := 0


func configure(payload: Dictionary, enemies: Array[BattleCombatant]) -> void:
	var action: String = payload.get("victory_action", "")
	var lead := StringName(payload.get("enemy_id", ""))
	if action == STORY.DUEL and lead == &"imperial_pei_zhao":
		route = "duel"
	elif action == STORY.ESCORT and lead == &"imperial_night_chainman":
		route = "escort"
	elif action == STORY.GATE and lead == &"imperial_gate_officer":
		route = String(GameState.get_flag(&"ch8_pei_gate_plan", "rescue"))
	if not route.is_empty() and not enemies.is_empty():
		target = enemies[0]


func begin_action() -> void:
	if target != null:
		_health_before_action = target.stats.hp


func after_action() -> void:
	if target == null or stopped or completed_turns >= LIMIT:
		return
	var health := target.stats.hp
	if route == "duel":
		if health < _health_before_action:
			interrupted_hits += 1
		stopped = interrupted_hits >= 2 or health <= 0
	elif route != "hold":
		stopped = health <= target.stats.max_hp * 0.75
	_health_before_action = health


func end_turn(is_protagonist: bool) -> void:
	if target != null and is_protagonist:
		completed_turns += 1


func should_end_duel() -> bool:
	return route == "duel" and (stopped or completed_turns >= LIMIT)


func hint() -> String:
	if target == null:
		return ""
	var remaining := maxi(0, LIMIT - completed_turns)
	match route:
		"duel": return "拦卷较量 · 命中裴照 %d/2 或守满四回合 · 余 %d" % [interrupted_hits, remaining]
		"hold": return "裴照在内侧守闸 · 击退截卷人，护送卷匣"
		"escort", "rescue":
			if stopped:
				return "已破截路 · 护送证人" if route == "escort" else "已破落闸蓄势 · 裴照可撤"
			if remaining == 0:
				return "证人已分头撤离 · 继续夺回副簿" if route == "escort" else "落闸已闭 · 继续护送卷匣"
			var target_name := "截证校尉" if route == "escort" else "落闸校尉"
			return "削去%s四分之一气血以打断蓄势 · 余 %d 主角回合" % [target_name, remaining]
	return ""


func commit_victory() -> void:
	match route:
		"escort": GameState.set_flag(&"ch7_pei_witness_together", stopped)
		"rescue", "hold":
			if not GameState.get_flag(STORY.PEI_OUTCOME, "") in ["alive", "dead"]:
				GameState.set_flag(STORY.PEI_OUTCOME, "alive" if route == "rescue" and stopped else "dead")
