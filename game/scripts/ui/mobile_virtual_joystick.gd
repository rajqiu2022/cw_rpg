extends Control

## 移动端武侠风格虚拟摇杆 + 纯图标情景感应交互按钮
## 驱动 move_left/move_right/move_up/move_down 模拟量输入与 KEY_SPACE 交互，
## 兼容全游戏所有可走场景，并在对话或弹窗期间自动隐藏并释放按键。

const ICONS := preload("res://scripts/ui/mobile_wuxia_icons.gd")
const OUTER_RADIUS := 104.0
const KNOB_RADIUS := 42.0
const MAX_DRAG_RADIUS := 74.0
const DEADZONE := 0.14
const ZONE_WIDTH := 420.0
const ZONE_HEIGHT := 360.0

var _touch_index: int = -1
var _mouse_dragging: bool = false
var _rest_center: Vector2 = Vector2(200.0, 860.0)
var _base_center: Vector2 = Vector2(200.0, 860.0)
var _knob_offset: Vector2 = Vector2.ZERO
var _current_vec: Vector2 = Vector2.ZERO
var _active_actions := {
	&"move_left": false,
	&"move_right": false,
	&"move_up": false,
	&"move_down": false,
}
var _controls_enabled: bool = true
var _interact_btn: Button = null
var _interact_icon: Control = null
var _context_poll_timer: float = 0.0


func _ready() -> void:
	name = "MobileVirtualJoystick"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	z_index = 20
	_build_interact_button()
	get_viewport().size_changed.connect(_update_layout)
	var pb := get_node_or_null("/root/PlatformBridge")
	if pb != null and pb.has_signal("safe_area_changed"):
		pb.safe_area_changed.connect(func(_rect: Rect2i) -> void: _update_layout())
	_update_layout.call_deferred()


func _exit_tree() -> void:
	_release_all_actions()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_reset_stick()


func _build_interact_button() -> void:
	var btn := Button.new()
	btn.name = "MobileInteractButton"
	btn.text = ""
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.custom_minimum_size = Vector2(108.0, 108.0)
	btn.size = Vector2(108.0, 108.0)

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.055, 0.105, 0.125, 0.88)
	normal.border_color = Color("#cfa96a")
	normal.set_border_width_all(3)
	normal.set_corner_radius_all(54)
	normal.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	normal.shadow_size = 7

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.20, 0.16, 0.095, 0.96)
	pressed.border_color = Color("#fae09f")
	pressed.set_border_width_all(4)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", normal)
	btn.add_theme_stylebox_override("pressed", pressed)

	# 内圈细金描边饰环
	var inner_ring := Panel.new()
	inner_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_ring.position = Vector2(8.0, 8.0)
	inner_ring.size = Vector2(92.0, 92.0)
	var ring_style := StyleBoxFlat.new()
	ring_style.bg_color = Color(0, 0, 0, 0)
	ring_style.border_color = Color(0.84, 0.70, 0.45, 0.36)
	ring_style.set_border_width_all(1)
	ring_style.set_corner_radius_all(46)
	inner_ring.add_theme_stylebox_override("panel", ring_style)
	btn.add_child(inner_ring)

	# 居中情景感应矢量图标（无文字）
	var icon := ICONS.make_icon_control(&"interact_talk", Vector2(58.0, 58.0))
	icon.position = Vector2(25.0, 25.0)
	btn.add_child(icon)
	_interact_icon = icon

	btn.pressed.connect(_on_interact_pressed)
	add_child(btn)
	_interact_btn = btn


func _get_safe_margins() -> Vector4:
	var pb := get_node_or_null("/root/PlatformBridge")
	if pb != null and pb.has_method("get_safe_margins"):
		return pb.call("get_safe_margins")
	return Vector4.ZERO


