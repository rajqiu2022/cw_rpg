extends "res://scripts/bounty/city_warrants.gd"

const SOUTH_STATION := {
	"scene_id": &"ch4_s0_luoyang_gate", "label": "洛阳南郊 · 旧官亭",
	"pos": Vector2(0.72, 0.68),
}
const CANAL_WAREHOUSE := {
	"scene_id": &"ch4_s2_canal_docks", "label": "洛阳漕渠码头 · 货栈旁",
	"pos": Vector2(0.64, 0.54),
}

var _luoyang_board: Area2D


func _process(_delta: float) -> void:
	if SceneRouter.get_current_field_id() != SOUTH_STATION.scene_id:
		return
	if is_instance_valid(_luoyang_board) and _luoyang_board.is_inside_tree():
		return
	var field := get_tree().current_scene
	if field == null or not field.has_method("_spawn_trigger_zones") or field.get("_scene_rebuilding"):
		return
	var loading: Dictionary = field.call("get_field_loading_state")
	if not loading.get("complete", false):
		return
	var scene := field.get("_current_scene") as SceneScript
	if scene == null or scene.scene_id != SOUTH_STATION.scene_id or scene.map_layout == null:
		return
	var triggers: Array = field.get("_trigger_areas")
	for area: Area2D in triggers:
		if area.get_meta("trigger_data", {}).get("action") == "bounty_board:luoyang":
			_luoyang_board = area
			return
	for row: Dictionary in scene.map_layout.interactions:
		if row.get("id") != "luoyang_repeatable_bounty_board":
			continue
		var demo_board := row.duplicate(true)
		demo_board.erase("require_flag")
		var count := triggers.size()
		field.call("_spawn_trigger_zones", [demo_board])
		if triggers.size() > count:
			_luoyang_board = triggers.back() as Area2D
		return


func _reload_definitions() -> void:
	super._reload_definitions()
	for id: String in _definitions.keys():
		var original := _definitions[id] as BountyDef
		if original.board_city != &"luoyang":
			_definitions.erase(id)
			continue
		var local_case := original.duplicate() as BountyDef
		local_case.locations.assign([CANAL_WAREHOUSE, SOUTH_STATION] if id == "luoyang_seal_thief" else [SOUTH_STATION, CANAL_WAREHOUSE])
		if id == "luoyang_case_robber":
			local_case.description = "窃走陈年案卷后向当事人索钱。卖药人见他拿着有朱封的包裹，在南郊旧官亭和漕渠货栈间来回躲藏。"
		_definitions[id] = local_case


func _pick_location_index(def: BountyDef, previous: int) -> int:
	var occupied: Dictionary = {}
	for other: BountyDef in _definitions.values():
		if other.bounty_id == def.bounty_id:
			continue
		var state := _state_for(other.bounty_id)
		if state.status == STATUS_ACTIVE:
			var location := _location_for(other, int(state.location_index))
			occupied[location.get("scene_id", &"")] = true
	for index in def.locations.size():
		if index != previous and not occupied.has(def.locations[index].scene_id):
			return index
	if previous >= 0 and not occupied.has(def.locations[previous].scene_id):
		return previous
	return super._pick_location_index(def, previous)
