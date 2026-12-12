extends Node

## JSON 存档管理（M7）。
## - 5 个槽位：0..4
## - 仅存领域数据（数值、id），不存 Node/Resource 实例
## - 提供槽位元数据读取，供主菜单展示

const SAVE_DIR := "user://"
const SLOT_COUNT := 5
const SAVE_VERSION := 14

var active_slot: int = 0
var _elapsed_game_seconds := 0.0
var _play_time_partial := false


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path not in ["res://scenes/main_menu.tscn", "res://scenes/loading_bootstrap.tscn"] and SceneRouter.get_current_field_id() != &"":
		_elapsed_game_seconds += delta


func reset_play_time() -> void:
	_elapsed_game_seconds = 0.0
	_play_time_partial = false


func clamp_slot(slot: int) -> int:
	return clamp(slot, 0, SLOT_COUNT - 1)


func slot_path(slot: int) -> String:
	return "%ssave_%d.json" % [SAVE_DIR, clamp_slot(slot)]


func slot_backup_path(slot: int) -> String:
	return "%ssave_%d.json.bak" % [SAVE_DIR, clamp_slot(slot)]


func has_save(slot: int) -> bool:
	if slot < 0 or slot >= SLOT_COUNT:
		return false
	return FileAccess.file_exists(slot_path(slot)) or FileAccess.file_exists(slot_backup_path(slot))


func save_to_slot(slot: int) -> bool:
	slot = clamp_slot(slot)
	active_slot = slot
	var exploration_script := preload("res://scripts/ui/minimap_exploration.gd")
	exploration_script.flush_all_dirty()
	var data := {
		"version": SAVE_VERSION,
		"slot": slot,
		"timestamp": Time.get_unix_time_from_system(),
		"timestamp_offset_minutes": _local_offset_minutes(),
		"play_time_seconds": floori(_elapsed_game_seconds),
		"play_time_partial": _play_time_partial,
		"chapter": GameState.current_chapter,
		"player_faction": String(GameState.player_faction),
		"skill_mastery": GameState.skill_mastery,
		"pending_skill_unlocks": GameState.pending_skill_unlocks.map(func(skill_id: StringName) -> String: return String(skill_id)),
		"training_points_total": GameState.training_points_total,
		"training_points_available": GameState.training_points_available,
		"reputation": GameState.reputation,
		"sparring_records": GameState.get_sparring_records_save_data(),
		"gold": GameState.gold,
		"flags": GameState.flags,
		"player": _serialize_stats(GameState.player),
		"party": GameState.party.map(func(member: CharacterStats) -> Dictionary: return _serialize_stats(member)),
		"inventory": Inventory.to_dict(),
		"quests": QuestManager.to_dict(),
		"bounties": BountyManager.to_dict(),
		"investigation": InvestigationState.to_dict(),
		"weather": WeatherManager.to_dict(),
		"current_field": String(SceneRouter.get_current_field_id()),
		"navigation": SceneRouter.get_navigation_state(),
		"audio_volumes": AudioManager.get_volumes(),
	}
	var payload := JSON.stringify(data, "  ")
	var ok := _write_slot_atomic(slot, payload)
	if ok:
		var steam_node := get_node_or_null("/root/SteamAchievements")
		if steam_node != null and steam_node.has_method("sync_save_to_cloud"):
			steam_node.call("sync_save_to_cloud", slot, payload)
	return ok


func sync_from_steam_cloud() -> int:
	## 启动时从 Steam Cloud 拉取全部槽位，仅当本地无档或云端时间戳更新时原子写入本地，避免覆盖更新的本地进度。
	var steam_node := get_node_or_null("/root/SteamAchievements")
	if steam_node == null or not steam_node.has_method("pull_save_from_cloud"):
		return 0
	var updated := 0
	for slot in range(SLOT_COUNT):
		var cloud_text := String(steam_node.call("pull_save_from_cloud", slot))
		if cloud_text.is_empty():
			continue
		var parsed: Variant = JSON.parse_string(cloud_text)
		if not (parsed is Dictionary):
			continue
		var cloud_dict: Dictionary = parsed
		var cloud_ts := int(cloud_dict.get("timestamp", 0))
		var local_ts := -1
		if has_save(slot):
			var local_data := _read_slot_data(slot)
			if not local_data.is_empty():
				local_ts = int(local_data.get("timestamp", 0))
		if local_ts < 0 or cloud_ts > local_ts:
			if _write_slot_atomic(slot, cloud_text):
				updated += 1
	return updated


