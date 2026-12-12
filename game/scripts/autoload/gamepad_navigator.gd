extends Node
## 手柄与 Steam Deck 全局输入桥接、全界面焦点补全、LB/RB 页签切换与动态键位提示条。

signal input_mode_changed(is_gamepad: bool)
signal glossary_toggle_requested

var is_gamepad_active: bool = false
var _hint_layer: CanvasLayer
var _hint_panel: PanelContainer
var _hint_label: Label


func _init() -> void:
	_ensure_gamepad_bindings()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_gamepad_bindings()
	_build_hint_bar()
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_signal("locale_changed"):
		loc.locale_changed.connect(func(_l: String) -> void: _refresh_hint_text())


func _ensure_gamepad_bindings() -> void:
	_bind_joy_motion(&"move_left", JOY_AXIS_LEFT_X, -1.0)
	_bind_joy_motion(&"move_right", JOY_AXIS_LEFT_X, 1.0)
	_bind_joy_motion(&"move_up", JOY_AXIS_LEFT_Y, -1.0)
	_bind_joy_motion(&"move_down", JOY_AXIS_LEFT_Y, 1.0)

	_bind_joy_button(&"move_left", JOY_BUTTON_DPAD_LEFT)
	_bind_joy_button(&"move_right", JOY_BUTTON_DPAD_RIGHT)
	_bind_joy_button(&"move_up", JOY_BUTTON_DPAD_UP)
	_bind_joy_button(&"move_down", JOY_BUTTON_DPAD_DOWN)

	_bind_joy_button(&"ui_left", JOY_BUTTON_DPAD_LEFT)
	_bind_joy_button(&"ui_right", JOY_BUTTON_DPAD_RIGHT)
	_bind_joy_button(&"ui_up", JOY_BUTTON_DPAD_UP)
	_bind_joy_button(&"ui_down", JOY_BUTTON_DPAD_DOWN)

	_bind_joy_button(&"interact", JOY_BUTTON_A)
	_bind_joy_button(&"ui_confirm", JOY_BUTTON_A)
	_bind_joy_button(&"ui_accept", JOY_BUTTON_A)
	_bind_joy_button(&"ui_cancel", JOY_BUTTON_B)
	_bind_joy_button(&"ui_cancel", JOY_BUTTON_START)

	_bind_joy_button(&"ui_tab_prev", JOY_BUTTON_LEFT_SHOULDER)
	_bind_joy_button(&"ui_tab_next", JOY_BUTTON_RIGHT_SHOULDER)

	if not InputMap.has_action(&"open_glossary"):
		InputMap.add_action(&"open_glossary")
		var key_ev := InputEventKey.new()
		key_ev.physical_keycode = KEY_H
		InputMap.action_add_event(&"open_glossary", key_ev)
	_bind_joy_button(&"open_glossary", JOY_BUTTON_BACK)


func _bind_joy_button(action: StringName, button_index: JoyButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventJoypadButton and existing.button_index == button_index:
			return
	var ev := InputEventJoypadButton.new()
	ev.button_index = button_index
	InputMap.action_add_event(action, ev)


func _bind_joy_motion(action: StringName, axis: JoyAxis, axis_value: float) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventJoypadMotion and existing.axis == axis and signf(existing.axis_value) == signf(axis_value):
			return
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = axis_value
	InputMap.action_add_event(action, ev)


func _build_hint_bar() -> void:
	_hint_layer = CanvasLayer.new()
	_hint_layer.layer = 90
	add_child(_hint_layer)

	var anchor := Control.new()
	_hint_layer.add_child(anchor)
	anchor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_hint_panel = PanelContainer.new()
	_hint_panel.visible = false
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.08, 0.10, 0.86)
	st.border_color = Color(0.72, 0.62, 0.40, 0.72)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(8)
	st.content_margin_left = 14
	st.content_margin_right = 14
	_hint_panel.add_theme_stylebox_override("panel", st)
	anchor.add_child(_hint_panel)
	_hint_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_panel.offset_right = -18
	_hint_panel.offset_bottom = -14

	_hint_label = Label.new()
	_hint_label.add_theme_font_size_override("font_size", 14)
	_hint_label.add_theme_color_override("font_color", Color("#ead8ae"))
	_hint_panel.add_child(_hint_label)
	_refresh_hint_text()


