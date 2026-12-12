extends CanvasLayer

## 《云影侠传》15 秒实时 2.5D 国风水墨卷轴开场动画（序幕）。
##
## 特点：
## - 四幕写实国风宽银幕插画 + 电影级 Ken Burns 推拉摇移 + 水墨云雾与微尘粒子 + 寒光剑气切镜
## - 原生适配 16:9 PC 与 20:9 手机横屏，自动避让安全区，绝无黑边裁切
## - 简中 / 繁中 / 英文实时自动切换字幕与片名（中文展示鎏金毛笔题字，英文展示鎏金衬线片名）
## - 精准 15.0 秒播完自动平滑衔接第一章卧房晨醒，随时支持点击或 Esc / 空格跳过

signal finished(skipped: bool)

const ART := preload("res://scripts/ui/lacquer_ui.gd")
const TOTAL_DURATION := 15.6
const SKIP_GUARD_SEC := 0.45

const INTRO_BGM := "res://art/audio/bgm/wuxia_20261011/exploration_journey.ogg"
const SWORD_TRANSITION_SFX := "res://art/audio/free/sfx_blade_light_wuxia_v2.wav"

const SHOT_TEXTURES := [
	preload("res://art/cutscenes/opening_intro/intro_01_five_sects.jpg"),
	preload("res://art/cutscenes/opening_intro/intro_02_dark_conspiracy.jpg"),
	preload("res://art/cutscenes/opening_intro/intro_03_hero_departure.jpg"),
	preload("res://art/cutscenes/opening_intro/intro_04_cloud_blade.jpg"),
]
const SHOT_VOICES := [
	preload("res://art/audio/voices/intro/intro_shot1_zh.mp3"),
	preload("res://art/audio/voices/intro/intro_shot2_zh.mp3"),
	preload("res://art/audio/voices/intro/intro_shot3_zh.mp3"),
	preload("res://art/audio/voices/intro/intro_shot4_zh.mp3"),
]
const TITLE_LOGO_ZH := preload("res://art/cutscenes/opening_intro/title_logo_zh.png")

## 四幕时间轴配置：按男声旁白实测时长（2.63s / 3.37s / 3.21s / 3.89s）精准对齐音画节拍
const SHOTS := [
	{
		"start": 0.0,
		"end": 3.75,
		"fade_in": 0.55,
		"fade_out": 0.60,
		"zoom_from": 1.15,
		"zoom_to": 1.04,
		"pan_from": Vector2(-0.35, -0.10),
		"pan_to": Vector2(0.35, 0.12),
		"voice_start": 0.40,
		"text_start": 0.35,
		"text_end": 3.45,
		"subtitle": "天下五派鼎立，江湖看似太平。",
		"warm_candle": false,
	},
	{
		"start": 3.15,
		"end": 7.60,
		"fade_in": 0.60,
		"fade_out": 0.50,
		"zoom_from": 1.04,
		"zoom_to": 1.16,
		"pan_from": Vector2(-0.18, -0.18),
		"pan_to": Vector2(0.24, 0.20),
		"voice_start": 3.75,
		"text_start": 3.70,
		"text_end": 7.35,
		"subtitle": "暗处伪令横行，一桩旧案正掀动风云。",
		"warm_candle": true,
	},
	{
		"start": 7.15,
		"end": 11.25,
		"fade_in": 0.50,
		"fade_out": 0.60,
		"zoom_from": 1.14,
		"zoom_to": 1.03,
		"pan_from": Vector2(-0.42, 0.24),
		"pan_to": Vector2(0.36, -0.14),
		"voice_start": 7.65,
		"text_start": 7.60,
		"text_end": 11.00,
		"subtitle": "林西少年冷孤云，辞师佩剑，初入江湖。",
		"warm_candle": false,
	},
	{
		"start": 10.65,
		"end": 15.60,
		"fade_in": 0.60,
		"fade_out": 0.0,
		"zoom_from": 1.03,
		"zoom_to": 1.10,
		"pan_from": Vector2(-0.10, 0.14),
		"pan_to": Vector2(0.14, -0.10),
		"voice_start": 11.20,
		"text_start": 11.15,
		"text_end": 15.15,
		"subtitle": "云影重重——此去，唯以手中之剑，寻一纸真相。",
		"warm_candle": false,
	},
]

var _elapsed: float = 0.0
var _done: bool = false
var _sword_sfx_played: bool = false
var _voice_played: Array[bool] = [false, false, false, false]
var _voice_player: AudioStreamPlayer

