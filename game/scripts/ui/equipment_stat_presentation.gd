extends RefCounted

## Signed intrinsic bonuses, shared by equipment details and hover tooltips.
const POSITIVE := "#72d2a6"
const NEGATIVE := "#ff8770"
const NEUTRAL := "#82949c"

static func _is_en() -> bool:
	var ml := Engine.get_main_loop() as SceneTree
	var loc := ml.root.get_node_or_null("LocalizationManager") if ml != null and ml.root != null else null
	return loc != null and not bool(loc.call("is_chinese_locale"))


static func _tr(text: String) -> String:
	var ml := Engine.get_main_loop() as SceneTree
	var loc := ml.root.get_node_or_null("LocalizationManager") if ml != null and ml.root != null else null
	if loc != null and loc.has_method("t_compound"):
		return String(loc.call("t_compound", text))
	return text


static func rows(equipment: Equipment) -> Array[Dictionary]:
	var en := _is_en()
	var result: Array[Dictionary] = []
	for stat in [
		["ATK" if en else "攻击", equipment.atk_bonus],
		["DEF" if en else "防御", equipment.def_bonus],
		["Guard" if en else "守御", equipment.get_guard_bonus()],
		["SPD" if en else "速度", equipment.speed_bonus],
		["STR" if en else "筋骨", equipment.get_strength_bonus()],
		["AGI" if en else "机敏", equipment.get_agility_bonus()],
		["Inner" if en else "内劲", equipment.get_inner_power_bonus()],
		["Insight" if en else "悟性", equipment.get_insight_bonus()],
		["Max HP" if en else "生命", equipment.get_vitality_bonus()],
		["Max Qi" if en else "内力", equipment.get_inner_pool_bonus()],
	]:
		_append(result, stat[0], stat[1])
	_append(result, "Crit Rate" if en else "暴击率", int(round(equipment.get_crit_chance_bonus() * 100.0)), "%")
	_append(result, "Accuracy" if en else "命中率", int(round(equipment.get_hit_chance_bonus() * 100.0)), "%")
	var styles := (
		{&"sword": "Sword", &"blade": "Saber", &"staff": "Staff", &"palm": "Palm", &"hidden": "Hidden Weapon", &"dagger": "Dagger"}
		if en else
		{&"sword": "剑法", &"blade": "刀法", &"staff": "棍法", &"palm": "掌法", &"hidden": "暗器", &"dagger": "短兵"}
	)
	var style_name: String = styles.get(equipment.get_martial_style(), "Weapon" if en else "兵器")
	_append(result, ("%s Skill Scaling" if en else "%s招式系数") % style_name, equipment.get_weapon_skill_scaling_bonus(), "%")
	var schools := (
		{"all": "All Sects", "linxi": "Linxi", "gufeng": "Gufeng", "huashan": "Huashan", "lingyue": "Lingyue", "mingwu": "Mingwu", "wudang": "Wudang"}
		if en else
		{"all": "全门派", "linxi": "林西", "gufeng": "古峰", "huashan": "华山", "lingyue": "凌月", "mingwu": "茗雾", "wudang": "武当"}
	)
	var school_name: String = schools.get(equipment.skill_bonus_school, equipment.skill_bonus_school)
	_append(result, ("%s Arts Scaling" if en else "%s武功系数") % school_name, equipment.get_skill_scaling_bonus(), "%")
	if not equipment.special_effect_description.strip_edges().is_empty():
		var eff := _tr(equipment.special_effect_description.strip_edges()) if en else equipment.special_effect_description.strip_edges()
		result.append({"text": "◆ %s" % eff, "kind": "special", "value": 0})
	return result


static func _append(result: Array[Dictionary], label: String, value: int, suffix: String = "") -> void:
	if value != 0:
		result.append({"text": "%s %+d%s" % [label, value, suffix], "kind": "stat", "value": value})


static func row_color(row: Dictionary, quality_color: String) -> String:
	if row.get("kind", "stat") == "special":
		return quality_color
	var value := int(row.get("value", 0))
	return POSITIVE if value > 0 else (NEGATIVE if value < 0 else NEUTRAL)


static func bbcode(equipment: Equipment, quality_color: String, separator: String = "\n") -> String:
	var formatted: Array[String] = []
	for row in rows(equipment):
		formatted.append("[color=%s]%s[/color]" % [row_color(row, quality_color), row.text])
	var empty_lbl := "No extra bonuses" if _is_en() else "无额外属性"
	return separator.join(formatted) if not formatted.is_empty() else "[color=%s]%s[/color]" % [NEUTRAL, empty_lbl]
