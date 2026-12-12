extends SceneTree

## Offline triage. Never enters a map, writes a save, or changes production art.
## "adult equivalents" use a 144-pixel local comparison ruler, not a live capture.
const ADULT_PX := 144.0
const BUILDING := "house|dwelling|residence|courtyard|mansion|office|warehouse|smithy|temple|monastery|pagoda|pavilion|shrine|shopfront|storefront|inn|hall|cottage"
const SMALL := "stall|shed|bench|shutter|banner|sign|table|jar|floor|column|pillar|fence|balcony|stairs|stair|window|cage|rubble|interior|desk|shelf|paving|mat_|lattice|step|foundation|shadow|frame|collision|chair|rail"
var building_pattern: RegEx
var small_pattern: RegEx
var alias_pattern: RegEx
var cache: Dictionary = {}
var rows: Array[Dictionary] = []
var coverage: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(2)
		return
	var target := String(args[0])
	building_pattern = RegEx.create_from_string(BUILDING)
	small_pattern = RegEx.create_from_string(SMALL)
	alias_pattern = RegEx.create_from_string('(?m)^scene_id = &?"([^"]+)"')
	var router := root.get_node("SceneRouter")
	var towns := load("res://build/three_towns_world_20261029j_system01/town_registry.gd") as GDScript
	var three := load("res://build/three_settlements_20261030e_system01/settlement_registry.gd") as GDScript
	var jinling := load("res://build/jinling_city_20261029_system01/city_author.gd") as GDScript
	var bianzhou := load("res://build/bianzhou_city_20261028_system01/city_author.gd") as GDScript
	var region := load("res://build/luoyang_regions_20261027d_source01/region_entry.gd") as GDScript
	var ids: Dictionary = {}
	collect_ids("res://data/scenes", router, ids)
	for id in region.SCENE_RESOURCES:
		ids[id] = true
	for id in towns.IDS + three.AUTHORS.keys():
		ids[String(id)] = true
	var keys := ids.keys()
	keys.sort()
	for key in keys:
		var id := StringName(key)
		if key.begins_with("world_map_") or key == "east_mainland_overworld":
			coverage.append({"id": key, "method": "world_excluded", "count": 0})
			continue
		var before := rows.size()
		var method := ""
		var origin := ""
		var label := ""
		if towns.IDS.has(id):
			var town: Dictionary = towns.town(id)
			origin = town.get("scene", "")
			label = town.get("label", "")
			method = "native_scene_static"
			if not origin.is_empty() and ResourceLoader.exists(origin):
				var packed := load(origin) as PackedScene
				if packed != null:
					var node := packed.instantiate()
					inspect_native(node, id, origin, Transform2D.IDENTITY, true)
					node.free()
		elif three.AUTHORS.has(id) or id in [jinling.ID, bianzhou.ID]:
			var author: GDScript = jinling if id == jinling.ID else (bianzhou if id == bianzhou.ID else three.author(id))
			origin = author.resource_path
			method = "native_author"
			var specs: Array[Dictionary] = author.building_specs()
			if id == bianzhou.ID:
				specs.append_array(bianzhou.neighborhood_buildings())
			for spec in specs:
				var authored := spec.duplicate()
				authored["scale"] = float(spec.get("native_scale", 1.0))
				record(authored, id, origin, ADULT_PX, Vector2(spec.get("foot", Vector2.ZERO)))
		else:
			origin = router.field_scene_resource_path(id)
			var scene: SceneScript = router._load_field_scene_def(id)
			if scene == null:
				method = "resolution_failed"
			elif scene.is_walkable:
				label = scene.display_name
				var objects: Array = scene.map_layout.visual_objects if scene.map_layout != null else scene.scene_objects
				method = "modular"
				if not scene.background_path.is_empty() or scene.streamed_background != null or region.SCENE_RESOURCES.has(key):
					method = "modular_plus_background_or_generated"
				for object: Dictionary in objects:
					record(object, id, origin, ADULT_PX * scene.player_visual_scale, object.get("pos", Vector2.ZERO))
			else:
				method = "nonwalkable"
		coverage.append({"id": key, "label": label, "path": origin, "method": method, "count": rows.size() - before})
	var output := FileAccess.open(target, FileAccess.WRITE)
	if output == null:
		quit(3)
		return
	output.store_string(JSON.stringify({"scenes": coverage, "buildings": rows}, "\t"))
	output.close()
	print("BUILDING_SCALE_SCAN scenes=", coverage.size(), " measurable_rows=", rows.size(), " textures=", cache.size())
	quit()