var _root: Control
var _stage: Control
var _shot_rects: Array[TextureRect] = []
var _atmosphere_fx: Control
var _top_bar: ColorRect
var _bottom_bar: ColorRect
var _top_grad: TextureRect
var _bottom_grad: TextureRect
var _title_container: Control
var _title_logo_zh: TextureRect
var _title_logo_en: VBoxContainer
var _subtitle_label: Label
var _progress_bar: ColorRect
var _skip_button: Button
var _black_curtain: ColorRect


func _ready() -> void:
	name = "OpeningIntroCutscene"
	layer = 190
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_setup_voice_player()
	_layout_ui()
	get_viewport().size_changed.connect(_layout_ui)
	if PlatformBridge.has_signal("safe_area_changed"):
		PlatformBridge.safe_area_changed.connect(_on_safe_area_changed)
	_start_audio()
	_update_visuals(0.0)


func _exit_tree() -> void:
	_stop_voice()
	if PlatformBridge.has_signal("safe_area_changed") and PlatformBridge.safe_area_changed.is_connected(_on_safe_area_changed):
		PlatformBridge.safe_area_changed.disconnect(_on_safe_area_changed)


func _setup_voice_player() -> void:
	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "OpeningIntroVoicePlayer"
	_voice_player.bus = &"Voice" if AudioServer.get_bus_index("Voice") >= 0 else &"Master"
	_voice_player.volume_db = 2.0
	_voice_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_voice_player)


func _is_voice_enabled() -> bool:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		return bool(audio.get("dialog_voice_enabled"))
	return true


func _play_shot_voice(index: int) -> void:
	if index < 0 or index >= SHOT_VOICES.size():
		return
	if not _is_voice_enabled() or not is_instance_valid(_voice_player):
		return
	var stream := SHOT_VOICES[index] as AudioStream
	if stream == null:
		return
	_voice_player.stop()
	_voice_player.stream = stream
	_voice_player.play(0.0)


func _stop_voice() -> void:
	if is_instance_valid(_voice_player) and _voice_player.playing:
		_voice_player.stop()


func _on_safe_area_changed(_rect: Rect2i) -> void:
	_layout_ui()


func _is_en() -> bool:
	var loc := get_node_or_null("/root/LocalizationManager")
	return loc != null and loc.has_method("is_chinese_locale") and not bool(loc.call("is_chinese_locale"))


func _tr_intro(text: String) -> String:
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_method("t"):
		return String(loc.call("t", text))
	return text


func _start_audio() -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_bgm") and ResourceLoader.exists(INTRO_BGM):
		audio.call("play_bgm", INTRO_BGM, 0.45, "intro:opening")


