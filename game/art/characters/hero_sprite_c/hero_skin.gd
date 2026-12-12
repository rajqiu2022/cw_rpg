extends RefCounted

const FRAMES = preload("res://art/characters/hero_sprite_c/frames.gd").FRAMES
const SHEETS = [
	preload("res://art/characters/hero_sprite_c/poses_0_idle_clean.png"),
	preload("res://art/characters/hero_sprite_c/poses_1.png"),
	preload("res://art/characters/hero_sprite_c/poses_2.png"),
	preload("res://art/characters/hero_sprite_c/poses_3.png"),
	preload("res://art/characters/hero_sprite_c/left_hip_clear.png"),
]

# Each cropped painting is registered in the native motion cell. The rig still
# owns the foot, weapon sockets, finger masks, facing and impact timing.
static var _clips: Dictionary = {}

static func apply_to(body: Sprite2D, clip: String, frame: int, foot: Vector2, source_scale: float, facing: int) -> void:
	if facing < 0 and clip in ["idle", "walk"]:
		clip += "_left"
	if not FRAMES.has(clip):
		return
	if not _clips.has(clip):
		var textures: Array[AtlasTexture] = []
		for row: Array in FRAMES[clip]:
			var tile := AtlasTexture.new()
			tile.atlas = SHEETS[row[0]]
			tile.region = Rect2(row[1], row[2], row[3], row[4])
			tile.filter_clip = true
			textures.append(tile)
		_clips[clip] = textures
	var placement: Array = FRAMES[clip][frame]
	body.texture = _clips[clip][frame]
	body.position = Vector2(placement[5], placement[6]) * source_scale - foot
	body.scale = Vector2.ONE * float(placement[7]) * source_scale
