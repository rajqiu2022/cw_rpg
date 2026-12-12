class_name StoryCinematicOverlay
extends CanvasLayer

## 通用剧情过场动画播放器（适配 PC 16:9 与手机 20:9 横屏）。
## 支持多幕 16:9 写实武侠画卷 + Ken Burns 运镜 + 主题粒子氛围（云雾/飞雪/暖烛/毒雾/海雾/月光）
## + 同步语音朗读 + 简中/英文双语字幕 + 标题匾额 + 随时跳过，结束后自动发出 finished 信号。

signal finished(cinematic_id: StringName, skipped: bool)

const ART := preload("res://scripts/ui/lacquer_ui.gd")
const CATALOG := preload("res://scripts/data/story_cinematic_catalog.gd")
const SKIP_GUARD_SEC := 0.45
const TRANSITION_SFX := "res://art/audio/free/sfx_blade_light_wuxia_v2.wav"

var _cinematic_id: StringName = &""
var _config: Dictionary = {}
var _shots: Array = []
var _total_duration: float = 10.0
var _elapsed: float = 0.0
var _done: bool = false
var _voice_played: Array[bool] = []
var _sfx_played: Array[bool] = []
var _voice_player: AudioStreamPlayer
var _prev_bgm_path: String = ""
var _prev_bgm_context: String = ""
var _prev_bgm_pos: float = -1.0
var _cinematic_bgm_context: String = ""

var _root: Control
var _stage: Control
var _shot_rects: Array[TextureRect] = []
var _atmosphere_fx: Control
var _top_bar: ColorRect
var _bottom_bar: ColorRect
var _top_grad: TextureRect
var _bottom_grad: TextureRect
var _title_box: VBoxContainer
var _title_label: Label
var _chapter_label: Label
var _subtitle_label: Label
var _progress_bar: ColorRect
var _skip_button: Button
var _black_curtain: ColorRect


func setup(cinematic_id: StringName) -> bool:
	_cinematic_id = cinematic_id
	_config = CATALOG.get_cinematic(cinematic_id)
	if _config.is_empty():
		return false
	_shots = _config.get("shots", [])
	if _shots.is_empty():
		return false
	_total_duration = float(_config.get("total_duration", 10.5))
	return true


func _ready() -> void:
	name = "StoryCinematicOverlay"
	layer = 185
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _shots.is_empty():
		queue_free()
		return
	_voice_played.resize(_shots.size())
	_sfx_played.resize(_shots.size())
	for i in range(_shots.size()):
		_voice_played[i] = false
		_sfx_played[i] = false
	_build_ui()
	_setup_voice_player()
	_layout_ui()
	get_viewport().size_changed.connect(_layout_ui)
	if PlatformBridge.has_signal("safe_area_changed"):
		PlatformBridge.safe_area_changed.connect(_on_safe_area_changed)
	var bgm_path: String = String(_config.get("bgm", ""))
	if not bgm_path.is_empty():
		var audio := get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_method("play_bgm") and ResourceLoader.exists(bgm_path):
			_prev_bgm_path = String(audio.call("get_current_bgm")) if audio.has_method("get_current_bgm") else ""
			_prev_bgm_context = String(audio.call("get_current_bgm_context")) if audio.has_method("get_current_bgm_context") else ""
			_prev_bgm_pos = float(audio.call("get_current_bgm_position")) if audio.has_method("get_current_bgm_position") else -1.0
			_cinematic_bgm_context = "cinematic:" + String(_cinematic_id)
			audio.call("play_bgm", bgm_path, 0.55, _cinematic_bgm_context)
	_update_visuals(0.0)


func _exit_tree() -> void:
	_stop_voice()
	if PlatformBridge.has_signal("safe_area_changed") and PlatformBridge.safe_area_changed.is_connected(_on_safe_area_changed):
		PlatformBridge.safe_area_changed.disconnect(_on_safe_area_changed)