func _play_sword_transition_sfx() -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_sfx") and ResourceLoader.exists(SWORD_TRANSITION_SFX):
		audio.call("play_sfx", SWORD_TRANSITION_SFX, -7.0)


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

	# 画面裁剪舞台
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.clip_contents = true
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stage)

	for i in SHOT_TEXTURES.size():
		var rect := TextureRect.new()
		rect.name = "Shot_%d" % (i + 1)
		rect.texture = SHOT_TEXTURES[i]
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.modulate = Color(1, 1, 1, 0)
		_stage.add_child(rect)
		_shot_rects.append(rect)

	# 2.5D 动态氛围层（流动云雾、微尘粒子、第 2 幕暖烛呼吸晕、第 3 幕寒光剑气划过）
	_atmosphere_fx = _IntroAtmosphereFX.new()
	_atmosphere_fx.name = "IntroAtmosphereFX"
	_atmosphere_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(_atmosphere_fx)

	# 上下柔和电影渐变暗角 + 宽银幕黑边遮幅
	_top_grad = TextureRect.new()
	_top_grad.texture = _make_vertical_gradient(Color(0.01, 0.016, 0.024, 0.88), Color(0.01, 0.016, 0.024, 0.0))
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

	# 第 4 幕片名题字层（中文：透明金箔毛笔题字；英文：鎏金电影主标）
	_title_container = Control.new()
	_title_container.name = "TitleContainer"
	_title_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_container.modulate = Color(1, 1, 1, 0)
	_root.add_child(_title_container)

	_title_logo_zh = TextureRect.new()
	_title_logo_zh.name = "TitleLogoZh"
	_title_logo_zh.texture = TITLE_LOGO_ZH
	_title_logo_zh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title_logo_zh.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title_logo_zh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_title_logo_zh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_container.add_child(_title_logo_zh)

	_title_logo_en = VBoxContainer.new()
	_title_logo_en.name = "TitleLogoEn"
	_title_logo_en.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_logo_en.add_theme_constant_override("separation", 10)
	_title_logo_en.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_container.add_child(_title_logo_en)

	var en_main := Label.new()
	en_main.name = "EnMainTitle"
	en_main.text = "CHRONICLES OF CLOUD & SHADOW"
	en_main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	en_main.add_theme_font_size_override("font_size", 50)
	en_main.add_theme_color_override("font_color", Color("#f6dea3"))
	en_main.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 0.92))
	en_main.add_theme_constant_override("outline_size", 7)
	_title_logo_en.add_child(en_main)

	var en_rule := ColorRect.new()
	en_rule.custom_minimum_size = Vector2(360, 2)
	en_rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	en_rule.color = Color(0.92, 0.78, 0.46, 0.78)
	_title_logo_en.add_child(en_rule)

	var en_sub := Label.new()
	en_sub.name = "EnSubTitle"
	en_sub.text = "A WUXIA CHRONICLE OF BLADE AND TRUTH"
	en_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	en_sub.add_theme_font_size_override("font_size", 20)
	en_sub.add_theme_color_override("font_color", Color("#c8dcd6"))
	en_sub.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.92))
	en_sub.add_theme_constant_override("outline_size", 4)
	_title_logo_en.add_child(en_sub)

	# 电影鎏金字幕
	_subtitle_label = Label.new()
	_subtitle_label.name = "SubtitleLabel"
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_label.add_theme_color_override("font_color", Color("#f5ebd4"))
	_subtitle_label.add_theme_color_override("font_outline_color", Color(0.015, 0.022, 0.032, 0.96))
	_subtitle_label.add_theme_constant_override("outline_size", 6)
	_subtitle_label.modulate = Color(1, 1, 1, 0)
	_root.add_child(_subtitle_label)

	# 极细淡金底部进度丝线
	_progress_bar = ColorRect.new()
	_progress_bar.color = Color(0.93, 0.78, 0.45, 0.55)
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_progress_bar)

	# 右下角优雅跳过按钮
	_skip_button = Button.new()
	_skip_button.name = "SkipIntroButton"
	_skip_button.focus_mode = Control.FOCUS_NONE
	_skip_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var is_mobile := PlatformBridge.is_mobile_runtime()
	_skip_button.text = _tr_intro("跳过序幕") if is_mobile else _tr_intro("跳过（Esc / 点击）")
	var skip_box := StyleBoxFlat.new()
	skip_box.bg_color = Color(0.05, 0.08, 0.11, 0.62)
	skip_box.border_color = Color(0.84, 0.70, 0.42, 0.68)
	skip_box.set_border_width_all(1)
	skip_box.set_corner_radius_all(6)
	skip_box.content_margin_left = 20
	skip_box.content_margin_right = 20
	skip_box.content_margin_top = 8
	skip_box.content_margin_bottom = 8
	var skip_hover := skip_box.duplicate() as StyleBoxFlat
	skip_hover.bg_color = Color(0.11, 0.18, 0.22, 0.85)
	skip_hover.border_color = Color(0.96, 0.84, 0.54, 0.95)
	_skip_button.add_theme_stylebox_override("normal", skip_box)
	_skip_button.add_theme_stylebox_override("hover", skip_hover)
	_skip_button.add_theme_stylebox_override("pressed", skip_hover)
	_skip_button.add_theme_color_override("font_color", Color("#edd9a8"))
	_skip_button.add_theme_color_override("font_hover_color", Color.WHITE)
	_skip_button.pressed.connect(_request_skip)
	_root.add_child(_skip_button)

	# 首尾全黑淡入淡出幕布
	_black_curtain = ColorRect.new()
	_black_curtain.name = "BlackCurtain"
	_black_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black_curtain.color = Color(0.008, 0.012, 0.018, 1.0)
	_black_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_black_curtain)


func _make_vertical_gradient(top_col: Color, bottom_col: Color) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, top_col)
	grad.set_color(1, bottom_col)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 4
	tex.height = 128
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	return tex


