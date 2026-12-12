class_name SystemSettingsPanel
extends Control
## 首页与游戏内通用的「系统设置」弹窗 —— 沿用游戏原生 LacquerUI 漆面雕框体系，
## 按雕框原图比例（1512×941 ≈ 1.607:1）居中展示，双栏无滚动、零控件变形。

signal closed

const ART := preload("res://scripts/ui/lacquer_ui.gd")
## 与 LacquerUI 雕框裁剪图 1512×941（1.607:1）严格同比例，避免四角玉饰与底纹变形
const PANEL_SIZE := Vector2(900, 560)
const TITLE_ART_SIZE := Vector2(232, 61)
const CLOSE_BTN_SIZE := 34.0
## Shape.ACTION 原图 472×128（3.688:1），底部按钮严格保持同比例
const ACTION_BTN_SIZE := Vector2(148, 40)

var _frame_bg: TextureRect
var _cn_title_art: TextureRect
var _en_title_lbl: Label
var _top_close_btn: TextureButton

var _sec_audio_lbl: Label
var _bgm_lbl: Label
var _bgm_slider: HSlider
var _bgm_val_lbl: Label
var _sfx_lbl: Label
var _sfx_slider: HSlider
var _sfx_val_lbl: Label
var _voice_lbl: Label
var _voice_check: CheckBox

var _sec_gfx_lbl: Label
var _mode_lbl: Label
var _mode_opt: OptionButton
var _res_lbl: Label
var _res_opt: OptionButton
var _vsync_lbl: Label
var _vsync_check: CheckBox
var _fps_lbl: Label
var _fps_opt: OptionButton
var _qual_lbl: Label
var _qual_opt: OptionButton

var _sec_lang_lbl: Label
var _lang_lbl: Label
var _lang_opt: OptionButton
var _lang_hint_lbl: Label

var _reset_btn: Button
var _close_btn: Button
var _syncing_ui: bool = false

var _tex_knob_normal: ImageTexture
var _tex_knob_hover: ImageTexture
var _tex_check_off: ImageTexture
var _tex_check_on: ImageTexture


func _init() -> void:
	# 入树前即锁死全屏锚点，杜绝首帧尺寸为 0 导致弹窗偏到左上角
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	z_index = 25


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_prepare_control_icons()
	_build_ui()
	# 必须先填充下拉项，再按 SettingsManager 同步选中索引，避免空列表越界报错
	_refresh_labels()
	_sync_from_manager()
	_refresh_checkbox_texts()
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_signal("locale_changed"):
		loc.locale_changed.connect(_on_locale_changed)
	_close_btn.grab_focus()


func _t(key: String) -> String:
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_method("t"):
		return String(loc.call("t", key))
	return TranslationServer.translate(key)


