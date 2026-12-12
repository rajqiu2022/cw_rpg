extends Control

## 《云影侠传》通用 2.5D 国风武侠动态漫导演播放器（JSON 剧本驱动，支持 16:9 横屏与 9:16 抖音/红果竖屏）。
##
## 支持五种镜头演出模式：
## - cg           : 宽幅/竖幅水墨画卷 + Ken Burns 运镜 + 粒子氛围 + 鎏金片名
## - title_card   : 水墨章节幕卡
## - stage        : 最新实景背景 + 高清透明半身立绘舞台剧（说话聚光、呼吸、入场缓动、中段插画空镜）
## - sprite_scene : 最新实景地图 + 场景物件（残碑/尸体）+ 多帧行走/练剑/半蹲精灵动画（带脚底投影）+ 漫画画中画特写框（PiP）
## - sprite_duel  : 全多帧序列精灵武打对决（冷孤云精确手心持钢剑剑招 vs 蓝巾札甲红缨枪 20 帧完整攻/受击/倒地动画 + 四帧剑气 + 招式大字 + 冲击帧）
## - action       : 兼容旧横屏漫画武打爆发模式
## - montage      : 高光快切蒙太奇

const DEFAULT_EPISODE_PATH := "res://data/anime/ep01_linxi_opening.json"

const HERO_WALK_SHEET := "res://art/characters/hero_sprite_c/poses_0_idle_clean.png"
const HERO_WALK_REGIONS := [
	Rect2(791, 2, 262, 470),
	Rect2(1057, 2, 221, 470),
	Rect2(1282, 2, 168, 470),
	Rect2(1454, 2, 258, 470),
	Rect2(1716, 2, 248, 470),
	Rect2(1968, 2, 204, 470),
	Rect2(2176, 2, 169, 470),
	Rect2(2349, 2, 267, 470),
]

const HERO_READY_SWORD_SHEET := "res://art/characters/battle_ready_loops_20261109/ready_sword_loop.png"
const HERO_SWORD_FORM_SHEET := "res://art/characters/combat_forms_20261112/sword.png"
const IRON_SWORD_TEX := "res://art/characters/layered_actor_20261106/sword.png"

# 来自 combat_forms_20261112/hero_frames.gd 的精确 4 帧手心坐标与剑身角度（单元格 768x512）
const HERO_SWORD_FORM_FRAMES := [
	{"region": Rect2(0, 0, 768, 512), "near": Vector2(349, 169), "angle": -47.0},
	{"region": Rect2(768, 0, 768, 512), "near": Vector2(465, 117), "angle": 12.0},
	{"region": Rect2(0, 512, 768, 512), "near": Vector2(558, 79), "angle": 68.0},
	{"region": Rect2(768, 512, 768, 512), "near": Vector2(555, 270), "angle": 132.0},
]

const LayeredPose := preload("res://scripts/appearance/layered_pose.gd")
const HERO_SOURCE_HEIGHT := 690.0
const THUG_ROOT := "res://art/sprites/battle/linxi_spearmen/thug_lone/"

var episode_path: String = DEFAULT_EPISODE_PATH
var _episode: Dictionary = {}
var _beats: Array = []
var _beat_starts: Array[float] = []
var _total_duration: float = 0.0
var _elapsed: float = 0.0
var _paused: bool = false
var _finished: bool = false
var _is_movie_mode: bool = false
var _is_vertical: bool = false
var _rotate_vertical_movie: bool = false
var _dump_dir: String = ""
var _dump_times: Array[float] = []
var _dump_idx: int = 0
var _dump_wait_frames: int = 0
var _canvas_root: Control

var _font: Font = null
var _tex_cache: Dictionary = {}
var _audio_cache: Dictionary = {}

# 播放状态
var _current_beat_idx: int = -1
var _fired_voices: Dictionary = {}
var _fired_sfx: Dictionary = {}
var _fired_bgm_beats: Dictionary = {}

# 场景节点
var _stage_shake_root: Control
var _bg_layer: Control
var _bg_rect: TextureRect
var _bg_dim_rect: ColorRect
var _insert_bg_rect: TextureRect

# 实景精灵层（用于 sprite_scene / sprite_duel）
var _sprite_stage_layer: Control
var _ground_shadow_fx: _GroundShadowFX
var _prop_nodes: Array[Dictionary] = []
var _sprite_nodes: Array[Dictionary] = []
var _burst_vfx_rect: TextureRect

# 舞台立绘层（用于 stage）
var _actor_layer: Control
var _actor_nodes: Array[Dictionary] = []

# 漫画画中画特写框（用于竖屏 sprite_scene 实景精灵戏）
var _pip_panel: PanelContainer
var _pip_clip: Control
var _pip_rect: TextureRect

# 武打爆发层（兼容 action + 新 sprite_duel）
var _action_layer: Control
var _action_hero_rect: TextureRect
var _action_hero_sword: Sprite2D
var _action_hero_rig_holder: Node2D
var _action_hero_rig_pose: Node2D
var _action_enemy_rect: TextureRect
var _action_vfx_rect: TextureRect
var _action_banner_box: VBoxContainer
var _action_title_label: Label
var _action_sub_label: Label

var _atmosphere_fx: _AnimeAtmosphereFX
var _impact_flash_rect: ColorRect

var _title_card_root: Control
var _card_tag_label: Label
var _card_title_label: Label
var _card_note_label: Label

var _top_grad: TextureRect
var _bottom_grad: TextureRect
var _top_bar: ColorRect
var _bottom_bar: ColorRect

var _episode_badge_panel: PanelContainer
var _episode_badge_label: Label
var _scene_banner_label: Label

var _title_overlay_root: Control
var _title_logo_rect: TextureRect
var _title_sub_label: Label
var _title_note_label: Label

var _montage_caption_label: Label
var _subtitle_box: VBoxContainer
var _speaker_label: Label
var _subtitle_label: Label
var _progress_bar: ColorRect
var _black_curtain: ColorRect
var _beat_fade_curtain: ColorRect

# 音频通道
var _bgm_players: Array[AudioStreamPlayer] = []
var _active_bgm_slot: int = 0
var _current_bgm_path: String = ""
var _bgm_target_dbs: Array[float] = [-80.0, -80.0]
var _bgm_fade_speeds: Array[float] = [20.0, 20.0]
var _voice_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_is_movie_mode = OS.has_feature("movie") or _has_cmdline_flag("--write-movie")
	_parse_cmdline_args()
	_stop_autoload_bgm()
	_hide_game_autoload_overlays()
	call_deferred("_hide_game_autoload_overlays")
	_load_episode(episode_path)
	_build_audio()
	_build_ui()
	_layout_ui()
	get_viewport().size_changed.connect(_layout_ui)
	_enter_beat(0)
	_update_frame(0.0, 0.0)
	if not _dump_times.is_empty():
		_seek_to(_dump_times[0])
		_dump_wait_frames = 3


func _has_cmdline_flag(flag: String) -> bool:
	for arg in OS.get_cmdline_args():
		if arg == flag or arg.begins_with(flag + "="):
			return true
	return false


func _parse_cmdline_args() -> void:
	var user_args := OS.get_cmdline_user_args()
	for i in range(user_args.size()):
		if user_args[i] == "--episode" and i + 1 < user_args.size():
			episode_path = user_args[i + 1]
		elif user_args[i] == "--rotate-vertical-movie":
			_rotate_vertical_movie = true
		elif user_args[i] == "--dump-dir" and i + 1 < user_args.size():
			_dump_dir = user_args[i + 1]
		elif user_args[i] == "--dump-times" and i + 1 < user_args.size():
			for tok in user_args[i + 1].split(","):
				if tok.strip_edges().is_valid_float():
					_dump_times.append(float(tok.strip_edges()))


func _stop_autoload_bgm() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("stop_bgm"):
		am.call("stop_bgm", 0.0)


func _hide_game_autoload_overlays() -> void:
	var root_vp := get_tree().root
	if root_vp == null:
		return
	for child in root_vp.get_children():
		if child == self:
			continue
		if child is CanvasLayer:
			(child as CanvasLayer).visible = false
		elif child is CanvasItem and child.name in ["GMConsole", "LoadingManager", "WeatherManager", "WuxiaGlossaryOverlay"]:
			(child as CanvasItem).visible = false
		for sub in child.get_children():
			if sub is CanvasLayer:
				(sub as CanvasLayer).visible = false
			elif sub is CanvasItem and child.name == "GMConsole":
				(sub as CanvasItem).visible = false


func _load_episode(path: String) -> void:
	if not FileAccess.file_exists(path):
		push_error("AnimeEpisodePlayer: episode file not found: " + path)
		return
	var raw := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("AnimeEpisodePlayer: invalid JSON in " + path)
		return
	_episode = parsed
	_beats = _episode.get("beats", [])
	_is_vertical = String(_episode.get("layout", "horizontal")) == "vertical"
	_beat_starts.clear()
	var acc := 0.0
	for beat in _beats:
		_beat_starts.append(acc)
		acc += float(beat.get("duration", 3.0))
	_total_duration = acc

	var font_path: String = String(_episode.get("font", ""))
	if not font_path.is_empty() and ResourceLoader.exists(font_path):
		_font = load(font_path) as Font

	# 预热公共核心精灵贴图
	_preload_tex(HERO_WALK_SHEET)
	_preload_tex(HERO_READY_SWORD_SHEET)
	_preload_tex(HERO_SWORD_FORM_SHEET)
	_preload_tex(IRON_SWORD_TEX)
	for clip in ["ready", "move", "attack", "hit", "defeat"]:
		for n in range(1, 5):
			_preload_tex("%s%s_%02d.png" % [THUG_ROOT, clip, n])

	# 预热剧本内所有贴图与音频
	for beat in _beats:
		_preload_tex(String(beat.get("bg", "")))
		var ibg: Dictionary = beat.get("insert_bg", {})
		if not ibg.is_empty():
			_preload_tex(String(ibg.get("path", "")))
		var tov: Dictionary = beat.get("title_overlay", {})
		if not tov.is_empty():
			_preload_tex(String(tov.get("logo", "")))
		var pip: Dictionary = beat.get("pip_actor", {})
		if not pip.is_empty():
			_preload_tex(String(pip.get("texture", "")))
		var vb: Dictionary = beat.get("vfx_burst", {})
		if not vb.is_empty():
			_preload_tex(String(vb.get("sheet", "")))
		var dl: Dictionary = beat.get("duel", {})
		if not dl.is_empty():
			_preload_tex(String(dl.get("vfx_sheet", "")))
		for act in beat.get("actors", []):
			_preload_tex(String(act.get("texture", "")))
		for pr in beat.get("props", []):
			_preload_tex(String(pr.get("texture", "")))
		for sp in beat.get("sprites", []):
			_preload_tex(String(sp.get("texture", "")))
			for fp in sp.get("frames", []):
				_preload_tex(String(fp))
		for sl in beat.get("slides", []):
			_preload_tex(String(sl.get("image", "")))
		var afx: Dictionary = beat.get("action_fx", {})
		if not afx.is_empty():
			_preload_tex(String(afx.get("hero_tex", "")))
			_preload_tex(String(afx.get("enemy_tex", "")))
			_preload_tex(String(afx.get("vfx_sheet", "")))
		var bgm: Dictionary = beat.get("bgm", {})
		if not bgm.is_empty():
			_preload_audio(String(bgm.get("path", "")))
		for v in beat.get("voices", []):
			_preload_audio(String(v.get("path", "")))
		for s in beat.get("sfx", []):
			_preload_audio(String(s.get("path", "")))


