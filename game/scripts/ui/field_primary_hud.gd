class_name FieldPrimaryHud
extends Control
## 一级 HUD 场景脚本。

signal inventory_pressed
signal equipment_pressed
signal skill_pressed
signal quest_pressed
signal system_pressed

# -- 角色面板 --
@onready var _player_panel: Control = $PlayerInfoPanel
@onready var _name_label: Label = $PlayerInfoPanel/NameLabel
@onready var _level_label: Label = $PlayerInfoPanel/LevelLabel
@onready var _gold_label: Label = $PlayerInfoPanel/GoldLabel
@onready var _hp_clip: Control = $PlayerInfoPanel/HpClip
@onready var _hp_fill: TextureRect = $PlayerInfoPanel/HpClip/HpFill
@onready var _hp_text: Label = $PlayerInfoPanel/HpText
@onready var _mp_clip: Control = $PlayerInfoPanel/MpClip
@onready var _mp_fill: TextureRect = $PlayerInfoPanel/MpClip/MpFill
@onready var _mp_text: Label = $PlayerInfoPanel/MpText

# -- 场景名牌 --
@onready var _map_panel: Control = $MapInfoPanel
@onready var _scene_label: Label = $MapInfoPanel/SceneLabel
@onready var _region_label: Label = get_node_or_null("MapInfoPanel/RegionLabel") as Label

# -- 任务追踪 --
@onready var _quest_summary: RichTextLabel = $QuestSummaryPanel/QuestSummary
@onready var _quest_panel: PanelContainer = $QuestSummaryPanel
var _quest_backplate: StyleBoxFlat = null
var _quest_backplate_hovered: bool = false
var _quest_backplate_pinned: bool = false
const QUEST_BACKPLATE_OPACITY := 0.38

# -- 系统按钮 --
@onready var _btn_inventory: TextureButton = $BtnInventory
@onready var _btn_equipment: TextureButton = $BtnEquipment
@onready var _btn_skill: TextureButton = $BtnSkill
@onready var _btn_quest: TextureButton = $BtnQuest
@onready var _btn_system: TextureButton = $BtnSystem

var _hp_bar_width := 160.0
var _mp_bar_width := 160.0
var _exp_bar_width := 152.0

# 右侧菜单 — 所有按钮一起滑动
var _right_menu_visible: bool = false
var _right_menu_was_visible: bool = false
var _menu_tween: Tween = null
const BTN_OFFSCREEN_X := 1950.0
const BTN_ONSCREEN_X := 1670.0
const MOBILE_JOYSTICK_SCRIPT := preload("res://scripts/ui/mobile_virtual_joystick.gd")
const MOBILE_ICONS := preload("res://scripts/ui/mobile_wuxia_icons.gd")
var _mobile_menu_btn: Button = null
var _mobile_menu_icon: Control = null
var _mobile_joystick: Control = null
var _base_quest_pos := Vector2.ZERO
var _base_map_right_inset := 129.0
var _base_map_top := 35.0
var _base_recorded := false

var _cached_player: CharacterStats = null
var _cached_gold: int = 0
var _cached_scene_name: String = ""
var _cached_region_name: String = ""
var _cached_main_title: String = ""
var _cached_main_desc: String = ""
var _cached_side_title: String = ""
var _cached_side_desc: String = ""


func _tr(text: String) -> String:
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_method("t_compound"):
		return String(loc.call("t_compound", text))
	if loc != null and loc.has_method("t"):
		return String(loc.call("t", text))
	return text


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_equipment.tooltip_text = _tr("角色与行囊") if PlatformBridge.is_mobile_runtime() else _tr("角色与行囊（C）")
	_connect_signals()
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_signal("locale_changed"):
		loc.locale_changed.connect(_on_locale_changed)

	_setup_quest_tracker_style()

	if is_instance_valid(_hp_clip):
		_hp_bar_width = _hp_clip.size.x
	if is_instance_valid(_mp_clip):
		_mp_bar_width = _mp_clip.size.x

	# 记录原始基准位置，按视口宽度与刘海安全区自适应排布（桌面 1920x1080 零偏移）
	_base_quest_pos = _quest_panel.position if is_instance_valid(_quest_panel) else Vector2(-44.0, 70.0)
	_base_map_top = _map_panel.position.y if is_instance_valid(_map_panel) else 35.0
	_base_recorded = true
	if PlatformBridge.is_mobile_runtime():
		_install_mobile_menu_button()
		_install_mobile_virtual_joystick()
	get_viewport().size_changed.connect(_apply_responsive_layout)
	if PlatformBridge.has_signal("safe_area_changed"):
		PlatformBridge.safe_area_changed.connect(func(_rect: Rect2i) -> void: _apply_responsive_layout())

	# 右侧菜单默认藏在屏幕外
	_set_all_btn_x(_get_btn_offscreen_x())
	_apply_responsive_layout.call_deferred()


