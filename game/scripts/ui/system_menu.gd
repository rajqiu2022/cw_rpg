class_name SystemMenu
extends Control
## 游戏内系统菜单（设置 / 保存游戏 / 读取存档）：
## - 右侧「设置」页完整接入 SettingsManager（音频与语音、画面与显示、语言设置、恢复默认），与主菜单设置一致；
## - 去除按钮冗余 tooltip 与底部「O 关闭系统菜单」提示文字；
## - 保存成功后保持在存档页签并刷新槽位详情。

const UI_THEME := preload("res://scripts/ui/wuxia_theme.gd")
const SLOT_PANEL := preload("res://scenes/ui/save_slot_panel.tscn")
const JOURNAL := preload("res://scripts/ui/journal_ui.gd")
const BUTTON_ART := preload("res://scripts/ui/menu_button_art.gd")
const ART := preload("res://scripts/ui/lacquer_ui.gd")

signal closed

@onready var settings_btn: Button = %SettingsBtn
@onready var settings_page: Control = %SettingsPage
@onready var save_btn: Button = %SaveBtn
@onready var load_btn: Button = %LoadBtn
@onready var bgm_slider: HSlider = %BgmSlider
@onready var sfx_slider: HSlider = %SfxSlider
@onready var close_btn: BaseButton = %CloseBtn

var _slot_panel: SaveSlotPanel

# 完整系统设置控件（与 SettingsManager 实时双向同步）
var _syncing_ui: bool = false
var _sec_audio_lbl: Label
var _bgm_lbl: Label
var _bgm_ctrl: HSlider
var _bgm_val_lbl: Label
var _sfx_lbl: Label
var _sfx_ctrl: HSlider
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
var _reset_btn: Button

var _tex_knob_normal: ImageTexture
var _tex_knob_hover: ImageTexture
var _tex_check_off: ImageTexture
var _tex_check_on: ImageTexture


func _ready() -> void:
	UI_THEME.style_label(%Title, 32, UI_THEME.GOLD_LIGHT)
	for button in [settings_btn, save_btn, load_btn]:
		button.toggle_mode = true
		button.tooltip_text = ""
		BUTTON_ART.style_button(button, "system", 22)
		var height: float = button.size.x / BUTTON_ART.aspect("system")
		button.position.y += (button.size.y - height) * 0.5
		button.size.y = height
	settings_btn.pressed.connect(_show_settings)
	save_btn.pressed.connect(_open_slots.bind(SaveSlotPanel.Mode.SAVE))
	load_btn.pressed.connect(_open_slots.bind(SaveSlotPanel.Mode.LOAD))
	close_btn.pressed.connect(close)

	_prepare_control_icons()
	_build_full_settings_page()
	_refresh_settings_labels()
	_sync_from_manager()
	_refresh_checkbox_texts()

	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_signal("locale_changed"):
		loc.locale_changed.connect(_on_locale_changed)

	_slot_panel = SLOT_PANEL.instantiate() as SaveSlotPanel
	_slot_panel.embedded = true
	add_child(_slot_panel)
	_slot_panel.closed.connect(_restore_menu)
	_restore_menu()


func _t(key: String) -> String:
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_method("t"):
		return String(loc.call("t", key))
	return TranslationServer.translate(key)


