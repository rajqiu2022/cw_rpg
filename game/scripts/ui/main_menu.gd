extends Control

## 武侠风格主菜单 —— 底框(frame)三态 + 文字贴图(text)分层叠加

const NEW_GAME_FIELD := &"linxi_hero_bedroom"
const WAKEUP_FOOT := Vector2(0.365, 0.635)

# 底框三态路径（共用同一套底框）
const BTN_FRAME_DIR := "res://art/ui/button/"
const FRAME_NORMAL := "btn_menu_frame_normal.png"
const FRAME_HOVER := "btn_menu_frame_hover.png"
const FRAME_PRESSED := "btn_menu_frame_pressed.png"

# 文字贴图路径（每个按钮各一张独立文字）
const BTN_TEXT_DIR := "res://art/ui/button/"
const TEXT_MAP := {
	"btn_new_game": "btn_menu_text_new_game.png",
	"btn_continue": "btn_menu_text_load.png",
	"btn_quit": "btn_menu_text_quit.png",
}

# v5 原图裁出的完整按钮（含文字、含每个按钮独立配色），优先使用。
const V5_BUTTON_MAP := {
	"btn_new_game": {
		"normal": "btn_menu_v5_new_game_normal.png",
		"hover": "btn_menu_v5_new_game_hover.png",
		"pressed": "btn_menu_v5_new_game_pressed.png",
	},
	"btn_continue": {
		"normal": "btn_menu_v5_load_normal.png",
		"hover": "btn_menu_v5_load_hover.png",
		"pressed": "btn_menu_v5_load_pressed.png",
	},
	"btn_quit": {
		"normal": "btn_menu_v5_quit_normal.png",
		"hover": "btn_menu_v5_quit_hover.png",
		"pressed": "btn_menu_v5_quit_pressed.png",
	},
}

# Trim the different transparent gutters around the three original paintings.
const BUTTON_INK := {
	"btn_new_game": Rect2(61, 23, 384, 105),
	"btn_continue": Rect2(60, 8, 384, 115),
	"btn_quit": Rect2(60, 14, 384, 114),
}

const SAVE_SLOT_PANEL_SCENE := "res://scenes/ui/save_slot_panel.tscn"
const SETTINGS_PANEL_SCRIPT := preload("res://scripts/ui/system_settings_panel.gd")
const OPENING_INTRO_SCRIPT := preload("res://scripts/ui/opening_intro_cutscene.gd")
const ART := preload("res://scripts/ui/lacquer_ui.gd")
const MAIN_MENU_BGM := "res://art/audio/bgm/bgm_title_ferry_at_dusk.ogg"
@onready var button_panel: VBoxContainer = %ButtonPanel
@onready var btn_new_game: Button = %BtnNewGame
@onready var btn_continue: Button = %BtnContinue
@onready var btn_settings: Button = %BtnSettings
@onready var btn_quit: Button = %BtnQuit
@onready var exit_overlay: Control = %ExitOverlay
@onready var exit_cancel: Button = %ExitCancel
@onready var exit_confirm: Button = %ExitConfirm

# 文字贴图 TextureRect 引用（用于 disabled 灰化等）
var _text_rects: Dictionary = {}
var _starting_new_game := false
var _opening_intro: CanvasLayer
var _load_panel: SaveSlotPanel
var _settings_panel: Control
var _keyboard_nav_active := false