func _preload_tex(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_tex_cache[path] = tex
		return tex
	# New cinematic inserts can be rendered from source without an editor-wide import.
	if path.begins_with("res://art/cutscenes/") and path.get_extension().to_lower() in ["png", "jpg", "webp"] and FileAccess.file_exists(path):
		var image := Image.load_from_file(path)
		if image != null and not image.is_empty():
			var tex := ImageTexture.create_from_image(image)
			_tex_cache[path] = tex
			return tex
	return null


func _preload_audio(path: String) -> AudioStream:
	if path.is_empty():
		return null
	if _audio_cache.has(path):
		return _audio_cache[path] as AudioStream
	if ResourceLoader.exists(path):
		var stream := load(path) as AudioStream
		_audio_cache[path] = stream
		return stream
	return null


func _build_audio() -> void:
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.name = "BgmPlayer_%d" % i
		p.volume_db = -80.0
		p.bus = &"Master"
		add_child(p)
		_bgm_players.append(p)

	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "VoicePlayer"
	_voice_player.volume_db = 2.0
	_voice_player.bus = &"Master"
	add_child(_voice_player)

	for i in 6:
		var sp := AudioStreamPlayer.new()
		sp.name = "SfxPlayer_%d" % i
		sp.bus = &"Master"
		add_child(sp)
		_sfx_pool.append(sp)


func _stage_size() -> Vector2:
	if _is_vertical:
		return Vector2(1080.0, 1920.0)
	return get_viewport_rect().size


func _build_ui() -> void:
	var outer_bg := ColorRect.new()
	outer_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer_bg.color = Color(0.0, 0.0, 0.0, 1.0)
	add_child(outer_bg)

	_canvas_root = Control.new()
	_canvas_root.name = "CanvasRoot"
	_canvas_root.clip_contents = true
	add_child(_canvas_root)

	var root_bg := ColorRect.new()
	root_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_bg.color = Color(0.012, 0.016, 0.024, 1.0)
	_canvas_root.add_child(root_bg)

	_stage_shake_root = Control.new()
	_stage_shake_root.name = "StageShakeRoot"
	_stage_shake_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage_shake_root.clip_contents = true
	_canvas_root.add_child(_stage_shake_root)

	# 1. 背景层
	_bg_layer = Control.new()
	_bg_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_layer.clip_contents = true
	_stage_shake_root.add_child(_bg_layer)

	_bg_rect = TextureRect.new()
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_bg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bg_layer.add_child(_bg_rect)

	_insert_bg_rect = TextureRect.new()
	_insert_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_insert_bg_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_insert_bg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_insert_bg_rect.modulate = Color(1, 1, 1, 0)
	_bg_layer.add_child(_insert_bg_rect)

	_bg_dim_rect = ColorRect.new()
	_bg_dim_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_dim_rect.color = Color(0.015, 0.022, 0.032, 0.0)
	_bg_layer.add_child(_bg_dim_rect)

	# 2. 实景精灵演出层（含柔和脚底投影 + 独立物件 + 多帧动画精灵 + 剑气爆发）
	_sprite_stage_layer = Control.new()
	_sprite_stage_layer.name = "SpriteStageLayer"
	_sprite_stage_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage_shake_root.add_child(_sprite_stage_layer)

	_ground_shadow_fx = _GroundShadowFX.new()
	_ground_shadow_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sprite_stage_layer.add_child(_ground_shadow_fx)

	_burst_vfx_rect = TextureRect.new()
	_burst_vfx_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_burst_vfx_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_burst_vfx_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_burst_vfx_rect.modulate = Color(1, 1, 1, 0)
	_sprite_stage_layer.add_child(_burst_vfx_rect)

	# 3. 高清半身立绘舞台层
	_actor_layer = Control.new()
	_actor_layer.name = "ActorLayer"
	_actor_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage_shake_root.add_child(_actor_layer)

	# 4. 武打爆发层（兼容 action 与全动画 sprite_duel）
	_action_layer = Control.new()
	_action_layer.name = "ActionLayer"
	_action_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_action_layer.visible = false
	_stage_shake_root.add_child(_action_layer)

	_action_hero_rect = TextureRect.new()
	_action_hero_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_action_hero_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_action_hero_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_action_layer.add_child(_action_hero_rect)

	_action_hero_sword = Sprite2D.new()
	_action_hero_sword.texture = _preload_tex(IRON_SWORD_TEX)
	_action_hero_sword.centered = false
	_action_hero_sword.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_action_hero_sword.visible = false
	_action_layer.add_child(_action_hero_sword)

	_action_hero_rig_holder = Node2D.new()
	_action_hero_rig_holder.name = "DuelHeroRigHolder"
	_action_hero_rig_holder.visible = false
	_action_layer.add_child(_action_hero_rig_holder)
	_action_hero_rig_pose = _create_hero_rig(false)
	if _action_hero_rig_pose != null:
		_action_hero_rig_holder.add_child(_action_hero_rig_pose)

	_action_enemy_rect = TextureRect.new()
	_action_enemy_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_action_enemy_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_action_enemy_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_action_layer.add_child(_action_enemy_rect)

	_action_vfx_rect = TextureRect.new()
	_action_vfx_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_action_vfx_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_action_vfx_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_action_vfx_rect.modulate = Color(1, 1, 1, 0)
	_action_layer.add_child(_action_vfx_rect)

	_action_banner_box = VBoxContainer.new()
	_action_banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_action_banner_box.add_theme_constant_override("separation", 8)
	_action_banner_box.modulate = Color(1, 1, 1, 0)
	_action_layer.add_child(_action_banner_box)

	_action_title_label = Label.new()
	_action_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_action_title_label, 96 if _is_vertical else 78, Color("#fff2cc"), Color(0.06, 0.02, 0.02, 0.96), 9)
	_action_banner_box.add_child(_action_title_label)

	_action_sub_label = Label.new()
	_action_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_action_sub_label, 34 if _is_vertical else 28, Color("#c8ecff"), Color(0.02, 0.06, 0.10, 0.95), 5)
	_action_banner_box.add_child(_action_sub_label)

	# 5. 动态氛围粒子/速度线/剑气切镜绘制层
	_atmosphere_fx = _AnimeAtmosphereFX.new()
	_atmosphere_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage_shake_root.add_child(_atmosphere_fx)

	# 6. 竖屏漫画画中画特写框（实景精灵演戏时，上方悬浮展示说话人高清半身神态）
	_pip_panel = PanelContainer.new()
	var pip_style := StyleBoxFlat.new()
	pip_style.bg_color = Color(0.04, 0.055, 0.08, 0.84)
	pip_style.border_color = Color(0.86, 0.72, 0.44, 0.92)
	pip_style.set_border_width_all(3)
	pip_style.set_corner_radius_all(12)
	pip_style.shadow_color = Color(0.0, 0.0, 0.0, 0.60)
	pip_style.shadow_size = 14
	_pip_panel.add_theme_stylebox_override("panel", pip_style)
	_pip_panel.visible = false
	_stage_shake_root.add_child(_pip_panel)

	_pip_clip = Control.new()
	_pip_clip.clip_contents = true
	_pip_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pip_panel.add_child(_pip_clip)

	_pip_rect = TextureRect.new()
	_pip_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pip_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_pip_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_pip_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pip_clip.add_child(_pip_rect)

	# 7. 冲击闪白层
	_impact_flash_rect = ColorRect.new()
	_impact_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_impact_flash_rect.color = Color(1, 1, 1, 0)
	_stage_shake_root.add_child(_impact_flash_rect)

	# 8. 水墨章节幕卡层
	_title_card_root = Control.new()
	_title_card_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_card_root.visible = false
	_stage_shake_root.add_child(_title_card_root)

	var card_vbox := VBoxContainer.new()
	card_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	card_vbox.add_theme_constant_override("separation", 18)
	_title_card_root.add_child(card_vbox)

	_card_tag_label = Label.new()
	_card_tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_card_tag_label, 28, Color("#c8a86b"), Color(0.02, 0.02, 0.03, 0.9), 3)
	card_vbox.add_child(_card_tag_label)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(320, 2)
	divider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	divider.color = Color(0.84, 0.69, 0.41, 0.72)
	card_vbox.add_child(divider)

	_card_title_label = Label.new()
	_card_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_card_title_label, 64, Color("#f7ecd2"), Color(0.02, 0.02, 0.03, 0.95), 6)
	card_vbox.add_child(_card_title_label)

	_card_note_label = Label.new()
	_card_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_card_note_label, 26, Color("#9fb6be"), Color(0.02, 0.02, 0.03, 0.85), 2)
	card_vbox.add_child(_card_note_label)

	# 9. 单镜黑幕过渡层
	_beat_fade_curtain = ColorRect.new()
	_beat_fade_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_beat_fade_curtain.color = Color(0.01, 0.014, 0.022, 0.0)
	_stage_shake_root.add_child(_beat_fade_curtain)

	# 10. 上下电影柔光暗角 +（仅横屏）宽银幕黑边
	_top_grad = TextureRect.new()
	_top_grad.texture = _make_vertical_gradient(Color(0.008, 0.012, 0.020, 0.86), Color(0.008, 0.012, 0.020, 0.0))
	_top_grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_top_grad.stretch_mode = TextureRect.STRETCH_SCALE
	_canvas_root.add_child(_top_grad)

	_bottom_grad = TextureRect.new()
	_bottom_grad.texture = _make_vertical_gradient(Color(0.008, 0.012, 0.020, 0.0), Color(0.008, 0.012, 0.020, 0.94))
	_bottom_grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bottom_grad.stretch_mode = TextureRect.STRETCH_SCALE
	_canvas_root.add_child(_bottom_grad)

	_top_bar = ColorRect.new()
	_top_bar.color = Color(0.006, 0.009, 0.015, 0.98)
	_top_bar.visible = not _is_vertical
	_canvas_root.add_child(_top_bar)

	_bottom_bar = ColorRect.new()
	_bottom_bar.color = Color(0.006, 0.009, 0.015, 0.98)
	_bottom_bar.visible = not _is_vertical
	_canvas_root.add_child(_bottom_bar)

	# 11. 竖屏左上集数鎏金徽标 & 场景地点条
	_episode_badge_panel = PanelContainer.new()
	var b_style := StyleBoxFlat.new()
	b_style.bg_color = Color(0.03, 0.04, 0.06, 0.72)
	b_style.border_color = Color(0.84, 0.69, 0.41, 0.80)
	b_style.set_border_width_all(2)
	b_style.set_corner_radius_all(8)
	b_style.content_margin_left = 18
	b_style.content_margin_right = 18
	b_style.content_margin_top = 8
	b_style.content_margin_bottom = 8
	_episode_badge_panel.add_theme_stylebox_override("panel", b_style)
	var badge_text := String(_episode.get("episode_badge", ""))
	_episode_badge_panel.visible = _is_vertical and not badge_text.is_empty()
	_canvas_root.add_child(_episode_badge_panel)

	_episode_badge_label = Label.new()
	_episode_badge_label.text = badge_text
	_apply_font(_episode_badge_label, 28, Color("#f2dca8"), Color(0.02, 0.02, 0.03, 0.95), 3)
	_episode_badge_panel.add_child(_episode_badge_label)

	_scene_banner_label = Label.new()
	_scene_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_apply_font(_scene_banner_label, 30, Color("#d4e6ea"), Color(0.01, 0.02, 0.03, 0.95), 4)
	_scene_banner_label.visible = false
	_canvas_root.add_child(_scene_banner_label)

	# 12. 鎏金片名题字叠加层
	_title_overlay_root = Control.new()
	_title_overlay_root.modulate = Color(1, 1, 1, 0)
	_canvas_root.add_child(_title_overlay_root)

	_title_logo_rect = TextureRect.new()
	_title_logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title_logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title_logo_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_title_overlay_root.add_child(_title_logo_rect)

	_title_sub_label = Label.new()
	_title_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_title_sub_label, 42 if _is_vertical else 30, Color("#f4dc9e"), Color(0.02, 0.025, 0.035, 0.96), 5)
	_title_overlay_root.add_child(_title_sub_label)

	_title_note_label = Label.new()
	_title_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_title_note_label, 30 if _is_vertical else 22, Color("#b8d7e4"), Color(0.015, 0.02, 0.03, 0.95), 4)
	_title_overlay_root.add_child(_title_note_label)

	# 13. 蒙太奇小注题字
	_montage_caption_label = Label.new()
	_montage_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_montage_caption_label, 42 if _is_vertical else 38, Color("#f7e8c4"), Color(0.01, 0.018, 0.026, 0.96), 5)
	_montage_caption_label.modulate = Color(1, 1, 1, 0)
	_canvas_root.add_child(_montage_caption_label)

	# 14. 字幕区（竖屏严格避让抖音/红果底部 360px 文案栏和右侧 150px 互动栏）
	_subtitle_box = VBoxContainer.new()
	_subtitle_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_subtitle_box.add_theme_constant_override("separation", 8 if _is_vertical else 4)
	_subtitle_box.modulate = Color(1, 1, 1, 0)
	_canvas_root.add_child(_subtitle_box)

	_speaker_label = Label.new()
	_speaker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_speaker_label, 32 if _is_vertical else 24, Color("#f2cc7c"), Color(0.015, 0.02, 0.03, 0.98), 5)
	_subtitle_box.add_child(_speaker_label)

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_subtitle_label, 46 if _is_vertical else 36, Color("#fff7e4"), Color(0.01, 0.014, 0.024, 0.98), 7 if _is_vertical else 5)
	_subtitle_box.add_child(_subtitle_label)

	# 15. 进度线（仅实时预览显示）
	_progress_bar = ColorRect.new()
	_progress_bar.color = Color(0.86, 0.72, 0.44, 0.65)
	_progress_bar.visible = not _is_movie_mode
	_canvas_root.add_child(_progress_bar)

	# 16. 全片首尾黑幕
	_black_curtain = ColorRect.new()
	_black_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black_curtain.color = Color(0.0, 0.0, 0.0, 1.0)
	_canvas_root.add_child(_black_curtain)


