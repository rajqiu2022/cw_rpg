extends RefCounted
## Lightweight projection of the authored world portals. Regenerate the catalog with
## scripts/generate_world_atlas_catalog.py when a west-world layout or preview changes.
const CATALOG := "res://config/world_atlas_catalog.json"
const TOWNS := preload("res://build/three_towns_world_20261029j_system01/town_registry.gd")
const TRAILS := preload("res://build/adventure_world_20261031f_system01/world_links.gd")

static var _profiles: Dictionary
static var _previews: Dictionary
static var _requests: Dictionary


static func profile(id: StringName) -> Dictionary:
	if _profiles.is_empty():
		var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
		if not catalog is Dictionary:
			return {}
		for key: String in catalog:
			var row: Dictionary = catalog[key]
			row.size = Vector2(row.size[0], row.size[1])
			for portal: Dictionary in row.portals:
				portal.pos = Vector2(portal.pos[0], portal.pos[1])
		_profiles = catalog
	return _profiles.get(String(id), {})


static func arrivals(id: StringName) -> Array[Dictionary]:
	var value := profile(id)
	var rows: Array[Dictionary] = []
	rows.assign(value.get("portals", []))
	if id in TOWNS.WORLDS:
		rows.append_array(TOWNS.portal_rows())
		for portal: Dictionary in TRAILS.portal_rows():
			portal.pos = Vector2(portal.world_foot) / TOWNS.WORLD_SIZE
			rows.append(portal)
	var by_target := {}
	for portal: Dictionary in rows:
		by_target[portal.target_scene] = portal
	rows.assign(by_target.values())
	return rows


static func anchor(world_id: StringName, field_id: StringName) -> Variant:
	if String(field_id).begins_with("linxi_south_"):
		field_id = &"linxi_village_scrollmap"
	if world_id in TOWNS.WORLDS:
		if field_id == SceneRouter.ZHUWEI_RIVERBANK:
			return TRAILS.gateway_position(field_id)
		for trail: Dictionary in TRAILS.portal_rows():
			if StringName(trail.target_scene) == field_id:
				return Vector2(trail.world_foot) / TOWNS.WORLD_SIZE
		if field_id in TOWNS.IDS:
			return Vector2(TOWNS.town(field_id).world_foot) / TOWNS.WORLD_SIZE
	var portal_id: StringName = SceneRouter.WORLD_MAP_REGION_PORTALS.get(field_id, &"")
	for portal: Dictionary in profile(world_id).get("portals", []):
		if (portal_id != &"" and portal.get("id", "") == String(portal_id)) or (portal_id == &"" and portal.get("target_scene", "") == String(field_id)):
			return portal.pos
	return null


static func request_preview(id: StringName) -> void:
	var path: String = profile(id).get("preview", "")
	if path.is_empty() or _requests.has(path) or _previews.has(path):
		return
	if ResourceLoader.exists(path, "Texture2D"):
		if ResourceLoader.load_threaded_request(path, "Texture2D", true) == OK:
			_requests[path] = true


static func preview(id: StringName) -> Texture2D:
	var path: String = profile(id).get("preview", "")
	if _previews.has(path):
		return _previews[path]
	if _requests.has(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
		var art := ResourceLoader.load_threaded_get(path) as Texture2D
		_requests.erase(path)
		if art != null:
			_previews[path] = art
		return art
	return null


static func preview_pending(id: StringName) -> bool:
	var path: String = profile(id).get("preview", "")
	return _requests.has(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS
