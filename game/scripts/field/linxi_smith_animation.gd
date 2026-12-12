extends Sprite2D

const ATLAS_PATH := "res://art/modules/linxi_du_smithy_20261109/du_hammer_atlas.png"
const METAL_PATH := "res://art/audio/free/sfx_hit_metal_wuxia_v2.wav"
const ANVIL_OFFSET := Vector2(61, -58)
const CLOSE_DISTANCE := 110.0
const AUDIBLE_DISTANCE := 330.0
const HAMMER_VOLUME_DB := -22.0
const CONTACT_FRAME := 2
const CELL := 627
const FOOT_X := [268, 225, 248, 236]
const FOOT_Y := [582, 582, 583, 583]
const HOLD_SECONDS := [0.49, 0.12, 0.14, 0.72]
var _npc: NPCNode
var _frame := 0
var _elapsed := 0.0
var _frames: Array[AtlasTexture] = []

func install(npc: NPCNode) -> bool:
	var atlas := load(ATLAS_PATH) as Texture2D
	if atlas == null or atlas.get_size() != Vector2(CELL * 2, CELL * 2):
		return false
	_npc = npc
	name = "SmithingAnimation"
	centered = false
	scale = Vector2.ONE * 0.282
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for i in range(4):
		var frame_texture := AtlasTexture.new()
		frame_texture.atlas = atlas
		frame_texture.region = Rect2((i % 2) * CELL, floori(i / 2.0) * CELL, CELL, CELL)
		frame_texture.filter_clip = true
		_frames.append(frame_texture)
	_show_frame()
	return true

func _process(delta: float) -> void:
	var working := not _npc._conversation_active
	visible = working
	# Keep the original visible to the NPC mouse hit-test. Its transparent
	# placeholder must not run the outline shader, which samples raw alpha.
	_npc.sprite.self_modulate.a = 0.0 if working else 1.0
	var outline := _npc._interaction_outline_material if _npc._in_range or _npc._pointer_hovered else null
	_npc.sprite.material = null if working else outline
	material = outline if working else null
	if not working:
		return
	_elapsed += delta
	if _elapsed < HOLD_SECONDS[_frame]:
		return
	_elapsed -= HOLD_SECONDS[_frame]
	_frame = (_frame + 1) % _frames.size()
	_show_frame()
	if _frame == CONTACT_FRAME:
		_play_hammer()

func _play_hammer() -> void:
	if DialogPlayer.is_playing() or AudioManager.sfx_volume <= 0.0:
		return
	var hero := get_tree().get_first_node_in_group("player") as Node2D
	if hero == null:
		return
	# The view can be zoomed or offset from the hero. Use the hero's distance
	# to the anvil once, rather than stacking a second camera-listener falloff.
	var distance := hero.global_position.distance_to(to_global(ANVIL_OFFSET / scale))
	if distance >= AUDIBLE_DISTANCE:
		return
	var gain := 1.0 - smoothstep(CLOSE_DISTANCE, AUDIBLE_DISTANCE, distance)
	AudioManager.play_sfx(METAL_PATH, HAMMER_VOLUME_DB + linear_to_db(gain))

func _show_frame() -> void:
	texture = _frames[_frame]
	offset = -Vector2(FOOT_X[_frame], FOOT_Y[_frame])