func _update_layout() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	var safe := _get_safe_margins()
	var parent_offset := Vector2.ZERO
	var parent_ctrl := get_parent() as Control
	if parent_ctrl != null:
		parent_offset = parent_ctrl.global_position
	position = -parent_offset
	size = vp

	# 左下角摇杆基准中心（避开左侧刘海与底部手势条）
	_rest_center = Vector2(
		safe.x + OUTER_RADIUS + 56.0,
		vp.y - safe.w - OUTER_RADIUS - 44.0
	)
	if _touch_index < 0 and not _mouse_dragging:
		_base_center = _rest_center

	# 右下角纯图标圆形「交互」按钮：位于圆形菜单按钮左侧，形成自然右手拇指弧线
	if is_instance_valid(_interact_btn):
		var btn_sz := _interact_btn.size
		_interact_btn.position = Vector2(
			vp.x - safe.z - btn_sz.x - 128.0,
			vp.y - safe.w - btn_sz.y - 32.0
		)
	queue_redraw()


func _should_enable_controls() -> bool:
	if not is_visible_in_tree():
		return false
	var dp := get_node_or_null("/root/DialogPlayer")
	if dp != null and dp.has_method("is_playing") and bool(dp.call("is_playing")):
		return false
	var lm := get_node_or_null("/root/LoadingManager")
	if lm != null:
		var trans: Variant = lm.get("_transition_active")
		if trans is bool and bool(trans):
			return false
	var cur := get_tree().current_scene
	if cur != null:
		var player: Variant = cur.get("_player")
		if player is Object and is_instance_valid(player):
			var can_move: Variant = player.get("can_move")
			if can_move is bool and not bool(can_move):
				return false
		# 若当前有全屏系统/背包/任务/商店等弹窗打开，则隐藏摇杆避免误触
		for modal_prop in ["_system_menu", "_inventory_ui", "_quest_log", "_shop_ui", "_skill_ui", "_life_skills_ui"]:
			var modal: Variant = cur.get(modal_prop)
			if modal is CanvasItem and is_instance_valid(modal) and (modal as CanvasItem).visible:
				return false
	return true


func _process(delta: float) -> void:
	var enabled := _should_enable_controls()
	if enabled != _controls_enabled:
		_controls_enabled = enabled
		if not enabled:
			_reset_stick()
		if is_instance_valid(_interact_btn):
			_interact_btn.visible = enabled
		queue_redraw()
	if enabled and is_instance_valid(_interact_icon):
		_context_poll_timer += delta
		if _context_poll_timer >= 0.12:
			_context_poll_timer = 0.0
			ICONS.set_icon_kind(_interact_icon, _detect_interact_icon_kind())


