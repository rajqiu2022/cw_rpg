extends "res://scripts/autoload/save_previews.gd"


func migrate_field_id(scene_id: StringName, saved_chapter: int = -1) -> StringName:
	if PlatformBridge.is_scene_allowed(String(scene_id)) and SceneRouter.REGION27D.enabled(SceneRouter, scene_id):
		var entry = SceneRouter.REGION27D.Entry
		var physical_scene: String = entry.ALIASES[String(scene_id)]
		if ResourceLoader.exists(entry.SCENE_RESOURCES[physical_scene]):
			return scene_id
	return super.migrate_field_id(scene_id, saved_chapter)


func load_from_menu(slot: int) -> bool:
	var data := _read_slot_data(clamp_slot(slot))
	if not _is_demo_slot(data):
		return false
	return await super.load_from_menu(slot)


func _apply_slot_data(slot: int, world_map_upgrade_target: StringName, data: Dictionary, feet = null) -> bool:
	return _is_demo_slot(data) and super._apply_slot_data(slot, world_map_upgrade_target, data, feet)


func _is_demo_slot(data: Dictionary) -> bool:
	return not data.is_empty() \
		and PlatformBridge.is_chapter_allowed(int(data.get("chapter", 1))) \
		and PlatformBridge.is_scene_allowed(String(data.get("current_field", SceneRouter.START_FIELD_SCENE))) \
		and PlatformBridge.is_scene_allowed(String(_saved_field_id(data)))
