extends "res://scripts/autoload/platform_bridge.gd"

const SCENE_CATALOG := "res://config/steam_demo_scenes.json"
var _catalog: Dictionary = {}


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SCENE_CATALOG))
	if parsed is Dictionary:
		_catalog = parsed
	else:
		push_error("Steam Demo: missing field allowlist")
	super._ready()


func max_playable_chapter() -> int:
	return 2


func is_scene_allowed(scene_id: String) -> bool:
	if scene_id in _catalog.get("included", []):
		return true
	for prefix: String in _catalog.get("prefixes", []):
		if scene_id.begins_with(prefix):
			return true
	return false


func is_action_allowed(action: String) -> bool:
	if action.begins_with("scene:"):
		return is_scene_allowed(action.trim_prefix("scene:"))
	if action.begins_with("dialog:"):
		return is_dialog_allowed(action.trim_prefix("dialog:"))
	if action.begins_with("bounty_board:"):
		return action == "bounty_board:luoyang"
	return true


func is_dialog_allowed(dialog_id: String) -> bool:
	return dialog_id != "ch2_hideout_intro" and not dialog_id.begins_with("ch4_")


func is_quest_allowed(quest_id: StringName) -> bool:
	return not String(quest_id).begins_with("q_ch4_") or String(quest_id) in _catalog.get("luoyang_quests", [])
