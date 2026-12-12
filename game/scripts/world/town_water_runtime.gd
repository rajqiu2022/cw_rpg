extends Node
## Only the named water surfaces in the published local maps receive a material.
## Buildings, bridge decks, painted bank overlays and map projections have their own nodes.

const SURFACE := preload("res://shaders/town_water.gdshader")
const DETAIL := preload("res://art/maps/jinling_city_20261029/river_water_v1.png")
const BED := preload("res://art/modules/miao_town_20261029f/water.png")
const PAINTED := {
	"res://art/modules/luoyang_estate_garden_20261029q/lotus_pond_v1.png": 0,
	"res://art/modules/jinling_reed_marsh_20261108/reed_pool_v1.png": 1,
	"res://art/backgrounds/bg_zhuwei_riverbank_20261116.png": 2,
	"res://art/modules/miao_recompose_20261029g/waterfall.png": 3,
}
# Shallows, deep water, shore width (world pixels), current (pixels/s), wave spacing (pixels).
const PROFILES := {
	&"underground": [Color("#526968"), Color("#18343c"), 56.0, 22.0, 24.0],
	&"creek": [Color("#93aa88"), Color("#3c7369"), 125.0, 31.0, 27.0],
	&"canal": [Color("#879780"), Color("#476b64"), 105.0, 14.0, 45.0],
	&"river": [Color("#aba58a"), Color("#476776"), 210.0, 37.0, 62.0],
	&"sea": [Color("#78afa3"), Color("#294f70"), 315.0, 27.0, 115.0],
	&"pool": [Color("#96afa0"), Color("#4b7879"), 105.0, 6.0, 36.0],
	&"brine": [Color("#b7bb92"), Color("#869e83"), 70.0, 3.0, 48.0],
}
const LOCAL := {
	&"JinlingPaving_canal_water": [&"openworld_jinling_city", &"canal", Vector2.RIGHT],
	&"JinlingPaving_river": [&"openworld_xiangzhou_city", &"river", Vector2.RIGHT],
	&"JinlingPaving_curved_river": [&"openworld_qinghe_town", &"creek", Vector2.RIGHT],
	&"Creek": [&"openworld_lanxi_zhai", &"creek", Vector2.DOWN],
	&"MoonPool": [&"ch2_s4_lingyue_gate", &"pool", Vector2.DOWN],
	&"APGardenSameCaptureRiver25h": [&"luoyang_riverside_garden_20261022ap", &"pool", Vector2.RIGHT],
	&"APGardenSameCaptureWater": [&"luoyang_riverside_garden_20261022ap", &"pool", Vector2.RIGHT],
}

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(node: Node) -> void:
	if node is Polygon2D:
		if LOCAL.has(node.name):
			var row: Array = LOCAL[node.name]
			if SceneRouter.get_current_field_id() == row[0]:
				var bank: PackedVector2Array = node.polygon
				if node.name in [&"JinlingPaving_canal_water", &"JinlingPaving_river"]:
					# The bank caps, stone faces and wet shoulders cover part of
					# this backing rectangle on both cities' shared quay.
					bank = bank.duplicate()
					for i in bank.size(): bank[i].y += 104.0 if i < 2 else -88.0
				apply_surface(node, row[1], [bank], row[2])
		elif node.name == &"Water":
			var id := SceneRouter.get_current_field_id()
			if id in [&"openworld_bailu_ferry", &"openworld_east_sea_port"]:
				# These two meshes cover the map east of a single waterfront.
				var points: PackedVector2Array = node.polygon
				apply_surface(node, &"river" if id == &"openworld_bailu_ferry" else &"sea",
					[PackedVector2Array([points[0], points[-1]])], Vector2.DOWN)
	elif node is Sprite2D and node.name == &"SceneObject_walkable_terrain":
		_add_layout_terrain(node)
	elif node is Sprite2D and node.name == &"HarbourSameCaptureWaterPatch":
		_add_docks_current.call_deferred(node)
	elif node is Sprite2D and node.texture != null and PAINTED.has(node.texture.resource_path):
		var reflection := ShaderMaterial.new()
		reflection.shader = preload("res://shaders/painted_water.gdshader")
		reflection.set_shader_parameter("water_body", PAINTED[node.texture.resource_path])
		node.material = reflection