func _apply_font(lbl: Label, px: int, color: Color, outline: Color, outline_px: int) -> void:
	if _font != null:
		lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", px)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", outline)
	lbl.add_theme_constant_override("outline_size", outline_px)


func _make_vertical_gradient(top_c: Color, bottom_c: Color) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	grad.colors = PackedColorArray([top_c, bottom_c])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 4
	tex.height = 256
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	return tex


func _layout_ui() -> void:
	var win_vp := get_viewport_rect().size
	if win_vp.x <= 10.0 or win_vp.y <= 10.0:
		return

	var vp := _stage_size()
	_canvas_root.size = vp
	if _is_vertical:
		if _rotate_vertical_movie:
			# 1:1 像素无损旋转嵌入 1920x1080 渲染画布，FFmpeg transpose=1 后得原生 1080x1920
			_canvas_root.rotation_degrees = -90.0
			_canvas_root.scale = Vector2.ONE
			_canvas_root.position = Vector2(0.0, win_vp.y)
		else:
			var sc := minf(win_vp.x / vp.x, win_vp.y / vp.y)
			_canvas_root.rotation_degrees = 0.0
			_canvas_root.scale = Vector2(sc, sc)
			_canvas_root.position = (win_vp - vp * sc) * 0.5
	else:
		_canvas_root.rotation_degrees = 0.0
		_canvas_root.scale = Vector2.ONE
		_canvas_root.position = Vector2.ZERO

	if _is_vertical:
		_top_grad.position = Vector2(0, 0)
		_top_grad.size = Vector2(vp.x, vp.y * 0.22)
		_bottom_grad.position = Vector2(0, vp.y * 0.66)
		_bottom_grad.size = Vector2(vp.x, vp.y * 0.34)

		_episode_badge_panel.position = Vector2(44, 118)
		_scene_banner_label.position = Vector2(48, 192)
		_scene_banner_label.size = Vector2(vp.x - 96, 52)

		var logo_w := vp.x * 0.84
		var logo_h := vp.y * 0.16
		_title_overlay_root.size = Vector2(logo_w, logo_h + 150.0)
		_title_overlay_root.position = Vector2((vp.x - logo_w) * 0.5, vp.y * 0.31)
		_title_overlay_root.pivot_offset = _title_overlay_root.size * 0.5
		_title_logo_rect.position = Vector2(0, 0)
		_title_logo_rect.size = Vector2(logo_w, logo_h)
		_title_sub_label.position = Vector2(0, logo_h + 16.0)
		_title_sub_label.size = Vector2(logo_w, 64.0)
		_title_note_label.position = Vector2(0, logo_h + 84.0)
		_title_note_label.size = Vector2(logo_w, 50.0)

		# 竖屏字幕放在 y=0.71..0.81（避开抖音/红果底部 360px 标题区与右侧 140px 按钮区）
		var sub_w := vp.x - 190.0
		_subtitle_box.position = Vector2(56.0, vp.y * 0.715)
		_subtitle_box.size = Vector2(sub_w, 210.0)
		_subtitle_label.custom_minimum_size = Vector2(sub_w, 0.0)

		var bw := vp.x * 0.86
		_action_banner_box.position = Vector2((vp.x - bw) * 0.5, vp.y * 0.19)
		_action_banner_box.size = Vector2(bw, 190.0)

		_montage_caption_label.position = Vector2(56.0, vp.y * 0.72)
		_montage_caption_label.size = Vector2(vp.x - 180.0, 80.0)
	else:
		var bar_h := roundf(vp.y * 0.088)
		var grad_h := roundf(vp.y * 0.20)
		_top_bar.position = Vector2(0, 0)
		_top_bar.size = Vector2(vp.x, bar_h)
		_bottom_bar.position = Vector2(0, vp.y - bar_h)
		_bottom_bar.size = Vector2(vp.x, bar_h)
		_top_grad.position = Vector2(0, bar_h - 2.0)
		_top_grad.size = Vector2(vp.x, grad_h)
		_bottom_grad.position = Vector2(0, vp.y - bar_h - grad_h + 2.0)
		_bottom_grad.size = Vector2(vp.x, grad_h)

		var logo_w := vp.x * 0.46
		var logo_h := vp.y * 0.25
		_title_overlay_root.size = Vector2(logo_w, logo_h + 110.0)
		_title_overlay_root.position = Vector2((vp.x - logo_w) * 0.5, vp.y * 0.24)
		_title_overlay_root.pivot_offset = _title_overlay_root.size * 0.5
		_title_logo_rect.position = Vector2(0, 0)
		_title_logo_rect.size = Vector2(logo_w, logo_h)
		_title_sub_label.position = Vector2(0, logo_h + 8.0)
		_title_sub_label.size = Vector2(logo_w, 54.0)
		_title_note_label.position = Vector2(0, logo_h + 62.0)
		_title_note_label.size = Vector2(logo_w, 40.0)

		_montage_caption_label.position = Vector2(vp.x * 0.12, vp.y - bar_h - 115.0)
		_montage_caption_label.size = Vector2(vp.x * 0.76, 66.0)

		var sub_w := vp.x * 0.80
		_subtitle_box.position = Vector2((vp.x - sub_w) * 0.5, vp.y - bar_h - 92.0)
		_subtitle_box.size = Vector2(sub_w, 120.0)
		_subtitle_label.custom_minimum_size = Vector2(sub_w, 0.0)

		var bw := vp.x * 0.65
		_action_banner_box.position = Vector2((vp.x - bw) * 0.5, vp.y * 0.17)
		_action_banner_box.size = Vector2(bw, 150.0)

	_progress_bar.position = Vector2(0, vp.y - 4.0)
	_progress_bar.size = Vector2(0.0, 4.0)


func _process(delta: float) -> void:
	if not _dump_times.is_empty():
		if _dump_wait_frames > 0:
			_dump_wait_frames -= 1
			return
		var img := get_viewport().get_texture().get_image()
		if _is_vertical and _rotate_vertical_movie:
			img.rotate_90(CLOCKWISE)
		DirAccess.make_dir_recursive_absolute(_dump_dir)
		var out_p := _dump_dir.path_join("check_%02d_t%.1f.png" % [_dump_idx, _dump_times[_dump_idx]])
		img.save_png(out_p)
		_dump_idx += 1
		if _dump_idx >= _dump_times.size():
			get_tree().quit(0)
			return
		_seek_to(_dump_times[_dump_idx])
		_dump_wait_frames = 3
		return

	if _finished or _paused:
		return
	var step := (1.0 / float(_episode.get("fps", 30))) if _is_movie_mode else minf(delta, 0.05)
	_elapsed += step
	_update_bgm_fades(step)

	if _elapsed >= _total_duration:
		_elapsed = _total_duration
		_update_frame(_elapsed, step)
		_finished = true
		if _is_movie_mode:
			get_tree().quit(0)
		return

	_update_frame(_elapsed, step)


func _update_bgm_fades(dt: float) -> void:
	for i in 2:
		var p := _bgm_players[i]
		var target := _bgm_target_dbs[i]
		var spd := _bgm_fade_speeds[i]
		if not is_equal_approx(p.volume_db, target):
			p.volume_db = move_toward(p.volume_db, target, spd * dt)
			if p.volume_db <= -79.0 and target <= -79.0 and p.playing:
				p.stop()


func _switch_bgm(bgm_cfg: Dictionary) -> void:
	var path: String = String(bgm_cfg.get("path", ""))
	if path.is_empty():
		return
	var target_db := float(bgm_cfg.get("db", -12.0))
	var fade := maxf(0.15, float(bgm_cfg.get("fade", 0.8)))
	if path == _current_bgm_path and _bgm_players[_active_bgm_slot].playing:
		_bgm_target_dbs[_active_bgm_slot] = target_db
		_bgm_fade_speeds[_active_bgm_slot] = absf(_bgm_players[_active_bgm_slot].volume_db - target_db) / fade
		return
	var stream := _preload_audio(path)
	if stream == null:
		return
	var old_slot := _active_bgm_slot
	var new_slot := 1 - _active_bgm_slot
	_active_bgm_slot = new_slot
	_current_bgm_path = path

	_bgm_target_dbs[old_slot] = -80.0
	_bgm_fade_speeds[old_slot] = absf(_bgm_players[old_slot].volume_db - (-80.0)) / fade

	var np := _bgm_players[new_slot]
	np.stop()
	np.stream = stream
	np.volume_db = -42.0
	np.play(0.0)
	_bgm_target_dbs[new_slot] = target_db
	_bgm_fade_speeds[new_slot] = absf(target_db - (-42.0)) / fade


func _play_voice(path: String, db: float, source_start: float = 0.0) -> void:
	var stream := _preload_audio(path)
	if stream == null:
		return
	_voice_player.stop()
	_voice_player.stream = stream
	_voice_player.volume_db = db
	_voice_player.play(clampf(source_start, 0.0, maxf(0.0, stream.get_length() - 0.02)))


func _play_sfx(path: String, db: float) -> void:
	var stream := _preload_audio(path)
	if stream == null:
		return
	for sp in _sfx_pool:
		if not sp.playing:
			sp.stream = stream
			sp.volume_db = db
			sp.play(0.0)
			return
	var fallback := _sfx_pool[0]
	fallback.stop()
	fallback.stream = stream
	fallback.volume_db = db
	fallback.play(0.0)


func _find_beat_index(t: float) -> int:
	for i in range(_beats.size()):
		var st := _beat_starts[i]
		var dur := float(_beats[i].get("duration", 3.0))
		if t >= st and t < st + dur:
			return i
	return max(_beats.size() - 1, 0)