func load_from_slot(slot: int, world_map_upgrade_target: StringName = &"") -> bool:
	# Candidate QA explicitly opts in. After canonical v14 activation, normal
	# menu loads automatically migrate navigation; save schema stays version 14.
	slot = clamp_slot(slot)
	if not has_save(slot):
		return false
	var data := _read_slot_data(slot)
	if data.is_empty():
		return false
	return _apply_slot_data(slot, world_map_upgrade_target, data)


func load_from_menu(slot: int) -> bool:
	slot = clamp_slot(slot)
	var data := _read_slot_data(slot)
	if data.is_empty(): return false
	var navigation: Variant = data.get("navigation", {})
	var feet = await SceneRouter.prepare_menu_save_feet(navigation if navigation is Dictionary else {})
	if feet == null: return false
	return _apply_slot_data(slot, &"", data, feet)


func _apply_slot_data(slot: int, world_map_upgrade_target: StringName, data: Dictionary, feet = null) -> bool:
	var saved_field := _saved_field_id(data)
	var raw_navigation: Variant = data.get("navigation", {})
	var saved_navigation: Dictionary = raw_navigation.duplicate(true) if raw_navigation is Dictionary else {}
	if String(saved_navigation.get("current_field", "")).is_empty():
		saved_navigation.current_field = String(saved_field)
	var selected_world: StringName = world_map_upgrade_target if world_map_upgrade_target != &"" else SceneRouter.WORLD_MAP_SCENE
	if not SceneRouter.navigation_coordinate_version_supported(saved_navigation, selected_world, feet): return false
	var prepared_v15_navigation: Dictionary = {}
	var v15_target: StringName = world_map_upgrade_target if world_map_upgrade_target in [SceneRouter.WORLD_MAP_V15_SCENE,SceneRouter.WORLD_MAP_V16_SCENE] else SceneRouter.WORLD_MAP_SCENE
	if world_map_upgrade_target in [SceneRouter.WORLD_MAP_V15_SCENE,SceneRouter.WORLD_MAP_V16_SCENE] or (world_map_upgrade_target == &"" and SceneRouter.WORLD_NATIVE.formal_version() in [15,16]):
		prepared_v15_navigation = SceneRouter.prepare_v15_navigation(saved_navigation, saved_field, v15_target)
		if prepared_v15_navigation.is_empty(): return false

	active_slot = slot
	var saved_play_time := _saved_play_time(data)
	_elapsed_game_seconds = float(maxi(0, saved_play_time))
	_play_time_partial = saved_play_time < 0 or data.get("play_time_partial", false) == true
	GameState.current_chapter = int(data.get("chapter", 1))
	GameState.player_faction = StringName(data.get("player_faction", GameState.flags.get("player_faction", "")))
	GameState.skill_mastery = data.get("skill_mastery", {})
	GameState.pending_skill_unlocks.clear()
	for skill_id: Variant in data.get("pending_skill_unlocks", []):
		GameState.pending_skill_unlocks.append(StringName(skill_id))
	GameState.training_points_total = maxi(0, int(data.get("training_points_total", 0)))
	GameState.training_points_available = clampi(int(data.get("training_points_available", GameState.training_points_total)), 0, GameState.training_points_total)
	GameState.reputation = maxi(0, int(data.get("reputation", 0)))
	GameState.restore_sparring_records(data.get("sparring_records", {}))
	GameState.gold = int(data.get("gold", 0))
	GameState.flags = data.get("flags", {})
	var saved_version := int(data.get("version", 0))
	_apply_stats(GameState.player, data.get("player", {}), saved_version)
	var saved_party: Array = data.get("party", [])
	GameState.restore_party(saved_party)
	for raw_member: Variant in saved_party:
		if raw_member is Dictionary:
			var member_id := StringName((raw_member as Dictionary).get("character_id", ""))
			var member := GameState.get_party_member(member_id)
			if member != null:
				_apply_stats(member, raw_member, saved_version)
	GameState.reconcile_progression_rewards()
	GameState.reconcile_equipped_internal_arts()
	GameState.call_deferred("_reconcile_pending_skills")
	Inventory.from_dict(data.get("inventory", {}))
	QuestManager.from_dict(data.get("quests", {}))
	GameState.reconcile_recruited_loadouts()
	BountyManager.from_dict(data.get("bounties", {}))
	var investigation_data: Variant = data.get("investigation", {})
	InvestigationState.from_dict(investigation_data if investigation_data is Dictionary else {})
	var weather_data: Variant = data.get("weather", {})
	WeatherManager.from_dict(weather_data if weather_data is Dictionary else {})
	if not prepared_v15_navigation.is_empty():
		SceneRouter.commit_v15_navigation(prepared_v15_navigation)
	else:
		SceneRouter.restore_navigation_state(
			saved_navigation,
			saved_field,
			world_map_upgrade_target
		)
	AudioManager.set_volumes(data.get("audio_volumes", {}))
	GameState.emit_signal("player_changed")
	GameState.emit_signal("party_changed")
	GameState.emit_signal("gold_changed", GameState.gold)
	EventBus.training_points_changed.emit(GameState.training_points_total, GameState.training_points_available)
	EventBus.reputation_changed.emit(GameState.reputation, GameState.get_reputation_title())
	return true


