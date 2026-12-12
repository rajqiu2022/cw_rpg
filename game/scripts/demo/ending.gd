extends CanvasLayer

const ART := preload("res://scripts/ui/lacquer_ui.gd")
const UI := preload("res://scripts/ui/wuxia_theme.gd")

var checkpoint_saved := false
var _was_paused := false
var _explore: Button


func _ready() -> void:
	name = "SteamDemoEnding"
	layer = 210
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was_paused = get_tree().paused
	get_tree().paused = true

	var shade := ColorRect.new()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.018, 0.028, 0.04, 0.72)

	var panel := Control.new()
	shade.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -510
	panel.offset_right = 510
	panel.offset_top = -275
	panel.offset_bottom = 275
	var frame := TextureRect.new()
	panel.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ART.use_frame(frame)

	var column := VBoxContainer.new()
	panel.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 92
	column.offset_right = -92
	column.offset_top = 62
	column.offset_bottom = -54
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 18)

	_line(column, "云影侠传  ·  竹尾风波", 26, ART.PALE_JADE)
	_line(column, "试玩完成", 58, Color("#ffe0a2"))
	_line(column, "悦无姮已脱险，但那枚崭新的令牌，究竟是谁留下的？\n旧矿洞的秘密，留待完整版揭晓。", 30, ART.IVORY)
	_line(column, "试玩进度已保存" if checkpoint_saved else "自动保存失败，返回后可尝试手动存档", 23, ART.PALE_JADE)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 22)
	column.add_child(actions)
	_explore = _button(actions, "返回自由探索", _close)
	_button(actions, "前往中原", _leave_for_world)
	var app_id := int(ProjectSettings.get_setting("yunying/demo/full_game_app_id", 0))
	if app_id > 0:
		_button(actions, "查看完整版", func() -> void:
			OS.shell_open("https://store.steampowered.com/app/%d/" % app_id)
		)
	_explore.grab_focus()


func _line(parent: Control, content: String, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = content
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	UI.style_label(label, font_size, color, false)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_constant_override("line_spacing", 8)


func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(248, 64)
	parent.add_child(button)
	ART.style_button(button)
	button.add_theme_font_size_override("font_size", 28)
	button.pressed.connect(action)
	return button


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	get_tree().paused = _was_paused
	queue_free()


func _leave_for_world() -> void:
	_close()
	SceneRouter.go_world_map.call_deferred()