func _create_hero_rig(field_skin: bool) -> Node2D:
	var lar := get_node_or_null("/root/LayeredAppearanceRuntime")
	if lar == null:
		return null
	if not bool(lar.call("_load_assets", false)):
		return null
	var pose: Node2D = LayeredPose.new()
	pose.call("configure", lar.get("manifest"), lar.get("textures"), field_skin)
	return pose


func _clear_sprite_stage() -> void:
	for item in _prop_nodes:
		var n: Node = item.get("node")
		if is_instance_valid(n):
			n.queue_free()
	_prop_nodes.clear()
	for item in _sprite_nodes:
		var n: Node = item.get("node")
		if is_instance_valid(n):
			n.queue_free()
		var sw: Node = item.get("sword")
		if is_instance_valid(sw):
			sw.queue_free()
		var rh: Node = item.get("rig_holder")
		if is_instance_valid(rh):
			rh.queue_free()
	_sprite_nodes.clear()
	_ground_shadow_fx.shadows.clear()
	_ground_shadow_fx.queue_redraw()
	_burst_vfx_rect.modulate = Color(1, 1, 1, 0)


func _enter_beat(idx: int) -> void:
	if idx < 0 or idx >= _beats.size():
		return
	_current_beat_idx = idx
	var beat: Dictionary = _beats[idx]
	var btype: String = String(beat.get("type", "cg"))

	var bgm_cfg: Dictionary = beat.get("bgm", {})
	if not bgm_cfg.is_empty() and not _fired_bgm_beats.has(idx):
		_fired_bgm_beats[idx] = true
		_switch_bgm(bgm_cfg)

	for child in _actor_layer.get_children():
		child.queue_free()
	_actor_nodes.clear()
	_clear_sprite_stage()

	_title_card_root.visible = (btype == "title_card")
	_sprite_stage_layer.visible = (btype in ["sprite_scene", "sprite_duel"])
	_action_layer.visible = (btype in ["action", "sprite_duel"])
	_action_hero_sword.visible = false
	_action_hero_rig_holder.visible = (btype == "sprite_duel")
	_action_hero_rect.visible = (btype == "action")
	_bg_rect.visible = (btype != "title_card")
	_insert_bg_rect.modulate = Color(1, 1, 1, 0)
	_insert_bg_rect.texture = null
	_montage_caption_label.modulate = Color(1, 1, 1, 0)
	_title_overlay_root.modulate = Color(1, 1, 1, 0)
	_impact_flash_rect.color = Color(1, 1, 1, 0)
	_pip_panel.visible = false

	# 顶部地点横幅
	var sbanner := String(beat.get("scene_banner", ""))
	_scene_banner_label.visible = _is_vertical and not sbanner.is_empty()
	_scene_banner_label.text = sbanner
	_episode_badge_panel.visible = not bool(beat.get("hide_badge", false))

	# 背景贴图与氛围着色
	var bg_path := String(beat.get("bg", ""))
	if not bg_path.is_empty():
		_bg_rect.texture = _preload_tex(bg_path)
	var bg_tint_arr: Array = beat.get("bg_tint", [])
	if bg_tint_arr.size() == 4:
		_bg_rect.modulate = Color(float(bg_tint_arr[0]), float(bg_tint_arr[1]), float(bg_tint_arr[2]), float(bg_tint_arr[3]))
	else:
		_bg_rect.modulate = Color.WHITE

	var dim := float(beat.get("bg_dim", 0.0))
	_bg_dim_rect.color = Color(0.012, 0.018, 0.028, clampf(1.0 - dim, 0.0, 0.85) if dim > 0.0 else 0.0)

	var ibg: Dictionary = beat.get("insert_bg", {})
	if not ibg.is_empty():
		_insert_bg_rect.texture = _preload_tex(String(ibg.get("path", "")))

	# 水墨章节幕卡
	if btype == "title_card":
		var card: Dictionary = beat.get("card", {})
		_card_tag_label.text = String(card.get("tag", ""))
		_card_title_label.text = String(card.get("title", ""))
		_card_note_label.text = String(card.get("note", ""))

	# 实景精灵演出物件与精灵初始化
	if btype == "sprite_scene":
		for pr_cfg in beat.get("props", []):
			var prect := TextureRect.new()
			prect.texture = _preload_tex(String(pr_cfg.get("texture", "")))
			prect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			prect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			prect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			_sprite_stage_layer.add_child(prect)
			_prop_nodes.append({"node": prect, "cfg": pr_cfg})

		for sp_cfg in beat.get("sprites", []):
			var kind := String(sp_cfg.get("kind", "seq"))
			if kind == "hero_rig":
				var clip_name := String(sp_cfg.get("clip", "ready_sword"))
				var use_field := clip_name in ["walk", "walk_up", "walk_down", "idle", "idle_up", "idle_down"]
				var holder := Node2D.new()
				var pose := _create_hero_rig(use_field)
				if pose != null:
					holder.add_child(pose)
				_sprite_stage_layer.add_child(holder)
				_sprite_nodes.append({"node": null, "sword": null, "rig_holder": holder, "rig_pose": pose, "cfg": sp_cfg})
				continue

			var srect := TextureRect.new()
			srect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			srect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			srect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			srect.flip_h = bool(sp_cfg.get("flip_h", false))
			_sprite_stage_layer.add_child(srect)

			var sword_sp: Sprite2D = null
			if kind in ["hero_ready_sword", "hero_sword_form"]:
				sword_sp = Sprite2D.new()
				sword_sp.texture = _preload_tex(IRON_SWORD_TEX)
				sword_sp.centered = false
				sword_sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				_sprite_stage_layer.add_child(sword_sp)

			_sprite_nodes.append({"node": srect, "sword": sword_sp, "rig_holder": null, "rig_pose": null, "cfg": sp_cfg})

		_sprite_stage_layer.move_child(_burst_vfx_rect, _sprite_stage_layer.get_child_count() - 1)

		var pip: Dictionary = beat.get("pip_actor", {})
		if not pip.is_empty():
			var base_tex := _preload_tex(String(pip.get("texture", "")))
			var reg: Array = pip.get("region", [])
			if base_tex != null and reg.size() == 4:
				var atlas := AtlasTexture.new()
				atlas.atlas = base_tex
				atlas.region = Rect2(float(reg[0]), float(reg[1]), float(reg[2]), float(reg[3]))
				atlas.filter_clip = true
				_pip_rect.texture = atlas
			else:
				_pip_rect.texture = base_tex

	# 舞台立绘
	if btype == "stage":
		for act_cfg in beat.get("actors", []):
			var rect := TextureRect.new()
			var base_tex := _preload_tex(String(act_cfg.get("texture", "")))
			var reg: Array = act_cfg.get("region", [])
			if base_tex != null and reg.size() == 4:
				var atlas := AtlasTexture.new()
				atlas.atlas = base_tex
				atlas.region = Rect2(float(reg[0]), float(reg[1]), float(reg[2]), float(reg[3]))
				atlas.filter_clip = true
				rect.texture = atlas
			else:
				rect.texture = base_tex
			rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			rect.flip_h = bool(act_cfg.get("flip_h", false))
			_actor_layer.add_child(rect)
			_actor_nodes.append({"node": rect, "cfg": act_cfg})

	# 兼容旧横屏 action 模式
	if btype == "action":
		var afx: Dictionary = beat.get("action_fx", {})
		_action_hero_rect.texture = _preload_tex(String(afx.get("hero_tex", "")))
		_action_hero_rect.flip_h = true
		_action_enemy_rect.texture = _preload_tex(String(afx.get("enemy_tex", "")))
		_action_enemy_rect.flip_h = true
		_action_vfx_rect.texture = null
		_action_vfx_rect.modulate = Color(1, 1, 1, 0)
		_action_title_label.text = String(afx.get("skill_title", ""))
		_action_sub_label.text = String(afx.get("skill_sub", ""))
		_action_banner_box.modulate = Color(1, 1, 1, 0)

	# 新版全多帧精灵武打对决模式
	if btype == "sprite_duel":
		var dl: Dictionary = beat.get("duel", {})
		_action_hero_rect.flip_h = false
		_action_enemy_rect.flip_h = false
		_action_vfx_rect.texture = null
		_action_vfx_rect.modulate = Color(1, 1, 1, 0)
		_action_title_label.text = String(dl.get("skill_title", ""))
		_action_sub_label.text = String(dl.get("skill_sub", ""))
		_action_banner_box.modulate = Color(1, 1, 1, 0)

	# 片名叠加
	var tov: Dictionary = beat.get("title_overlay", {})
	if not tov.is_empty():
		_title_logo_rect.texture = _preload_tex(String(tov.get("logo", "")))
		_title_sub_label.text = String(tov.get("sub_title", ""))
		_title_note_label.text = String(tov.get("note", ""))


