extends "res://scripts/ui/quest_reward_tip.gd"

const STATS := preload("res://scripts/ui/equipment_stat_presentation.gd")
const STAT_LABELS := {
	"attack": ["攻击", "ATK"],
	"defense": ["防御力", "DEF"],
	"speed": ["速度", "SPD"],
	"strength": ["筋骨", "Strength"],
	"agility": ["机敏", "Agility"],
	"inner_power": ["内劲", "Inner Power"],
	"insight": ["悟性", "Insight"],
	"vitality": ["生命", "Vitality"],
	"inner_pool": ["内力属性", "Inner Pool"],
	"guard": ["防御属性", "Guard"],
	"crit_bonus": ["暴击率加成", "Crit Rate Bonus", "%"],
	"hit_bonus": ["命中率加成", "Accuracy Bonus", "%"],
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	super._ready()
	layer = 116
	var anchor := _panel.get_parent() as Control
	anchor.offset_top = 188
	var background := _panel.get_theme_stylebox("panel") as StyleBoxTexture
	background.modulate_color = Color(1.0, 1.0, 1.0, 0.6)


func show_change(character_name: String, item_name: String, worn: bool, before: Dictionary, after: Dictionary) -> void:
	var en := not LocalizationManager.is_chinese_locale()
	var rows: Array[Dictionary] = []
	for key: String in STAT_LABELS:
		var previous: int = before[key]
		var current: int = after[key]
		var delta := current - previous
		if delta == 0:
			continue
		var labels: Array = STAT_LABELS[key]
		var suffix: String = labels[2] if labels.size() > 2 else ""
		rows.append({
			"label": labels[1] if en else LocalizationManager.t_compound(labels[0]),
			"value": "%+d%s  (%d%s → %d%s)" % [delta, suffix, previous, suffix, current, suffix],
			"color": Color(STATS.POSITIVE if delta > 0 else STATS.NEGATIVE),
		})
	if rows.is_empty():
		rows.append({"label": "No stat changes" if en else LocalizationManager.t_compound("属性无变化"), "value": "", "color": Color(STATS.NEUTRAL)})
	var heading := ("Equipped" if worn else "Unequipped") if en else ("已装备" if worn else "已卸下")
	var title := "%s · %s" % [LocalizationManager.t_compound(character_name), LocalizationManager.t_compound(item_name)]
	clear()
	enqueue(heading if en else LocalizationManager.t_compound(heading), title, rows, Kind.EQUIPMENT_CHANGE)