func _build_full_settings_page() -> void:
	# 隐藏旧版仅含两根音量条的占位控件
	for legacy_name in ["SettingsTitle", "BgmRow", "SfxRow"]:
		var legacy := settings_page.get_node_or_null(legacy_name) as CanvasItem
		if legacy != null:
			legacy.hide()

	var root_v := VBoxContainer.new()
	root_v.name = "FullSettingsBody"
	root_v.position = Vector2(424, 146)
	root_v.size = Vector2(698, 584)
	root_v.add_theme_constant_override("separation", 10)
	settings_page.add_child(root_v)

	# --- 音频与语音 ---
	var audio_card := _add_section_card(root_v)
	_sec_audio_lbl = audio_card[0]
	var audio_v: VBoxContainer = audio_card[1]

	var bgm_row := _add_setting_row(audio_v)
	_bgm_lbl = bgm_row[0]
	var bgm_box := HBoxContainer.new()
	bgm_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bgm_box.add_theme_constant_override("separation", 10)
	bgm_row[1].add_child(bgm_box)
	_bgm_ctrl = _make_styled_slider()
	_bgm_ctrl.value_changed.connect(_on_bgm_changed)
	bgm_box.add_child(_bgm_ctrl)
	_bgm_val_lbl = _make_value_label()
	bgm_box.add_child(_bgm_val_lbl)

	var sfx_row := _add_setting_row(audio_v)
	_sfx_lbl = sfx_row[0]
	var sfx_box := HBoxContainer.new()
	sfx_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_box.add_theme_constant_override("separation", 10)
	sfx_row[1].add_child(sfx_box)
	_sfx_ctrl = _make_styled_slider()
	_sfx_ctrl.value_changed.connect(_on_sfx_changed)
	sfx_box.add_child(_sfx_ctrl)
	_sfx_val_lbl = _make_value_label()
	sfx_box.add_child(_sfx_val_lbl)

	var voice_row := _add_setting_row(audio_v)
	_voice_lbl = voice_row[0]
	_voice_check = _make_styled_checkbox()
	_voice_check.toggled.connect(_on_voice_toggled)
	voice_row[1].add_child(_voice_check)

	# --- 画面与显示 ---
	var gfx_card := _add_section_card(root_v)
	_sec_gfx_lbl = gfx_card[0]
	var gfx_v: VBoxContainer = gfx_card[1]

	var mode_row := _add_setting_row(gfx_v)
	_mode_lbl = mode_row[0]
	_mode_opt = _make_styled_option()
	_mode_opt.item_selected.connect(_on_display_mode_selected)
	mode_row[1].add_child(_mode_opt)

	var res_row := _add_setting_row(gfx_v)
	_res_lbl = res_row[0]
	_res_opt = _make_styled_option()
	for r: Vector2i in SettingsManager.RESOLUTIONS:
		var suffix := " (Steam Deck)" if r == Vector2i(1280, 800) else ""
		_res_opt.add_item("%d × %d%s" % [r.x, r.y, suffix])
	_res_opt.item_selected.connect(_on_resolution_selected)
	res_row[1].add_child(_res_opt)

	var vsync_row := _add_setting_row(gfx_v)
	_vsync_lbl = vsync_row[0]
	_vsync_check = _make_styled_checkbox()
	_vsync_check.toggled.connect(_on_vsync_toggled)
	vsync_row[1].add_child(_vsync_check)

	var fps_row := _add_setting_row(gfx_v)
	_fps_lbl = fps_row[0]
	_fps_opt = _make_styled_option()
	_fps_opt.item_selected.connect(_on_fps_selected)
	fps_row[1].add_child(_fps_opt)

	var qual_row := _add_setting_row(gfx_v)
	_qual_lbl = qual_row[0]
	_qual_opt = _make_styled_option()
	_qual_opt.item_selected.connect(_on_quality_selected)
	qual_row[1].add_child(_qual_opt)

	# --- 语言设置 ---
	var lang_card := _add_section_card(root_v)
	_sec_lang_lbl = lang_card[0]
	var lang_v: VBoxContainer = lang_card[1]

	var lang_row := _add_setting_row(lang_v)
	_lang_lbl = lang_row[0]
	_lang_opt = _make_styled_option()
	_lang_opt.item_selected.connect(_on_language_selected)
	lang_row[1].add_child(_lang_opt)

	# --- 底部操作栏 ---
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(spacer)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	root_v.add_child(footer)

	_reset_btn = Button.new()
	_reset_btn.custom_minimum_size = Vector2(148, 40)
	_reset_btn.focus_mode = Control.FOCUS_NONE
	_reset_btn.add_theme_font_size_override("font_size", 16)
	ART.style_button(_reset_btn, ART.Shape.ACTION)
	_reset_btn.pressed.connect(_on_reset_pressed)
	footer.add_child(_reset_btn)


func _add_section_card(parent: VBoxContainer) -> Array:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#111e24")
	box.border_color = Color("#46585c")
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 8
	box.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", box)
	parent.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	var header := Label.new()
	header.add_theme_font_size_override("font_size", 16)
	header.add_theme_color_override("font_color", Color("#e8cc8c"))
	vbox.add_child(header)

	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 1)
	line.color = Color(0.68, 0.62, 0.45, 0.30)
	vbox.add_child(line)
	return [header, vbox]


func _add_setting_row(parent: VBoxContainer) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.custom_minimum_size = Vector2(168, 30)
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
	slider.custom_minimum_size = Vector2(0, 24)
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