func _update_frame(t: float, _dt: float) -> void:
	if _beats.is_empty():
		return
	var idx := _find_beat_index(t)
	if idx != _current_beat_idx:
		_enter_beat(idx)

	var beat: Dictionary = _beats[idx]
	var local_t := maxf(0.0, t - _beat_starts[idx])
	var dur := maxf(0.1, float(beat.get("duration", 3.0)))
	var u := clampf(local_t / dur, 0.0, 1.0)
	var btype := String(beat.get("type", "cg"))
	var vp := _stage_size()
	var bar_h := 0.0 if _is_vertical else roundf(vp.y * 0.088)

	# 1. 触发语音与音效
	var voices: Array = beat.get("voices", [])
	for vi in range(voices.size()):
		var vkey := "%d_v_%d" % [idx, vi]
		var vcfg: Dictionary = voices[vi]
		if not _fired_voices.has(vkey) and local_t >= float(vcfg.get("at", 0.0)):
			_fired_voices[vkey] = true
			_play_voice(String(vcfg.get("path", "")), float(vcfg.get("db", 2.0)), float(vcfg.get("source_start", 0.0)))

	var sfxs: Array = beat.get("sfx", [])
	for si in range(sfxs.size()):
		var skey := "%d_s_%d" % [idx, si]
		var scfg: Dictionary = sfxs[si]
		if not _fired_sfx.has(skey) and local_t >= float(scfg.get("at", 0.0)):
			_fired_sfx[skey] = true
			_play_sfx(String(scfg.get("path", "")), float(scfg.get("db", -5.0)))

	# 2. 更新背景运镜
	var wipe_progress := -1.0
	if btype == "montage":
		wipe_progress = _update_montage(beat, local_t, vp)
	elif btype != "title_card":
		_apply_ken_burns(
			_bg_rect, vp, u,
			float(beat.get("zoom_from", 1.06)),
			float(beat.get("zoom_to", 1.14)),
			_vec2(beat.get("pan_from", [0.0, 0.0])),
			_vec2(beat.get("pan_to", [0.0, 0.0]))
		)

	# 3. 更新中段穿插空镜
	var ibg: Dictionary = beat.get("insert_bg", {})
	if not ibg.is_empty() and _insert_bg_rect.texture != null:
		var ifr := float(ibg.get("from", 0.0))
		var ito := float(ibg.get("to", 0.0))
		var ifad := maxf(0.1, float(ibg.get("fade", 0.5)))
		var ia := 0.0
		if local_t >= ifr and local_t <= ito:
			ia = minf(_smoothstep(0.0, 1.0, (local_t - ifr) / ifad), _smoothstep(0.0, 1.0, (ito - local_t) / ifad))
		_insert_bg_rect.modulate = Color(1, 1, 1, ia)
		if ia > 0.001:
			var iu := clampf((local_t - ifr) / maxf(0.1, ito - ifr), 0.0, 1.0)
			_apply_ken_burns(_insert_bg_rect, vp, iu, 1.05, 1.18, Vector2(-0.15, -0.05), Vector2(0.18, 0.06))

	# 4. 更新实景精灵演出层（sprite_scene）
	if btype == "sprite_scene":
		_update_sprite_scene(beat, local_t, dur, vp)

	# 5. 更新舞台立绘层（stage）
	if btype == "stage":
		_update_stage_actors(local_t, vp, bar_h)

	# 6. 更新武打层（action / sprite_duel）
	var action_speed_lines := bool(beat.get("speed_lines", false))
	var shake_strength := 0.0
	if btype == "action":
		var res := _update_action_beat(beat, local_t, vp, bar_h)
		action_speed_lines = bool(res.get("speed_lines", false))
		shake_strength = maxf(shake_strength, float(res.get("shake", 0.0)))
	elif btype == "sprite_duel":
		var res := _update_sprite_duel(beat, local_t, vp)
		action_speed_lines = bool(res.get("speed_lines", false))
		shake_strength = maxf(shake_strength, float(res.get("shake", 0.0)))

	# 7. 通用镜头震动
	var shake_cfg: Dictionary = beat.get("shake", {})
	if not shake_cfg.is_empty():
		var sa := float(shake_cfg.get("at", 0.0))
		var sd := maxf(0.05, float(shake_cfg.get("duration", 0.3)))
		if local_t >= sa and local_t <= sa + sd:
			var decay := 1.0 - (local_t - sa) / sd
			shake_strength = maxf(shake_strength, float(shake_cfg.get("strength", 12.0)) * decay)

	if shake_strength > 0.1:
		var ox := sin(t * 97.3) * shake_strength
		var oy := cos(t * 113.7) * shake_strength * 0.72
		_stage_shake_root.position = Vector2(ox, oy)
	else:
		_stage_shake_root.position = Vector2.ZERO

	# 8. 剑光划镜
	var sw: Dictionary = beat.get("sword_wipe", {})
	if not sw.is_empty():
		var sw_at := float(sw.get("at", 0.0))
		if local_t >= sw_at and local_t <= sw_at + 0.55:
			wipe_progress = clampf((local_t - sw_at) / 0.55, 0.0, 1.0)

	# 9. 动态氛围层
	_atmosphere_fx.timeline_t = t
	_atmosphere_fx.atmosphere = String(beat.get("atmosphere", "mist"))
	_atmosphere_fx.sword_wipe_p = wipe_progress
	_atmosphere_fx.speed_lines_active = action_speed_lines
	_atmosphere_fx.queue_redraw()

	# 10. 片名叠加层
	var tov: Dictionary = beat.get("title_overlay", {})
	if not tov.is_empty():
		var tf := float(tov.get("from", 0.3))
		var tt := float(tov.get("to", dur))
		if local_t >= tf and local_t <= tt:
			var a_in := _smoothstep(0.0, 1.0, (local_t - tf) / 0.65)
			var a_out := _smoothstep(0.0, 1.0, (tt - local_t) / 0.50)
			var ta := minf(a_in, a_out)
			var sc := lerpf(1.08, 1.0, a_in)
			_title_overlay_root.scale = Vector2(sc, sc)
			_title_overlay_root.modulate = Color(1, 1, 1, ta)
		else:
			_title_overlay_root.modulate = Color(1, 1, 1, 0)
	else:
		_title_overlay_root.modulate = Color(1, 1, 1, 0)

	# 11. 字幕更新
	_update_subtitles(beat, local_t)

	# 12. 单镜黑幕过渡 + 首尾黑幕 + 结尾 BGM 淡出
	var fade_in := float(beat.get("fade_in", 0.25))
	var fade_out := float(beat.get("fade_out", 0.25))
	var beat_black := 0.0
	if fade_in > 0.001 and local_t < fade_in:
		beat_black = maxf(beat_black, 1.0 - _smoothstep(0.0, 1.0, local_t / fade_in))
	if fade_out > 0.001 and local_t > dur - fade_out:
		beat_black = maxf(beat_black, _smoothstep(0.0, 1.0, (local_t - (dur - fade_out)) / fade_out))
	_beat_fade_curtain.color.a = beat_black * 0.90

	var master_curtain := 0.0
	var head_fade := maxf(0.0, float(_episode.get("opening_fade", 0.25)))
	var tail_fade := maxf(0.0, float(_episode.get("closing_fade", 1.10)))
	if t < head_fade:
		master_curtain = 1.0 - _smoothstep(0.0, 1.0, t / head_fade)
	elif tail_fade > 0.0 and t > _total_duration - tail_fade:
		var out_p := clampf((t - (_total_duration - tail_fade)) / tail_fade, 0.0, 1.0)
		master_curtain = _smoothstep(0.0, 1.0, out_p)
		_bgm_target_dbs[_active_bgm_slot] = -60.0
		_bgm_fade_speeds[_active_bgm_slot] = 48.0
	_black_curtain.color.a = master_curtain
	_progress_bar.size.x = vp.x * clampf(t / maxf(0.1, _total_duration), 0.0, 1.0)


func _update_sprite_scene(beat: Dictionary, local_t: float, dur: float, vp: Vector2) -> void:
	var shadows: Array[Dictionary] = []

	# 1. 实景物件（如残碑、路边写实尸体）
	for item in _prop_nodes:
		var prect: TextureRect = item["node"]
		var cfg: Dictionary = item["cfg"]
		if prect.texture == null:
			continue
		var p := _vec2(cfg.get("pos", [0.5, 0.6]))
		var pw := vp.x * float(cfg.get("width", 0.30))
		var tex_sz := prect.texture.get_size()
		var ph := pw * (tex_sz.y / maxf(1.0, tex_sz.x))
		prect.size = Vector2(pw, ph)
		prect.position = Vector2(p.x * vp.x - pw * 0.5, p.y * vp.y - ph * 0.5)
		shadows.append({"pos": Vector2(p.x * vp.x, p.y * vp.y + ph * 0.28), "rx": pw * 0.44, "ry": ph * 0.22, "a": 0.42})

	# 2. 多帧角色精灵演出（官方 LayeredPose 持剑/步行骨骼、木剑练招、半蹲验尸、红缨枪冲刺等）
	for item in _sprite_nodes:
		var cfg: Dictionary = item["cfg"]
		var st := float(cfg.get("start_at", 0.0))
		var en := float(cfg.get("end_at", dur + 1.0))
		var active := local_t >= st and local_t < en
		var kind := String(cfg.get("kind", "seq"))

		if kind == "hero_rig":
			var holder: Node2D = item["rig_holder"]
			var pose: Node2D = item["rig_pose"]
			if holder != null:
				holder.visible = active
			if not active or holder == null or pose == null:
				continue
			var seg_t := local_t - st
			var seg_dur := maxf(0.1, minf(en, dur) - st)
			var seg_u := clampf(seg_t / seg_dur, 0.0, 1.0)
			var pos_norm := _vec2(cfg.get("pos_from", [0.5, 0.6])).lerp(_vec2(cfg.get("pos_to", [0.5, 0.6])), seg_u)
			var target_h := vp.y * float(cfg.get("height", 0.25))
			var clip_name := String(cfg.get("clip", "ready_sword"))
			var weapon_id := String(cfg.get("weapon", "plain_sword"))
			var sheathed := bool(cfg.get("sheathed", false))
			var facing := int(cfg.get("facing", 1))
			var fps := float(cfg.get("fps", 8.0))
			var do_loop := bool(cfg.get("loop", true))
			var frames_count := 8 if clip_name.begins_with("walk") else 4
			var raw_idx := int(floor(seg_t * fps))
			var fidx := (raw_idx % frames_count) if do_loop else clampi(raw_idx, 0, frames_count - 1)
			var foot_pos := Vector2(pos_norm.x * vp.x, pos_norm.y * vp.y)
			var rig_sc := target_h / HERO_SOURCE_HEIGHT
			holder.position = foot_pos
			holder.scale = Vector2(rig_sc, rig_sc)
			pose.call("show_pose", weapon_id, clip_name, fidx, facing, _elapsed, sheathed, false)
			shadows.append({"pos": Vector2(foot_pos.x, foot_pos.y + 4.0), "rx": target_h * 0.24, "ry": target_h * 0.038, "a": 0.28})
			continue

		var srect: TextureRect = item["node"]
		var sword_sp: Sprite2D = item["sword"]
		srect.visible = active
		if sword_sp != null:
			sword_sp.visible = false
		if not active:
			continue

		var seg_t := local_t - st
		var seg_dur := maxf(0.1, minf(en, dur) - st)
		var seg_u := clampf(seg_t / seg_dur, 0.0, 1.0)
		var pos_norm := _vec2(cfg.get("pos_from", [0.5, 0.6])).lerp(_vec2(cfg.get("pos_to", [0.5, 0.6])), seg_u)
		var target_h := vp.y * float(cfg.get("height", 0.26))
		var fps := float(cfg.get("fps", 8.0))
		var do_loop := bool(cfg.get("loop", true))

		var cell_w := 1.0
		var cell_h := 1.0
		var hand_local := Vector2.ZERO
		var sword_angle := 0.0
		var has_sword := false

		if kind == "hero_walk":
			var fidx := int(floor(seg_t * fps)) % HERO_WALK_REGIONS.size()
			var reg: Rect2 = HERO_WALK_REGIONS[fidx]
			var atlas := AtlasTexture.new()
			atlas.atlas = _preload_tex(HERO_WALK_SHEET)
			atlas.region = reg
			atlas.filter_clip = true
			srect.texture = atlas
			cell_w = reg.size.x
			cell_h = reg.size.y
		elif kind == "hero_ready_sword":
			var sheet := _preload_tex(HERO_READY_SWORD_SHEET)
			var fidx := int(floor(seg_t * fps)) % 4
			var fw := sheet.get_width() / 4.0
			var fh := float(sheet.get_height())
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(fidx * fw, 0, fw, fh)
			atlas.filter_clip = true
			srect.texture = atlas
			cell_w = fw
			cell_h = fh
			hand_local = Vector2(fw * 0.59, fh * 0.48)
			sword_angle = 44.0
			has_sword = true
		elif kind == "hero_sword_form":
			var sheet := _preload_tex(HERO_SWORD_FORM_SHEET)
			var raw_idx := int(floor(seg_t * fps))
			var fidx := (raw_idx % 4) if do_loop else clampi(raw_idx, 0, 3)
			var fdata: Dictionary = HERO_SWORD_FORM_FRAMES[fidx]
			var reg: Rect2 = fdata["region"]
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = reg
			atlas.filter_clip = true
			srect.texture = atlas
			cell_w = reg.size.x
			cell_h = reg.size.y
			hand_local = fdata["near"]
			sword_angle = float(fdata["angle"])
			has_sword = true
		elif kind == "grid":
			var sheet := _preload_tex(String(cfg.get("texture", "")))
			var cols := maxi(1, int(cfg.get("cols", 2)))
			var rows := maxi(1, int(cfg.get("rows", 2)))
			var indices: Array = cfg.get("frame_indices", [0])
			var raw_idx := int(floor(seg_t * fps))
			var pick := (raw_idx % indices.size()) if do_loop else clampi(raw_idx, 0, indices.size() - 1)
			var gidx := int(indices[pick])
			var cw := float(sheet.get_width()) / float(cols)
			var ch := float(sheet.get_height()) / float(rows)
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2((gidx % cols) * cw, int(gidx / cols) * ch, cw, ch)
			atlas.filter_clip = true
			srect.texture = atlas
			cell_w = cw
			cell_h = ch
		elif kind == "seq":
			var flist: Array = cfg.get("frames", [])
			if not flist.is_empty():
				var raw_idx := int(floor(seg_t * fps))
				var pick := (raw_idx % flist.size()) if do_loop else clampi(raw_idx, 0, flist.size() - 1)
				var tex := _preload_tex(String(flist[pick]))
				srect.texture = tex
				if tex != null:
					cell_w = float(tex.get_width())
					cell_h = float(tex.get_height())

		var target_w := target_h * (cell_w / maxf(1.0, cell_h))
		var foot_pos := Vector2(pos_norm.x * vp.x, pos_norm.y * vp.y)
		srect.size = Vector2(target_w, target_h)
		srect.position = Vector2(foot_pos.x - target_w * 0.5, foot_pos.y - target_h * 0.92)
		shadows.append({"pos": Vector2(foot_pos.x, foot_pos.y + 4.0), "rx": target_w * 0.30, "ry": target_h * 0.042, "a": 0.28})

		if has_sword and sword_sp != null and sword_sp.texture != null:
			_place_held_sword(sword_sp, srect.position, srect.size, Vector2(cell_w, cell_h), hand_local, sword_angle, target_h * 0.62)

	_ground_shadow_fx.shadows = shadows
	_ground_shadow_fx.queue_redraw()

	# 3. 剑气特效叠加（vfx_burst）
	var vb: Dictionary = beat.get("vfx_burst", {})
	if not vb.is_empty():
		var vat := float(vb.get("at", 0.0))
		var vdur := maxf(0.1, float(vb.get("duration", 0.8)))
		if local_t >= vat and local_t <= vat + vdur:
			var sheet := _preload_tex(String(vb.get("sheet", "")))
			var vp_p := clampf((local_t - vat) / vdur, 0.0, 0.999)
			var fidx := int(floor(vp_p * 4.0))
			var fw := sheet.get_width() * 0.5
			var fh := sheet.get_height() * 0.5
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2((fidx % 2) * fw, int(fidx / 2) * fh, fw, fh)
			_burst_vfx_rect.texture = atlas
			var pnorm := _vec2(vb.get("pos", [0.5, 0.5]))
			var vsz := vp.x * float(vb.get("size", 0.85))
			_burst_vfx_rect.size = Vector2(vsz, vsz)
			_burst_vfx_rect.position = Vector2(pnorm.x * vp.x - vsz * 0.5, pnorm.y * vp.y - vsz * 0.5)
			_burst_vfx_rect.modulate = Color(1.25, 1.35, 1.45, sin(vp_p * PI))
		else:
			_burst_vfx_rect.modulate = Color(1, 1, 1, 0)
	else:
		_burst_vfx_rect.modulate = Color(1, 1, 1, 0)

	# 4. 漫画画中画特写框（pip_actor）
	var pip: Dictionary = beat.get("pip_actor", {})
	if not pip.is_empty() and _pip_rect.texture != null:
		var pfrom := float(pip.get("from", 0.2))
		var pto := float(pip.get("to", dur))
		if local_t >= pfrom and local_t <= pto:
			_pip_panel.visible = true
			var side := String(pip.get("side", "right"))
			var pin := _ease_out_cubic(clampf((local_t - pfrom) / 0.35, 0.0, 1.0))
			var pout := _smoothstep(0.0, 1.0, (pto - local_t) / 0.30)
			var pw := vp.x * 0.31 if _is_vertical else vp.x * 0.17
			var ph := pw * 1.24
			var target_x := (vp.x - pw - 44.0) if side == "right" else 44.0
			var slide := (1.0 - pin) * (110.0 if side == "right" else -110.0)
			var target_y := vp.y * 0.125 if _is_vertical else vp.y * 0.14
			_pip_panel.size = Vector2(pw, ph)
			_pip_panel.position = Vector2(target_x + slide, target_y)
			_pip_panel.modulate = Color(1, 1, 1, minf(pin, pout))
			_pip_rect.flip_h = (side == "right")
		else:
			_pip_panel.visible = false
	else:
		_pip_panel.visible = false