func _setup_voice_player() -> void:
	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "CinematicVoicePlayer"
	_voice_player.bus = &"Voice" if AudioServer.get_bus_index("Voice") >= 0 else &"Master"
	_voice_player.volume_db = 2.0
	_voice_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_voice_player)


func _is_voice_enabled() -> bool:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		return bool(audio.get("dialog_voice_enabled"))
	return true


func _play_shot_voice(path: String) -> void:
	if path.is_empty() or not _is_voice_enabled() or not is_instance_valid(_voice_player):
		return
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	_voice_player.stop()
	_voice_player.stream = stream
	_voice_player.play(0.0)


func _stop_voice() -> void:
	if is_instance_valid(_voice_player) and _voice_player.playing:
		_voice_player.stop()


func _is_en() -> bool:
	var loc := get_node_or_null("/root/LocalizationManager")
	return loc != null and loc.has_method("is_chinese_locale") and not bool(loc.call("is_chinese_locale"))


func _on_safe_area_changed(_rect: Rect2i) -> void:
	_layout_ui()


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.012, 0.018, 0.026, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)

	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.clip_contents = true
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stage)

	for i in range(_shots.size()):
		var shot: Dictionary = _shots[i]
		var rect := TextureRect.new()
		rect.name = "Shot_%d" % (i + 1)
		var tex_path: String = String(shot.get("image", ""))
		if not tex_path.is_empty() and ResourceLoader.exists(tex_path):
			rect.texture = load(tex_path) as Texture2D
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.modulate = Color(1, 1, 1, 0)
		_stage.add_child(rect)
		_shot_rects.append(rect)

	_atmosphere_fx = _CinematicAtmosphereFX.new()
	_atmosphere_fx.set_atmosphere(String(_config.get("atmosphere", "mist")))
	_atmosphere_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(_atmosphere_fx)

	_top_grad = TextureRect.new()
	_top_grad.texture = _make_vertical_gradient(Color(0.01, 0.016, 0.024, 0.86), Color(0.01, 0.016, 0.024, 0.0))
	_top_grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_top_grad.stretch_mode = TextureRect.STRETCH_SCALE
	_top_grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_top_grad)

	_bottom_grad = TextureRect.new()
	_bottom_grad.texture = _make_vertical_gradient(Color(0.01, 0.016, 0.024, 0.0), Color(0.01, 0.016, 0.024, 0.94))
	_bottom_grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bottom_grad.stretch_mode = TextureRect.STRETCH_SCALE
	_bottom_grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bottom_grad)

	_top_bar = ColorRect.new()
	_top_bar.color = Color(0.008, 0.012, 0.018, 0.96)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_top_bar)

	_bottom_bar = ColorRect.new()
	_bottom_bar.color = Color(0.008, 0.012, 0.018, 0.96)
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bottom_bar)

	# 左上章节标题匾额（淡入停留 4 秒后渐隐，增强电影感）
	_title_box = VBoxContainer.new()
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_box.add_theme_constant_override("separation", 4)
	_root.add_child(_title_box)

	_chapter_label = Label.new()
	_chapter_label.text = String(_config.get("chapter_en" if _is_en() else "chapter_zh", ""))
	_chapter_label.add_theme_font_size_override("font_size", 16)
	_chapter_label.add_theme_color_override("font_color", Color("#b8cfc8"))
	_chapter_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.92))
	_chapter_label.add_theme_constant_override("outline_size", 4)
	_title_box.add_child(_chapter_label)

	_title_label = Label.new()
	_title_label.text = String(_config.get("title_en" if _is_en() else "title_zh", ""))
	_title_label.add_theme_font_size_override("font_size", 32)
	_title_label.add_theme_color_override("font_color", Color("#f5dba0"))
	_title_label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 0.95))
	_title_label.add_theme_constant_override("outline_size", 6)
	_title_box.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.add_theme_font_size_override("font_size", 24)
	_subtitle_label.add_theme_color_override("font_color", Color("#f7ecd0"))
	_subtitle_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.96))
	_subtitle_label.add_theme_constant_override("outline_size", 5)
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_subtitle_label)

	_progress_bar = ColorRect.new()
	_progress_bar.color = Color(0.88, 0.74, 0.44, 0.75)
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_progress_bar)

	_skip_button = Button.new()
	_skip_button.text = "Skip" if _is_en() else "跳过动画"
	_skip_button.focus_mode = Control.FOCUS_NONE
	_skip_button.custom_minimum_size = Vector2(118, 40)
	_skip_button.add_theme_font_size_override("font_size", 17)
	ART.style_button(_skip_button, ART.Shape.ACTION, false)
	_skip_button.pressed.connect(func() -> void: _finish(true))
	_root.add_child(_skip_button)

	_black_curtain = ColorRect.new()
	_black_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black_curtain.color = Color(0.0, 0.0, 0.0, 1.0)
	_black_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_black_curtain)