func _layout_ui() -> void:
	if not is_instance_valid(_root):
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x <= 10.0 or vp.y <= 10.0:
		vp = Vector2(1920, 1080)
	var is_mobile := PlatformBridge.is_mobile_runtime()
	var safe := PlatformBridge.get_safe_margins() if is_mobile else Vector4.ZERO
	var bar_h := roundf(vp.y * (0.075 if is_mobile else 0.085))
	var grad_h := roundf(vp.y * 0.24)

	_top_bar.position = Vector2.ZERO
	_top_bar.size = Vector2(vp.x, bar_h)
	_bottom_bar.position = Vector2(0.0, vp.y - bar_h)
	_bottom_bar.size = Vector2(vp.x, bar_h)

	_top_grad.position = Vector2(0.0, bar_h)
	_top_grad.size = Vector2(vp.x, grad_h * 0.65)
	_bottom_grad.position = Vector2(0.0, vp.y - bar_h - grad_h)
	_bottom_grad.size = Vector2(vp.x, grad_h)

	# 片名题字位于第 4 幕左中上方开阔深墨云海区域，既大气又绝不压住右侧插崖古剑
	var en := _is_en()
	_title_logo_zh.visible = not en
	_title_logo_en.visible = en
	var title_w := minf(vp.x * 0.56, 980.0)
	var title_h := minf(vp.y * 0.30, 310.0)
	_title_container.size = Vector2(title_w, title_h)
	_title_container.position = Vector2(vp.x * 0.43 - title_w * 0.5, vp.y * 0.31 - title_h * 0.5)
	_title_logo_zh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_logo_en.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_container.pivot_offset = _title_container.size * 0.5

	# 电影字幕区（位于底部黑边与暗角过渡带之间，居中醒目）
	var sub_margin_x := maxf(safe.x, safe.z) + 120.0
	var sub_w := maxf(360.0, vp.x - sub_margin_x * 2.0)
	var sub_h := 96.0 if is_mobile else 84.0
	_subtitle_label.position = Vector2((vp.x - sub_w) * 0.5, vp.y - bar_h - sub_h - 14.0)
	_subtitle_label.size = Vector2(sub_w, sub_h)
	_subtitle_label.add_theme_font_size_override("font_size", 36 if is_mobile else (30 if en else 34))

	# 跳过按钮置于右下安全角
	var skip_font := 24 if is_mobile else 19
	_skip_button.add_theme_font_size_override("font_size", skip_font)
	var skip_size := Vector2(180.0, 54.0) if is_mobile else Vector2(220.0, 44.0)
	_skip_button.size = skip_size
	_skip_button.position = Vector2(
		vp.x - safe.z - skip_size.x - 28.0,
		vp.y - maxf(safe.w, bar_h * 0.16) - skip_size.y - 14.0
	)

	_progress_bar.position = Vector2(0.0, vp.y - 3.0)
	_progress_bar.size = Vector2(vp.x * clampf(_elapsed / TOTAL_DURATION, 0.0, 1.0), 3.0)


func _process(delta: float) -> void:
	if _done:
		return
	_elapsed += minf(delta, 0.05)
	for i in SHOTS.size():
		if not _voice_played[i] and _elapsed >= float(SHOTS[i].voice_start):
			_voice_played[i] = true
			_play_shot_voice(i)
	if not _sword_sfx_played and _elapsed >= 7.20:
		_sword_sfx_played = true
		_play_sword_transition_sfx()
	_update_visuals(_elapsed)
	if _elapsed >= TOTAL_DURATION:
		_finish(false)


