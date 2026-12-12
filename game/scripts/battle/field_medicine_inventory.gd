extends "res://scripts/ui/inventory_panel.gd"

signal medicine_used(item_name: String, changes: Vector4i)

const ART := preload("res://scripts/ui/lacquer_ui.gd")
const CRAFTED_ITEMS := [&"field_edge_pill", &"field_breath_pill", &"field_guard_powder", &"field_focus_pill", &"clear_sight_powder"]
const TABS := {"all": "全部", "consumable": "药品", "equipment": "装备"}

var _actor: CharacterStats
var _committing := false
var _title: Label
var _tab_controls: Dictionary = {}


func _ready() -> void:
	_battle_mode = true
	super._ready()
	_install_battle_layout()


func open_for(actor: CharacterStats) -> void:
	_actor = actor
	_committing = false
	_current_filter = "all"
	_selected_item = null
	_title.text = "战斗背包   ·   %s" % actor.display_name
	open()


func _install_battle_layout() -> void:
	var panel := $MainPanel as Control
	var frame := $MainPanel/PanelBg as TextureRect
	var layout := $MainPanel/Hotspots as Control
	panel.offset_left = -526
	panel.offset_right = 526
	panel.offset_top = -305
	panel.offset_bottom = 305
	ART.use_frame(frame)
	ART.section(panel, Rect2(53, 131, 578, 378))
	ART.section(panel, Rect2(645, 131, 352, 378), 2)
	ART.place_close_button(_close_btn, frame)
	_title = _label(layout, "战斗背包", Rect2(61, 44, 560, 41), 32, Color("f3d498"))
	_label(layout, "用药或换装后结束当前行动", Rect2(62, 530, 570, 35), 20, ART.PALE_JADE)
	$MainPanel/Hotspots/TabPanel.hide()
	$MainPanel/Hotspots/CapacityLabel.hide()
	_btn_drop.hide()
	for key: String in TABS:
		var tab := Button.new()
		tab.text = TABS[key]
		tab.position = Vector2(63 + _tab_controls.size() * 146, 91)
		tab.size = Vector2(132, 36)
		tab.pressed.connect(_set_filter.bind(key))
		layout.add_child(tab)
		_tab_controls[key] = tab

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(70, 149)
	scroll.size = Vector2(544, 342)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	_slot_grid.reparent(scroll, false)
	_slot_grid.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_slot_grid.add_theme_constant_override("h_separation", 3)
	_slot_grid.add_theme_constant_override("v_separation", 4)
	var detail := _detail_label.get_parent_control()
	detail.position = Vector2(665, 144)
	detail.size = Vector2(312, 349)
	_detail_icon.position = Vector2(81, 2)
	_detail_icon.size = Vector2(150, 112)
	_detail_label.offset_left = 8
	_detail_label.offset_right = -8
	_detail_label.offset_top = 125
	_detail_label.offset_bottom = 0
	for button: TextureButton in [_btn_use, _btn_equip]:
		button.position = Vector2(709, 516)
		button.size = Vector2(250, 57)
		ART.style_texture_button(button)
		var caption := _label(button, "使用道具" if button == _btn_use else "更换装备", Rect2(Vector2.ZERO, button.size), 23, ART.IVORY)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.hide()


func _label(parent: Control, value: String, bounds: Rect2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.position = bounds.position
	label.size = bounds.size
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.keycode == KEY_C:
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)


func _set_filter(key: String) -> void:
	_set_filter_internal(key, false)


func _update_tab_highlights() -> void:
	for key: String in _tab_controls:
		ART.style_button(_tab_controls[key], ART.Shape.ACTION, key == _current_filter)


func _refresh() -> void:
	if _slot_grid == null or _committing:
		return
	super._refresh()
	if _filtered_slots().is_empty():
		_selected_item = null
		_detail_icon.hide()
		_btn_use.hide()
		_btn_equip.hide()


func _passes_filter(item: Item) -> bool:
	return (item is Equipment or item.can_use(true)) and super._passes_filter(item)