func _place_held_sword(sword_sp: Sprite2D, rect_pos: Vector2, rect_sz: Vector2, cell_sz: Vector2, hand_local: Vector2, angle_deg: float, sword_len: float) -> void:
	var scale_x := rect_sz.x / maxf(1.0, cell_sz.x)
	var scale_y := rect_sz.y / maxf(1.0, cell_sz.y)
	var hand_world := rect_pos + Vector2(hand_local.x * scale_x, hand_local.y * scale_y)
	var stex_sz := sword_sp.texture.get_size()
	var sc := sword_len / maxf(1.0, stex_sz.y)
	sword_sp.visible = true
	sword_sp.scale = Vector2(sc, sc)
	sword_sp.offset = Vector2(-stex_sz.x * 0.5, -stex_sz.y * 0.78)
	sword_sp.position = hand_world
	sword_sp.rotation_degrees = angle_deg


func _update_sprite_duel(beat: Dictionary, local_t: float, vp: Vector2) -> Dictionary:
	var dl: Dictionary = beat.get("duel", {})
	var clash_at := float(dl.get("clash_at", 1.75))
	var slash_at := float(dl.get("slash_at", 3.55))
	var hit_at := float(dl.get("hit_at", 4.35))
	var defeat_at := float(dl.get("defeat_at", 5.85))

	var hero_h := vp.y * (0.31 if _is_vertical else 0.52)
	var enemy_h := vp.y * (0.33 if _is_vertical else 0.54)
	var foot_y := vp.y * (0.61 if _is_vertical else 0.80)

	var hero_x := vp.x * 0.25
	var enemy_x := vp.x * 0.78
	var speed_lines := false
	var shake := 0.0

	# 角色当前动作帧
	var hero_use_form := false
	var hero_form_idx := 0
	var hero_ready_idx := int(floor(local_t * 6.5)) % 4

	var enemy_clip := "ready"
	var enemy_fidx := 1

	if local_t < clash_at:
		# 阶段 1：散兵红缨枪疾冲突刺，冷孤云持剑稳守迎敌
		var p := _ease_out_cubic(clampf(local_t / clash_at, 0.0, 1.0))
		hero_x = lerpf(vp.x * 0.16, vp.x * 0.34, p)
		enemy_x = lerpf(vp.x * 0.90, vp.x * 0.64, p)
		if local_t < clash_at - 0.55:
			enemy_clip = "move"
			enemy_fidx = (int(floor(local_t * 8.0)) % 4) + 1
		else:
			enemy_clip = "attack"
			var ap := clampf((local_t - (clash_at - 0.55)) / 0.55, 0.0, 0.999)
			enemy_fidx = int(floor(ap * 4.0)) + 1
			hero_use_form = true
			hero_form_idx = 0 if ap < 0.5 else 1
		speed_lines = local_t > clash_at - 0.65
	elif local_t < slash_at:
		# 阶段 2：金铁交鸣震退 + 蓄势亮招「扫 叶 式」
		var p := _ease_out_cubic(clampf((local_t - clash_at) / (slash_at - clash_at), 0.0, 1.0))
		hero_x = lerpf(vp.x * 0.34, vp.x * 0.24, p)
		enemy_x = lerpf(vp.x * 0.64, vp.x * 0.73, p)
		enemy_clip = "ready"
		enemy_fidx = (int(floor(local_t * 5.0)) % 4) + 1
		if local_t < clash_at + 0.35:
			shake = 22.0 * (1.0 - (local_t - clash_at) / 0.35)
		if local_t > slash_at - 0.45:
			hero_use_form = true
			hero_form_idx = 0
			speed_lines = true
	elif local_t < defeat_at:
		# 阶段 3：扫叶式四帧剑招突进连斩 + 散兵中剑受击 4 帧踉跄
		var dash_p := _ease_out_cubic(clampf((local_t - slash_at) / 0.48, 0.0, 1.0))
		hero_x = lerpf(vp.x * 0.24, vp.x * 0.45, dash_p)
		hero_use_form = true
		var fp := clampf((local_t - slash_at) / 1.05, 0.0, 0.999)
		hero_form_idx = clampi(int(floor(fp * 4.0)), 0, 3)
		speed_lines = local_t < hit_at + 0.65

		if local_t < hit_at:
			enemy_x = vp.x * 0.73
			enemy_clip = "attack"
			enemy_fidx = 1
		else:
			var hp := clampf((local_t - hit_at) / (defeat_at - hit_at), 0.0, 0.999)
			enemy_x = lerpf(vp.x * 0.73, vp.x * 0.79, _ease_out_cubic(hp))
			enemy_clip = "hit"
			enemy_fidx = clampi(int(floor(hp * 4.0)) + 1, 1, 4)
			if local_t < hit_at + 0.50:
				shake = 30.0 * (1.0 - (local_t - hit_at) / 0.50)
	else:
		# 阶段 4：散兵 4 帧伏地倒下、红缨枪落地，冷孤云收剑肃立！
		var dp := clampf((local_t - defeat_at) / 1.25, 0.0, 0.999)
		hero_x = lerpf(vp.x * 0.44, vp.x * 0.30, _ease_out_cubic(dp))
		enemy_x = vp.x * 0.67
		enemy_clip = "defeat"
		enemy_fidx = clampi(int(floor(dp * 4.0)) + 1, 1, 4)

	# 应用游戏官方 LayeredPose 英雄持剑骨骼（铁剑 plain_sword + 手指压剑柄零穿帮）
	_action_hero_rect.visible = false
	_action_hero_sword.visible = false
	_action_hero_rig_holder.visible = true
	if _action_hero_rig_pose != null:
		var hero_clip := "fast_sword_group" if hero_use_form else "ready_sword"
		var hero_fidx := hero_form_idx if hero_use_form else hero_ready_idx
		var rig_sc := (hero_h * 0.86) / HERO_SOURCE_HEIGHT
		_action_hero_rig_holder.position = Vector2(hero_x, foot_y)
		_action_hero_rig_holder.scale = Vector2(rig_sc, rig_sc)
		_action_hero_rig_pose.call("show_pose", "plain_sword", hero_clip, hero_fidx, 1, _elapsed, false, false)

	# 应用江湖散兵 20 帧序列贴图
	var etex := _preload_tex("%s%s_%02d.png" % [THUG_ROOT, enemy_clip, enemy_fidx])
	_action_enemy_rect.texture = etex
	var ew := enemy_h * (768.0 / 576.0)
	_action_enemy_rect.size = Vector2(ew, enemy_h)
	_action_enemy_rect.position = Vector2(enemy_x - ew * 0.5, foot_y - enemy_h * 0.90)
	_action_enemy_rect.modulate = Color(1.15, 0.78, 0.78, 1.0) if (enemy_clip == "hit" and local_t < hit_at + 0.35) else Color.WHITE

	# 脚底柔和环境投影
	_ground_shadow_fx.shadows = [
		{"pos": Vector2(hero_x, foot_y + 4.0), "rx": hero_h * 0.22, "ry": hero_h * 0.036, "a": 0.28},
		{"pos": Vector2(enemy_x, foot_y + 4.0), "rx": ew * (0.34 if enemy_clip == "defeat" else 0.24), "ry": enemy_h * 0.038, "a": 0.28},
	]
	_ground_shadow_fx.queue_redraw()

	# 招式水墨大字「扫 叶 式」
	if local_t >= clash_at + 0.60 and local_t <= hit_at + 0.90:
		var bin := _smoothstep(0.0, 1.0, (local_t - (clash_at + 0.60)) / 0.28)
		var bout := _smoothstep(0.0, 1.0, ((hit_at + 0.90) - local_t) / 0.35)
		_action_banner_box.modulate = Color(1, 1, 1, minf(bin, bout))
		_action_banner_box.scale = Vector2.ONE * lerpf(1.24, 1.0, bin)
		_action_banner_box.pivot_offset = _action_banner_box.size * 0.5
	else:
		_action_banner_box.modulate = Color(1, 1, 1, 0)

	# 银蓝四帧剑气斜劈
	var vfx_sheet := _preload_tex(String(dl.get("vfx_sheet", "")))
	if vfx_sheet != null and local_t >= slash_at + 0.15 and local_t <= slash_at + 1.35:
		var vp_p := clampf((local_t - (slash_at + 0.15)) / 1.20, 0.0, 0.999)
		var fidx := int(floor(vp_p * 4.0))
		var fw := vfx_sheet.get_width() * 0.5
		var fh := vfx_sheet.get_height() * 0.5
		var atlas := AtlasTexture.new()
		atlas.atlas = vfx_sheet
		atlas.region = Rect2((fidx % 2) * fw, int(fidx / 2) * fh, fw, fh)
		_action_vfx_rect.texture = atlas
		var vsz := vp.x * (0.86 + vp_p * 0.28) if _is_vertical else vp.y * (0.86 + vp_p * 0.30)
		_action_vfx_rect.size = Vector2(vsz, vsz)
		_action_vfx_rect.position = Vector2(lerpf(vp.x * 0.42, vp.x * 0.70, vp_p) - vsz * 0.5, foot_y - hero_h * 0.48 - vsz * 0.5)
		_action_vfx_rect.modulate = Color(1.25, 1.35, 1.45, clampf(sin(vp_p * PI) * 1.25, 0.0, 1.0))
	else:
		_action_vfx_rect.modulate = Color(1, 1, 1, 0)

	# 交锋火花与命中高反差冲击帧（Impact Frame）
	var flash_c := Color(1, 1, 1, 0)
	if local_t >= clash_at and local_t <= clash_at + 0.18:
		var fp := 1.0 - (local_t - clash_at) / 0.18
		flash_c = Color(1.0, 0.94, 0.78, fp * 0.74)
	elif local_t >= hit_at - 0.05 and local_t <= hit_at + 0.22:
		var fp := 1.0 - (local_t - (hit_at - 0.05)) / 0.27
		flash_c = Color(0.84, 0.97, 1.0, fp * 0.88)
	_impact_flash_rect.color = flash_c

	return {"speed_lines": speed_lines, "shake": shake}