func _connect_signals() -> void:
	_btn_inventory.pressed.connect(func() -> void: inventory_pressed.emit())
	_btn_equipment.pressed.connect(func() -> void: equipment_pressed.emit())
	_btn_skill.pressed.connect(func() -> void: skill_pressed.emit())
	_btn_quest.pressed.connect(func() -> void: quest_pressed.emit())
	_btn_system.pressed.connect(func() -> void: system_pressed.emit())


# ── 右侧菜单 ──

func _all_btns() -> Array[TextureButton]:
	# All utility controls, including the system menu, share one hidden-to-open
	# slide group. Esc reveals this group; clicking the system control opens the
	# formal system panel.
	return [_btn_inventory, _btn_equipment, _btn_skill, _btn_quest, _btn_system]


func _set_all_btn_x(x: float) -> void:
	for btn in _all_btns():
		if is_instance_valid(btn):
			btn.position.x = x


func is_right_menu_visible() -> bool:
	return _right_menu_visible


func toggle_right_menu() -> void:
	if _right_menu_visible:
		slide_right_menu_out()
	else:
		slide_right_menu_in()


func _get_safe_margins() -> Vector4:
	var pb := get_node_or_null("/root/PlatformBridge")
	if pb != null and pb.has_method("get_safe_margins"):
		return pb.call("get_safe_margins")
	return Vector4.ZERO


func _get_btn_offscreen_x() -> float:
	var vw := get_viewport_rect().size.x
	if vw <= 0.0:
		return BTN_OFFSCREEN_X
	return vw - position.x + 40.0


func _get_btn_onscreen_x() -> float:
	var vw := get_viewport_rect().size.x
	if vw <= 0.0:
		return BTN_ONSCREEN_X
	var safe := _get_safe_margins()
	var delta_w := vw - 1920.0
	return BTN_ONSCREEN_X + delta_w - safe.z


func _apply_responsive_layout() -> void:
	if not _base_recorded or not is_inside_tree():
		return
	var vw := get_viewport_rect().size.x
	var vh := get_viewport_rect().size.y
	if vw <= 0.0 or vh <= 0.0:
		return
	var safe := _get_safe_margins()
	var delta_w := vw - 1920.0
	# 左上角角色卡与任务追踪避让左侧刘海/挖孔
	if is_instance_valid(_player_panel) and _player_panel.has_node("StatusCard"):
		_player_panel.position = Vector2(14.0 + safe.x, 14.0 + safe.y) - position
	if is_instance_valid(_quest_panel):
		_quest_panel.position = Vector2(_base_quest_pos.x + safe.x, _base_quest_pos.y + safe.y)
	# 右上角场景名牌紧贴右边缘并避让右侧刘海/挖孔
	if is_instance_valid(_map_panel):
		_map_panel.position = Vector2(1271.0 + delta_w - safe.z, _base_map_top + safe.y)
	# 右侧滑动菜单位置同步
	if _menu_tween == null or not _menu_tween.is_valid():
		_set_all_btn_x(_get_btn_onscreen_x() if _right_menu_visible else _get_btn_offscreen_x())
	# 移动端右下角纯图标圆形菜单按钮
	if is_instance_valid(_mobile_menu_btn):
		var bw := _mobile_menu_btn.size.x
		var bh := _mobile_menu_btn.size.y
		_mobile_menu_btn.position = Vector2(vw - safe.z - bw - 26.0, vh - safe.w - bh - 34.0) - position
	if is_instance_valid(_mobile_joystick) and _mobile_joystick.has_method("_update_layout"):
		_mobile_joystick.call("_update_layout")


