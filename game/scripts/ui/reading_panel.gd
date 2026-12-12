class_name ReadingPanel
extends Control

const UI_THEME := preload("res://scripts/ui/wuxia_theme.gd")
const LACQUER_UI := preload("res://scripts/ui/lacquer_ui.gd")
const TORN_PAPER := preload("res://art/ui/inventory/reading/readable_torn_paper_v2.png")
const INK := Color("#35271f")
const FADED_INK := Color("#684839")

var _title: Label
var _source: Label
var _body: RichTextLabel
var _icon: TextureRect
var _close_button: Button
var _study_button: Button
var _study_status: Label
var _scroll: ScrollContainer
var _current_item: Item


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func _is_en() -> bool:
	var loc := get_node_or_null("/root/LocalizationManager")
	return loc != null and loc.has_method("is_chinese_locale") and not bool(loc.call("is_chinese_locale"))


func _tr_rd(text: String) -> String:
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc == null or bool(loc.call("is_chinese_locale")):
		return text
	return String(loc.call("t_compound", text)) if loc.has_method("t_compound") else String(loc.call("t", text))


func open_item(item: Item) -> bool:
	if item == null or not item.is_readable():
		return false
	var en := _is_en()
	_title.text = _tr_rd(item.read_title if not item.read_title.strip_edges().is_empty() else item.display_name)
	_title.add_theme_font_size_override("font_size", 33 if en else 38)
	_source.text = _tr_rd(item.read_source)
	_source.visible = not item.read_source.strip_edges().is_empty()
	# Older manuscripts use pale gold emphasis intended for the dark reader.
	_body.text = _tr_rd(item.read_content).replace("[color=#d8bd78]", "[color=#784422]")
	_close_button.text = "Close" if en else "合卷"
	_icon.texture = load(item.icon_path) as Texture2D if not item.icon_path.is_empty() and ResourceLoader.exists(item.icon_path) else null
	_icon.visible = _icon.texture != null
	_current_item = item
	_update_study_ui()
	_scroll.scroll_vertical = 0
	visible = true
	move_to_front()
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.grab_focus()
	return true


func close_reader() -> void:
	visible = false
	_current_item = null


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_reader()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = LACQUER_UI.INK_DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var sheet := Control.new()
	sheet.name = "OpenManuscript"
	sheet.set_anchors_preset(Control.PRESET_CENTER)
	sheet.size = Vector2(1008, 736)
	sheet.position = -sheet.size / 2.0
	add_child(sheet)
	LACQUER_UI.fit_mobile_modal(sheet, 0.92, 0.92, 1.45)

	var paper := TextureRect.new()
	paper.name = "TornPaper"
	paper.size = Vector2(1008, 672)
	paper.texture = TORN_PAPER
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_SCALE
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(paper)

	var heading := VBoxContainer.new()
	heading.position = Vector2(94, 86)
	heading.size.x = 730
	heading.add_theme_constant_override("separation", 4)
	sheet.add_child(heading)

	_title = Label.new()
	_title.name = "ReadableTitle"
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI_THEME.style_label(_title, 38, INK, false)
	heading.add_child(_title)

	_source = Label.new()
	_source.name = "ReadableSource"
	_source.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI_THEME.style_label(_source, 19, FADED_INK, false)
	heading.add_child(_source)

	_icon = TextureRect.new()
	_icon.name = "ReadableIcon"
	_icon.position = Vector2(836, 82)
	_icon.size = Vector2(76, 76)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(_icon)

	var rule := ColorRect.new()
	rule.color = Color(0.34, 0.23, 0.16, 0.3)
	rule.position = Vector2(94, 180)
	rule.size = Vector2(820, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(rule)

	_scroll = ScrollContainer.new()
	_scroll.name = "ReadableScroll"
	_scroll.position = Vector2(94, 206)
	_scroll.size = Vector2(820, 376)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.add_child(_scroll)

	_body = RichTextLabel.new()
	_body.name = "ReadableBody"
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.scroll_active = false
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_font_size_override("normal_font_size", 24)
	_body.add_theme_color_override("default_color", INK)
	_body.add_theme_constant_override("line_separation", 11)
	_scroll.add_child(_body)

	_study_status = Label.new()
	_study_status.name = "StudyStatus"
	_study_status.position = Vector2(94, 554)
	_study_status.size = Vector2(760, 48)
	_study_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_study_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI_THEME.style_label(_study_status, 20, FADED_INK, false)
	sheet.add_child(_study_status)

	var actions := HBoxContainer.new()
	actions.name = "ReaderActions"
	actions.position = Vector2(0, 672)
	actions.size.x = sheet.size.x
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 20)
	sheet.add_child(actions)

	_study_button = Button.new()
	_study_button.name = "StudyManual"
	_study_button.text = "研习秘籍"
	_install_button_style(_study_button)
	_study_button.pressed.connect(_on_study_pressed)
	actions.add_child(_study_button)

	_close_button = Button.new()
	_close_button.name = "CloseReader"
	_close_button.text = "合卷"
	_install_button_style(_close_button)
	_close_button.pressed.connect(close_reader)
	actions.add_child(_close_button)