func _update_stage_actors(local_t: float, vp: Vector2, bar_h: float) -> void:
	var playable_h := vp.y - bar_h * 2.0
	for item in _actor_nodes:
		var rect: TextureRect = item["node"]
		var cfg: Dictionary = item["cfg"]
		if rect.texture == null:
			continue

		var speaking := bool(cfg.get("speaking", true))
		if cfg.has("speaking_until") and local_t >= float(cfg["speaking_until"]):
			speaking = false
		if cfg.has("speaking_from") and local_t >= float(cfg["speaking_from"]):
			speaking = true

		var slot := String(cfg.get("slot", "center"))
		var scale_f := float(cfg.get("scale", 0.88)) * (1.035 if speaking else 0.965)
		var tex_sz := rect.texture.get_size()
		var target_h := playable_h * scale_f
		var aspect := tex_sz.x / maxf(1.0, tex_sz.y)
		var target_w := target_h * aspect

		var anchor_x := vp.x * 0.50
		if slot == "left":
			anchor_x = vp.x * (0.28 if _is_vertical else 0.255)
		elif slot == "right":
			anchor_x = vp.x * (0.72 if _is_vertical else 0.745)

		var enter_mode := String(cfg.get("enter", "none"))
		var slide_offset_x := 0.0
		var alpha := 1.0
		if enter_mode == "slide_in":
			var p := _ease_out_cubic(clampf(local_t / 0.52, 0.0, 1.0))
			var dir := -1.0 if slot != "right" else 1.0
			slide_offset_x = dir * (1.0 - p) * vp.x * 0.14
			alpha = p
		elif enter_mode == "dash_in":
			var p := _ease_out_cubic(clampf(local_t / 0.25, 0.0, 1.0))
			var dir := -1.0 if slot != "right" else 1.0
			slide_offset_x = dir * (1.0 - p) * vp.x * 0.22
			alpha = clampf(local_t / 0.14, 0.0, 1.0)
		elif enter_mode == "fade_in":
			alpha = _smoothstep(0.0, 1.0, local_t / 0.42)

		var breath_amp := 6.0 if speaking else 2.2
		var breath_y := sin(_elapsed * (2.3 if speaking else 1.4) + (0.0 if slot == "left" else 1.9)) * breath_amp
		var base_y := (vp.y * 0.92 - target_h + breath_y) if _is_vertical else (vp.y - bar_h - target_h + vp.y * 0.035 + breath_y)

		rect.size = Vector2(target_w, target_h)
		rect.position = Vector2(anchor_x - target_w * 0.5 + slide_offset_x, base_y)

		var bright := 1.0 if speaking else 0.58
		rect.modulate = Color(bright, bright, bright * (1.0 if speaking else 1.04), alpha)


func _update_action_beat(beat: Dictionary, local_t: float, vp: Vector2, bar_h: float) -> Dictionary:
	var afx: Dictionary = beat.get("action_fx", {})
	var clash_at := float(afx.get("clash_at", 1.05))
	var slash_at := float(afx.get("slash_at", 2.45))
	var finish_at := float(afx.get("finish_at", 4.20))
	var playable_h := vp.y - bar_h * 2.0

	var hero_h := playable_h * 0.84
	var enemy_h := playable_h * 0.86
	_action_hero_rect.size = Vector2(hero_h, hero_h)
	_action_enemy_rect.size = Vector2(enemy_h, enemy_h)

	var hero_x := vp.x * 0.22
	var enemy_x := vp.x * 0.78
	var hero_y := vp.y - bar_h - hero_h * 0.92
	var enemy_y := vp.y - bar_h - enemy_h * 0.92
	var enemy_alpha := 1.0
	var shake := 0.0
	var speed_lines := false

	if local_t < clash_at:
		var p := _ease_out_cubic(clampf(local_t / clash_at, 0.0, 1.0))
		hero_x = lerpf(vp.x * 0.08, vp.x * 0.39, p)
		enemy_x = lerpf(vp.x * 0.92, vp.x * 0.61, p)
		speed_lines = local_t > 0.35
	elif local_t < slash_at:
		var p := _ease_out_cubic(clampf((local_t - clash_at) / (slash_at - clash_at), 0.0, 1.0))
		hero_x = lerpf(vp.x * 0.39, vp.x * 0.28, p)
		enemy_x = lerpf(vp.x * 0.61, vp.x * 0.70, p)
		if local_t < clash_at + 0.32:
			shake = 22.0 * (1.0 - (local_t - clash_at) / 0.32)
		speed_lines = local_t > slash_at - 0.55
	elif local_t < finish_at:
		var p := clampf((local_t - slash_at) / (finish_at - slash_at), 0.0, 1.0)
		var dash_p := _ease_out_cubic(clampf((local_t - slash_at) / 0.32, 0.0, 1.0))
		hero_x = lerpf(vp.x * 0.28, vp.x * 0.47, dash_p)
		enemy_x = lerpf(vp.x * 0.70, vp.x * 0.80, p)
		speed_lines = local_t < slash_at + 0.95
		if local_t >= slash_at + 0.20 and local_t <= slash_at + 0.65:
			shake = 28.0 * (1.0 - (local_t - (slash_at + 0.20)) / 0.45)
	else:
		var p := _ease_out_cubic(clampf((local_t - finish_at) / 1.4, 0.0, 1.0))
		hero_x = lerpf(vp.x * 0.47, vp.x * 0.38, p)
		enemy_x = lerpf(vp.x * 0.80, vp.x * 0.94, p)
		enemy_alpha = clampf(1.0 - p * 1.25, 0.0, 1.0)

	_action_hero_rect.position = Vector2(hero_x - hero_h * 0.5, hero_y + sin(_elapsed * 3.0) * 4.0)
	_action_hero_rect.modulate = Color.WHITE
	_action_enemy_rect.position = Vector2(enemy_x - enemy_h * 0.5, enemy_y)
	_action_enemy_rect.modulate = Color(1.0, 0.92 if local_t >= slash_at + 0.25 else 1.0, 0.90 if local_t >= slash_at + 0.25 else 1.0, enemy_alpha)

	if local_t >= 1.55 and local_t <= 3.55:
		var bin := _smoothstep(0.0, 1.0, (local_t - 1.55) / 0.28)
		var bout := _smoothstep(0.0, 1.0, (3.55 - local_t) / 0.35)
		_action_banner_box.modulate = Color(1, 1, 1, minf(bin, bout))
		_action_banner_box.scale = Vector2.ONE * lerpf(1.22, 1.0, bin)
		_action_banner_box.pivot_offset = _action_banner_box.size * 0.5
	else:
		_action_banner_box.modulate = Color(1, 1, 1, 0)

	var vfx_sheet := _preload_tex(String(afx.get("vfx_sheet", "")))
	if vfx_sheet != null and local_t >= slash_at and local_t <= slash_at + 1.10:
		var vp_p := clampf((local_t - slash_at) / 1.10, 0.0, 0.999)
		var frame_idx := int(floor(vp_p * 4.0))
		var fw := vfx_sheet.get_width() * 0.5
		var fh := vfx_sheet.get_height() * 0.5
		var atlas := AtlasTexture.new()
		atlas.atlas = vfx_sheet
		atlas.region = Rect2((frame_idx % 2) * fw, int(frame_idx / 2) * fh, fw, fh)
		_action_vfx_rect.texture = atlas
		var v_size := vp.y * (0.88 + vp_p * 0.34)
		_action_vfx_rect.size = Vector2(v_size, v_size)
		_action_vfx_rect.position = Vector2(lerpf(vp.x * 0.44, vp.x * 0.68, vp_p) - v_size * 0.5, vp.y * 0.48 - v_size * 0.5)
		_action_vfx_rect.modulate = Color(1.25, 1.35, 1.45, clampf(sin(vp_p * PI) * 1.25, 0.0, 1.0))
	else:
		_action_vfx_rect.modulate = Color(1, 1, 1, 0)

	var flash_c := Color(1, 1, 1, 0)
	if local_t >= clash_at and local_t <= clash_at + 0.16:
		var fp := 1.0 - (local_t - clash_at) / 0.16
		flash_c = Color(1.0, 0.95, 0.80, fp * 0.72)
	elif local_t >= slash_at + 0.24 and local_t <= slash_at + 0.44:
		var fp := 1.0 - (local_t - (slash_at + 0.24)) / 0.20
		flash_c = Color(0.84, 0.96, 1.0, fp * 0.88)
	_impact_flash_rect.color = flash_c

	return {"speed_lines": speed_lines, "shake": shake}


func _update_montage(beat: Dictionary, local_t: float, vp: Vector2) -> float:
	var slides: Array = beat.get("slides", [])
	var wipe_p := -1.0
	var active_caption := ""
	var cap_alpha := 0.0
	for sl in slides:
		var sfrom := float(sl.get("from", 0.0))
		var sto := float(sl.get("to", 1.0))
		if local_t >= sfrom and local_t < sto:
			var img := _preload_tex(String(sl.get("image", "")))
			if _bg_rect.texture != img:
				_bg_rect.texture = img
			var su := clampf((local_t - sfrom) / maxf(0.1, sto - sfrom), 0.0, 1.0)
			_apply_ken_burns(
				_bg_rect, vp, su,
				float(sl.get("zoom_from", 1.05)),
				float(sl.get("zoom_to", 1.14)),
				_vec2(sl.get("pan_from", [0.0, 0.0])),
				_vec2(sl.get("pan_to", [0.0, 0.0]))
			)
			if bool(sl.get("wipe", false)) and (local_t - sfrom) < 0.36:
				wipe_p = clampf((local_t - sfrom) / 0.36, 0.0, 1.0)
			active_caption = String(sl.get("caption", ""))
			if not active_caption.is_empty():
				var cin := _smoothstep(0.0, 1.0, (local_t - sfrom) / 0.22)
				var cout := _smoothstep(0.0, 1.0, (sto - local_t) / 0.22)
				cap_alpha = minf(cin, cout)
			break
	_montage_caption_label.text = active_caption
	_montage_caption_label.modulate = Color(1, 1, 1, cap_alpha)
	return wipe_p