func _update_visuals(t: float) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x <= 10.0 or vp.y <= 10.0:
		vp = Vector2(1920, 1080)

	# 1. 更新四幕插画的透明度与平滑 Ken Burns 推拉摇移
	for i in SHOTS.size():
		var cfg: Dictionary = SHOTS[i]
		var rect := _shot_rects[i]
		var s: float = float(cfg.start)
		var e: float = float(cfg.end)
		if t < s - 0.05 or t > e + 0.05:
			rect.visible = false
			continue
		rect.visible = true
		var alpha := 1.0
		var fi: float = float(cfg.fade_in)
		var fo: float = float(cfg.fade_out)
		if fi > 0.0 and t < s + fi:
			alpha = _smoothstep(0.0, 1.0, (t - s) / fi)
		elif fo > 0.0 and t > e - fo:
			alpha = _smoothstep(0.0, 1.0, (e - t) / fo)
		rect.modulate = Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0))

		var u := clampf((t - s) / maxf(0.01, e - s), 0.0, 1.0)
		var ease_u := u * u * (3.0 - 2.0 * u)
		var zoom := lerpf(float(cfg.zoom_from), float(cfg.zoom_to), ease_u)
		var pan: Vector2 = (cfg.pan_from as Vector2).lerp(cfg.pan_to as Vector2, ease_u)
		var tex_size := rect.texture.get_size() if rect.texture != null else Vector2(1920, 1080)
		var cover := maxf(vp.x / maxf(1.0, tex_size.x), vp.y / maxf(1.0, tex_size.y))
		var draw_size := tex_size * cover * zoom
		var overflow := Vector2(maxf(0.0, draw_size.x - vp.x), maxf(0.0, draw_size.y - vp.y))
		var center_offset := (vp - draw_size) * 0.5
		rect.size = draw_size
		rect.position = center_offset - Vector2(overflow.x * 0.5 * pan.x, overflow.y * 0.5 * pan.y)

	# 2. 更新字幕淡入淡出
	var active_text := ""
	var sub_alpha := 0.0
	for cfg: Dictionary in SHOTS:
		var ts: float = float(cfg.text_start)
		var te: float = float(cfg.text_end)
		if t >= ts and t <= te:
			active_text = _tr_intro(String(cfg.subtitle))
			var fade_span := 0.42
			if t < ts + fade_span:
				sub_alpha = _smoothstep(0.0, 1.0, (t - ts) / fade_span)
			elif t > te - fade_span:
				sub_alpha = _smoothstep(0.0, 1.0, (te - t) / fade_span)
			else:
				sub_alpha = 1.0
			break
	if _subtitle_label.text != active_text:
		_subtitle_label.text = active_text
	_subtitle_label.modulate = Color(1.0, 1.0, 1.0, sub_alpha)

	# 3. 更新第 4 幕片名题字优雅浮现 + 微缩放定格
	if t >= 11.05:
		var tu := clampf((t - 11.05) / 1.15, 0.0, 1.0)
		var ta := _smoothstep(0.0, 1.0, tu)
		var title_scale := lerpf(1.08, 1.0, ta)
		_title_container.scale = Vector2(title_scale, title_scale)
		_title_container.modulate = Color(1.0, 1.0, 1.0, ta)
	else:
		_title_container.modulate = Color(1.0, 1.0, 1.0, 0.0)

	# 4. 更新动态氛围层（云雾、烛光、剑气切镜与微尘）
	if is_instance_valid(_atmosphere_fx):
		_atmosphere_fx.set("timeline_t", t)
		_atmosphere_fx.queue_redraw()

	# 5. 首尾幕布淡入淡出与底部细金进度条
	var curtain_alpha := 0.0
	if t < 0.55:
		curtain_alpha = 1.0 - _smoothstep(0.0, 1.0, t / 0.55)
	elif t > TOTAL_DURATION - 0.65:
		curtain_alpha = _smoothstep(0.0, 1.0, (t - (TOTAL_DURATION - 0.65)) / 0.65)
	_black_curtain.color.a = curtain_alpha
	_progress_bar.size.x = vp.x * clampf(t / TOTAL_DURATION, 0.0, 1.0)