func _detect_interact_icon_kind() -> StringName:
	var cur := get_tree().current_scene
	if cur == null:
		return &"interact_talk"
	var player: Node2D = cur.get("_player") as Node2D
	if not is_instance_valid(player):
		return &"interact_talk"

	# 楼层过滤（宗门多层场景）
	var actor_floor: int = -1
	var native_town: Variant = cur.get("native_town")
	if native_town is Object and is_instance_valid(native_town):
		var terrain: Variant = native_town.get("terrain")
		if terrain is Object and is_instance_valid(terrain):
			var fl: Variant = terrain.get("actor_level")
			if fl is int:
				actor_floor = int(fl)

	# 1. NPC 对话（与空格键最高优先级一致）
	var npcs: Variant = cur.get("_npc_nodes")
	if npcs is Array:
		for npc in npcs:
			if npc is Node and is_instance_valid(npc) and (npc as CanvasItem).is_visible_in_tree():
				if actor_floor >= 0 and npc.has_meta("sect_floor") and int(npc.get_meta("sect_floor")) != actor_floor:
					continue
				var in_range_v: Variant = npc.get("_in_range")
				if in_range_v is bool and bool(in_range_v):
					return &"interact_talk"
				if npc.has_method("_is_player_within_interaction_distance") and bool(npc.call("_is_player_within_interaction_distance")):
					return &"interact_talk"
				if npc is Node2D and (npc as Node2D).global_position.distance_to(player.global_position) <= 118.0:
					return &"interact_talk"

	# 兰溪寨原生居民对话检测
	if cur.has_method("_lanxi_room_door"):
		if native_town is Node and is_instance_valid(native_town):
			var town_node := (native_town as Node).get_node_or_null("Town")
			if town_node != null:
				for child in town_node.get_children():
					if child is Node2D and (child as CanvasItem).is_visible_in_tree() and child.has_meta("talk_id"):
						if (child as Node2D).global_position.distance_to(player.global_position) <= 148.0:
							return &"interact_talk"

	# 2. 采药 / 采矿（LifeSkills Autoload，优先于门外的宽泛触发）
	var ls := get_node_or_null("/root/LifeSkills")
	if ls != null:
		var nearest_site: String = String(ls.get("_nearest"))
		if not nearest_site.is_empty():
			var active_sites: Variant = ls.get("_active_sites")
			if active_sites is Dictionary and (active_sites as Dictionary).has(nearest_site):
				var site_meta: Variant = (active_sites as Dictionary)[nearest_site]
				if site_meta is Dictionary:
					var site_type: String = String((site_meta as Dictionary).get("type", ""))
					if site_type == "herb":
						return &"interact_herb"
					if site_type == "ore":
						return &"interact_mine"

	# 3. 场景交互区（宝箱 / 采药 / 采矿 / 拾取物件）
	var areas: Variant = cur.get("_trigger_areas")
	if areas is Array:
		for area in areas:
			if area is Area2D and is_instance_valid(area) and (area as Area2D).overlaps_body(player):
				if actor_floor >= 0 and area.has_meta("sect_floor") and int(area.get_meta("sect_floor")) != actor_floor:
					continue
				var td: Variant = area.get_meta("trigger_data", null)
				if not (td is Dictionary):
					continue
				var data := td as Dictionary
				if not bool(data.get("interaction_only", false)):
					continue
				if cur.has_method("_is_trigger_active") and not bool(cur.call("_is_trigger_active", data)):
					continue
				return _classify_trigger_icon_kind(data)

	# 4. 野外奇遇点（AdventureRuntime：拾取包裹 / 线索 / 连接出口）
	var adv := get_node_or_null("/root/AdventureRuntime")
	if adv != null:
		var near_feat: String = String(adv.get("_near"))
		if not near_feat.is_empty():
			var feats: Variant = adv.get("_features")
			if feats is Dictionary and (feats as Dictionary).has(near_feat):
				var fmeta: Variant = (feats as Dictionary)[near_feat]
				if fmeta is Dictionary:
					var fkind: String = String((fmeta as Dictionary).get("kind", ""))
					match fkind:
						"connector":
							return &"interact_door"
						"cache", "clue":
							return &"interact_pickup"
						"challenge":
							return &"interact_talk"

	# 5. 门 / 传送出口（ExitZone / OutskirtsExitZone / WorldV15ExitZone / TownField）
	var exits: Variant = cur.get("_exit_nodes")
	if exits is Array:
		for zone in exits:
			if zone is Node and is_instance_valid(zone):
				if actor_floor >= 0 and zone.has_meta("sect_floor") and int(zone.get_meta("sect_floor")) != actor_floor:
					continue
				if zone.has_method("can_enter") and bool(zone.call("can_enter")):
					return &"interact_door"
				if zone.has_method("_can_enter") and bool(zone.call("_can_enter")):
					return &"interact_door"
				var z_in_range: Variant = zone.get("_in_range")
				if z_in_range is bool and bool(z_in_range):
					return &"interact_door"

	var town_exit: Variant = cur.get("town_exit")
	if town_exit is Node and is_instance_valid(town_exit) and town_exit.has_method("can_enter") and bool(town_exit.call("can_enter")):
		return &"interact_door"

	if cur.has_method("_lanxi_room_door"):
		var door_id: Variant = cur.call("_lanxi_room_door")
		if door_id is String and not (door_id as String).is_empty():
			return &"interact_door"

	return &"interact_talk"