func _ready() -> void:
	_style_settings_button(btn_settings)
	ART.use_frame(%ExitFrame)
	_style_exit_action(exit_cancel, preload("res://art/ui/button/exit_return_home.png"))
	_style_exit_action(exit_confirm, preload("res://art/ui/button/exit_confirm_leave.png"))
	btn_new_game.pressed.connect(_on_new_game)
	btn_continue.pressed.connect(_on_continue)
	btn_settings.pressed.connect(_on_settings)
	btn_quit.pressed.connect(_on_quit)
	for menu_btn: Button in [btn_new_game, btn_continue, btn_settings, btn_quit]:
		if menu_btn != null:
			menu_btn.mouse_entered.connect(_on_menu_button_mouse_entered.bind(menu_btn))
	exit_cancel.pressed.connect(_close_exit)
	exit_confirm.pressed.connect(func() -> void: get_tree().quit())
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_signal("locale_changed"):
		loc.locale_changed.connect(_on_locale_changed)
	var steam_node := get_node_or_null("/root/SteamAchievements")
	if steam_node != null and steam_node.has_signal("cloud_saves_synced"):
		steam_node.cloud_saves_synced.connect(func(_cnt: int) -> void: _check_save_state())
	_refresh_main_menu_locale_buttons()
	_check_save_state()
	btn_new_game.grab_focus()
	AudioManager.play_bgm(MAIN_MENU_BGM, 0.7)


func _on_menu_button_mouse_entered(_hovered_btn: Button) -> void:
	# 鼠标悬停任意主菜单按钮时释放旧键盘焦点，避免按钮（尤其是刚关闭设置后的 Settings）粘滞在本该仅悬停显示的亮态。
	_keyboard_nav_active = false
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and focused in [btn_new_game, btn_continue, btn_settings, btn_quit]:
		focused.release_focus()


func _on_locale_changed(_new_locale: String) -> void:
	_refresh_main_menu_locale_buttons()


func _refresh_main_menu_locale_buttons() -> void:
	_refresh_settings_button_text()
	var loc := get_node_or_null("/root/LocalizationManager")
	var is_zh := true if loc == null else bool(loc.call("is_chinese_locale"))
	var mapping := [
		[btn_new_game, "btn_new_game", "new_game", "UI_MENU_NEW_GAME"],
		[btn_continue, "btn_continue", "load", "UI_MENU_LOAD"],
		[btn_quit, "btn_quit", "quit", "UI_MENU_QUIT"],
	]
	for entry in mapping:
		var btn: Button = entry[0]
		var key: String = entry[1]
		var blank_id: String = entry[2]
		var i18n_key: String = entry[3]
		if btn == null:
			continue
		if is_zh:
			_apply_frame_text_button(btn, key)
		else:
			_apply_blank_v5_localized_button(btn, key, blank_id, String(loc.call("t", i18n_key)))


func _bind_focus_styles(btn: Button, normal_style: StyleBox, hover_style: StyleBox) -> void:
	btn.set_meta(&"_focus_style_normal", normal_style)
	btn.set_meta(&"_focus_style_hover", hover_style)
	if not btn.has_meta(&"_focus_styles_bound"):
		btn.set_meta(&"_focus_styles_bound", true)
		btn.focus_entered.connect(func() -> void:
			var sh: Variant = btn.get_meta(&"_focus_style_hover", null)
			if sh is StyleBox:
				btn.add_theme_stylebox_override("normal", sh as StyleBox)
		)
		btn.focus_exited.connect(func() -> void:
			var sn: Variant = btn.get_meta(&"_focus_style_normal", null)
			if sn is StyleBox:
				btn.add_theme_stylebox_override("normal", sn as StyleBox)
		)
	btn.add_theme_stylebox_override("normal", hover_style if btn.has_focus() else normal_style)