func get_save_field_id(slot: int, world_map_upgrade_target: StringName = &"") -> StringName:
	## 仅查看存档应返回哪个场景，不应用整个存档。
	var data := _read_slot_data(slot)
	if data.is_empty():
		return &""
	var saved_field := _saved_field_id(data)
	if world_map_upgrade_target in [SceneRouter.WORLD_MAP_V15_SCENE,SceneRouter.WORLD_MAP_V16_SCENE] and SceneRouter.is_world_map_scene(saved_field):
		return world_map_upgrade_target
	if world_map_upgrade_target == &"" and SceneRouter.WORLD_NATIVE.formal_version() in [15,16] and SceneRouter.is_world_map_scene(saved_field):
		return SceneRouter.WORLD_MAP_SCENE
	if world_map_upgrade_target == SceneRouter.WORLD_MAP_V14_SCENE and SceneRouter.is_world_map_scene(saved_field):
		return SceneRouter.WORLD_MAP_V14_SCENE
	if world_map_upgrade_target == &"" and SceneRouter.WORLD_V14.formal_version() == 14 and SceneRouter.is_world_map_scene(saved_field):
		return SceneRouter.WORLD_MAP_SCENE
	if world_map_upgrade_target == SceneRouter.WORLD_MAP_STAGING_SCENE and saved_field == SceneRouter.WORLD_MAP_SCENE:
		return SceneRouter.WORLD_MAP_STAGING_SCENE
	return saved_field


func _saved_field_id(data: Dictionary) -> StringName:
	var scene_id := StringName(data.get("current_field", SceneRouter.START_FIELD_SCENE))
	# The prototype rescue moved to chapter two. The expanded chapter one
	# reused the forest ID before v11. Its quests identify transitional saves.
	if scene_id == &"ch1_s3_zhuwei_forest" and int(data.get("version", 0)) < 11:
		var quests: Variant = data.get("quests", {})
		var expanded_forest: bool = quests is Dictionary and (
			quests.has("q_ch1_main_village_inquiry")
			or quests.has("q_ch1_main_zhuwei_wilds")
			or quests.has("q_ch1_main_west_ruin_trace")
		)
		if not expanded_forest:
			scene_id = &"ch2_s3_forest_ambush"
	return migrate_field_id(scene_id, int(data.get("chapter", 1)))


func migrate_field_id(scene_id: StringName, saved_chapter: int = -1) -> StringName:
	# This declared private World must never fall back to a chapter entry.
	if scene_id != &"" and ResourceLoader.exists(SceneRouter.field_scene_resource_path(scene_id)):
		return scene_id
	if scene_id == SceneRouter.WORLD_MAP_V16_SCENE:
		return &""
	var chapter: int = clampi(saved_chapter if saved_chapter > 0 else GameState.current_chapter, 1, 8)
	var entry: StringName = SceneRouter.get_chapter_entry(chapter)
	return entry if entry != &"" else SceneRouter.START_FIELD_SCENE