func _classify_trigger_icon_kind(data: Dictionary) -> StringName:
	var visual_kind: String = String(data.get("interaction_visual_kind", "")).to_lower()
	var probe: String = ("%s %s %s" % [
		String(data.get("id", "")),
		String(data.get("label", "")),
		String(data.get("action", "")),
	]).to_lower()

	# 采药优先于泛采集词
	if visual_kind == "herb" or probe.contains("herb") or probe.contains("药草") or probe.contains("止血草") or probe.contains("采药") or probe.contains("草药"):
		return &"interact_herb"
	# 采矿
	if visual_kind == "ore" or visual_kind == "mine" or probe.contains("ore") or probe.contains("采矿") or probe.contains("矿石") or probe.contains("矿脉"):
		return &"interact_mine"
	# 宝箱 / 补给箱 / 货箱
	if visual_kind == "chest" or probe.contains("chest") or probe.contains("supply_box") or probe.contains("crate") or probe.contains("宝箱") or probe.contains("木箱") or probe.contains("货箱") or probe.contains("药篓") or probe.contains("箱"):
		return &"interact_chest"
	# 拾取物件 / 包裹 / 线索 / 书信 / 残页
	if visual_kind in ["parcel", "letter", "ledger", "stain", "pickup"] or String(data.get("hide_flag", "")).begins_with("looted_") or probe.contains("pickup") or probe.contains("loot") or probe.contains("cache") or probe.contains("拾取") or probe.contains("包裹") or probe.contains("麻布") or probe.contains("令牌") or probe.contains("信"):
		return &"interact_pickup"
	# 其余调查/物件统一用拾取图标
	return &"interact_pickup"


func _zone_rect() -> Rect2:
	var vp := get_viewport_rect().size
	var safe := _get_safe_margins()
	var left := safe.x
	var top := maxf(vp.y * 0.48, vp.y - safe.w - ZONE_HEIGHT)
	return Rect2(left, top, ZONE_WIDTH, vp.y - top)


func _clamp_base(pos: Vector2) -> Vector2:
	var vp := get_viewport_rect().size
	var safe := _get_safe_margins()
	var min_x := safe.x + OUTER_RADIUS + 16.0
	var max_x := safe.x + ZONE_WIDTH - OUTER_RADIUS * 0.6
	var min_y := maxf(vp.y * 0.52, vp.y - safe.w - ZONE_HEIGHT + OUTER_RADIUS)
	var max_y := vp.y - safe.w - OUTER_RADIUS - 18.0
	return Vector2(clampf(pos.x, min_x, max_x), clampf(pos.y, min_y, max_y))


func _input(event: InputEvent) -> void:
	if not _controls_enabled:
		return

	# 原生多点触控优先（真机）
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if te.pressed:
			if _touch_index == -1 and _zone_rect().has_point(te.position):
				_touch_index = te.index
				_base_center = _clamp_base(te.position)
				_update_stick_from_point(te.position)
				get_viewport().set_input_as_handled()
		elif te.index == _touch_index:
			_reset_stick()
			get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index == _touch_index:
			_update_stick_from_point(de.position)
			get_viewport().set_input_as_handled()
		return

	# 桌面 --mobile-preview 鼠标预览兼容（忽略 touch 模拟的 device < 0 事件避免冲突）
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device < 0 or mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if _touch_index == -1 and _zone_rect().has_point(mb.position):
				_mouse_dragging = true
				_base_center = _clamp_base(mb.position)
				_update_stick_from_point(mb.position)
				get_viewport().set_input_as_handled()
		elif _mouse_dragging:
			_reset_stick()
			get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion and _mouse_dragging:
		var mm := event as InputEventMouseMotion
		if mm.device >= 0:
			_update_stick_from_point(mm.position)
			get_viewport().set_input_as_handled()


func _update_stick_from_point(point: Vector2) -> void:
	var delta := point - _base_center
	var dist := delta.length()
	if dist > MAX_DRAG_RADIUS:
		delta = delta.normalized() * MAX_DRAG_RADIUS
		dist = MAX_DRAG_RADIUS
	_knob_offset = delta
	var norm := dist / MAX_DRAG_RADIUS
	if norm < DEADZONE:
		_current_vec = Vector2.ZERO
	else:
		var scaled := (norm - DEADZONE) / (1.0 - DEADZONE)
		_current_vec = delta.normalized() * clampf(scaled, 0.0, 1.0)
	_apply_movement_actions(_current_vec)
	queue_redraw()


func _reset_stick() -> void:
	_touch_index = -1
	_mouse_dragging = false
	_base_center = _rest_center
	_knob_offset = Vector2.ZERO
	_current_vec = Vector2.ZERO
	_release_all_actions()
	queue_redraw()