func _apply_blank_v5_localized_button(btn: Button, _key: String, blank_id: String, caption: String) -> void:
	var tex_n := _load_tex_path(BTN_FRAME_DIR + "btn_menu_v5_%s_blank_normal.png" % blank_id)
	var tex_h := _load_tex_path(BTN_FRAME_DIR + "btn_menu_v5_%s_blank_hover.png" % blank_id)
	var tex_p := _load_tex_path(BTN_FRAME_DIR + "btn_menu_v5_%s_blank_pressed.png" % blank_id)
	# 所有无字英文 V5 底框统一基于 btn_menu_v5_load 规范坐标生成，严格对齐银雕边框
	var art_region := Rect2(60, 8, 384, 115)
	btn.custom_minimum_size = Vector2(334, roundf(334.0 * art_region.size.y / art_region.size.x))
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.flat = false
	if tex_n != null:
		var sn := StyleBoxTexture.new(); sn.texture = tex_n; sn.region_rect = art_region
		var sh := StyleBoxTexture.new(); sh.texture = tex_h if tex_h != null else tex_n; sh.region_rect = art_region
		var sp := StyleBoxTexture.new(); sp.texture = tex_p if tex_p != null else tex_n; sp.region_rect = art_region
		for s: StyleBoxTexture in [sn, sh, sp]:
			s.content_margin_left = 0; s.content_margin_right = 0
			s.content_margin_top = 0; s.content_margin_bottom = 0
		btn.add_theme_stylebox_override("hover", sh)
		btn.add_theme_stylebox_override("pressed", sp)
		btn.add_theme_stylebox_override("hover_pressed", sp)
		btn.add_theme_stylebox_override("disabled", sn)
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		_bind_focus_styles(btn, sn, sh)
	btn.text = caption
	btn.accessibility_name = caption
	btn.add_theme_font_size_override("font_size", 28)
	btn.add_theme_color_override("font_color", Color("#f2cc70"))
	btn.add_theme_color_override("font_hover_color", Color("#fff6d4"))
	btn.add_theme_color_override("font_pressed_color", Color("#d6ae55"))
	btn.add_theme_color_override("font_hover_pressed_color", Color("#d6ae55"))
	btn.add_theme_color_override("font_focus_color", Color("#fff6d4"))
	btn.add_theme_color_override("font_disabled_color", Color(0.65, 0.65, 0.65, 0.8))
	btn.add_theme_color_override("font_outline_color", Color(0.16, 0.10, 0.04, 0.92))
	btn.add_theme_constant_override("outline_size", 5)


func _style_settings_button(btn: Button) -> void:
	if btn == null:
		return
	var tex_n := _load_tex_path(BTN_FRAME_DIR + "btn_menu_v5_settings_normal.png")
	var tex_h := _load_tex_path(BTN_FRAME_DIR + "btn_menu_v5_settings_hover.png")
	var tex_p := _load_tex_path(BTN_FRAME_DIR + "btn_menu_v5_settings_pressed.png")
	var art_region := Rect2(60, 8, 384, 115)
	btn.custom_minimum_size = Vector2(334, roundf(334.0 * art_region.size.y / art_region.size.x))
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.flat = false
	if tex_n != null:
		var sn := StyleBoxTexture.new(); sn.texture = tex_n; sn.region_rect = art_region
		var sh := StyleBoxTexture.new(); sh.texture = tex_h if tex_h != null else tex_n; sh.region_rect = art_region
		# 银灰底板本身反差较柔和，悬停态叠加冷银提亮以与绿/蓝/红三钮保持同级移上反馈
		sh.modulate_color = Color(1.22, 1.25, 1.30, 1.0)
		var sp := StyleBoxTexture.new(); sp.texture = tex_p if tex_p != null else tex_n; sp.region_rect = art_region
		sp.modulate_color = Color(0.88, 0.90, 0.94, 1.0)
		for s: StyleBoxTexture in [sn, sh, sp]:
			s.content_margin_left = 0; s.content_margin_right = 0
			s.content_margin_top = 0; s.content_margin_bottom = 0
		btn.add_theme_stylebox_override("hover", sh)
		btn.add_theme_stylebox_override("pressed", sp)
		btn.add_theme_stylebox_override("hover_pressed", sp)
		btn.add_theme_stylebox_override("disabled", sn)
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		_bind_focus_styles(btn, sn, sh)
	else:
		_style_button_fallback(btn, "btn_settings")
	btn.add_theme_font_size_override("font_size", 34)
	btn.add_theme_color_override("font_color", Color("#f2cc70"))
	btn.add_theme_color_override("font_hover_color", Color("#fff6d4"))
	btn.add_theme_color_override("font_pressed_color", Color("#d6ae55"))
	btn.add_theme_color_override("font_hover_pressed_color", Color("#d6ae55"))
	btn.add_theme_color_override("font_focus_color", Color("#fff6d4"))
	btn.add_theme_color_override("font_outline_color", Color(0.16, 0.10, 0.04, 0.92))
	btn.add_theme_constant_override("outline_size", 6)
	_refresh_settings_button_text()


