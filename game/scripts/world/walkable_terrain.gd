extends RefCounted

## Paint the walking surface from the same polygons used by navigation.
## The small, filtered mask defines the verge. Detail comes from repeatable ground materials.
static func install(sprite: Sprite2D, layout: WalkableMapLayout, extent: Vector2) -> void:
	var size := Vector2i(256, maxi(1, roundi(256.0 * extent.y / extent.x)))
	var mask := Image.create_empty(size.x, size.y, false, Image.FORMAT_L8)
	for polygon: PackedVector2Array in layout.walkable_regions:
		var poly := Transform2D.IDENTITY.scaled(Vector2(size)) * polygon
		var bounds := Rect2(poly[0], Vector2.ZERO)
		for point in poly:
			bounds = bounds.expand(point)
		for y in range(maxi(0, floori(bounds.position.y)), mini(size.y, ceili(bounds.end.y))):
			for x in range(maxi(0, floori(bounds.position.x)), mini(size.x, ceili(bounds.end.x))):
				if Geometry2D.is_point_in_polygon(Vector2(x + .5, y + .5), poly):
					mask.set_pixel(x, y, Color.WHITE)
	mask.generate_mipmaps()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/walkable_terrain.gdshader")
	material.set_shader_parameter("path_mask", ImageTexture.create_from_image(mask))
	material.set_shader_parameter("underground", layout.get_meta("terrain") == "cave")
	material.set_shader_parameter("cave_edge_fade", bool(layout.get_meta("cave_edge_fade", false)))
	material.set_shader_parameter("terrain_texture_scale", layout.get_meta("terrain_texture_scale", Vector2.ONE))
	material.set_shader_parameter("rock", preload("res://art/modules/huashan_map_20261029m/granite_ground.png"))
	material.set_shader_parameter("soil", preload("res://art/modules/miao_town_20261029f/ground.png"))
	material.set_shader_parameter("vegetation", preload("res://art/modules/miao_recompose_20261029g/woodland_floor.png"))
	sprite.scale = extent / sprite.texture.get_size()
	sprite.material = material
