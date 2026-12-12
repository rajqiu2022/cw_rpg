extends RefCounted

const MARKET_REGION := "luoyang_civic_market_region_27d"
const YIHONG_ROOM := "yihongyuan27n_interior"
const APOTHECARY_DOOR := "enter_market_northeast_rear_frontage_room"
const PAWNSHOP_DOOR := "t_enter_market_west_ward_frontage_pawnshop"
const NOTE_VISUAL := "ch4_s3_luoyang_market/xuantong_note_scroll"
const NOTE_TRIGGER := "ch4_s3_luoyang_market/xuantong_note"
const NOTE_FLAG := &"found_xuantong_scale_weave_note"
const NOTE_FOOT := Vector2(3715, 3366)
const NOTE_APPROACH := NOTE_FOOT + Vector2(0, 24)
const APOTHECARY_BACK := Rect2(746, 3460, 508, 164)
const STAIR := "yihong_lower_ascending_stair"
const FIELD_CUTOUTS := {
	"elder": ["res://art/modules/luoyang_field_20261206/elder.png", Rect2(196, 24, 732, 1260)],
	"woman": ["res://art/modules/luoyang_field_20261206/woman.png", Rect2(228, 25, 661, 1231)],
	"freight": ["res://art/modules/luoyang_field_20261206/freight.png", Rect2(238, 133, 1041, 808)],
}
const STANDING_ROLES := {
	"district_life_yamen_clerk": "res://art/modules/luoyang_field_20261206/clerk_idle.tres",
	"luoyang_poetry_host": "res://art/modules/luoyang_field_20261206/poet_idle.tres",
}
const SEATS := {
	"yihongyuan27n_elder_guest": ["elder", Vector2(201, 642), true],
	"yihongyuan27n_woman_guest": ["woman", Vector2(1174, 743), false],
}


static func field_texture(asset: String) -> AtlasTexture:
	var cutout: Array = FIELD_CUTOUTS[asset]
	var source := load(cutout[0]) as Texture2D
	if source == null:
		return null
	var texture := AtlasTexture.new()
	texture.atlas = source
	texture.region = cutout[1]
	texture.filter_clip = true
	return texture


static func apply_standing_role(npc: NPCNode) -> void:
	var path: String = STANDING_ROLES[npc.npc_id]
	var texture := load(path) as Texture2D
	if texture == null:
		return
	npc.conversation_sprite_paths = {"down": path, "left": path, "right": path, "up": path}
	npc.conversation_base_facing = "front"
	npc._calibrate_adult_body = false
	npc.sprite_scale = 140.0 / texture.get_height()
	npc.apply_runtime_idle_texture(texture)
	npc.refresh_depth_sort()


static func seat_guests(field: Node) -> void:
	for npc: NPCNode in field.get("_npc_nodes"):
		if not SEATS.has(npc.npc_id):
			continue
		var seat: Array = SEATS[npc.npc_id]
		var texture := field_texture(seat[0])
		if texture == null:
			continue
		npc.position = seat[1]
		npc._patrol_origin = seat[1]
		npc.sprite_scale = 110.0 / texture.get_height()
		npc.apply_runtime_idle_texture(texture)
		npc.sprite.flip_h = seat[2]
		npc.refresh_depth_sort()


static func apply_freight_crate(sprite: Sprite2D) -> void:
	var texture := field_texture("freight")
	if texture == null:
		return
	var display := Sprite2D.new()
	display.name = "PlainFreightCrate"
	display.texture = texture
	display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var bounds := Rect2(20, 32, 84, 72)
	var offset := sprite.texture.get_size() * 0.5 if sprite.centered else Vector2.ZERO
	display.scale = Vector2.ONE * (bounds.size.x / texture.get_width())
	display.position = Vector2(bounds.get_center().x, bounds.end.y - texture.get_height() * display.scale.y * 0.5) - offset
	sprite.add_child(display)
	sprite.self_modulate.a = 0.0


static func portal_approach(row: Dictionary) -> Rect2:
	var size: Vector2 = row.get("size_px", Vector2(48, 40))
	var rect := Rect2(row.foot - size * 0.5, size)
	if row.id in [APOTHECARY_DOOR, PAWNSHOP_DOOR]:
		# The door image and its original return foot stay at the threshold.
		# Include the step immediately in front so the marker can be used from the street.
		rect = rect.grow_individual(18.0, 0.0, 18.0, 62.0)
	return rect


static func interaction_foot(row: Dictionary) -> Vector2:
	return NOTE_APPROACH if row.key == NOTE_TRIGGER else row.foot


static func add_apothecary_body(parent: Node2D) -> void:
	var body := StaticBody2D.new()
	body.name = "ApothecaryBackWall"
	body.position = APOTHECARY_BACK.get_center()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var footprint := RectangleShape2D.new()
	footprint.size = APOTHECARY_BACK.size
	shape.shape = footprint
	body.add_child(shape)
	parent.add_child(body)


static func fit_stair(sprite: Sprite2D, foot: Vector2) -> void:
	# The visible cutout ends before the transparent bottom padding.
	# Keep its bottom step on the original stair footprint.
	sprite.scale.y *= 0.75
	sprite.position.y = foot.y - 1480.0 * sprite.scale.y
	var rail_depth := floori(foot.y / 8.0)
	sprite.get_node("YihongStairRail1").z_index = rail_depth
	sprite.get_node("YihongStairRail2").z_index = rail_depth



static func trial_door_message() -> String:
	return "此处未在试玩版开放。" if LocalizationManager.is_chinese_locale() else "This location is unavailable in the demo."


static func trial_door_name(zone: ExitZone) -> String:
	var name := zone.destination_name.trim_prefix("进入")
	if LocalizationManager.is_chinese_locale():
		return name + " · 试玩版未开放"
	var titles := {
		"客栈大厅": "Inn Hall",
		"铁匠铺": "Smithy",
		"布庄裁缝": "Tailor's Shop",
		"文人书斋": "Scholar's Study",
		"药铺": "Apothecary",
		"当铺": "Pawnshop",
		"怡红院": "Scarlet Pavilion",
	}
	var translated: String = titles.get(name, "")
	if translated.is_empty():
		translated = LocalizationManager.t_compound(name)
	for index: int in translated.length():
		var codepoint := translated.unicode_at(index)
		if codepoint >= 0x4e00 and codepoint <= 0x9fff:
			return "Unavailable in the demo"
	return translated + " · Unavailable in the demo"