func _update_study_ui() -> void:
	var en := _is_en()
	var can_study := _current_item != null and not String(_current_item.study_skill_id).is_empty()
	_study_button.visible = can_study
	_study_status.visible = can_study
	_scroll.size.y = 326.0 if can_study else 376.0
	if not can_study:
		return
	var path := "res://data/skills/%s.tres" % String(_current_item.study_skill_id)
	var skill: Skill = null
	if ResourceLoader.exists(path):
		skill = load(path) as Skill
	if skill == null:
		_study_status.text = "Manual is incomplete and cannot be studied yet" if en else "秘籍内容残缺，暂时无法研习"
		_study_button.disabled = true
		return
	var game_state := _game_state()
	if game_state != null and game_state.player != null and _current_item.study_skill_id in game_state.player.skills:
		_study_status.text = ("Mastered: %s" if en else "已领悟：%s") % _tr_rd(skill.display_name)
		_study_button.text = "Mastered" if en else "已领悟"
		_study_button.disabled = true
		return
	if _current_item.study_requires_item != &"" and not Inventory.has_item(_current_item.study_requires_item):
		var missing := Inventory.load_item_by_id(_current_item.study_requires_item)
		var miss_name := _tr_rd(missing.display_name) if missing != null else ("another fragment" if en else "另一张残页")
		_study_status.text = ("Missing page: %s" if en else "研习还缺：%s") % miss_name
		_study_button.text = "Incomplete" if en else "残页未齐"
		_study_button.disabled = true
		return
	var current_insight: int = int(game_state.get_effective_insight()) if game_state != null else 0
	var required_insight: int = skill.get_required_insight()
	_study_status.text = ("Requires Insight %d (Current: %d)" if en else "研习条件：悟性 %d（当前 %d）") % [required_insight, current_insight]
	_study_button.text = ("Study Manual" if current_insight >= required_insight else "Low Insight") if en else ("研习秘籍" if current_insight >= required_insight else "悟性不足")
	_study_button.disabled = current_insight < required_insight


func _on_study_pressed() -> void:
	if _current_item == null or String(_current_item.study_skill_id).is_empty():
		return
	if _current_item.study_requires_item != &"" and not Inventory.has_item(_current_item.study_requires_item):
		_update_study_ui()
		return
	var path := "res://data/skills/%s.tres" % String(_current_item.study_skill_id)
	var skill: Skill = null
	if ResourceLoader.exists(path):
		skill = load(path) as Skill
	var game_state := _game_state()
	if game_state == null or skill == null or game_state.get_effective_insight() < skill.get_required_insight():
		_update_study_ui()
		return
	game_state.learn_skill(_current_item.study_skill_id)
	_update_study_ui()


func _game_state() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("GameState") if tree != null else null


func _install_button_style(button: Button) -> void:
	button.custom_minimum_size = Vector2(208, 56)
	button.add_theme_font_size_override("font_size", 22)
	LACQUER_UI.style_button(button)