func _make_slot_cell(item: Item, count: int, instance_id: String, slot_index: int) -> Control:
	var cell := super._make_slot_cell(item, count, instance_id, slot_index) as TextureRect
	cell.texture = ART.control_texture(ART.Shape.CELL)
	# Remove the old outline so the active frame is the shared gold-edged art.
	var border := cell.get_node_or_null("QualityFrame")
	if border != null:
		border.queue_free()
	return cell


func _make_empty_cell() -> Control:
	var cell := super._make_empty_cell() as TextureRect
	cell.texture = ART.control_texture(ART.Shape.CELL)
	cell.modulate.a = 0.43
	return cell


func _highlight_cell(cell: TextureRect) -> void:
	if is_instance_valid(_highlighted_cell):
		_highlighted_cell.texture = ART.control_texture(ART.Shape.CELL)
	_highlighted_cell = cell
	cell.texture = ART.control_texture(ART.Shape.CELL, 1)


func _on_cell_input(event: InputEvent, item: Item, count: int, instance_id: String, _slot_index: int, cell: TextureRect) -> void:
	if not visible or _committing or _confirm_dialog.is_open() or not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		_highlight_cell(cell)
		_show_detail(item, count, instance_id)
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if item is Equipment:
			_on_equip(item.item_id, instance_id)
		else:
			_on_use(item.item_id)


func _show_detail(item: Item, count: int, instance_id: String = "") -> void:
	super._show_detail(item, count, instance_id)
	_btn_use.visible = item.can_use(true)
	_btn_equip.visible = item is Equipment
	if item is Equipment:
		var owner := Inventory.get_instance_equipped_character_id(instance_id)
		_btn_equip.disabled = owner != &""
		_btn_equip.tooltip_text = "此装备已穿戴" if _btn_equip.disabled else "换装并结束当前行动"
	var lines := _detail_label.text.split("\n")
	for i in range(lines.size() - 1, -1, -1):
		if lines[i].contains("]卖出 "):
			lines.remove_at(i)
			break
	_detail_label.text = "\n".join(lines)


func _on_use(id: StringName) -> bool:
	if not _can_commit() or _confirm_dialog.is_open():
		return false
	var item := Inventory.load_item_by_id(id)
	if _requires_precious_use_confirmation(item):
		_pending_confirm_action = &"use"
		_pending_confirm_item_id = id
		_confirm_dialog.show_confirm("确认使用珍贵丹药", "[center]给 %s 使用 %s？\n永久属性变化将无法撤销，并结束当前行动。[/center]" % [_actor.display_name, item.display_name], "确认使用", "取消")
		return false
	return _use_item_now(id)


func _use_item_now(id: StringName) -> bool:
	if not _can_commit():
		return false
	_committing = true
	var before := Vector4i(_actor.hp, _actor.mp, _actor.max_hp, _actor.max_mp)
	var succeeded := false
	if id in CRAFTED_ITEMS:
		var battle := get_tree().current_scene
		succeeded = Inventory.has_item(id) and battle.call("apply_field_medicine", String(id)) == true
		if succeeded:
			Inventory.remove_item(id, 1)
			EventBus.item_used.emit(id)
	else:
		succeeded = Inventory.use_item_for(_actor.character_id, id, true)
	if succeeded:
		var changes := Vector4i(_actor.hp, _actor.mp, _actor.max_hp, _actor.max_mp) - before
		if changes != Vector4i.ZERO:
			medicine_used.emit(Inventory.load_item_by_id(id).display_name, changes)
	return _finish_action(succeeded, &"use_item")


func _on_equip(_id: StringName, instance_id: String = "") -> bool:
	if not _can_commit() or _confirm_dialog.is_open() or instance_id.is_empty() or Inventory.is_instance_equipped(instance_id):
		return false
	_committing = true
	return _finish_action(Inventory.equip_instance_for(_actor.character_id, instance_id, true), &"equip")


func _can_commit() -> bool:
	return visible and not _committing and _actor != null and not _actor.is_dead()


func _finish_action(succeeded: bool, action: StringName) -> bool:
	if succeeded:
		action_committed.emit(action)
	else:
		_committing = false
		_show_tip("当前状态无法完成这项操作", false)
	return succeeded