func _install_mobile_menu_button() -> void:
	if is_instance_valid(_mobile_menu_btn):
		return
	var btn := Button.new()
	btn.name = "MobileMenuButton"
	btn.text = ""
	btn.custom_minimum_size = Vector2(82.0, 82.0)
	btn.size = Vector2(82.0, 82.0)
	btn.focus_mode = Control.FOCUS_NONE
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.055, 0.105, 0.125, 0.88)
	normal.border_color = Color("#cfa96a")
	normal.set_border_width_all(3)
	normal.set_corner_radius_all(41)
	normal.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	normal.shadow_size = 6
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.20, 0.16, 0.095, 0.96)
	pressed.border_color = Color("#fae09f")
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", normal)
	btn.add_theme_stylebox_override("pressed", pressed)

	var inner_ring := Panel.new()
	inner_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_ring.position = Vector2(7.0, 7.0)
	inner_ring.size = Vector2(68.0, 68.0)
	var ring_style := StyleBoxFlat.new()
	ring_style.bg_color = Color(0, 0, 0, 0)
	ring_style.border_color = Color(0.84, 0.70, 0.45, 0.34)
	ring_style.set_border_width_all(1)
	ring_style.set_corner_radius_all(34)
	inner_ring.add_theme_stylebox_override("panel", ring_style)
	btn.add_child(inner_ring)

	var icon := MOBILE_ICONS.make_icon_control(&"menu", Vector2(44.0, 44.0))
	icon.position = Vector2(19.0, 19.0)
	btn.add_child(icon)
	_mobile_menu_icon = icon

	btn.pressed.connect(toggle_right_menu)
	add_child(btn)
	_mobile_menu_btn = btn


func _install_mobile_virtual_joystick() -> void:
	if is_instance_valid(_mobile_joystick):
		return
	var joy := MOBILE_JOYSTICK_SCRIPT.new() as Control
	if joy == null:
		return
	add_child(joy)
	# 放在菜单按钮之前，确保菜单按钮层级始终在最前
	if is_instance_valid(_mobile_menu_btn):
		move_child(joy, _mobile_menu_btn.get_index())
	_mobile_joystick = joy


func slide_right_menu_in() -> void:
	_right_menu_visible = true
	_tween_menu_to(_get_btn_onscreen_x())
	if is_instance_valid(_mobile_menu_icon):
		MOBILE_ICONS.set_icon_kind(_mobile_menu_icon, &"menu_close")


func slide_right_menu_out() -> void:
	_right_menu_visible = false
	_tween_menu_to(_get_btn_offscreen_x())
	if is_instance_valid(_mobile_menu_icon):
		MOBILE_ICONS.set_icon_kind(_mobile_menu_icon, &"menu")


func hide_right_menu_now() -> void:
	_right_menu_was_visible = _right_menu_visible
	_right_menu_visible = false
	if _menu_tween != null and _menu_tween.is_valid():
		_menu_tween.kill()
	_set_all_btn_x(_get_btn_offscreen_x())
	if is_instance_valid(_mobile_menu_icon):
		MOBILE_ICONS.set_icon_kind(_mobile_menu_icon, &"menu")


func restore_right_menu() -> void:
	if _right_menu_was_visible:
		slide_right_menu_in()
	_right_menu_was_visible = false


func _tween_menu_to(target_x: float) -> void:
	if _menu_tween != null and _menu_tween.is_valid():
		_menu_tween.kill()
	_menu_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_menu_tween.set_parallel(true)
	for btn in _all_btns():
		if is_instance_valid(btn):
			_menu_tween.tween_property(btn, "position:x", target_x, 0.22)


# ── 系统UI切换时隐藏/恢复主HUD ──

func hide_for_system_ui() -> void:
	_player_panel.visible = false
	_map_panel.visible = false
	_quest_panel.visible = false
	if is_instance_valid(_mobile_menu_btn):
		_mobile_menu_btn.visible = false
	_quest_backplate_hovered = false
	_update_quest_backplate()
	hide_right_menu_now()


func show_after_system_ui() -> void:
	_player_panel.visible = true
	_map_panel.visible = true
	_quest_panel.visible = true
	if is_instance_valid(_mobile_menu_btn):
		_mobile_menu_btn.visible = true
	_apply_responsive_layout.call_deferred()
	_sync_quest_backplate_bounds.call_deferred()
	restore_right_menu()


# ── 公开接口 ──

func _on_locale_changed(_new_locale: String) -> void:
	_btn_equipment.tooltip_text = _tr("角色与行囊") if PlatformBridge.is_mobile_runtime() else _tr("角色与行囊（C）")
	if is_instance_valid(_mobile_menu_icon):
		MOBILE_ICONS.set_icon_kind(_mobile_menu_icon, &"menu_close" if _right_menu_visible else &"menu")
	if _cached_player != null:
		set_player_stats(_cached_player, _cached_gold)
	if not _cached_scene_name.is_empty():
		set_scene_info(_cached_scene_name, _cached_region_name)
	set_quest_tracker(_cached_main_title, _cached_main_desc, _cached_side_title, _cached_side_desc)