func _refresh_settings_button_text() -> void:
	if btn_settings == null:
		return
	var loc := get_node_or_null("/root/LocalizationManager")
	var is_zh := true if loc == null else bool(loc.call("is_chinese_locale"))
	var label := String(loc.call("t", "UI_MENU_SETTINGS")) if loc != null and loc.has_method("t") else "系统设置"
	btn_settings.text = label
	btn_settings.accessibility_name = label
	btn_settings.add_theme_font_size_override("font_size", 34 if is_zh else 28)
	btn_settings.add_theme_color_override("font_color", Color("#f2cc70"))
	btn_settings.add_theme_color_override("font_hover_color", Color("#fff6d4"))
	btn_settings.add_theme_color_override("font_pressed_color", Color("#d6ae55"))
	btn_settings.add_theme_color_override("font_hover_pressed_color", Color("#d6ae55"))
	btn_settings.add_theme_color_override("font_focus_color", Color("#fff6d4"))
	btn_settings.add_theme_color_override("font_outline_color", Color(0.16, 0.10, 0.04, 0.92))
	btn_settings.add_theme_constant_override("outline_size", 6 if is_zh else 5)


func _style_exit_action(button: Button, painting: Texture2D) -> void:
	button.accessibility_name = button.text
	button.text = ""
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var hover := StyleBoxTexture.new()
	hover.texture = painting
	var normal := hover.duplicate() as StyleBoxTexture
	normal.modulate_color = Color(0.84, 0.84, 0.84)
	var pressed := hover.duplicate() as StyleBoxTexture
	pressed.modulate_color = Color(0.68, 0.68, 0.68)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.focus_entered.connect(func() -> void: button.add_theme_stylebox_override("normal", hover))
	button.focus_exited.connect(func() -> void: button.add_theme_stylebox_override("normal", normal))