func _make_option_box(bg: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.content_margin_left = 12
	box.content_margin_right = 10
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	return box


func _make_styled_option() -> OptionButton:
	var opt := OptionButton.new()
	opt.custom_minimum_size = Vector2(0, 32)
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	opt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	opt.clip_text = true
	opt.focus_mode = Control.FOCUS_NONE
	opt.add_theme_font_size_override("font_size", 14)
	opt.add_theme_stylebox_override("normal", _make_option_box(Color("#132127"), Color("#5f6b66")))
	opt.add_theme_stylebox_override("hover", _make_option_box(Color("#1c3037"), Color("#bda068")))
	opt.add_theme_stylebox_override("pressed", _make_option_box(Color("#0f1a1f"), Color("#d2b473")))
	opt.add_theme_stylebox_override("disabled", _make_option_box(Color("#121a1e"), Color("#394346")))
	opt.add_theme_color_override("font_color", ART.IVORY)
	opt.add_theme_color_override("font_hover_color", Color.WHITE)
	opt.add_theme_color_override("font_pressed_color", Color("#f7dfa1"))
	opt.add_theme_color_override("font_disabled_color", Color("#6f7b7e"))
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
	return opt


func _make_styled_checkbox() -> CheckBox:
	var cb := CheckBox.new()
	cb.custom_minimum_size = Vector2(0, 28)
	cb.focus_mode = Control.FOCUS_NONE
	cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cb.add_theme_font_size_override("font_size", 15)
	cb.add_theme_constant_override("h_separation", 8)
	cb.add_theme_color_override("font_color", ART.PALE_JADE)
	cb.add_theme_color_override("font_hover_color", ART.IVORY)
	cb.add_theme_color_override("font_pressed_color", Color("#f2dfb2"))
	cb.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	cb.add_theme_icon_override("checked", _tex_check_on)
	cb.add_theme_icon_override("unchecked", _tex_check_off)
	cb.add_theme_icon_override("checked_disabled", _tex_check_on)
	cb.add_theme_icon_override("unchecked_disabled", _tex_check_off)
	return cb


func _make_value_label() -> Label:
	var lbl := Label.new()
	lbl.custom_minimum_size = Vector2(48, 0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color("#e8cc8c"))
	return lbl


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
	for y in s:
		for x in s:
			var d := Vector2(x, y).distance_to(center)
			if d <= 5.2:
				img.set_pixel(x, y, fill)
			elif d <= 6.8:
				img.set_pixel(x, y, Color(rim.r, rim.g, rim.b, clampf((6.8 - d), 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _build_checkbox_texture(checked: bool) -> ImageTexture:
	var s := 18
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bg := Color("#1c3439") if checked else Color("#101b20")
	var border := Color("#cfa95e") if checked else Color("#616e68")
	for y in range(1, s - 1):
		for x in range(1, s - 1):
			if (x == 1 or x == s - 2) and (y == 1 or y == s - 2):
				continue
			var is_edge := (x == 1 or x == s - 2 or y == 1 or y == s - 2)
			img.set_pixel(x, y, border if is_edge else bg)
	if checked:
		var mark := Color("#f5dc99")
		for p: Vector2i in [
			Vector2i(4, 9), Vector2i(5, 10), Vector2i(6, 11), Vector2i(7, 12),
			Vector2i(8, 11), Vector2i(9, 10), Vector2i(10, 9), Vector2i(11, 8),
			Vector2i(12, 7), Vector2i(13, 6),
		]:
			img.set_pixel(p.x, p.y, mark)
			if p.y + 1 < s - 2:
				img.set_pixel(p.x, p.y + 1, mark)
	return ImageTexture.create_from_image(img)


func _refresh_checkbox_texts() -> void:
	var is_zh := TranslationServer.get_locale().begins_with("zh")
	_voice_check.text = ("已开启" if _voice_check.button_pressed else "已关闭") if is_zh else ("Enabled" if _voice_check.button_pressed else "Muted")
	_vsync_check.text = ("已开启" if _vsync_check.button_pressed else "已关闭") if is_zh else ("On" if _vsync_check.button_pressed else "Off")


func _refresh_settings_labels() -> void:
	_syncing_ui = true
	var is_zh := TranslationServer.get_locale().begins_with("zh")
	if is_instance_valid(%Title):
		%Title.text = "系统菜单" if is_zh else "System Menu"
	if is_instance_valid(settings_btn):
		settings_btn.text = "设置" if is_zh else "Settings"
	if is_instance_valid(save_btn):
		save_btn.text = "保存游戏" if is_zh else "Save Game"
	if is_instance_valid(load_btn):
		load_btn.text = "读取存档" if is_zh else "Load Game"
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
	_reset_btn.text = _t("UI_SETTINGS_RESET")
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
	_bgm_ctrl.value = roundf(SettingsManager.bgm_volume * 100.0)
	_bgm_val_lbl.text = "%d%%" % int(_bgm_ctrl.value)
	_sfx_ctrl.value = roundf(SettingsManager.sfx_volume * 100.0)
	_sfx_val_lbl.text = "%d%%" % int(_sfx_ctrl.value)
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
	_refresh_settings_labels()
	_refresh_checkbox_texts()


func _on_locale_changed(_new_locale: String) -> void:
	_refresh_settings_labels()


func allows_hotkey_close() -> bool:
	return not _slot_panel.visible or not _slot_panel.has_pending_confirmation()


func open() -> void:
	_sync_from_manager()
	_refresh_checkbox_texts()
	_restore_menu()
	show()


func close() -> void:
	if not visible:
		return
	if _slot_panel.visible:
		_slot_panel.close()
	hide()
	closed.emit()


func _open_slots(mode: SaveSlotPanel.Mode) -> void:
	if _slot_panel.has_pending_confirmation():
		return
	_select_page(save_btn if mode == SaveSlotPanel.Mode.SAVE else load_btn)
	settings_page.hide()
	_slot_panel.open(mode)


func _show_settings() -> void:
	if _slot_panel.has_pending_confirmation():
		return
	if _slot_panel.visible:
		_slot_panel.close()
	else:
		_sync_from_manager()
		_refresh_checkbox_texts()
		_restore_menu()


func _restore_menu() -> void:
	_select_page(settings_btn)
	settings_page.show()


func _select_page(active: Button) -> void:
	for button in [settings_btn, save_btn, load_btn]:
		button.set_pressed_no_signal(button == active)


func _unhandled_input(event: InputEvent) -> void:
	if visible and not _slot_panel.visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
