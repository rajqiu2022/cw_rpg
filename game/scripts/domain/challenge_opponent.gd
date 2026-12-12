extends RefCounted

## 邀约切磋有自己固定的难度。共享的剧情、通缉模板继续按原任务配置使用。
const SPARRING_LEVELS := {
	"zhuwei_dojo_apprentice": 1, "zhuwei_dojo_senior": 3, "zhuwei_dojo_guard": 5,
	"wudang_disciple": 8, "gufeng_trainee": 9, "lingyue_guard": 11,
	"ch2_tournament_guard": 14, "luoyang_patrol": 17, "wulin_examiner": 24,
	"wandering_blademaster": 22, "boss_luoyang_captain": 26,
}
# Display-only sentinel. Combat stats and progression always keep the real level.
const HIDDEN_LEVEL := -1
const SKULL := "☠"
const SKULL_FONT := preload("res://art/fonts/challenge_skull.tres")
const HIDDEN_ENEMIES := [
	&"masked_killer_ambush", &"masked_killer_leader", &"fake_liuyun_assassin",
	&"ch5_false_banner_captain", &"boss_ancient_demon",
	&"ch8_su_wusheng_final", &"boss_su_wusheng", &"ch8_xueying_last_guard", &"boss_xueying",
]
const GRANDMASTERS := ["刑樊天", "游天鸿", "薛影"]
const DUELS := preload("res://scripts/domain/sect_duels.gd")

static func display_level(opponent: EnemyDef) -> int:
	if opponent.get_meta(&"conceal_level", false) or opponent.enemy_id in HIDDEN_ENEMIES:
		return HIDDEN_LEVEL
	return opponent.level


static func _loc_node() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("LocalizationManager") if ml != null and ml.root != null else null


static func _tr_name(raw_name: String) -> String:
	var loc := _loc_node()
	if loc != null and loc.has_method("t_compound"):
		return String(loc.call("t_compound", raw_name))
	if loc != null and loc.has_method("t"):
		return String(loc.call("t", raw_name))
	return raw_name


static func level_text(level: int, spaced := false) -> String:
	if level == HIDDEN_LEVEL:
		return SKULL
	var loc := _loc_node()
	var is_zh := true if loc == null else bool(loc.call("is_chinese_locale"))
	if is_zh:
		return ("%d 级" if spaced else "%d级") % level
	return ("Lv. %d" if spaced else "Lv.%d") % level


static func use_skull_font(control: Control, slot := &"font") -> void:
	# PlatformBridge installs the shared Chinese font on tree entry.
	if not control.is_inside_tree():
		control.ready.connect(use_skull_font.bind(control, slot), CONNECT_ONE_SHOT)
		return
	var normal := control.get_theme_font(slot)
	if normal is FontVariation and normal.base_font == SKULL_FONT:
		return
	var font := FontVariation.new()
	font.base_font = SKULL_FONT
	font.fallbacks = [normal]
	control.add_theme_font_override(slot, font)


static func is_master_name(npc_name: String) -> bool:
	for part in npc_name.split("·"):
		var name_part := part.strip_edges()
		if name_part in GRANDMASTERS:
			return true
		for school: Dictionary in DUELS.SCHOOLS.values():
			if name_part == school.master:
				return true
	return false


static var _dialog_levels: Dictionary = {}


static func enemy_level(id: String, sparring: bool) -> int:
	var path := "res://data/enemies/%s.tres" % id
	if not ResourceLoader.exists(path):
		return 0
	var template := load(path) as EnemyDef
	if template == null:
		return 0
	var shown := display_level(template)
	return SPARRING_LEVELS.get(id, shown) if sparring and shown != HIDDEN_LEVEL else shown


static func sparring_opponent(source: EnemyDef, spar_id: StringName = &"") -> EnemyDef:
	var opponent := source.duplicate() as EnemyDef
	var bout := DUELS.parse(spar_id)
	if not bout.is_empty():
		DUELS.configure(opponent, bout, GameState.player.level)
		return opponent
	opponent.level = SPARRING_LEVELS.get(String(source.enemy_id), source.level)
	if source.enemy_id in [&"companion_tang_xingzhou_spar", &"linxi_south_militia_coach"]:
		return opponent
	var growth := opponent.level - 1
	opponent.max_hp = 121 + 22 * growth
	opponent.attack = 23 + roundi(4.95 * growth)
	opponent.defense = 7 + roundi(3.4 * growth)
	opponent.speed = 12 + 2 * growth
	if source.max_mp > 0 or source.skill_ids.size() > 1:
		opponent.max_mp = maxi(source.max_mp, 18 + 4 * growth)
	return opponent


static func _action_levels(action: String) -> Array[int]:
	var parts := action.split(":")
	var levels: Array[int] = []
	if parts.size() < 2:
		return levels
	match parts[0]:
		"spar", "spar_then":
			if parts.size() >= 3:
				levels.append(enemy_level(parts[2], true))
		"battle_solo", "battle_solo_then":
			levels.append(enemy_level(parts[1], false))
		"bounty_battle":
			var warrant := BountyManager.get_definition(StringName(parts[1]))
			if warrant:
				for id: StringName in warrant.enemy_ids:
					var level := enemy_level(String(id), false)
					if not level in levels:
						levels.append(level)
	levels.erase(0)
	return levels


static func difficulty_color(level: int, hero_level: int) -> Color:
	if level == HIDDEN_LEVEL:
		return Color("#ff7d7d")
	var gap := level - hero_level
	if gap <= -4:
		return Color("#8de19c")
	if gap <= 3:
		return Color("#84ceff")
	if gap <= 5:
		return Color("#ffb557")
	return Color("#ff7d7d")


static func field_levels(action: String, dialog_id: String, npc_name := "") -> Array[int]:
	if is_master_name(npc_name):
		return [HIDDEN_LEVEL]
	var levels := _action_levels(action)
	if action.begins_with("dialog:"):
		dialog_id = action.trim_prefix("dialog:")
	if levels.is_empty() and not dialog_id.is_empty() and (action.is_empty() or action.begins_with("dialog:")):
		if not _dialog_levels.has(dialog_id):
			var path := "res://data/dialogs/%s.tres" % dialog_id
			if ResourceLoader.exists(path):
				var dialog := load(path) as DialogScript
				if dialog:
					for node: DialogNode in dialog.nodes:
						for level: int in _action_levels(node.on_end):
							if not level in levels:
								levels.append(level)
			_dialog_levels[dialog_id] = levels
		levels = _dialog_levels[dialog_id]
	return levels


static func field_name(npc_name: String, action: String, dialog_id: String) -> String:
	return caption(npc_name, field_levels(action, dialog_id, npc_name))


static func encounter_levels(ids: Array[StringName]) -> Array[int]:
	var levels: Array[int] = []
	for id: StringName in ids:
		var level := enemy_level(String(id), false)
		if level != 0 and not level in levels:
			levels.append(level)
	return levels


static func encounter_name(label: String, ids: Array[StringName]) -> String:
	return caption(label, encounter_levels(ids))


static func caption(npc_name: String, levels: Array[int]) -> String:
	var shown_name := _tr_name(npc_name)
	if levels.is_empty():
		return shown_name
	var numbers := PackedStringArray()
	for level: int in levels:
		numbers.append(level_text(level))
	return "%s · %s" % [shown_name, " / ".join(numbers)]