func _apply_frame_text_button(btn: Button, key: String) -> void:
	"""底框三态做按钮背景 + 文字贴图作为子节点叠加"""
	if btn == null:
		return

	# 优先加载 v5 完整按钮；缺失时回落到底框 + 文字分层方案。
	var uses_embedded_text := false
	var tex_frame_n: Texture2D = null
	var tex_frame_h: Texture2D = null
	var tex_frame_p: Texture2D = null
	var v5_files: Dictionary = V5_BUTTON_MAP.get(key, {})
	if not v5_files.is_empty():
		tex_frame_n = _load_tex_path(BTN_FRAME_DIR + String(v5_files.get("normal", "")))
		if tex_frame_n != null:
			tex_frame_h = _load_tex_path(BTN_FRAME_DIR + String(v5_files.get("hover", "")))
			tex_frame_p = _load_tex_path(BTN_FRAME_DIR + String(v5_files.get("pressed", "")))
			uses_embedded_text = true

	if tex_frame_n == null:
		tex_frame_n = _load_tex_path(BTN_FRAME_DIR + FRAME_NORMAL)
		tex_frame_h = _load_tex_path(BTN_FRAME_DIR + FRAME_HOVER)
		tex_frame_p = _load_tex_path(BTN_FRAME_DIR + FRAME_PRESSED)

	if tex_frame_n == null:
		# 底框不存在，走代码保底样式
		_style_button_fallback(btn, key)
		return

	# Keep each painted silhouette proportional; use its visible bounds for input.
	var art_region: Rect2 = BUTTON_INK[key] if uses_embedded_text else Rect2(Vector2.ZERO, tex_frame_n.get_size())
	var frame_size := tex_frame_n.get_size()
	btn.custom_minimum_size = Vector2(334, roundf(334.0 * art_region.size.y / art_region.size.x))
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	# 必须保持非 flat，否则 Godot 不绘制 normal/hover/pressed 的底框 StyleBox。
	btn.flat = false
	btn.text = ""

	# 底框三态 StyleBoxTexture
	var style_normal: StyleBoxTexture = StyleBoxTexture.new()
	style_normal.texture = tex_frame_n
	style_normal.content_margin_left = 0
	style_normal.content_margin_right = 0
	style_normal.content_margin_top = 0
	style_normal.content_margin_bottom = 0

	var style_hover: StyleBoxTexture = StyleBoxTexture.new()
	style_hover.texture = tex_frame_h if tex_frame_h else tex_frame_n
	style_hover.content_margin_left = 0
	style_hover.content_margin_right = 0
	style_hover.content_margin_top = 0
	style_hover.content_margin_bottom = 0

	var style_pressed: StyleBoxTexture = StyleBoxTexture.new()
	style_pressed.texture = tex_frame_p if tex_frame_p else tex_frame_n
	style_pressed.content_margin_left = 0
	style_pressed.content_margin_right = 0
	style_pressed.content_margin_top = 0
	style_pressed.content_margin_bottom = 0

	for style: StyleBoxTexture in [style_normal, style_hover, style_pressed]:
		style.region_rect = art_region
	btn.add_theme_stylebox_override("hover", style_hover)
	btn.add_theme_stylebox_override("pressed", style_pressed)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_bind_focus_styles(btn, style_normal, style_hover)
	btn.add_theme_stylebox_override("disabled", style_normal)

	# 隐藏原生文字
	btn.add_theme_font_size_override("font_size", 1)
	btn.add_theme_color_override("font_color", Color(0, 0, 0, 0))
	btn.add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
	btn.add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))
	btn.add_theme_color_override("font_disabled_color", Color(0, 0, 0, 0))
	btn.add_theme_color_override("font_focus_color", Color(0, 0, 0, 0))
	btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
	btn.add_theme_constant_override("outline_size", 0)

	if uses_embedded_text:
		print("[MainMenu] V5 button OK: %s (%dx%d)" % [key, int(frame_size.x), int(frame_size.y)])
		return

	# 叠加文字贴图（独立 TextureRect 子节点）
	var text_file: String = TEXT_MAP.get(key, "")
	if text_file != "":
		var tex_text := _load_tex_path(BTN_TEXT_DIR + text_file)
		if tex_text != null:
			var text_rect: TextureRect = TextureRect.new()
			text_rect.texture = tex_text
			text_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			text_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			text_rect.anchors_preset = Control.PRESET_FULL_RECT
			text_rect.anchor_left = 0.0
			text_rect.anchor_top = 0.0
			text_rect.anchor_right = 1.0
			text_rect.anchor_bottom = 1.0
			text_rect.offset_left = 0.0
			text_rect.offset_top = 0.0
			text_rect.offset_right = 0.0
			text_rect.offset_bottom = 0.0
			btn.add_child(text_rect)
			_text_rects[key] = text_rect
			print("[MainMenu] Frame+Text button OK: %s (%dx%d)" % [key, int(frame_size.x), int(frame_size.y)])
		else:
			print("[MainMenu] Frame OK but text missing: %s" % key)
	else:
		print("[MainMenu] Frame OK, no text mapping for: %s" % key)


func _load_tex_path(path: String) -> Texture2D:
	"""安全加载贴图（按完整路径）"""
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			return res
	return null