func set_player_stats(player: CharacterStats, gold: int) -> void:
	if player == null:
		return
	_cached_player = player
	_cached_gold = gold
	if _name_label != null:
		_name_label.text = _tr(player.display_name)
	if _level_label != null:
		_level_label.text = "%d" % player.level

	var hp_ratio := clampf(float(player.hp) / max(player.max_hp, 1), 0.0, 1.0)
	var mp_ratio := clampf(float(player.mp) / max(player.max_mp, 1), 0.0, 1.0)

	if is_instance_valid(_hp_clip):
		_hp_clip.size.x = _hp_bar_width * hp_ratio
	if is_instance_valid(_mp_clip):
		_mp_clip.size.x = _mp_bar_width * mp_ratio

	if _hp_text != null:
		_hp_text.text = "%d / %d" % [player.hp, player.max_hp]
	if _mp_text != null:
		_mp_text.text = "%d / %d" % [player.mp, player.max_mp]
	var exp_need: int = maxi(1, player.exp_required_for_next_level())
	var exp_ratio := clampf(float(player.exp) / float(exp_need), 0.0, 1.0)
	var exp_clip := _player_panel.get_node_or_null("ExpClip") as Control if is_instance_valid(_player_panel) else null
	if is_instance_valid(exp_clip):
		exp_clip.size.x = _exp_bar_width * exp_ratio
	var exp_text := _player_panel.get_node_or_null("ExpText") as Label if is_instance_valid(_player_panel) else null
	if is_instance_valid(exp_text):
		exp_text.text = "%d / %d" % [player.exp, exp_need]
	if _gold_label != null:
		var loc := get_node_or_null("/root/LocalizationManager")
		var is_zh := true if loc == null else bool(loc.call("is_chinese_locale"))
		_gold_label.text = ("金 %d · 声望 %d" if is_zh else "Gold %d · Rep %d") % [gold, GameState.reputation]


func set_scene_info(scene_name: String, region_name: String = "第一章 · 林西村") -> void:
	_cached_scene_name = scene_name
	_cached_region_name = region_name
	if _scene_label != null:
		var shown := "%s" % _tr(scene_name)
		_scene_label.text = shown
		_scene_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var loc := get_node_or_null("/root/LocalizationManager")
		var is_zh := true if loc == null else bool(loc.call("is_chinese_locale"))
		var map_art := get_node_or_null("MapInfoPanel/MapPanelArt") as TextureRect
		if is_zh:
			_scene_label.remove_theme_font_size_override("font_size")
			_scene_label.remove_theme_stylebox_override("normal")
			_scene_label.offset_left = 387.0
			_scene_label.offset_right = 510.0
			_scene_label.clip_text = false
			if map_art != null:
				map_art.visible = true
				map_art.offset_left = 169.0
				map_art.offset_right = 691.0
				map_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		else:
			var font_sz := 13 if shown.length() > 28 else 14
			_scene_label.add_theme_font_size_override("font_size", font_sz)
			var f := _scene_label.get_theme_font("font")
			var text_w := f.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz).x if f != null else float(shown.length() * 8)
			var target_w := clampf(text_w + 34.0, 170.0, 360.0)
			# 英文长场景名使用自适应玄青描金底牌贴右显示，完整无截断且底牌与文字严格居中对齐
			var right_edge := 518.0
			_scene_label.offset_right = right_edge
			_scene_label.offset_left = right_edge - target_w
			_scene_label.offset_top = -103.0
			_scene_label.offset_bottom = -71.0
			_scene_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_scene_label.clip_text = true
			_scene_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			var pill := StyleBoxFlat.new()
			pill.bg_color = Color(0.04, 0.11, 0.14, 0.86)
			pill.border_color = Color(0.62, 0.72, 0.72, 0.85)
			pill.set_border_width_all(1)
			pill.set_corner_radius_all(6)
			pill.content_margin_left = 12.0
			pill.content_margin_right = 12.0
			_scene_label.add_theme_stylebox_override("normal", pill)
			if map_art != null:
				map_art.visible = false
	if _region_label != null:
		_region_label.text = _tr(region_name)