func _build_ui() -> void:
	var dim := ColorRect.new()
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(ART.INK_DIM.r, ART.INK_DIM.g, ART.INK_DIM.b, 0.68)

	# 直接居中锚点定位，保证在桌面端绝对居中且手机端可按安全区近全屏等比放大
	var dialog := Control.new()
	dialog.name = "SettingsDialogPanel"
	add_child(dialog)
	dialog.set_anchors_preset(Control.PRESET_CENTER)
	dialog.offset_left = -PANEL_SIZE.x * 0.5
	dialog.offset_right = PANEL_SIZE.x * 0.5
	dialog.offset_top = -PANEL_SIZE.y * 0.5
	dialog.offset_bottom = PANEL_SIZE.y * 0.5
	dialog.custom_minimum_size = PANEL_SIZE
	dialog.size = PANEL_SIZE
	ART.fit_mobile_modal(dialog, 0.90, 0.92, 1.85)

	# 1. 原生漆面雕花主框 —— 先入树再设 FULL_RECT，避免入树前改 size 导致 offset 叠加成 2 倍尺寸
	_frame_bg = TextureRect.new()
	dialog.add_child(_frame_bg)
	_frame_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ART.use_frame(_frame_bg)

	# 2. 顶部标题（中文显示官方书法匾额，英文切换为鎏金标题）
	var title_bounds := Rect2(
		roundf((PANEL_SIZE.x - TITLE_ART_SIZE.x) * 0.5),
		16.0,
		TITLE_ART_SIZE.x,
		TITLE_ART_SIZE.y
	)
	_cn_title_art = ART.title(dialog, ART.Heading.SYSTEM, title_bounds)
	_en_title_lbl = Label.new()
	_en_title_lbl.position = Vector2(120.0, 22.0)
	_en_title_lbl.size = Vector2(PANEL_SIZE.x - 240.0, 50.0)
	_en_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_en_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_en_title_lbl.add_theme_font_size_override("font_size", 26)
	_en_title_lbl.add_theme_color_override("font_color", Color("#f2dfb2"))
	_en_title_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.10, 0.9))
	_en_title_lbl.add_theme_constant_override("outline_size", 4)
	dialog.add_child(_en_title_lbl)

	# 3. 右上角漆面关闭按钮 —— 使用 TextureButton 保持 1:1 比例不拉伸，避开右上角云纹玉饰
	_top_close_btn = TextureButton.new()
	dialog.add_child(_top_close_btn)
	ART.style_texture_button(_top_close_btn, ART.Shape.CLOSE)
	_top_close_btn.position = Vector2(PANEL_SIZE.x - 42.0 - CLOSE_BTN_SIZE - 8.0, 44.0)
	_top_close_btn.size = Vector2(CLOSE_BTN_SIZE, CLOSE_BTN_SIZE)
	_top_close_btn.pressed.connect(close)

	# 4. 主内容安全区（严守雕花边框与底纹内边距，双栏排布无需滚动条）
	var margin := MarginContainer.new()
	dialog.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 84)
	margin.add_theme_constant_override("margin_bottom", 32)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 12)
	margin.add_child(root_v)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 14)
	root_v.add_child(columns)

	# === 左栏：音频与语音 + 语言设置 ===
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 0.89
	left_col.add_theme_constant_override("separation", 12)
	columns.add_child(left_col)

	# 卡片 1：音频与语音
	var audio_card := _add_lacquer_card(left_col, false)
	_sec_audio_lbl = audio_card[0]
	var audio_v: VBoxContainer = audio_card[1]
	audio_v.add_theme_constant_override("separation", 12)

	var bgm_row := _add_row(audio_v, 122.0)
	_bgm_lbl = bgm_row[0]
	var bgm_box := HBoxContainer.new()
	bgm_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bgm_box.add_theme_constant_override("separation", 6)
	bgm_row[1].add_child(bgm_box)
	_bgm_slider = _make_styled_slider()
	_bgm_slider.value_changed.connect(_on_bgm_changed)
	bgm_box.add_child(_bgm_slider)
	_bgm_val_lbl = _make_value_label()
	bgm_box.add_child(_bgm_val_lbl)

	var sfx_row := _add_row(audio_v, 122.0)
	_sfx_lbl = sfx_row[0]
	var sfx_box := HBoxContainer.new()
	sfx_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_box.add_theme_constant_override("separation", 6)
	sfx_row[1].add_child(sfx_box)
	_sfx_slider = _make_styled_slider()
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	sfx_box.add_child(_sfx_slider)
	_sfx_val_lbl = _make_value_label()
	sfx_box.add_child(_sfx_val_lbl)

	var voice_row := _add_row(audio_v, 122.0)
	_voice_lbl = voice_row[0]
	_voice_check = _make_styled_checkbox()
	_voice_check.toggled.connect(_on_voice_toggled)
	voice_row[1].add_child(_voice_check)

	# 卡片 2：语言设置（底部与右栏对齐，下拉框占满整宽以容纳中英文长选项）
	var lang_card := _add_lacquer_card(left_col, true)
	_sec_lang_lbl = lang_card[0]
	var lang_v: VBoxContainer = lang_card[1]

	var lang_stack := VBoxContainer.new()
	lang_stack.add_theme_constant_override("separation", 10)
	lang_v.add_child(lang_stack)

	_lang_lbl = Label.new()
	_lang_lbl.add_theme_font_size_override("font_size", 15)
	_lang_lbl.add_theme_color_override("font_color", ART.IVORY)
	lang_stack.add_child(_lang_lbl)

	_lang_opt = _make_styled_option()
	_lang_opt.item_selected.connect(_on_language_selected)
	lang_stack.add_child(_lang_opt)

	_lang_hint_lbl = Label.new()
	_lang_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lang_hint_lbl.add_theme_font_size_override("font_size", 13)
	_lang_hint_lbl.add_theme_color_override("font_color", ART.MUTED)
	lang_stack.add_child(_lang_hint_lbl)

	# === 右栏：画面与显示 ===
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.11
	columns.add_child(right_col)

	var gfx_card := _add_lacquer_card(right_col, true)
	_sec_gfx_lbl = gfx_card[0]
	var gfx_v: VBoxContainer = gfx_card[1]
	gfx_v.add_theme_constant_override("separation", 12)

	var mode_row := _add_row(gfx_v, 146.0)
	_mode_lbl = mode_row[0]
	_mode_opt = _make_styled_option()
	_mode_opt.item_selected.connect(_on_display_mode_selected)
	mode_row[1].add_child(_mode_opt)

	var res_row := _add_row(gfx_v, 146.0)
	_res_lbl = res_row[0]
	_res_opt = _make_styled_option()
	for r: Vector2i in SettingsManager.RESOLUTIONS:
		var suffix := " (Steam Deck)" if r == Vector2i(1280, 800) else ""
		_res_opt.add_item("%d × %d%s" % [r.x, r.y, suffix])
	_res_opt.item_selected.connect(_on_resolution_selected)
	res_row[1].add_child(_res_opt)

	var vsync_row := _add_row(gfx_v, 146.0)
	_vsync_lbl = vsync_row[0]
	_vsync_check = _make_styled_checkbox()
	_vsync_check.toggled.connect(_on_vsync_toggled)
	vsync_row[1].add_child(_vsync_check)

	var fps_row := _add_row(gfx_v, 146.0)
	_fps_lbl = fps_row[0]
	_fps_opt = _make_styled_option()
	_fps_opt.item_selected.connect(_on_fps_selected)
	fps_row[1].add_child(_fps_opt)

	var qual_row := _add_row(gfx_v, 146.0)
	_qual_lbl = qual_row[0]
	_qual_opt = _make_styled_option()
	_qual_opt.item_selected.connect(_on_quality_selected)
	qual_row[1].add_child(_qual_opt)

	# --- 底部漆面操作按钮 ---
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 14)
	root_v.add_child(footer)

	_reset_btn = _make_action_button()
	_reset_btn.pressed.connect(_on_reset_pressed)
	footer.add_child(_reset_btn)

	_close_btn = _make_action_button()
	_close_btn.pressed.connect(close)
	footer.add_child(_close_btn)