func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var v := clampf((x - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return v * v * (3.0 - 2.0 * v)


func _input(event: InputEvent) -> void:
	if _done or _elapsed < SKIP_GUARD_SEC:
		return
	if event is InputEventKey and event.pressed and not event.is_echo():
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept") or event.keycode == KEY_SPACE:
			get_viewport().set_input_as_handled()
			_request_skip()


func _request_skip() -> void:
	if _done:
		return
	_finish(true)


func _finish(skipped: bool) -> void:
	if _done:
		return
	_done = true
	set_process(false)
	_stop_voice()
	finished.emit(skipped)


## 公开给自动化验证脚本直接定位到任意时间点拍截图
func seek_for_preview(seconds: float) -> void:
	_elapsed = clampf(seconds, 0.0, TOTAL_DURATION)
	_layout_ui()
	_update_visuals(_elapsed)


## 2.5D 氛围粒子与水墨流云/剑光特效绘制层（使用径向羽化贴图，彻底杜绝硬圆形边缘）
class _IntroAtmosphereFX extends Control:
	var timeline_t: float = 0.0
	var _motes: Array[Dictionary] = []
	var _mist_tex: GradientTexture2D
	var _candle_tex: GradientTexture2D

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mist_tex = _make_radial_glow(Color(0.86, 0.92, 0.96, 1.0))
		_candle_tex = _make_radial_glow(Color(1.0, 0.72, 0.30, 1.0))
		# 确定性伪随机生成 42 枚缓慢浮动的云尘/流光粒子
		var seed_val := 20261205
		for _i in 42:
			seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
			var rx := float(seed_val % 1000) / 1000.0
			seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
			var ry := float(seed_val % 1000) / 1000.0
			seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
			var spd := 0.012 + float(seed_val % 100) / 100.0 * 0.026
			seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
			var rad := 1.6 + float(seed_val % 100) / 100.0 * 3.4
			seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
			var phase := float(seed_val % 628) / 100.0
			_motes.append({"x": rx, "y": ry, "spd": spd, "r": rad, "phase": phase})

	func _make_radial_glow(base_col: Color) -> GradientTexture2D:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		grad.colors = PackedColorArray([
			Color(base_col.r, base_col.g, base_col.b, 1.0),
			Color(base_col.r, base_col.g, base_col.b, 0.35),
			Color(base_col.r, base_col.g, base_col.b, 0.0),
		])
		var tex := GradientTexture2D.new()
		tex.gradient = grad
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

		# 1. 柔和羽化流动云雾带（第 1、3、4 幕营造飘逸仙侠纵深感，零硬边）
		var mist_strength := 0.0
		if timeline_t < 3.7:
			mist_strength = 0.85
		elif timeline_t > 7.3:
			mist_strength = 0.72
		if mist_strength > 0.01 and _mist_tex != null:
			for band in 3:
				var bx := fmod((timeline_t * (0.032 + band * 0.014) + band * 0.37), 1.6) - 0.3
				var by := 0.28 + band * 0.22 + sin(timeline_t * 0.4 + band) * 0.02
				var rw := w * (0.62 + band * 0.12)
				var rh := h * (0.34 + band * 0.06)
				var rect := Rect2(bx * w - rw * 0.5, by * h - rh * 0.5, rw, rh)
				draw_texture_rect(_mist_tex, rect, false, Color(1.0, 1.0, 1.0, 0.11 * mist_strength))

		# 2. 第 2 幕（暗室伪令 3.2s~7.6s）孤烛暖光丝滑羽化呼吸晕影
		if timeline_t >= 3.2 and timeline_t <= 7.7 and _candle_tex != null:
			var env := minf((timeline_t - 3.2) / 0.55, (7.7 - timeline_t) / 0.45)
			env = clampf(env, 0.0, 1.0)
			var flicker := 0.88 + 0.12 * sin(timeline_t * 7.3) * cos(timeline_t * 3.1)
			var cx := w * 0.285
			var cy := h * 0.20
			var outer_r := w * 0.26 * flicker
			var inner_r := w * 0.12 * flicker
			draw_texture_rect(_candle_tex, Rect2(cx - outer_r, cy - outer_r, outer_r * 2.0, outer_r * 2.0), false, Color(1.0, 0.90, 0.72, 0.22 * env))
			draw_texture_rect(_candle_tex, Rect2(cx - inner_r, cy - inner_r, inner_r * 2.0, inner_r * 2.0), false, Color(1.0, 0.96, 0.85, 0.20 * env))

		# 3. 7.15s~7.75s 寒光剑气斜掠过屏切镜特效
		if timeline_t >= 7.15 and timeline_t <= 7.75:
			var p := clampf((timeline_t - 7.15) / 0.60, 0.0, 1.0)
			var flash := sin(p * PI)
			var start_pt := Vector2(w * (-0.10 + p * 0.95), h * (0.78 - p * 0.65))
			var end_pt := start_pt + Vector2(w * 0.42, -h * 0.28)
			draw_line(start_pt, end_pt, Color(0.76, 0.94, 1.0, 0.28 * flash), 24.0, true)
			draw_line(start_pt, end_pt, Color(1.0, 0.96, 0.82, 0.72 * flash), 6.0, true)

		# 4. 漂浮流光微尘粒子（随不同幕自动切换暖金/冷霜色调）
		var warm_mode := timeline_t >= 3.3 and timeline_t <= 7.5
		for mote: Dictionary in _motes:
			var mx := fmod(float(mote.x) + timeline_t * float(mote.spd) * 0.65, 1.0) * w
			var my := fmod(float(mote.y) - timeline_t * float(mote.spd) + 10.0, 1.0) * h
			var twinkle := 0.45 + 0.55 * sin(timeline_t * 1.9 + float(mote.phase))
			var col := Color(1.0, 0.78, 0.42, 0.34 * twinkle) if warm_mode else Color(0.95, 0.92, 0.76, 0.30 * twinkle)
			draw_circle(Vector2(mx, my), float(mote.r), col)