func set_quest_tracker(main_title: String, main_desc: String, side_title: String, side_desc: String) -> void:
	_cached_main_title = main_title
	_cached_main_desc = main_desc
	_cached_side_title = side_title
	_cached_side_desc = side_desc
	if _quest_summary == null:
		return
	var lbl_main := _tr("当前主线")
	var lbl_no_main := _tr("暂无进行中的主线任务")
	var lbl_loc := _tr("目标地点：")
	var lbl_side := _tr("追踪支线")
	var lbl_no_side := _tr("未追踪支线（点击菜单选择）") if PlatformBridge.is_mobile_runtime() else _tr("未追踪支线（按 J 选择）")
	var main_block := "[color=#e0b064][font_size=18]%s[/font_size][/color]\n[color=#b9c4c3]%s[/color]" % [lbl_main, lbl_no_main]
	if not main_title.is_empty():
		main_block = "[color=#e0b064][font_size=18]%s[/font_size][/color]\n[color=#e1e7e4]%s[/color]" % [lbl_main, _tr(main_title)]
		if not main_desc.is_empty():
			main_block += "\n[color=#c7d0ce]%s%s[/color]" % [lbl_loc, _tr(main_desc)]
	var side_block := "[color=#78bdbe][font_size=18]%s[/font_size][/color]\n[color=#b9c4c3]%s[/color]" % [lbl_side, lbl_no_side]
	if not side_title.is_empty():
		var side_prefix := ""
		var tracked_q := QuestManager.get_tracked_side_quest()
		if tracked_q != null and tracked_q.is_high_difficulty:
			side_prefix = "[img=14x18]res://art/ui/quest/icon_high_diff_pennant.png[/img] "
		side_block = "[color=#78bdbe][font_size=18]%s[/font_size][/color]\n%s[color=#e1e7e4]%s[/color]" % [lbl_side, side_prefix, _tr(side_title)]
		if not side_desc.is_empty():
			side_block += "\n[color=#c7d0ce]%s%s[/color]" % [lbl_loc, _tr(side_desc)]
	_quest_summary.text = "%s\n\n%s" % [main_block, side_block]
	_sync_quest_backplate_bounds.call_deferred()


func set_quest_summary(title: String, desc: String, _progress: String = "") -> void:
	set_quest_tracker(title, desc, "", "")


func _setup_quest_tracker_style() -> void:
	if not is_instance_valid(_quest_panel) or not is_instance_valid(_quest_summary):
		return
	_quest_backplate = StyleBoxFlat.new()
	_quest_backplate.bg_color = Color(0.025, 0.04, 0.05, QUEST_BACKPLATE_OPACITY)
	_quest_backplate.set_corner_radius_all(6)
	_quest_backplate.content_margin_left = 18.0
	_quest_backplate.content_margin_right = 18.0
	_quest_backplate.content_margin_top = 15.0
	_quest_backplate.content_margin_bottom = 15.0
	_quest_panel.add_theme_stylebox_override("panel", _quest_backplate)
	_quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_summary.fit_content = true
	_quest_summary.resized.connect(_sync_quest_backplate_bounds)
	_sync_quest_backplate_bounds.call_deferred()


func _sync_quest_backplate_bounds() -> void:
	if not is_instance_valid(_quest_panel) or not is_instance_valid(_quest_summary):
		return
	# The real wrapped text determines height; the original width/layout stay.
	var height: float = maxf(1.0, float(_quest_summary.get_content_height())) + 30.0
	if not is_equal_approx(_quest_panel.size.y, height):
		_quest_panel.size.y = height
	_quest_backplate_hovered = _quest_panel.is_visible_in_tree() and _quest_panel.get_global_rect().has_point(get_global_mouse_position())
	_update_quest_backplate()


func _update_quest_backplate() -> void:
	if _quest_backplate != null:
		_quest_backplate.bg_color.a = 0.62 if _quest_backplate_hovered or _quest_backplate_pinned else QUEST_BACKPLATE_OPACITY


func _input(event: InputEvent) -> void:
	# Observe pointer movement without changing GUI mouse filters. Only the
	# explicit local left press is handled, so it cannot also click the map.
	if not is_instance_valid(_quest_panel) or not _quest_panel.is_visible_in_tree() or DialogPlayer.is_playing():
		return
	if event is InputEventMouseMotion:
		_quest_backplate_hovered = _quest_panel.get_global_rect().has_point(event.position)
		_update_quest_backplate()
	elif event is InputEventMouseButton and event.device >= 0 and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not _quest_panel.get_global_rect().has_point(event.position):
			return
		_quest_backplate_pinned = not _quest_backplate_pinned
		_quest_backplate_hovered = true
		_update_quest_backplate()
		get_viewport().set_input_as_handled()


func set_hint_text(text: String) -> void:
	pass


func set_hint_visible(value: bool) -> void:
	pass