func _layout_ui() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var bar_h := clampf(vp.y * 0.075, 40.0, 74.0)
	var grad_h := clampf(vp.y * 0.22, 110.0, 210.0)
	_top_bar.position = Vector2.ZERO
	_top_bar.size = Vector2(vp.x, bar_h)
	_bottom_bar.position = Vector2(0.0, vp.y - bar_h)
	_bottom_bar.size = Vector2(vp.x, bar_h)
	_top_grad.position = Vector2(0.0, bar_h - 4.0)
	_top_grad.size = Vector2(vp.x, grad_h)
	_bottom_grad.position = Vector2(0.0, vp.y - bar_h - grad_h + 4.0)
	_bottom_grad.size = Vector2(vp.x, grad_h)

	var margin_x := clampf(vp.x * 0.05, 28.0, 76.0)
	_title_box.position = Vector2(margin_x, bar_h + 18.0)
	_title_box.size = Vector2(vp.x * 0.55, 96.0)

	var sub_w := minf(vp.x - margin_x * 2.0, 1080.0)
	_subtitle_label.position = Vector2((vp.x - sub_w) * 0.5, vp.y - bar_h - 84.0)
	_subtitle_label.size = Vector2(sub_w, 76.0)
	_subtitle_label.add_theme_font_size_override("font_size", 22 if vp.y < 600.0 else 25)

	_skip_button.size = Vector2(120.0, 42.0)
	_skip_button.position = Vector2(vp.x - margin_x - _skip_button.size.x, bar_h + 18.0)

	_progress_bar.position = Vector2(0.0, vp.y - 3.0)
	_progress_bar.size = Vector2(vp.x * clampf(_elapsed / maxf(_total_duration, 0.1), 0.0, 1.0), 3.0)
	_update_shot_transforms(_elapsed)


func _process(delta: float) -> void:
	if _done:
		return
	_elapsed += minf(delta, 0.05)
	_update_visuals(_elapsed)
	if _elapsed >= _total_duration:
		_finish(false)


func _input(event: InputEvent) -> void:
	if _done or _elapsed < SKIP_GUARD_SEC:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			get_viewport().set_input_as_handled()
			_finish(true)