func _style_button_fallback(btn: Button, key: String) -> void:
	"""贴图缺失时的代码保底样式"""
	var labels := {"btn_new_game": "新游戏", "btn_continue": "读取存档", "btn_quit": "离开"}
	btn.text = labels.get(key, key)
	btn.visible = true
	btn.custom_minimum_size = Vector2(400, 64)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var style_normal: StyleBoxFlat = StyleBoxFlat.new()
	style_normal.bg_color = Color(0.1, 0.13, 0.18, 0.95)
	style_normal.border_color = Color(0.4, 0.5, 0.6, 1.0)
	style_normal.set_border_width_all(2)
	style_normal.set_corner_radius_all(4)
	style_normal.content_margin_left = 20
	style_normal.content_margin_right = 20
	style_normal.content_margin_top = 12
	style_normal.content_margin_bottom = 12

	var style_hover: StyleBoxFlat = StyleBoxFlat.new()
	style_hover.bg_color = Color(0.13, 0.18, 0.25, 0.98)
	style_hover.border_color = Color(0.3, 0.75, 0.85, 1.0)
	style_hover.set_border_width_all(2)
	style_hover.set_corner_radius_all(4)
	style_hover.content_margin_left = 20
	style_hover.content_margin_right = 20
	style_hover.content_margin_top = 12
	style_hover.content_margin_bottom = 12

	btn.add_theme_stylebox_override("normal", style_normal)
	btn.add_theme_stylebox_override("hover", style_hover)
	btn.add_theme_stylebox_override("pressed", style_normal)
	btn.add_theme_stylebox_override("focus", style_hover)

	btn.add_theme_color_override("font_color", Color(0.85, 0.88, 0.92, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	btn.add_theme_font_size_override("font_size", 26)


func _check_save_state() -> void:
	var sm: Node = get_node_or_null("/root/SaveManager")
	if sm == null:
		print("[MainMenu] SaveManager not found, skip save check")
		_disable_continue_button()
		return
	var has_save := false
	for slot in range(SaveManager.SLOT_COUNT):
		if SaveManager.has_save(slot):
			has_save = true
			break
	if not has_save:
		_disable_continue_button()
	elif btn_continue != null:
		btn_continue.disabled = false
		btn_continue.modulate = Color.WHITE


func _disable_continue_button() -> void:
	"""禁用读取存档按钮（底框+文字一起灰化）"""
	if btn_continue == null:
		return
	btn_continue.disabled = true
	btn_continue.modulate = Color(0.58, 0.60, 0.64, 0.94)
	# 文字贴图也一起灰化（跟随按钮 modulate 自动生效，因为是子节点）


func _on_new_game() -> void:
	if _starting_new_game:
		return
	print("[MainMenu] New Game pressed")
	# Keep the remote-pack owner in charge of download progress on Web.
	if not ContentPackManager.is_scene_ready(NEW_GAME_FIELD):
		_start_new_game()
		return
	_starting_new_game = true
	btn_new_game.disabled = true
	if DisplayServer.get_name() != "headless" and not bool(get_tree().get_meta("skip_opening_intro", false)):
		_opening_intro = OPENING_INTRO_SCRIPT.new() as CanvasLayer
		add_child(_opening_intro)
		await _opening_intro.finished
		if is_instance_valid(_opening_intro):
			_opening_intro.queue_free()
			_opening_intro = null
		if not is_inside_tree():
			return
	_begin_new_game_load()


func _begin_new_game_load() -> void:
	var token := LoadingManager.begin_field_preparation("进入林西村")
	if token == 0:
		_starting_new_game = false
		btn_new_game.disabled = false
		return
	# The first loading frame must reach the screen before the native route check.
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	await get_tree().process_frame
	if _start_new_game():
		LoadingManager.finish_field_preparation(token)
		return
	await LoadingManager.finish_field_preparation(token)
	_starting_new_game = false
	btn_new_game.disabled = false
	LoadingManager.show_external_failure("林西村地图未能通过加载检查，请重试。", _begin_new_game_load)


func _start_new_game() -> bool:
	SaveManager.reset_play_time()
	if get_node_or_null("/root/GameState") != null:
		GameState.reset_for_new_game()
	if get_node_or_null("/root/Inventory") != null:
		Inventory.reset_for_new_game()
	if get_node_or_null("/root/QuestManager") != null:
		QuestManager.reset_for_new_game()
		BountyManager.reset_for_new_game()
	if get_node_or_null("/root/InvestigationState") != null:
		InvestigationState.reset_for_new_game()
	if get_node_or_null("/root/WeatherManager") != null:
		WeatherManager.reset_for_new_game()
	if get_node_or_null("/root/SceneRouter") != null:
		SceneRouter.reset_for_new_game()
		if SceneRouter.go_field_smart(NEW_GAME_FIELD, WAKEUP_FOOT, "dialog:ch1_opening_find_master"):
			QuestManager.accept(&"q_ch1_main_find_master")
			return true
	return false


func _on_continue() -> void:
	if is_instance_valid(_load_panel):
		return
	print("[MainMenu] Continue pressed")
	var sm: Node = get_node_or_null("/root/SaveManager")
	if sm == null:
		return
	# 检查是否有任何存档
	var has_any := false
	for z in range(SaveManager.SLOT_COUNT):
		if SaveManager.has_save(z):
			has_any = true
			break
	if not has_any:
		return
	# 使用 save_slot_panel 做加载选择
	var packed := load(SAVE_SLOT_PANEL_SCENE) as PackedScene
	if packed == null:
		return
	_load_panel = packed.instantiate() as SaveSlotPanel
	_load_panel.closed.connect(_close_load_panel)
	%Home.hide()
	add_child(_load_panel)
	_load_panel.open(SaveSlotPanel.Mode.LOAD)


func _close_load_panel() -> void:
	_load_panel.queue_free()
	_load_panel = null
	%Home.show()
	if _keyboard_nav_active:
		btn_continue.grab_focus()


func _on_settings() -> void:
	if _starting_new_game or exit_overlay.visible or is_instance_valid(_load_panel) or is_instance_valid(_settings_panel):
		return
	if not _keyboard_nav_active:
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null:
			focused.release_focus()
	_settings_panel = SETTINGS_PANEL_SCRIPT.new()
	_settings_panel.closed.connect(_close_settings)
	button_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	add_child(_settings_panel)


func _close_settings() -> void:
	if is_instance_valid(_settings_panel):
		_settings_panel.queue_free()
		_settings_panel = null
	button_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if _keyboard_nav_active:
		btn_settings.grab_focus()
	else:
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null:
			focused.release_focus()


func _on_quit() -> void:
	if _starting_new_game or exit_overlay.visible or is_instance_valid(_load_panel) or is_instance_valid(_settings_panel):
		return
	button_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	exit_overlay.show()
	exit_cancel.grab_focus()


func _close_exit() -> void:
	exit_overlay.hide()
	button_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if _keyboard_nav_active:
		btn_quit.grab_focus()


func _input(event: InputEvent) -> void:
	if is_instance_valid(_opening_intro):
		return
	if event is InputEventKey and event.pressed:
		if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev"):
			_keyboard_nav_active = true
			if not exit_overlay.visible and not is_instance_valid(_load_panel) and not is_instance_valid(_settings_panel):
				var focused := get_viewport().gui_get_focus_owner()
				if focused == null or focused not in [btn_new_game, btn_continue, btn_settings, btn_quit]:
					btn_new_game.grab_focus()
					get_viewport().set_input_as_handled()
					return
	if not event.is_action_pressed("ui_cancel"):
		return
	if is_instance_valid(_settings_panel):
		_close_settings()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_load_panel):
		if not _load_panel.has_pending_confirmation():
			_load_panel.close()
			get_viewport().set_input_as_handled()
		return
	if exit_overlay.visible:
		_close_exit()
	else:
		_on_quit()
	get_viewport().set_input_as_handled()