func _add_layout_terrain(tile: Sprite2D) -> void:
	var field := tile.get_parent()
	while field != null and not field.has_method("get_field_loading_state"):
		field = field.get_parent()
	if field == null: return
	var scene := field.get("_current_scene") as SceneScript
	if scene == null or scene.map_layout == null: return
	var extent: Vector2 = field.get("_world_size")
	preload("res://scripts/world/walkable_terrain.gd").install(tile, scene.map_layout, extent)
	for course: Dictionary in scene.map_layout.get_meta("watercourses", []):
		var water := Polygon2D.new()
		water.name = course.id
		var transform := Transform2D.IDENTITY.scaled(extent)
		var perimeter := PackedVector2Array()
		var banks: Array[PackedVector2Array] = []
		for bank: PackedVector2Array in course.banks:
			var points := transform * bank
			perimeter.append_array(points)
			for i in range(1, points.size()):
				banks.append(PackedVector2Array([points[i-1], points[i]]))
		perimeter.append_array(transform * PackedVector2Array(course.boundary))
		water.polygon = perimeter
		water.z_index = -970
		apply_surface(water, course.type, banks, course.direction)
		# The field owns and frees the terrain sprite on every rebuild.
		# Cancel its art-space transform so the mesh uses the same map coordinates as the doors.
		water.transform = tile.transform.affine_inverse()
		water.z_as_relative = false
		tile.add_child(water)

func _add_docks_current(patch: Sprite2D) -> void:
	if not is_instance_valid(patch) or not patch.is_inside_tree(): return
	# The floor capture includes the whole quay. Its 200x280 repair sprite alone
	# is not the water boundary. Keep the pilings and baked shadows visible.
	var water := Polygon2D.new()
	water.name = "CanalCurrent"
	water.position = -patch.position
	water.polygon = PackedVector2Array([Vector2(2232, 0), Vector2(3072, 0),
		Vector2(3072, 2048), Vector2(2232, 2048)])
	water.self_modulate.a = 0.74
	apply_surface(water, &"canal", [PackedVector2Array([water.polygon[0], water.polygon[3]])], Vector2.DOWN)
	patch.add_child(water)
	patch.move_child(water, 0)

func apply_surface(surface: Polygon2D, kind: StringName, banks: Array[PackedVector2Array], downstream: Vector2) -> void:
	var bounds := Rect2(surface.polygon[0], Vector2.ZERO)
	for p in surface.polygon: bounds = bounds.expand(p)
	var profile: Array = PROFILES[kind]
	var shore_width: float = profile[2]
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	material.set_shader_parameter("detail", DETAIL)
	material.set_shader_parameter("bed_detail", BED)
	material.set_shader_parameter("bank_data", _bank_map(bounds, banks, downstream, shore_width, kind))
	material.set_shader_parameter("bounds_px", Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))
	material.set_shader_parameter("shallow", profile[0])
	material.set_shader_parameter("deep", profile[1])
	material.set_shader_parameter("speed", profile[3])
	material.set_shader_parameter("spacing", profile[4])
	material.set_shader_parameter("tidal", kind == &"sea")
	material.set_shader_parameter("sheltered", kind in [&"pool", &"brine"])
	surface.material = material

# A small field in local map coordinates records distance and tangent to the
# nearest authored bank. Sampling it costs one texture read per visible pixel.
func _bank_map(bounds: Rect2, banks: Array[PackedVector2Array], downstream: Vector2, width: float, kind: StringName) -> ImageTexture:
	var grid := Vector2i((bounds.size / 36.0).ceil()).clamp(Vector2i(4, 4), Vector2i(160, 160))
	var image := Image.create_empty(grid.x, grid.y, false, Image.FORMAT_RGBA8)
	var starts := PackedVector2Array()
	var ends := PackedVector2Array()
	for bank in banks:
		for i in (1 if bank.size() == 2 else bank.size()):
			var a := bank[i]
			var b := bank[(i + 1) % bank.size()]
			# End caps across a channel mark the map limit, not shallow riverbed.
			if bank.size() > 2 and kind in [&"river", &"creek", &"canal"] and is_equal_approx(a.dot(downstream), b.dot(downstream)):
				var t := a.dot(downstream)
				if is_equal_approx(t, bounds.position.dot(downstream)) or is_equal_approx(t, bounds.end.dot(downstream)): continue
			if a != b:
				starts.append(a)
				ends.append(b)
	for y in grid.y:
		for x in grid.x:
			var p := bounds.position + (Vector2(x, y) + Vector2(0.5, 0.5)) / Vector2(grid) * bounds.size
			var best := INF
			var tangent := downstream
			var shoreward := downstream.orthogonal()
			for i in starts.size():
				var nearest := Geometry2D.get_closest_point_to_segment(p, starts[i], ends[i])
				var distance := nearest.distance_squared_to(p)
				if distance < best:
					best = distance
					tangent = starts[i].direction_to(ends[i])
					if tangent.dot(downstream) < 0.0: tangent = -tangent
					shoreward = p.direction_to(nearest)
			var flow := downstream.lerp(tangent, 0.8).normalized()
			if kind == &"sea": flow = shoreward
			image.set_pixel(x, y, Color(clampf(sqrt(best) / width, 0, 1), flow.x * 0.5 + 0.5, flow.y * 0.5 + 0.5))
	return ImageTexture.create_from_image(image)