func _update_subtitles(beat: Dictionary, local_t: float) -> void:
	var subs: Array = beat.get("subtitles", [])
	var found := false
	for sc in subs:
		var sa := float(sc.get("at", 0.0))
		var se := float(sc.get("end", 0.0))
		if local_t >= sa and local_t <= se:
			found = true
			var spk := String(sc.get("speaker", ""))
			var txt := String(sc.get("text", ""))
			var italic := bool(sc.get("italic", false))
			_speaker_label.visible = not spk.is_empty()
			_speaker_label.text = ("— " + spk + " —") if not spk.is_empty() else ""
			_subtitle_label.text = txt
			_subtitle_label.add_theme_color_override("font_color", Color("#c7e4f2") if italic else Color("#fff7e4"))
			var fin := _smoothstep(0.0, 1.0, (local_t - sa) / 0.20)
			var fout := _smoothstep(0.0, 1.0, (se - local_t) / 0.20)
			_subtitle_box.modulate = Color(1, 1, 1, minf(fin, fout))
			break
	if not found:
		_subtitle_box.modulate = Color(1, 1, 1, 0)


func _apply_ken_burns(rect: TextureRect, vp: Vector2, u: float, z0: float, z1: float, p0: Vector2, p1: Vector2) -> void:
	if rect.texture == null:
		return
	var eu := _smoothstep(0.0, 1.0, u)
	var zoom := lerpf(z0, z1, eu)
	var pan := p0.lerp(p1, eu)
	var tex_sz := rect.texture.get_size()
	var cover := maxf(vp.x / maxf(1.0, tex_sz.x), vp.y / maxf(1.0, tex_sz.y))
	var draw_sz := tex_sz * cover * zoom
	var overflow := Vector2(maxf(0.0, draw_sz.x - vp.x), maxf(0.0, draw_sz.y - vp.y))
	var center_offset := (vp - draw_sz) * 0.5
	rect.size = draw_sz
	rect.position = center_offset - Vector2(overflow.x * 0.5 * pan.x, overflow.y * 0.5 * pan.y)


func _vec2(arr: Variant) -> Vector2:
	if typeof(arr) == TYPE_ARRAY and arr.size() >= 2:
		return Vector2(float(arr[0]), float(arr[1]))
	return Vector2.ZERO


func _smoothstep(e0: float, e1: float, x: float) -> float:
	var v := clampf((x - e0) / maxf(0.0001, e1 - e0), 0.0, 1.0)
	return v * v * (3.0 - 2.0 * v)


func _ease_out_cubic(x: float) -> float:
	var inv := 1.0 - clampf(x, 0.0, 1.0)
	return 1.0 - inv * inv * inv


func _input(event: InputEvent) -> void:
	if _is_movie_mode:
		return
	if event is InputEventKey and event.pressed and not event.is_echo():
		if event.keycode == KEY_ESCAPE:
			get_tree().quit(0)
		elif event.keycode == KEY_SPACE:
			_paused = not _paused
		elif event.keycode == KEY_RIGHT:
			_seek_to(_elapsed + 5.0)
		elif event.keycode == KEY_LEFT:
			_seek_to(maxf(0.0, _elapsed - 5.0))


func _seek_to(target: float) -> void:
	_elapsed = clampf(target, 0.0, maxf(0.0, _total_duration - 0.05))
	_fired_voices.clear()
	_fired_sfx.clear()
	_fired_bgm_beats.clear()
	_voice_player.stop()
	_current_beat_idx = -1
	_update_frame(_elapsed, 0.0)


## 脚底柔和投影绘制层（让实景地图上的精灵扎实落地、不悬空）
class _GroundShadowFX extends Control:
	var shadows: Array[Dictionary] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for sh in shadows:
			var c: Vector2 = sh["pos"]
			var rx: float = float(sh["rx"])
			var ry: float = float(sh["ry"])
			var a: float = float(sh.get("a", 0.45))
			for ring in [1.0, 0.68]:
				var pts := PackedVector2Array()
				for k in 24:
					var ang := float(k) / 24.0 * TAU
					pts.append(c + Vector2(cos(ang) * rx * ring, sin(ang) * ry * ring))
				draw_colored_polygon(pts, Color(0.01, 0.015, 0.02, a * (0.45 if ring > 0.8 else 0.72)))


## 2.5D 国风氛围层：羽化流云、竹林落叶、孤烛呼吸光晕、寒光剑气划屏与漫画速度线
class _AnimeAtmosphereFX extends Control:
	var timeline_t: float = 0.0
	var atmosphere: String = "mist"
	var sword_wipe_p: float = -1.0
	var speed_lines_active: bool = false

	var _motes: Array[Dictionary] = []
	var _leaves: Array[Dictionary] = []
	var _mist_tex: GradientTexture2D
	var _candle_tex: GradientTexture2D
	var _dawn_tex: GradientTexture2D

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mist_tex = _make_radial(Color(0.84, 0.92, 0.97, 1.0))
		_candle_tex = _make_radial(Color(1.0, 0.72, 0.30, 1.0))
		_dawn_tex = _make_radial(Color(1.0, 0.90, 0.65, 1.0))

		var seed_val := 20261208
		for _i in 48:
			seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
			var rx := float(seed_val % 1000) / 1000.0
			seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
			var ry := float(seed_val % 1000) / 1000.0
			seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
			var spd := 0.012 + float(seed_val % 100) / 100.0 * 0.032
			seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
			var rad := 1.8 + float(seed_val % 100) / 100.0 * 3.8
			seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
			var phase := float(seed_val % 628) / 100.0
			_motes.append({"x": rx, "y": ry, "spd": spd, "r": rad, "phase": phase})

		for _j in 18:
			seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
			var lx := float(seed_val % 1000) / 1000.0
			seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
			var ly := float(seed_val % 1000) / 1000.0
			seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
			var lspd := 0.055 + float(seed_val % 100) / 100.0 * 0.075
			seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
			var lsz := 10.0 + float(seed_val % 100) / 100.0 * 12.0
			seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
			var lph := float(seed_val % 628) / 100.0
			_leaves.append({"x": lx, "y": ly, "spd": lspd, "sz": lsz, "phase": lph})

	func _make_radial(c: Color) -> GradientTexture2D:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([
			Color(c.r, c.g, c.b, 1.0),
			Color(c.r, c.g, c.b, 0.32),
			Color(c.r, c.g, c.b, 0.0),
		])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.width = 128
		tex.height = 128
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		return tex

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 10.0 or h <= 10.0:
			return

		if atmosphere in ["mist", "battle", "dawn"]:
			var alpha_scale := 0.12 if atmosphere == "mist" else (0.09 if atmosphere == "battle" else 0.06)
			for band in 3:
				var bx := fmod((timeline_t * (0.028 + band * 0.014) + band * 0.37), 1.6) - 0.3
				var by := 0.26 + band * 0.24 + sin(timeline_t * 0.45 + band) * 0.025
				var rw := w * (0.72 + band * 0.14)
				var rh := h * (0.30 + band * 0.06)
				draw_texture_rect(_mist_tex, Rect2(bx * w - rw * 0.5, by * h - rh * 0.5, rw, rh), false, Color(1, 1, 1, alpha_scale))

		if atmosphere == "candle":
			var flicker := 0.88 + 0.12 * sin(timeline_t * 7.1) * cos(timeline_t * 3.3)
			var cx := w * 0.32
			var cy := h * 0.28
			var r := maxf(w, h) * 0.26 * flicker
			draw_texture_rect(_candle_tex, Rect2(cx - r, cy - r, r * 2.0, r * 2.0), false, Color(1.0, 0.88, 0.68, 0.22))
		elif atmosphere in ["dawn", "warm_dawn"]:
			var cx := w * 0.20 if atmosphere == "dawn" else w * 0.80
			var cy := h * 0.18
			var r := maxf(w, h) * 0.30 * (0.94 + 0.06 * sin(timeline_t * 1.1))
			var col := Color(1.0, 0.92, 0.72, 0.17 if atmosphere == "warm_dawn" else 0.13)
			draw_texture_rect(_dawn_tex, Rect2(cx - r, cy - r, r * 2.0, r * 2.0), false, col)

		if atmosphere in ["dawn", "bamboo_wind", "warm_dawn"]:
			var leaf_col := Color(0.56, 0.78, 0.46, 0.48) if atmosphere != "warm_dawn" else Color(0.86, 0.72, 0.42, 0.44)
			for lf in _leaves:
				var lx := fmod(float(lf.x) + timeline_t * float(lf.spd) * 1.35 + 10.0, 1.2) - 0.1
				var ly := fmod(float(lf.y) + timeline_t * float(lf.spd) * 0.75 + sin(timeline_t * 1.8 + float(lf.phase)) * 0.02 + 10.0, 1.2) - 0.1
				var p := Vector2(lx * w, ly * h)
				var ang := timeline_t * 1.6 + float(lf.phase)
				var d := Vector2(cos(ang), sin(ang)) * float(lf.sz)
				var n := Vector2(-d.y, d.x) * 0.28
				draw_colored_polygon(PackedVector2Array([p - d, p + n, p + d, p - n]), leaf_col)

		var mote_rgb := Color(0.95, 0.92, 0.76)
		if atmosphere == "candle":
			mote_rgb = Color(1.0, 0.76, 0.38)
		elif atmosphere == "battle":
			mote_rgb = Color(0.70, 0.90, 1.0)
		elif atmosphere == "warm_dawn":
			mote_rgb = Color(1.0, 0.85, 0.55)

		for mote in _motes:
			var mx := fmod(float(mote.x) + timeline_t * float(mote.spd) * 0.7, 1.0) * w
			var my := fmod(float(mote.y) - timeline_t * float(mote.spd) + 10.0, 1.0) * h
			var twinkle := 0.42 + 0.58 * sin(timeline_t * 2.1 + float(mote.phase))
			draw_circle(Vector2(mx, my), float(mote.r), Color(mote_rgb.r, mote_rgb.g, mote_rgb.b, 0.34 * twinkle))

		if speed_lines_active:
			var center := Vector2(w * 0.5, h * 0.48)
			var diag := maxf(w, h)
			for k in 36:
				var ang := float(k) / 36.0 * TAU + sin(timeline_t * 18.0 + k * 1.7) * 0.03
				var inner_r := diag * (0.20 + 0.08 * fmod(sin(k * 12.3 + floor(timeline_t * 24.0)) * 43758.5, 1.0))
				var outer_r := diag * 0.72
				var dir := Vector2(cos(ang), sin(ang))
				var c := Color(0.84, 0.94, 1.0, 0.26) if (k % 2 == 0) else Color(1.0, 0.97, 0.86, 0.18)
				draw_line(center + dir * inner_r, center + dir * outer_r, c, 2.5 if (k % 3 == 0) else 1.4, true)

		if sword_wipe_p >= 0.0 and sword_wipe_p <= 1.0:
			var flash := sin(sword_wipe_p * PI)
			var start_pt := Vector2(w * (-0.12 + sword_wipe_p * 0.98), h * (0.72 - sword_wipe_p * 0.56))
			var end_pt := start_pt + Vector2(w * 0.55, -h * 0.22)
			draw_line(start_pt, end_pt, Color(0.72, 0.94, 1.0, 0.32 * flash), 28.0, true)
			draw_line(start_pt, end_pt, Color(1.0, 0.97, 0.84, 0.82 * flash), 7.0, true)