func _refresh_hint_text() -> void:
	if _hint_label == null:
		return
	var loc := get_node_or_null("/root/LocalizationManager")
	var t_fn := func(k: String, fallback: String) -> String:
		if loc != null and loc.has_method("t"):
			var v := String(loc.call("t", k))
			return v if v != k else fallback
		return fallback
	_hint_label.text = "[A] %s   [B] %s   [LB/RB] %s   [Select] %s" % [
		t_fn.call("UI_GAMEPAD_HINT_CONFIRM", "确认/交互"),
		t_fn.call("UI_GAMEPAD_HINT_CANCEL", "返回/菜单"),
		t_fn.call("UI_GAMEPAD_HINT_TAB", "切换页签"),
		t_fn.call("UI_GAMEPAD_HINT_GLOSSARY", "江湖词典"),
	]


func _process(delta: float) -> void:
	if not is_gamepad_active:
		return
	# 右摇杆上下平滑滚动当前可见且聚焦/最顶层的 ScrollContainer
	var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(ry) > 0.25:
		var sc := _find_active_scroll_container(get_tree().root)
		if sc != null:
			sc.scroll_vertical = maxi(0, sc.scroll_vertical + int(round(ry * 520.0 * delta)))


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.35):
		if not is_gamepad_active:
			is_gamepad_active = true
			if _hint_panel != null:
				_hint_panel.visible = true
			input_mode_changed.emit(true)
		_ensure_ui_focus_on_gamepad_nav(event)
		if event.is_action_pressed(&"ui_tab_prev"):
			if _cycle_visible_tab(-1):
				get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"ui_tab_next"):
			if _cycle_visible_tab(1):
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion or event is InputEventMouseButton or event is InputEventKey:
		if is_gamepad_active:
			is_gamepad_active = false
			if _hint_panel != null:
				_hint_panel.visible = false
			input_mode_changed.emit(false)

	if event.is_action_pressed(&"open_glossary"):
		glossary_toggle_requested.emit()
		get_viewport().set_input_as_handled()


func _cycle_visible_tab(step: int) -> bool:
	## 自动查找当前界面最顶层的页签组（toggle_mode=true 的同级按钮），用 LB/RB 循环切换。
	var group := _find_topmost_tab_group(get_tree().root)
	if group.size() < 2:
		return false
	var current_idx := 0
	for i in group.size():
		if (group[i] as BaseButton).button_pressed:
			current_idx = i
			break
	var next_idx := posmod(current_idx + step, group.size())
	var target: BaseButton = group[next_idx]
	if target.disabled:
		return false
	target.grab_focus()
	target.emit_signal("pressed")
	if target.toggle_mode:
		target.button_pressed = true
	return true


func _find_topmost_tab_group(node: Node) -> Array:
	var children := node.get_children()
	for i in range(children.size() - 1, -1, -1):
		var found := _find_topmost_tab_group(children[i])
		if not found.is_empty():
			return found
	if node is Container and (node as Control).is_visible_in_tree():
		var tabs: Array = []
		for ch in children:
			if ch is BaseButton:
				var btn := ch as BaseButton
				if btn.toggle_mode and btn.is_visible_in_tree() and not btn.disabled:
					tabs.append(btn)
		if tabs.size() >= 2:
			return tabs
	return []


func _find_active_scroll_container(node: Node) -> ScrollContainer:
	var children := node.get_children()
	for i in range(children.size() - 1, -1, -1):
		var found := _find_active_scroll_container(children[i])
		if found != null:
			return found
	if node is ScrollContainer and (node as ScrollContainer).is_visible_in_tree():
		return node as ScrollContainer
	return null


func _ensure_ui_focus_on_gamepad_nav(event: InputEvent) -> void:
	var is_nav := event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down") \
		or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right")
	if not is_nav:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var focused := vp.gui_get_focus_owner()
	if focused != null and focused.is_visible_in_tree():
		return
	var candidate := _find_first_focusable_button(get_tree().root)
	if candidate != null:
		if candidate.focus_mode == Control.FOCUS_NONE:
			candidate.focus_mode = Control.FOCUS_ALL
		candidate.grab_focus()


func _find_first_focusable_button(node: Node) -> Control:
	if node is BaseButton:
		var btn := node as BaseButton
		if btn.is_visible_in_tree() and not btn.disabled:
			return btn
	var children := node.get_children()
	for i in range(children.size() - 1, -1, -1):
		var found := _find_first_focusable_button(children[i])
		if found != null:
			return found
	return null