func _update_visuals(t: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	_progress_bar.size.x = vp.x * clampf(t / maxf(_total_duration, 0.1), 0.0, 1.0)

	# 开场黑幕淡出 + 结尾淡黑
	var fade_in_a := 1.0 - smoothstep(0.0, 0.45, t)
	var fade_out_a := smoothstep(_total_duration - 0.65, _total_duration, t)
	_black_curtain.color.a = clampf(maxf(fade_in_a, fade_out_a), 0.0, 1.0)

	# 标题匾额 0.25~4.5s 显示
	var title_a := smoothstep(0.20, 0.85, t) * (1.0 - smoothstep(3.8, 4.7, t))
	_title_box.modulate.a = clampf(title_a, 0.0, 1.0)

	_update_shot_transforms(t)

	# 字幕与语音驱动
	var active_sub := ""
	var active_sub_a := 0.0
	for i in range(_shots.size()):
		var s: Dictionary = _shots[i]
		var s_start := float(s.get("start", 0.0))
		var s_end := float(s.get("end", 5.0))
		var v_start := float(s.get("voice_start", s_start + 0.35))
		if not _voice_played[i] and t >= v_start:
			_voice_played[i] = true
			_play_shot_voice(String(s.get("voice", "")))
		if i > 0 and not _sfx_played[i] and t >= s_start:
			_sfx_played[i] = true
			var audio := get_node_or_null("/root/AudioManager")
			if audio != null and audio.has_method("play_sfx") and ResourceLoader.exists(TRANSITION_SFX):
				audio.call("play_sfx", TRANSITION_SFX, -9.0)
		var ts := float(s.get("text_start", s_start + 0.25))
		var te := float(s.get("text_end", s_end - 0.25))
		if t >= ts and t <= te:
			active_sub = String(s.get("subtitle_en" if _is_en() else "subtitle_zh", ""))
			var in_a := smoothstep(ts, ts + 0.32, t)
			var out_a := 1.0 - smoothstep(te - 0.35, te, t)
			active_sub_a = clampf(minf(in_a, out_a), 0.0, 1.0)
	_subtitle_label.text = active_sub
	_subtitle_label.modulate.a = active_sub_a
	if is_instance_valid(_atmosphere_fx):
		_atmosphere_fx.set_time(t)


func _update_shot_transforms(t: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	for i in range(_shots.size()):
		if i >= _shot_rects.size():
			break
		var rect := _shot_rects[i]
		var s: Dictionary = _shots[i]
		var s_start := float(s.get("start", 0.0))
		var s_end := float(s.get("end", 5.0))
		var fin := float(s.get("fade_in", 0.55))
		var fout := float(s.get("fade_out", 0.55))
		var alpha := 0.0
		if t >= s_start and t <= s_end:
			var a_in := smoothstep(s_start, s_start + maxf(fin, 0.01), t)
			var a_out := 1.0 if fout <= 0.0 else (1.0 - smoothstep(s_end - fout, s_end, t))
			alpha = clampf(minf(a_in, a_out), 0.0, 1.0)
		rect.modulate.a = alpha
		if alpha <= 0.001 or rect.texture == null:
			continue
		var frac := clampf((t - s_start) / maxf(s_end - s_start, 0.01), 0.0, 1.0)
		var eased := frac * frac * (3.0 - 2.0 * frac)
		var zoom := lerpf(float(s.get("zoom_from", 1.04)), float(s.get("zoom_to", 1.13)), eased)
		var pan_from: Vector2 = s.get("pan_from", Vector2(-0.2, 0.0))
		var pan_to: Vector2 = s.get("pan_to", Vector2(0.2, 0.0))
		var pan := pan_from.lerp(pan_to, eased)
		var tex_sz := rect.texture.get_size()
		var cover_scale := maxf(vp.x / maxf(tex_sz.x, 1.0), vp.y / maxf(tex_sz.y, 1.0)) * zoom
		var draw_sz := tex_sz * cover_scale
		var slack := draw_sz - vp
		rect.size = draw_sz
		rect.position = -slack * 0.5 + Vector2(pan.x * slack.x * 0.42, pan.y * slack.y * 0.42)


func _finish(skipped: bool) -> void:
	if _done:
		return
	_done = true
	_stop_voice()
	if not _cinematic_bgm_context.is_empty() and not _prev_bgm_path.is_empty():
		var audio := get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_method("get_current_bgm_context") and String(audio.call("get_current_bgm_context")) == _cinematic_bgm_context:
			audio.call("play_bgm", _prev_bgm_path, 0.35, _prev_bgm_context, _prev_bgm_pos)
	finished.emit(_cinematic_id, skipped)
	queue_free()


static func _make_vertical_gradient(top_c: Color, bot_c: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([top_c, bot_c])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 4
	tex.height = 64
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	return tex


class _CinematicAtmosphereFX extends Control:
	var _t: float = 0.0
	var _theme: String = "mist"
	var _soft_tex: GradientTexture2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		_soft_tex = GradientTexture2D.new()
		_soft_tex.gradient = g
		_soft_tex.fill = GradientTexture2D.FILL_RADIAL
		_soft_tex.fill_from = Vector2(0.5, 0.5)
		_soft_tex.fill_to = Vector2(1.0, 0.5)
		_soft_tex.width = 128
		_soft_tex.height = 128

	func set_atmosphere(theme_name: String) -> void:
		_theme = theme_name

	func set_time(t: float) -> void:
		_t = t
		queue_redraw()

	func _draw() -> void:
		var sz := size
		if sz.x <= 1.0 or sz.y <= 1.0:
			return
		# 柔和云雾/烛光呼吸晕
		var cloud_col := Color(0.78, 0.86, 0.90, 0.10)
		var dot_col := Color(0.95, 0.92, 0.80, 0.42)
		var speed_y := -18.0
		var speed_x := 22.0
		match _theme:
			"snow":
				cloud_col = Color(0.88, 0.94, 1.0, 0.14)
				dot_col = Color(0.96, 0.98, 1.0, 0.72)
				speed_y = 65.0
				speed_x = -48.0
			"candle":
				cloud_col = Color(1.0, 0.72, 0.36, 0.14 + 0.04 * sin(_t * 3.1))
				dot_col = Color(1.0, 0.82, 0.46, 0.55)
				speed_y = -24.0
				speed_x = 12.0
			"emerald_mist":
				cloud_col = Color(0.28, 0.82, 0.62, 0.16)
				dot_col = Color(0.45, 0.96, 0.72, 0.55)
				speed_y = -28.0
				speed_x = 34.0
			"sea_fog":
				cloud_col = Color(0.68, 0.82, 0.88, 0.15)
				dot_col = Color(0.84, 0.92, 0.96, 0.40)
				speed_y = -10.0
				speed_x = 36.0
			"moonlight":
				cloud_col = Color(0.62, 0.76, 0.94, 0.13)
				dot_col = Color(0.86, 0.92, 1.0, 0.48)
				speed_y = -14.0
				speed_x = 16.0

		for k in range(3):
			var r := sz.x * (0.28 + k * 0.08)
			var cx := fposmod(sz.x * (0.2 + k * 0.34) + _t * (16.0 + k * 7.0), sz.x + r) - r * 0.5
			var cy := sz.y * (0.28 + k * 0.22) + sin(_t * 0.6 + k) * 22.0
			draw_texture_rect(_soft_tex, Rect2(cx - r, cy - r * 0.55, r * 2.0, r * 1.1), false, cloud_col)

		for p in range(28):
			var seed_v := float(p) * 1.73205
			var px := fposmod(sin(seed_v * 12.3) * 0.5 * sz.x + sz.x * 0.5 + _t * speed_x * (0.6 + fmod(seed_v, 0.8)), sz.x)
			var py := fposmod(cos(seed_v * 7.7) * 0.5 * sz.y + sz.y * 0.5 + _t * speed_y * (0.5 + fmod(seed_v * 1.3, 0.9)), sz.y)
			var rad := 2.0 + fmod(seed_v * 2.1, 3.2)
			var tw := 0.55 + 0.45 * sin(_t * 2.4 + seed_v * 3.0)
			var c := Color(dot_col.r, dot_col.g, dot_col.b, dot_col.a * tw)
			draw_texture_rect(_soft_tex, Rect2(px - rad * 2.0, py - rad * 2.0, rad * 4.0, rad * 4.0), false, c)
