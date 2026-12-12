extends RefCounted

static func on_layer_added(layer: Node) -> void:
	if layer.name != &"RegionVisuals" or not layer is Node2D:
		return
	var field := layer.get_parent().get_parent()
	if not field.has_method("region_physical_scene") or field.region_physical_scene().scene_id != &"luoyang_civic_market_region_27d":
		return
	# Install before the city takes its one-shot minimap image of the static ground.
	layer.ready.connect(install.bind(layer, field.get("_world_size")), CONNECT_ONE_SHOT)

static func install(layer: Node2D, extent: Vector2) -> void:
	var floor := Polygon2D.new()
	floor.name = "SouthMarketPaving"
	floor.polygon = PackedVector2Array([Vector2(0, 2236), Vector2(extent.x, 2236), extent, Vector2(0, extent.y)])
	floor.z_index = -975
	var paving := ShaderMaterial.new()
	paving.shader = preload("res://shaders/south_market_paving.gdshader")
	paving.set_shader_parameter("setts", preload("res://art/modules/luoyang_moat_v1/cobblestone_floor_08_diff_1k.jpg"))
	paving.set_shader_parameter("flags", preload("res://art/modules/ancient_temple_assembled_20261016/courtyard_floor_v1.png"))
	paving.set_shader_parameter("earth", preload("res://art/external/polyhaven/world_terrain_v14_sixth/brown_mud_03/brown_mud_03_diff_2k.jpg"))
	floor.material = paving
	layer.add_child(floor)
