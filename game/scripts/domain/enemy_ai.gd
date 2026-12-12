class_name EnemyAI
extends RefCounted

## 敌人语义决策树（支持全量 105 门武学按属性标签动态分类 + 战术目标权重）。
##
## 决策层级：
##   1. 保命：自身 HP < 28% 且拥有治疗/增益/防御类招式时优先自保
##   2. 斩杀：自身血量健康且目标残血（< 40%）时优先使用池内最高威力招式
##   3. 消耗/控场：目标血量较高（> 50%）时优先施加毒/流血/虚弱/内伤封脉
##   4. 狂暴：目标濒死（< 25%）时全力输出高伤招式
##   5. 常规：按侵略性在强招与基础招之间权衡

const SKILL_DIR := "res://data/skills/"
const DOT_DEBUFF_STATUSES := [&"poison", &"severe_poison", &"bleed", &"weaken", &"vulnerable", &"stun", &"freeze"]

static var _skill_meta_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()


static func _get_skill_meta(skill_id: StringName) -> Dictionary:
	var key := String(skill_id)
	if _skill_meta_cache.has(key):
		return _skill_meta_cache[key]
	var meta := {
		"is_buff_or_heal": key == "defend",
		"is_dot_or_control": false,
		"power": 100,
	}
	var path := SKILL_DIR + key + ".tres"
	if ResourceLoader.exists(path):
		var sk := load(path) as Skill
		if sk != null:
			meta["is_buff_or_heal"] = (sk.kind == Skill.Kind.BUFF or sk.kind == Skill.Kind.HEAL or sk.target == Skill.Target.SELF or key == "defend")
			meta["is_dot_or_control"] = (sk.inflicted_status in DOT_DEBUFF_STATUSES or sk.internal_injury_gain >= 25)
			meta["power"] = sk.get_attack_scaling() + sk.fixed_damage * 2
	_skill_meta_cache[key] = meta
	return meta


func choose_target(targets: Array, enemy_aggression: float = 0.5) -> Variant:
	## 战术目标权重选择：优先集火残血（<35%）或治疗/脆皮单位，避免纯随机盲打。
	if targets.is_empty():
		return null
	if targets.size() == 1:
		return targets[0]
	_rng.randomize()
	var low_hp_targets: Array = []
	var support_targets: Array = []
	for t in targets:
		if t == null or t.stats == null:
			continue
		var ratio := float(t.stats.hp) / maxf(1.0, float(t.stats.max_hp))
		if ratio < 0.35:
			low_hp_targets.append(t)
		for sid: StringName in t.stats.skills:
			var m := _get_skill_meta(sid)
			if bool(m.get("is_buff_or_heal", false)) and String(sid) != "defend":
				support_targets.append(t)
				break
	var roll := _rng.randf()
	if not low_hp_targets.is_empty() and roll < clampf(0.45 + enemy_aggression * 0.25, 0.45, 0.70):
		low_hp_targets.sort_custom(func(a, b) -> bool: return a.stats.hp < b.stats.hp)
		return low_hp_targets[0]
	if not support_targets.is_empty() and roll < 0.75:
		return support_targets[_rng.randi() % support_targets.size()]
	return targets[_rng.randi() % targets.size()]


func choose_skill(skill_pool: Array[StringName], enemy_hp_ratio: float, enemy_aggression: float, player_hp_ratio: float) -> StringName:
	if skill_pool.is_empty():
		return &"basic_attack"

	_rng.randomize()
	var roll: float = _rng.randf()
	var buff_ids: Array[StringName] = []
	var control_ids: Array[StringName] = []
	var strongest_id: StringName = skill_pool[0]
	var strongest_power: int = -1

	for sid: StringName in skill_pool:
		var m := _get_skill_meta(sid)
		if bool(m.get("is_buff_or_heal", false)):
			buff_ids.append(sid)
		else:
			var pwr := int(m.get("power", 100))
			if pwr > strongest_power:
				strongest_power = pwr
				strongest_id = sid
		if bool(m.get("is_dot_or_control", false)):
			control_ids.append(sid)

	# 1. 保命：自身残血优先治疗/防御/增益
	if enemy_hp_ratio < 0.28 and not buff_ids.is_empty() and roll < 0.58:
		return buff_ids[_rng.randi() % buff_ids.size()]

	# 2. 压制斩杀：自身血量健康 + 目标残血
	if enemy_hp_ratio > enemy_aggression and player_hp_ratio < 0.40 and roll < 0.65:
		return strongest_id

	# 3. 消耗/控场：目标血量较高时优先挂毒/流血/虚弱/内伤
	if player_hp_ratio > 0.50 and not control_ids.is_empty() and roll < 0.48:
		return control_ids[_rng.randi() % control_ids.size()]

	# 4. 濒死强攻
	if player_hp_ratio < 0.25 and roll < 0.72:
		return strongest_id

	# 5. 常规权重选择
	if enemy_hp_ratio > enemy_aggression and roll < 0.55:
		return strongest_id
	return skill_pool[_rng.randi() % skill_pool.size()]