func get_slot_meta(slot: int) -> Dictionary:
	var data := _read_slot_data(slot)
	if data.is_empty():
		return {
			"exists": false,
			"slot": clamp_slot(slot),
		}
	var quest_states: Variant = data.get("quests", {})
	var progress := QuestManager.get_saved_main_progress(quest_states) if quest_states is Dictionary else {}
	if progress.is_empty():
		var field_id := String(data.get("current_field", ""))
		var field_path := "res://data/scenes/%s.tres" % field_id
		if not field_id.is_empty() and ResourceLoader.exists(field_path):
			var field := load(field_path) as SceneScript
			if field != null and not field.display_name.is_empty():
				progress.description = "存档地点 · " + field.display_name
	return {
		"exists": true,
		"slot": clamp_slot(slot),
		"version": int(data.get("version", 0)),
		"timestamp": int(data.get("timestamp", 0)),
		"timestamp_offset_minutes": data.get("timestamp_offset_minutes"),
		"play_time_seconds": _saved_play_time(data),
		"play_time_partial": data.get("play_time_partial", false) == true,
		"chapter": int(data.get("chapter", 1)),
		"gold": int(data.get("gold", 0)),
		"reputation": int(data.get("reputation", 0)),
		"field": String(data.get("current_field", "")),
		"main_progress": progress,
	}


func format_timestamp(ts: int, offset_minutes: Variant = null) -> String:
	if ts <= 0:
		return "--"
	# New saves carry the local offset at the moment of saving. Legacy files
	# only store UTC and use the system's current local offset.
	var bias := int(offset_minutes) if (offset_minutes is int or offset_minutes is float) and absf(offset_minutes) <= 14 * 60 else _local_offset_minutes()
	var d := Time.get_datetime_dict_from_unix_time(ts + bias * 60)
	return "%04d-%02d-%02d %02d:%02d" % [
		int(d.get("year", 0)),
		int(d.get("month", 0)),
		int(d.get("day", 0)),
		int(d.get("hour", 0)),
		int(d.get("minute", 0)),
	]


func _local_offset_minutes() -> int:
	var local_calendar := Time.get_datetime_dict_from_system()
	var local_as_utc := Time.get_unix_time_from_datetime_dict(local_calendar)
	return roundi((local_as_utc - Time.get_unix_time_from_system()) / 60.0)


func _saved_play_time(data: Dictionary) -> int:
	var recorded: Variant = data.get("play_time_seconds")
	return int(recorded) if (recorded is int or recorded is float) and recorded >= 0 else -1


func format_play_time(seconds: int, partial: bool = false) -> String:
	if seconds < 0:
		return "未记录"
	@warning_ignore("integer_division")
	var duration := "%02d:%02d:%02d" % [seconds / 3600, seconds / 60 % 60, seconds % 60]
	return duration + "（升级后）" if partial else duration


func _read_slot_data(slot: int) -> Dictionary:
	slot = clamp_slot(slot)
	if not has_save(slot):
		return {}
	var parsed := _read_json_file(slot_path(slot))
	if not parsed.is_empty():
		return parsed
	parsed = _read_json_file(slot_backup_path(slot))
	if not parsed.is_empty():
		push_warning("[SaveManager] recovered slot=%d from backup" % slot)
	return parsed


func _read_json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var raw := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("[SaveManager] save file corrupted: %s" % path)
		return {}
	return parsed


func _write_slot_atomic(slot: int, payload: String) -> bool:
	var final_path := slot_path(slot)
	var backup_path := slot_backup_path(slot)
	var temp_path := "%s.tmp" % final_path
	var f := FileAccess.open(temp_path, FileAccess.WRITE)
	if f == null:
		push_error("[SaveManager] open temp file for write failed slot=%d" % slot)
		return false
	f.store_string(payload)
	f.flush()
	f.close()

	var final_abs := ProjectSettings.globalize_path(final_path)
	var backup_abs := ProjectSettings.globalize_path(backup_path)
	var temp_abs := ProjectSettings.globalize_path(temp_path)
	if FileAccess.file_exists(backup_path):
		DirAccess.remove_absolute(backup_abs)
	if FileAccess.file_exists(final_path):
		var backup_err := DirAccess.rename_absolute(final_abs, backup_abs)
		if backup_err != OK:
			push_warning("[SaveManager] could not rotate backup slot=%d error=%d" % [slot, backup_err])
	var commit_err := DirAccess.rename_absolute(temp_abs, final_abs)
	if commit_err == OK:
		return true

	# Some virtual filesystems cannot atomically rename. Preserve compatibility
	# with them by falling back to a direct write after the temp payload is safe.
	var fallback := FileAccess.open(final_path, FileAccess.WRITE)
	if fallback == null:
		push_error("[SaveManager] commit failed slot=%d error=%d" % [slot, commit_err])
		return false
	fallback.store_string(payload)
	fallback.flush()
	fallback.close()
	DirAccess.remove_absolute(temp_abs)
	return true


