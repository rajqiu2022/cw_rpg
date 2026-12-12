extends CanvasLayer
## 双语「江湖词典（Wuxia Glossary）」浮层与渐进式新手引导。
##
## - 按 H 键或手柄 Select/Back 键随时呼出/关闭，内置中/英文实时切换按钮
## - 自动监听首次战斗、首次心法、首次破境等关键节点，弹出一次性轻量化引导提示

const GLOSSARY_ENTRIES := [
	["GLOSS_EXTERNAL_TITLE", "GLOSS_EXTERNAL_DESC"],
	["GLOSS_INTERNAL_TITLE", "GLOSS_INTERNAL_DESC"],
	["GLOSS_NEIGONG_TITLE", "GLOSS_NEIGONG_DESC"],
	["GLOSS_MERIDIAN_TITLE", "GLOSS_MERIDIAN_DESC"],
	["GLOSS_GUARD_TITLE", "GLOSS_GUARD_DESC"],
	["GLOSS_BREAKTHROUGH_TITLE", "GLOSS_BREAKTHROUGH_DESC"],
	["GLOSS_ARMOR_BREAK_TITLE", "GLOSS_ARMOR_BREAK_DESC"],
	["GLOSS_SECT_REP_TITLE", "GLOSS_SECT_REP_DESC"],
]

var _root: Control
var _title_label: Label
var _lang_btn: Button
var _close_btn: Button
var _list_box: VBoxContainer
var _opened_paused_tree := false


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_root.visible = false

	var nav := get_node_or_null("/root/GamepadNavigator")
	if nav != null and nav.has_signal("glossary_toggle_requested"):
		nav.glossary_toggle_requested.connect(toggle_glossary)
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_signal("locale_changed"):
		loc.locale_changed.connect(func(_l: String) -> void: _refresh_texts())
	if has_node("/root/EventBus"):
		if EventBus.has_signal("battle_started"):
			EventBus.battle_started.connect(_on_first_battle_hint)
		if EventBus.has_signal("internal_art_equipped"):
			EventBus.internal_art_equipped.connect(_on_first_internal_art_hint)


func _tr_text(key: String) -> String:
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_method("t"):
		return String(loc.call("t", key))
	return TranslationServer.translate(key)


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.035, 0.045, 0.72)
	_root.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(920, 680)
	panel.offset_left = -460
	panel.offset_right = 460
	panel.offset_top = -340
	panel.offset_bottom = 340
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.11, 0.13, 0.96)
	style.border_color = Color(0.76, 0.65, 0.42, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	_root.add_child(panel)
	preload("res://scripts/ui/lacquer_ui.gd").fit_mobile_modal(panel, 0.90, 0.92, 1.55)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)

	_title_label = Label.new()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 26)
	_title_label.add_theme_color_override("font_color", Color("#eed8a1"))
	header.add_child(_title_label)

	_lang_btn = Button.new()
	_lang_btn.custom_minimum_size = Vector2(140, 36)
	_lang_btn.pressed.connect(_on_toggle_language)
	header.add_child(_lang_btn)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(96, 36)
	_close_btn.pressed.connect(close_glossary)
	header.add_child(_close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 12)
	scroll.add_child(_list_box)

	_refresh_texts()


func _refresh_texts() -> void:
	if _title_label == null:
		return
	var is_zh := TranslationServer.get_locale().begins_with("zh")
	_title_label.text = _tr_text("UI_MENU_GLOSSARY") + ("  [H]" if is_zh else "  [H / Select]")
	_lang_btn.text = "Switch: English" if is_zh else "切换：简体中文"
	_close_btn.text = _tr_text("UI_BTN_CLOSE")

	for child in _list_box.get_children():
		child.queue_free()

	for pair in GLOSSARY_ENTRIES:
		var card := PanelContainer.new()
		var cstyle := StyleBoxFlat.new()
		cstyle.bg_color = Color(0.12, 0.16, 0.18, 0.90)
		cstyle.border_color = Color(0.45, 0.42, 0.34, 0.65)
		cstyle.set_border_width_all(1)
		cstyle.set_corner_radius_all(6)
		cstyle.set_content_margin_all(14)
		card.add_theme_stylebox_override("panel", cstyle)
		_list_box.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)

		var t_lbl := Label.new()
		t_lbl.text = _tr_text(pair[0])
		t_lbl.add_theme_font_size_override("font_size", 19)
		t_lbl.add_theme_color_override("font_color", Color("#efd39a"))
		cv.add_child(t_lbl)

		var d_lbl := Label.new()
		d_lbl.text = _tr_text(pair[1])
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.add_theme_font_size_override("font_size", 15)
		d_lbl.add_theme_color_override("font_color", Color("#d3e0dc"))
		cv.add_child(d_lbl)


func toggle_glossary() -> void:
	if _root.visible:
		close_glossary()
	else:
		open_glossary()


func open_glossary() -> void:
	_refresh_texts()
	_root.visible = true
	if not get_tree().paused:
		get_tree().paused = true
		_opened_paused_tree = true
	_close_btn.grab_focus()


func close_glossary() -> void:
	_root.visible = false
	if _opened_paused_tree:
		get_tree().paused = false
		_opened_paused_tree = false


func _on_toggle_language() -> void:
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_method("set_locale"):
		var next := "en" if TranslationServer.get_locale().begins_with("zh") else "zh_CN"
		loc.call("set_locale", next, true)


func _unhandled_input(event: InputEvent) -> void:
	if _root.visible and event.is_action_pressed(&"ui_cancel"):
		close_glossary()
		get_viewport().set_input_as_handled()


func _emit_once_tip(flag_key: String, zh_tip: String, en_tip: String) -> void:
	if not has_node("/root/GameState") or not has_node("/root/EventBus"):
		return
	var full_key := "tut_seen/" + flag_key
	if GameState.flags.get(full_key, false) == true:
		return
	GameState.flags[full_key] = true
	var msg := zh_tip if TranslationServer.get_locale().begins_with("zh") else en_tip
	EventBus.toast_requested.emit(msg)


func _on_first_battle_hint(_a: Variant = null, _b: Variant = null) -> void:
	_emit_once_tip(
		"first_battle",
		"【实战提示】外功吃筋骨，内功吃内劲并可叠内伤封脉。预先防御可减轻下一次受击的伤害（按 H 查看江湖词典）。",
		"[Tip] External arts scale with Brawn; Internal arts build Meridian Strain. Guard to reduce damage from the next hit. (Press H for Wuxia Glossary)"
	)


func _on_first_internal_art_hint(_char_id: Variant = null, _skill_id: Variant = null) -> void:
	_emit_once_tip(
		"first_internal_art",
		"【心法提示】习得心法即永久加属性；放入「运功槽」后将在战斗中激活流派与招式协同，队友也可共享主角已学心法。",
		"[Tip] Learned Inner Skills grant permanent stats; equipping one activates school & skill synergies in battle (companions can share yours too!)."
	)
