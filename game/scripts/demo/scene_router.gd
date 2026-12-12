extends "res://scripts/autoload/scene_router.gd"

const RESCUE := preload("res://scripts/demo/luoyang_rescue.gd")
const RESCUE_LEADER := &"demo_luoyang_xue_head"
const RESCUE_GUARD := &"demo_luoyang_xue_guard"

var _demo_boundary_notice_at := -2000
var _rescue := RESCUE.new()


func _ready() -> void:
	_rescue.name = "LuoyangRescue"
	add_child(_rescue)


func _allows_field(scene_id: StringName) -> bool:
	if PlatformBridge.is_scene_allowed(String(scene_id)):
		return true
	_boundary_notice()
	return false


func _boundary_notice() -> void:
	var now := Time.get_ticks_msec()
	if now - _demo_boundary_notice_at >= 2000:
		_demo_boundary_notice_at = now
		EventBus.toast_requested.emit("这条路通往完整版。你仍可在试玩地图继续探索。")


func go_field(scene_id: StringName) -> void:
	if _allows_field(scene_id):
		super.go_field(scene_id)


func go_field_smart(scene_id: StringName, player_spawn: Variant = null, pending_action: String = "", spawn_version: int = -1, local_spawn_version: int = -1) -> bool:
	return _allows_field(scene_id) and super.go_field_smart(scene_id, player_spawn, pending_action, spawn_version, local_spawn_version)


func go_field_walkable(scene_id: StringName, player_spawn: Vector2 = Vector2(0.5, 0.8)) -> void:
	if _allows_field(scene_id):
		super.go_field_walkable(scene_id, player_spawn)


func go_field_from_portal(scene_id: StringName, authored_target_spawn: Variant = null, source_player_spawn: Variant = null, pending_action: String = "") -> void:
	if _allows_field(scene_id):
		super.go_field_from_portal(scene_id, authored_target_spawn, source_player_spawn, pending_action)


func go_from_region27d_portal(logical: String, door_id: String, target: String, uv: Vector2, legacy_uv: Vector2) -> bool:
	return _allows_field(StringName(target)) and super.go_from_region27d_portal(logical, door_id, target, uv, legacy_uv)


func go_chapter_end(chapter: int) -> void:
	if chapter == 1:
		super.go_chapter_end(chapter)


func go_chapter(chapter: int) -> bool:
	if PlatformBridge.is_chapter_allowed(chapter):
		return super.go_chapter(chapter)
	_boundary_notice()
	return false


func _action_dialog(dialog_id: String) -> void:
	if not PlatformBridge.is_dialog_allowed(dialog_id):
		_boundary_notice()
		return
	super._action_dialog(dialog_id)


func go_bounty_board(city_id: StringName) -> void:
	if city_id == &"luoyang":
		super.go_bounty_board(city_id)


func resolve_action(action: String) -> void:
	if action.begins_with("demo_rescue:"):
		_rescue.take_action(action.trim_prefix("demo_rescue:"))
		return
	if not PlatformBridge.is_action_allowed(action):
		_boundary_notice()
		return
	super.resolve_action(action)


func start_rescue_battle() -> void:
	if _current_field_id not in [RESCUE.MARKET, RESCUE.ESTATE] or not QuestManager.is_active(RESCUE.QUEST):
		return
	var enemies: Array[StringName] = [RESCUE_LEADER, RESCUE_GUARD, RESCUE_GUARD, RESCUE_GUARD, RESCUE_GUARD]
	_battle_payload = {
		"enemy_id": String(RESCUE_LEADER),
		"enemy_ids": enemies,
		"return_scene": _current_field_id,
		"battle_arena": _battle_arena_for_scene(_current_field_id),
		"battle_mode": RESCUE.MODE,
		"victory_action": "demo_rescue:liberate",
	}
	_transition_to(SCENE_BATTLE, &"battle_enter", {"title": "薛宅打手"})


func go_defeat() -> void:
	if _battle_payload.get("battle_mode") != RESCUE.MODE:
		super.go_defeat()
		return
	GameState.set_flag(RESCUE.DEFEATS, int(GameState.get_flag(RESCUE.DEFEATS, 0)) + 1)
	for member in GameState.get_battle_party():
		member.hp = maxi(member.hp, ceili(member.max_hp * 0.30))
	GameState.party_changed.emit()
	return_from_battle_payload(_battle_payload, "demo_rescue:mock")


func go_victory(reward_gold: int = 0, reward_exp: int = 0, party_exp_results: Array[Dictionary] = []) -> void:
	if _battle_payload.get("battle_mode") == RESCUE.MODE:
		GameState.set_flag(RESCUE.WON, true)
	super.go_victory(reward_gold, reward_exp, party_exp_results)