func _serialize_stats(s: CharacterStats) -> Dictionary:
	if s == null:
		return {}
	return {
		"character_id": s.character_id,
		"display_name": s.display_name,
		"portrait_path": s.portrait_path,
		"role_title": s.role_title,
		"origin": s.origin,
		"biography": s.biography,
		"weapon_specialty": String(s.weapon_specialty),
		"fixed_martial_arts": s.fixed_martial_arts,
		"equipped_internal_art": String(s.equipped_internal_art),
		"battle_actor_path": s.battle_actor_path,
		"battle_sprite_root": s.battle_sprite_root,
		"battle_sprite_prefix": s.battle_sprite_prefix,
		"battle_actor_scale": s.battle_actor_scale,
		"level": s.level,
		"exp": s.exp,
		"skills": s.skills.map(func(skill_id: StringName) -> String: return String(skill_id)),
		"hp": s.hp, "max_hp": s.max_hp,
		"mp": s.mp, "max_mp": s.max_mp,
		"permanent_resource_bonuses": s.permanent_resource_bonuses.duplicate(true),
		"attack": s.attack, "defense": s.defense, "speed": s.speed,
		"strength": s.strength,
		"agility": s.agility,
		"inner_power": s.inner_power,
		"insight": s.insight,
		"vitality": s.vitality,
		"inner_pool": s.inner_pool,
		"guard": s.guard,
	}


func _apply_stats(s: CharacterStats, d: Dictionary, saved_version: int = SAVE_VERSION) -> void:
	if s == null or d.is_empty():
		return
	s.level = int(d.get("level", s.level))
	s.display_name = String(d.get("display_name", s.display_name))
	s.portrait_path = String(d.get("portrait_path", s.portrait_path))
	s.equipped_internal_art = StringName(d.get("equipped_internal_art", ""))
	s.exp = int(d.get("exp", 0))
	if d.has("skills") and d.skills is Array:
		s.skills.clear()
		for skill_id in d.skills:
			s.skills.append(StringName(skill_id))
	s.max_hp = int(d.get("max_hp", s.max_hp))
	s.hp = int(d.get("hp", s.hp))
	s.max_mp = int(d.get("max_mp", s.max_mp))
	s.mp = int(d.get("mp", s.mp))
	s.attack = int(d.get("attack", s.attack))
	s.defense = int(d.get("defense", s.defense))
	s.speed = int(d.get("speed", s.speed))
	# Clear the previous slot's ledger even when this save predates the field.
	s.restore_permanent_resource_bonuses(d.get("permanent_resource_bonuses", {}))

	var has_core := d.has("strength") and d.has("agility") and d.has("inner_power") and d.has("insight") and d.has("vitality") and d.has("inner_pool") and d.has("guard")
	if has_core:
		s.strength = int(d.get("strength", s.strength))
		s.agility = int(d.get("agility", s.agility))
		s.inner_power = int(d.get("inner_power", s.inner_power))
		s.insight = int(d.get("insight", s.insight))
		s.vitality = int(d.get("vitality", s.vitality))
		s.inner_pool = int(d.get("inner_pool", s.inner_pool))
		s.guard = int(d.get("guard", s.guard))
		if saved_version <= 12 and not d.has("permanent_resource_bonuses"):
			s.preserve_legacy_saved_capacities(int(d.get("max_hp", 0)), int(d.get("max_mp", 0)))
		s.refresh_derived_stats(false)
	else:
		s.infer_core_attributes_from_legacy()
