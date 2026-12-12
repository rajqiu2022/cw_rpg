extends Node

const MOTION := preload("res://shaders/living_sprite_idle.gdshader")
var npc: NPCNode
var idle: ShaderMaterial
var outlined: ShaderMaterial
var original_outline: ShaderMaterial
var texture: Texture2D
var frame := -1
var columns := 0

static func material_for(key: String, highlight := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = MOTION
	mat.set_shader_parameter("phase", float(absi(hash(key)) % 628) / 100.0)
	mat.set_shader_parameter("highlighted", highlight)
	return mat

static func set_cell(mat: ShaderMaterial, tex: Texture2D, index := 0, frames := 1) -> void:
	var rect := Rect2(Vector2.ZERO, tex.get_size())
	var sheet := tex
	if tex is AtlasTexture:
		rect = tex.region
		sheet = tex.atlas
	var extent := Vector2(sheet.get_size())
	rect.size.x /= frames
	rect.position.x += index * rect.size.x
	mat.set_shader_parameter("cell", Vector4(rect.position.x / extent.x, rect.position.y / extent.y, rect.size.x / extent.x, rect.size.y / extent.y))

static func install(actor: NPCNode) -> void:
	# Remains and authored scenery may also use an NPC interaction hitbox.
	var description := (actor.npc_id + " " + actor.npc_name + " " + actor.sprite_path).to_lower()
	for token in ["corpse", "cadaver", "statue", "memorial", "dummy", "尸体", "遗体", "雕像", "石碑", "木桩"]:
		if token in description:
			return
	var driver := new()
	driver.name = "LivingSpriteIdle"
	driver.npc = actor
	actor.add_child(driver)

func sync_cell_now() -> void:
	if npc == null or npc.sprite == null or npc.sprite.texture == null:
		return
	var body := npc.sprite
	if idle == null:
		return
	texture = body.texture
	frame = body.frame
	columns = body.hframes
	set_cell(idle, texture, frame, columns)
	set_cell(outlined, texture, frame, columns)

func _process(_delta: float) -> void:
	var body := npc.sprite
	if body == null or not body.is_visible_in_tree() or body.texture == null:
		return
	var native_material := npc._interaction_outline_material
	# Keep authored multiframe clips (both hframes > 1 and Timer-driven FieldIdleFrames), weapon effects and bespoke shaders.
	var has_field_frame_cycle := npc.get_node_or_null("FieldIdleFrames") != null
	if (body.hframes > 1 or has_field_frame_cycle) and not npc._conversation_freeze_frame:
		if idle and body.material == idle:
			body.material = null
		elif outlined and body.material == outlined:
			body.material = original_outline
		if outlined and native_material == outlined:
			npc._interaction_outline_material = original_outline
		return
	if body.material != null and body.material != idle and body.material != outlined and body.material != native_material:
		return
	if idle == null:
		idle = material_for(npc.npc_id)
		outlined = material_for(npc.npc_id, true)
	if texture != body.texture or frame != body.frame or columns != body.hframes:
		texture = body.texture
		frame = body.frame
		columns = body.hframes
		set_cell(idle, texture, frame, columns)
		set_cell(outlined, texture, frame, columns)
	# NPCNode compares against this exact material when clearing a highlight.
	if native_material != outlined:
		original_outline = native_material
		if body.material == native_material and native_material != null:
			body.material = outlined
		npc._interaction_outline_material = outlined
	if body.material == null:
		body.material = idle