func _apply_movement_actions(vec: Vector2) -> void:
	_set_action_strength(&"move_left", maxf(0.0, -vec.x))
	_set_action_strength(&"move_right", maxf(0.0, vec.x))
	_set_action_strength(&"move_up", maxf(0.0, -vec.y))
	_set_action_strength(&"move_down", maxf(0.0, vec.y))


func _set_action_strength(action: StringName, strength: float) -> void:
	if strength > 0.01:
		Input.action_press(action, strength)
		_active_actions[action] = true
	elif _active_actions.get(action, false):
		Input.action_release(action)
		_active_actions[action] = false


func _release_all_actions() -> void:
	for action: StringName in _active_actions.keys():
		if _active_actions[action]:
			Input.action_release(action)
			_active_actions[action] = false


func _on_interact_pressed() -> void:
	if not _controls_enabled:
		return
	# 模拟真实空格键 InputEventKey（同时匹配 FieldWalkable 的 interact/ui_accept 动作，
	# 以及 TownField / SectField / FourSettlements 的 event.keycode == KEY_SPACE 分支）
	var key_down := InputEventKey.new()
	key_down.keycode = KEY_SPACE
	key_down.physical_keycode = KEY_SPACE
	key_down.pressed = true
	key_down.echo = false
	Input.parse_input_event(key_down)
	call_deferred("_release_interact_key")


func _release_interact_key() -> void:
	var key_up := InputEventKey.new()
	key_up.keycode = KEY_SPACE
	key_up.physical_keycode = KEY_SPACE
	key_up.pressed = false
	key_up.echo = false
	Input.parse_input_event(key_up)


func get_joystick_vector() -> Vector2:
	return _current_vec


func get_rest_center() -> Vector2:
	return _rest_center


func _draw() -> void:
	if not _controls_enabled:
		return
	var active := _touch_index >= 0 or _mouse_dragging
	var alpha_scale := 0.92 if active else 0.56
	var center := _base_center

	# 1. 外盘黑漆半透明底
	draw_circle(center, OUTER_RADIUS, Color(0.05, 0.08, 0.11, 0.46 * alpha_scale))
	# 2. 外圈古铜金双环
	draw_arc(center, OUTER_RADIUS, 0.0, TAU, 48, Color(0.79, 0.65, 0.42, 0.82 * alpha_scale), 2.5, true)
	draw_arc(center, OUTER_RADIUS - 10.0, 0.0, TAU, 48, Color(0.79, 0.65, 0.42, 0.32 * alpha_scale), 1.5, true)

	# 3. 四向武侠罗盘刻度（上/下/左/右微三角）
	var tick_col := Color(0.92, 0.80, 0.54, 0.68 * alpha_scale)
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var perp := Vector2(-dir.y, dir.x)
		var tip: Vector2 = center + dir * (OUTER_RADIUS - 16.0)
		var base: Vector2 = center + dir * (OUTER_RADIUS - 27.0)
		draw_colored_polygon(
			PackedVector2Array([tip, base + perp * 6.5, base - perp * 6.5]),
			tick_col
		)

	# 4. 拖动方向高亮弧
	if active and _knob_offset.length() > 8.0:
		var ang := _knob_offset.angle()
		draw_arc(center, OUTER_RADIUS - 4.0, ang - 0.48, ang + 0.48, 20, Color(0.96, 0.84, 0.56, 0.95), 4.5, true)

	# 5. 摇杆中心玉漆金边拇指球
	var knob_pos := center + _knob_offset
	draw_circle(knob_pos + Vector2(0.0, 3.0), KNOB_RADIUS + 2.0, Color(0.0, 0.0, 0.0, 0.35 * alpha_scale))
	draw_circle(knob_pos, KNOB_RADIUS, Color(0.11, 0.15, 0.19, 0.88 * alpha_scale))
	draw_arc(knob_pos, KNOB_RADIUS, 0.0, TAU, 36, Color(0.86, 0.72, 0.46, 0.95 * alpha_scale), 3.0, true)
	draw_circle(knob_pos, KNOB_RADIUS * 0.56, Color(0.24, 0.34, 0.36, 0.72 * alpha_scale))
	draw_arc(knob_pos, KNOB_RADIUS * 0.56, 0.0, TAU, 28, Color(0.95, 0.85, 0.62, 0.55 * alpha_scale), 1.5, true)