func _add_lacquer_card(parent: VBoxContainer, expand_v: bool = false) -> Array:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if expand_v:
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", ART.surface(ART.Shape.CARD, 0, Vector4(18, 12, 18, 14)))
	parent.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	var header := Label.new()
	header.add_theme_font_size_override("font_size", 17)
	header.add_theme_color_override("font_color", Color("#e8cc8c"))
	vbox.add_child(header)

	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 1)
	line.color = Color(0.68, 0.62, 0.45, 0.35)
	vbox.add_child(line)

	return [header, vbox]


func _add_row(parent: VBoxContainer, label_width: float) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.custom_minimum_size = Vector2(label_width, 32)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", ART.IVORY)
	row.add_child(lbl)

	var holder := HBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_child(holder)
	return [lbl, holder]


func _make_styled_slider() -> HSlider:
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.custom_minimum_size = Vector2(0, 26)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var track := StyleBoxFlat.new()
	track.bg_color = Color("#0c161b")
	track.border_color = Color("#4d5a58")
	track.set_border_width_all(1)
	track.set_corner_radius_all(3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3

	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#c8a55a")
	fill.set_corner_radius_all(3)

	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	slider.add_theme_icon_override("grabber", _tex_knob_normal)
	slider.add_theme_icon_override("grabber_highlight", _tex_knob_hover)
	slider.add_theme_icon_override("grabber_disabled", _tex_knob_normal)
	return slider


func _make_option_box(bg: Color, border: Color, border_w: int = 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_w)
	box.set_corner_radius_all(4)
	box.content_margin_left = 12
	box.content_margin_right = 10
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	return box


func _make_styled_option() -> OptionButton:
	# 使用漆面配色矢量边框，避免把无九宫格的 Shape.ACTION 贴图拉成细长条导致角饰变形
	var opt := OptionButton.new()
	opt.custom_minimum_size = Vector2(0, 34)
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	opt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	opt.clip_text = true
	opt.add_theme_font_size_override("font_size", 14)

	opt.add_theme_stylebox_override("normal", _make_option_box(Color("#132127"), Color("#5f6b66")))
	opt.add_theme_stylebox_override("hover", _make_option_box(Color("#1c3037"), Color("#bda068")))
	opt.add_theme_stylebox_override("pressed", _make_option_box(Color("#0f1a1f"), Color("#d2b473")))
	opt.add_theme_stylebox_override("disabled", _make_option_box(Color("#121a1e"), Color("#394346")))
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = ART.PALE_JADE
	focus.set_border_width_all(1)
	focus.set_corner_radius_all(4)
	opt.add_theme_stylebox_override("focus", focus)

	opt.add_theme_color_override("font_color", ART.IVORY)
	opt.add_theme_color_override("font_hover_color", Color.WHITE)
	opt.add_theme_color_override("font_pressed_color", Color("#f7dfa1"))
	opt.add_theme_color_override("font_focus_color", ART.IVORY)
	opt.add_theme_color_override("font_disabled_color", Color("#6f7b7e"))

	# 同步美化下拉菜单弹窗，保持漆面风格统一
	var popup := opt.get_popup()
	if popup != null:
		var pop_panel := StyleBoxFlat.new()
		pop_panel.bg_color = Color("#101b20")
		pop_panel.border_color = Color("#8f7a4f")
		pop_panel.set_border_width_all(1)
		pop_panel.set_corner_radius_all(4)
		pop_panel.content_margin_left = 4
		pop_panel.content_margin_right = 4
		pop_panel.content_margin_top = 4
		pop_panel.content_margin_bottom = 4
		var pop_hover := StyleBoxFlat.new()
		pop_hover.bg_color = Color("#243940")
		pop_hover.set_corner_radius_all(3)
		popup.add_theme_stylebox_override("panel", pop_panel)
		popup.add_theme_stylebox_override("hover", pop_hover)
		popup.add_theme_font_size_override("font_size", 14)
		popup.add_theme_color_override("font_color", ART.IVORY)
		popup.add_theme_color_override("font_hover_color", Color("#f7dfa1"))
		popup.add_theme_color_override("font_accelerator_color", ART.MUTED)
	return opt


func _make_styled_checkbox() -> CheckBox:
	var cb := CheckBox.new()
	cb.custom_minimum_size = Vector2(0, 32)
	cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cb.add_theme_font_size_override("font_size", 15)
	cb.add_theme_constant_override("h_separation", 8)
	cb.add_theme_color_override("font_color", ART.PALE_JADE)
	cb.add_theme_color_override("font_hover_color", ART.IVORY)
	cb.add_theme_color_override("font_pressed_color", Color("#f2dfb2"))
	cb.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	cb.add_theme_color_override("font_focus_color", ART.IVORY)
	cb.add_theme_icon_override("checked", _tex_check_on)
	cb.add_theme_icon_override("unchecked", _tex_check_off)
	cb.add_theme_icon_override("checked_disabled", _tex_check_on)
	cb.add_theme_icon_override("unchecked_disabled", _tex_check_off)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color(ART.PALE_JADE.r, ART.PALE_JADE.g, ART.PALE_JADE.b, 0.7)
	focus.set_border_width_all(1)
	focus.set_corner_radius_all(3)
	cb.add_theme_stylebox_override("focus", focus)
	return cb


func _make_value_label() -> Label:
	var lbl := Label.new()
	lbl.custom_minimum_size = Vector2(44, 0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color("#e8cc8c"))
	return lbl


func _make_action_button() -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = ACTION_BTN_SIZE
	btn.add_theme_font_size_override("font_size", 16)
	ART.style_button(btn, ART.Shape.ACTION)
	# 键盘焦点沿用漆面按钮贴图轮廓，不叠加生硬的矩形外框
	var normal_box := btn.get_theme_stylebox("normal")
	var hover_box := btn.get_theme_stylebox("hover")
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.focus_entered.connect(func() -> void: btn.add_theme_stylebox_override("normal", hover_box))
	btn.focus_exited.connect(func() -> void: btn.add_theme_stylebox_override("normal", normal_box))
	return btn


func _prepare_control_icons() -> void:
	_tex_knob_normal = _build_knob_texture(Color("#d9b970"), Color("#6d5830"))
	_tex_knob_hover = _build_knob_texture(Color("#f7df9d"), Color("#9a7f45"))
	_tex_check_off = _build_checkbox_texture(false)
	_tex_check_on = _build_checkbox_texture(true)


func _build_knob_texture(fill: Color, rim: Color) -> ImageTexture:
	var s := 16
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var center := Vector2(s - 1, s - 1) * 0.5
	var r_outer := 6.8
	var r_inner := 5.2
	for y in s:
		for x in s:
			var d := Vector2(x, y).distance_to(center)
			if d <= r_inner:
				img.set_pixel(x, y, fill)
			elif d <= r_outer:
				var alpha := clampf((r_outer - d) / 1.0, 0.0, 1.0)
				img.set_pixel(x, y, Color(rim.r, rim.g, rim.b, alpha))
	return ImageTexture.create_from_image(img)


func _build_checkbox_texture(checked: bool) -> ImageTexture:
	var s := 18
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bg := Color("#1c3439") if checked else Color("#101b20")
	var border := Color("#cfa95e") if checked else Color("#616e68")
	for y in range(1, s - 1):
		for x in range(1, s - 1):
			var is_corner := (x == 1 or x == s - 2) and (y == 1 or y == s - 2)
			if is_corner:
				continue
			var is_edge := (x == 1 or x == s - 2 or y == 1 or y == s - 2)
			img.set_pixel(x, y, border if is_edge else bg)
	if checked:
		var mark := Color("#f5dc99")
		var pts := [
			Vector2i(4, 9), Vector2i(5, 10), Vector2i(6, 11), Vector2i(7, 12),
			Vector2i(8, 11), Vector2i(9, 10), Vector2i(10, 9), Vector2i(11, 8),
			Vector2i(12, 7), Vector2i(13, 6),
		]
		for p: Vector2i in pts:
			img.set_pixel(p.x, p.y, mark)
			if p.y + 1 < s - 2:
				img.set_pixel(p.x, p.y + 1, mark)
	return ImageTexture.create_from_image(img)


func _refresh_checkbox_texts() -> void:
	var is_zh := TranslationServer.get_locale().begins_with("zh")
	_voice_check.text = ("已开启" if _voice_check.button_pressed else "已关闭") if is_zh else ("Enabled" if _voice_check.button_pressed else "Muted")
	_vsync_check.text = ("已开启" if _vsync_check.button_pressed else "已关闭") if is_zh else ("On" if _vsync_check.button_pressed else "Off")


func _refresh_labels() -> void:
	_syncing_ui = true
	var is_zh := TranslationServer.get_locale().begins_with("zh")
	_cn_title_art.visible = is_zh
	_en_title_lbl.visible = not is_zh
	_en_title_lbl.text = _t("UI_SETTINGS_TITLE")
	_top_close_btn.tooltip_text = _t("UI_BTN_CLOSE")

	_sec_audio_lbl.text = _t("UI_SETTINGS_SEC_AUDIO")
	_bgm_lbl.text = _t("UI_SETTINGS_BGM")
	_sfx_lbl.text = _t("UI_SETTINGS_SFX")
	_voice_lbl.text = _t("UI_SETTINGS_DIALOG_VOICE")
	_sec_gfx_lbl.text = _t("UI_SETTINGS_SEC_GRAPHICS")
	_mode_lbl.text = _t("UI_SETTINGS_DISPLAY_MODE")
	_res_lbl.text = _t("UI_SETTINGS_RESOLUTION")
	_vsync_lbl.text = _t("UI_SETTINGS_VSYNC")
	_fps_lbl.text = _t("UI_SETTINGS_FPS_LIMIT")
	_qual_lbl.text = _t("UI_SETTINGS_QUALITY")
	_sec_lang_lbl.text = _t("UI_SETTINGS_SEC_LANGUAGE")
	_lang_lbl.text = _t("UI_SETTINGS_LANGUAGE")
	_lang_hint_lbl.text = "切换语言与各项设置均即时生效并自动保存。" if is_zh else "Language and settings apply immediately and save automatically."
	_reset_btn.text = _t("UI_SETTINGS_RESET")
	_close_btn.text = _t("UI_BTN_CLOSE")
	# 按语种微调标签列宽，保证同栏所有控件左边缘严格对齐
	var left_w := 120.0 if is_zh else 156.0
	for lbl: Label in [_bgm_lbl, _sfx_lbl, _voice_lbl]:
		lbl.custom_minimum_size.x = left_w
	var right_w := 146.0 if is_zh else 136.0
	for lbl: Label in [_mode_lbl, _res_lbl, _vsync_lbl, _fps_lbl, _qual_lbl]:
		lbl.custom_minimum_size.x = right_w
	_refresh_checkbox_texts()

	var mode_idx := _mode_opt.selected
	_mode_opt.clear()
	_mode_opt.add_item(_t("UI_SETTINGS_MODE_WINDOWED"))
	_mode_opt.add_item(_t("UI_SETTINGS_MODE_FULLSCREEN"))
	_mode_opt.add_item(_t("UI_SETTINGS_MODE_EXCLUSIVE"))
	_mode_opt.select(clampi(mode_idx, 0, _mode_opt.item_count - 1))

	var fps_idx := _fps_opt.selected
	_fps_opt.clear()
	for f: int in SettingsManager.FPS_OPTIONS:
		_fps_opt.add_item(_t("UI_SETTINGS_FPS_UNLIMITED") if f == 0 else "%d FPS" % f)
	_fps_opt.select(clampi(fps_idx, 0, _fps_opt.item_count - 1))

	var qual_idx := _qual_opt.selected
	_qual_opt.clear()
	_qual_opt.add_item(_t("UI_SETTINGS_QUALITY_HIGH"))
	_qual_opt.add_item(_t("UI_SETTINGS_QUALITY_MED"))
	_qual_opt.add_item(_t("UI_SETTINGS_QUALITY_LOW"))
	_qual_opt.select(clampi(qual_idx, 0, _qual_opt.item_count - 1))

	var lang_idx := _lang_opt.selected
	_lang_opt.clear()
	_lang_opt.add_item(_t("UI_SETTINGS_LANG_AUTO"))
	_lang_opt.add_item("简体中文")
	_lang_opt.add_item("繁體中文")
	_lang_opt.add_item("English")
	_lang_opt.select(clampi(lang_idx, 0, _lang_opt.item_count - 1))
	_syncing_ui = false


func _sync_from_manager() -> void:
	_syncing_ui = true
	_bgm_slider.value = roundf(SettingsManager.bgm_volume * 100.0)
	_bgm_val_lbl.text = "%d%%" % int(_bgm_slider.value)
	_sfx_slider.value = roundf(SettingsManager.sfx_volume * 100.0)
	_sfx_val_lbl.text = "%d%%" % int(_sfx_slider.value)
	_voice_check.button_pressed = SettingsManager.dialog_voice_enabled

	var mode_map := {"windowed": 0, "fullscreen": 1, "exclusive_fullscreen": 2}
	if _mode_opt.item_count > 0:
		_mode_opt.select(clampi(int(mode_map.get(SettingsManager.display_mode, 0)), 0, _mode_opt.item_count - 1))

	var res_idx := SettingsManager.RESOLUTIONS.find(SettingsManager.resolution)
	if _res_opt.item_count > 0:
		_res_opt.select(res_idx if res_idx >= 0 else 0)
	_res_opt.disabled = (SettingsManager.display_mode != "windowed")

	_vsync_check.button_pressed = SettingsManager.vsync_enabled

	var fps_idx := SettingsManager.FPS_OPTIONS.find(SettingsManager.fps_limit)
	if _fps_opt.item_count > 0:
		_fps_opt.select(fps_idx if fps_idx >= 0 else 0)

	var qual_map := {"high": 0, "medium": 1, "low": 2}
	if _qual_opt.item_count > 0:
		_qual_opt.select(clampi(int(qual_map.get(SettingsManager.quality_preset, 0)), 0, _qual_opt.item_count - 1))

	var lang_map := {"auto": 0, "zh_CN": 1, "zh_TW": 2, "en": 3}
	if _lang_opt.item_count > 0:
		_lang_opt.select(clampi(int(lang_map.get(SettingsManager.language_mode, 0)), 0, _lang_opt.item_count - 1))
	_syncing_ui = false


func _on_bgm_changed(val: float) -> void:
	_bgm_val_lbl.text = "%d%%" % int(val)
	if _syncing_ui:
		return
	SettingsManager.bgm_volume = val / 100.0
	SettingsManager.apply_audio()
	SettingsManager.save_settings()


func _on_sfx_changed(val: float) -> void:
	_sfx_val_lbl.text = "%d%%" % int(val)
	if _syncing_ui:
		return
	SettingsManager.sfx_volume = val / 100.0
	SettingsManager.apply_audio()
	SettingsManager.save_settings()


func _on_voice_toggled(enabled: bool) -> void:
	_refresh_checkbox_texts()
	if _syncing_ui:
		return
	SettingsManager.dialog_voice_enabled = enabled
	SettingsManager.apply_audio()
	SettingsManager.save_settings()


func _on_display_mode_selected(idx: int) -> void:
	if _syncing_ui:
		return
	var modes := ["windowed", "fullscreen", "exclusive_fullscreen"]
	SettingsManager.display_mode = modes[clampi(idx, 0, modes.size() - 1)]
	_res_opt.disabled = (SettingsManager.display_mode != "windowed")
	SettingsManager.apply_graphics()
	SettingsManager.save_settings()


func _on_resolution_selected(idx: int) -> void:
	if _syncing_ui:
		return
	SettingsManager.resolution = SettingsManager.RESOLUTIONS[clampi(idx, 0, SettingsManager.RESOLUTIONS.size() - 1)]
	SettingsManager.apply_graphics()
	SettingsManager.save_settings()


func _on_vsync_toggled(enabled: bool) -> void:
	_refresh_checkbox_texts()
	if _syncing_ui:
		return
	SettingsManager.vsync_enabled = enabled
	SettingsManager.apply_graphics()
	SettingsManager.save_settings()


func _on_fps_selected(idx: int) -> void:
	if _syncing_ui:
		return
	SettingsManager.fps_limit = SettingsManager.FPS_OPTIONS[clampi(idx, 0, SettingsManager.FPS_OPTIONS.size() - 1)]
	SettingsManager.apply_graphics()
	SettingsManager.save_settings()


func _on_quality_selected(idx: int) -> void:
	if _syncing_ui:
		return
	var quals := ["high", "medium", "low"]
	SettingsManager.quality_preset = quals[clampi(idx, 0, quals.size() - 1)]
	SettingsManager.apply_graphics()
	SettingsManager.save_settings()


func _on_language_selected(idx: int) -> void:
	if _syncing_ui:
		return
	var langs := ["auto", "zh_CN", "zh_TW", "en"]
	SettingsManager.language_mode = langs[clampi(idx, 0, langs.size() - 1)]
	SettingsManager.apply_language()
	SettingsManager.save_settings()


func _on_reset_pressed() -> void:
	SettingsManager.reset_to_defaults()
	_sync_from_manager()
	_refresh_labels()
	_refresh_checkbox_texts()


func _on_locale_changed(_new_locale: String) -> void:
	_refresh_labels()


func close() -> void:
	closed.emit()