func collect_ids(dir: String, router: Node, ids: Dictionary) -> void:
	for file in DirAccess.get_files_at(dir):
		if not file.ends_with(".tres"):
			continue
		var path := dir.path_join(file)
		var match_id := alias_pattern.search(FileAccess.get_file_as_string(path))
		if match_id == null:
			continue
		var key := match_id.get_string(1)
		if router.field_scene_resource_path(StringName(key)) == path:
			ids[key] = true
	for folder in DirAccess.get_directories_at(dir):
		if not folder.begins_with("."):
			collect_ids(dir.path_join(folder), router, ids)

func inspect_native(node: Node, id: StringName, origin: String, basis: Transform2D, visible_parent: bool) -> void:
	var inherited := basis
	var rendered := visible_parent
	if node is Node2D:
		inherited = basis * node.transform
		rendered = rendered and node.visible
	if rendered and node is Sprite2D and node.texture != null:
		var spec := {"id": String(node.get_parent().name) + "/" + String(node.name), "texture": node.texture.resource_path,
			"scale": inherited.get_scale().abs()}
		if node.region_enabled:
			spec["source_region_px"] = [node.region_rect.position.x, node.region_rect.position.y, node.region_rect.size.x, node.region_rect.size.y]
		record(spec, id, origin, ADULT_PX, inherited.origin)
	for child in node.get_children():
		inspect_native(child, id, origin, inherited, rendered)

func record(spec: Dictionary, id: StringName, origin: String, adult: float, location: Vector2) -> void:
	var key := String(spec.get("id", ""))
	var path := String(spec.get("texture", ""))
	var name_key := (key + " " + path.get_file()).to_lower()
	var classification := "building"
	if building_pattern.search(name_key) == null:
		if path.get_base_dir().get_file() != "building" and not ("gate" in name_key or "granary" in name_key):
			return
		classification = "gate_or_untyped"
	if small_pattern.search(name_key) != null:
		classification = "small_or_component"
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var region_spec: Array = spec.get("source_region_px", [])
	var cache_key := path + ":" + str(region_spec)
	if not cache.has(cache_key):
		var texture := load(path) as Texture2D
		if texture == null:
			return
		var image := texture.get_image()
		if image == null or image.is_empty():
			return
		if image.is_compressed() and image.decompress() != OK:
			return
		if region_spec.size() == 4:
			var bounds := Rect2i(int(region_spec[0]), int(region_spec[1]), int(region_spec[2]), int(region_spec[3]))
			if not bounds.has_area():
				return
			image = image.get_region(bounds)
		cache[cache_key] = [Vector2(image.get_size()), Vector2(image.get_used_rect().size)]
	var dimensions: Array = cache[cache_key]
	var value: Variant = spec.get("scale", Vector2.ONE)
	var factor := Vector2(float(value), float(value)) if value is float or value is int else Vector2(value)
	if spec.get("render_size_px") is Vector2:
		factor = spec.render_size_px / dimensions[0]
	var extent: Vector2 = dimensions[1] * factor.abs()
	if extent.y <= 0.0:
		return
	rows.append({"scene": String(id), "id": key, "texture": path, "origin": origin, "classification": classification,
		"width": snappedf(extent.x, 0.1), "height": snappedf(extent.y, 0.1),
		"adult_ruler": adult, "ratio": snappedf(extent.y / adult, 0.01),
		"x": location.x, "y": location.y, "usage": spec.get("usage", ""), "conditional": spec.has("require_flag") or spec.has("hide_flag")})
