extends RefCounted

const STREET := "res://art/characters/street_expansion_v1/"
const EXAMINER := "res://art/characters/examiner_field_complete/"
const REPLACEMENTS := {
	"npc_wulin_examiner_idle_down_4f.png": EXAMINER + "ready.res",
	"npc_wulin_examiner_field_move_4f.png": EXAMINER + "move.res",
	"npc_wulin_examiner_field_attack_4f.png": EXAMINER + "attack.res",
	"npc_wulin_examiner_field_hit_4f.png": EXAMINER + "hit.res",
	"npc_wulin_examiner_field_defeat_4f.png": EXAMINER + "defeat.res",
	"npc_escort_guard_idle_down_4f.png": STREET + "npc_escort_guard_idle_down_4f_v2_runtime.png",
	"npc_inn_waiter_idle_down_4f.png": "res://art/characters/npc_zhuwei_inn_waiter_idle_down_25d_4f_v2_runtime.png",
	"npc_vegetable_seller_idle_down_4f.png": "res://art/characters/npc_zhuwei_vegetable_vendor_idle_down_25d_4f_v2_runtime.png",
	"npc_street_merchant_idle_down_4f.png": STREET + "npc_street_merchant_idle_down_4f_v3_runtime.png",
	"npc_street_merchant_right_walk_8f.png": STREET + "npc_street_merchant_right_walk_8f_v3_runtime.png",
	"npc_street_merchant_left_walk_8f.png": STREET + "npc_street_merchant_left_walk_8f_v3_runtime.png",
	"npc_street_merchant_up_walk_8f.png": STREET + "npc_street_merchant_up_walk_8f_v3_runtime.png",
	"npc_street_merchant_down_walk_8f.png": STREET + "npc_street_merchant_down_walk_8f_v3_runtime.png",
}

static func replacement(path: String) -> String:
	if path.get_base_dir() + "/" == STREET:
		return REPLACEMENTS.get(path.get_file(), "")
	return ""

static func install(npc: NPCNode) -> void:
	if not is_instance_valid(npc) or npc.is_queued_for_deletion() or npc.sprite == null:
		return
	var idle := replacement(npc.sprite_path)
	var walk := replacement(npc.walk_sprite_path)
	var showing_walk := npc._walk_texture != null and npc.sprite.texture == npc._walk_texture
	var directions := npc.conversation_sprite_paths.duplicate()
	for facing in ["left", "right", "up", "down"]:
		var original := npc._load_directional_texture(facing)
		if original != null:
			var corrected := replacement(original.resource_path)
			if not corrected.is_empty():
				directions[facing] = corrected
	npc.conversation_sprite_paths = directions
	if not idle.is_empty() and npc._idle_texture != null and npc._idle_texture.resource_path == npc.sprite_path:
		var tex := load(idle) as Texture2D
		# Preserve the authored canvas height used by legacy centre-based maps.
		npc.sprite_scale *= float(npc._idle_texture.get_height()) / tex.get_height()
		npc.apply_runtime_idle_texture(tex)
	if not walk.is_empty():
		npc._walk_texture = load(walk) as Texture2D
		if walk.ends_with("right_walk_8f_v3_runtime.png") and absf(npc.patrol_axis.x) > absf(npc.patrol_axis.y):
			npc.invert_patrol_facing = npc.patrol_axis.x > 0
	if showing_walk:
		npc._apply_patrol_walk_visual()
