extends CanvasLayer

## 海外版「前两章免费试玩 → 一次性买断解锁完整版」黑漆古铜金弹窗。
## 支持简中 / 繁中 / 英文自动切换，适配 16:9 与 20:9 手机横屏安全区。

const ART := preload("res://scripts/ui/lacquer_ui.gd")
const UI := preload("res://scripts/ui/wuxia_theme.gd")

var on_unlocked_callback: Callable = Callable()
var _was_paused: bool = false
var _buy_btn: Button = null
var _restore_btn: Button = null
var _close_btn: Button = null
var _status_label: Label = null


func _ready() -> void:
	name = "FullGameUnlockDialog"
	layer = 215
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was_paused = get_tree().paused
	get_tree().paused = true

	var shade := ColorRect.new()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.015, 0.025, 0.036, 0.78)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP

	var panel := Control.new()
	shade.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -520
	panel.offset_right = 520
	panel.offset_top = -305
	panel.offset_bottom = 305
	panel.size = Vector2(1040, 610)
	ART.fit_mobile_modal(panel, 0.88, 0.92, 1.65)

	var frame := TextureRect.new()
	panel.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ART.use_frame(frame)

	var col := VBoxContainer.new()
	panel.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 86
	col.offset_right = -86
	col.offset_top = 56
	col.offset_bottom = -48
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 16)

	_add_label(col, _tr("云影侠传 · 完整版江湖"), 24, ART.PALE_JADE)
	_add_label(col, _tr("前两章免费试玩已告一段落"), 44, Color("#ffe0a2"))
	_add_label(
		col,
		_tr("解锁第 3～8 章全部主线剧情、五大门派绝学、洛阳与东大陆开放探索，以及十五种终章结局。\n一次买断 · 永久畅玩 · 无内购抽卡 · 离线可玩"),
		24,
		ART.IVORY
	)

	_status_label = _add_label(col, _tr("你的试玩存档已完整保留，解锁后立即无缝续玩。"), 20, ART.PALE_JADE)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 18)
	col.add_child(btn_row)

	var unlock_mgr: Node = PlatformBridge.get_overseas_unlock()
	var price_text: String = String(unlock_mgr.call("get_display_price")) if unlock_mgr != null else "$4.99"
	_buy_btn = _add_button(btn_row, _format_buy_caption(price_text), _on_buy_pressed, 320)
	_restore_btn = _add_button(btn_row, _tr("恢复购买"), _on_restore_pressed, 196)
	_close_btn = _add_button(btn_row, _tr("返回探索"), _close, 196)

	if unlock_mgr != null:
		unlock_mgr.price_updated.connect(_on_price_updated)
		unlock_mgr.purchase_feedback.connect(_on_purchase_feedback)
		unlock_mgr.entitlement_changed.connect(_on_entitlement_changed)

	_buy_btn.grab_focus()


func _exit_tree() -> void:
	var unlock_mgr := PlatformBridge.get_overseas_unlock()
	if unlock_mgr != null:
		if unlock_mgr.price_updated.is_connected(_on_price_updated):
			unlock_mgr.price_updated.disconnect(_on_price_updated)
		if unlock_mgr.purchase_feedback.is_connected(_on_purchase_feedback):
			unlock_mgr.purchase_feedback.disconnect(_on_purchase_feedback)
		if unlock_mgr.entitlement_changed.is_connected(_on_entitlement_changed):
			unlock_mgr.entitlement_changed.disconnect(_on_entitlement_changed)


func _format_buy_caption(price: String) -> String:
	return "%s (%s)" % [_tr("解锁完整版"), price]


func _on_price_updated(formatted_price: String) -> void:
	if is_instance_valid(_buy_btn):
		_buy_btn.text = _format_buy_caption(formatted_price)


func _on_purchase_feedback(_ok: bool, message: String) -> void:
	if is_instance_valid(_status_label) and not message.is_empty():
		_status_label.text = message


func _on_entitlement_changed(unlocked: bool) -> void:
	if not unlocked:
		return
	var cb := on_unlocked_callback
	_close()
	if cb.is_valid():
		cb.call_deferred()


func _on_buy_pressed() -> void:
	var unlock_mgr := PlatformBridge.get_overseas_unlock()
	if unlock_mgr != null:
		unlock_mgr.start_unlock_purchase()


func _on_restore_pressed() -> void:
	var unlock_mgr := PlatformBridge.get_overseas_unlock()
	if unlock_mgr != null:
		unlock_mgr.restore_purchases()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	get_tree().paused = _was_paused
	queue_free()


func _add_label(parent: Control, content: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = content
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	UI.style_label(label, font_size, color, false)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_constant_override("line_spacing", 8)
	return label


func _add_button(parent: Control, caption: String, action: Callable, min_w: float) -> Button:
	var btn := Button.new()
	btn.text = caption
	btn.custom_minimum_size = Vector2(min_w, 62)
	parent.add_child(btn)
	ART.style_button(btn)
	btn.add_theme_font_size_override("font_size", 24)
	btn.pressed.connect(action)
	return btn


func _tr(text: String) -> String:
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_method("t"):
		return String(loc.call("t", text))
	return text
