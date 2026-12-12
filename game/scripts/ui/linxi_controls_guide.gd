extends CanvasLayer

signal dismissed

const CONFIRM := preload("res://scenes/ui/formal_confirm_dialog.tscn")
const ART := preload("res://scripts/ui/lacquer_ui.gd")
const BUTTONS := preload("res://scripts/ui/confirm_layout.gd")
const MOBILE_ICONS := preload("res://scripts/ui/mobile_wuxia_icons.gd")
const CONTROLS := [
	[["W", "A", "S", "D", "↑", "←", "↓", "→"], "移动"],
	[["鼠标左键"], "点地面行走，点人物走近交谈"],
	[["空格"], "交谈、使用入口和采集"],
	[["Esc"], "展开右侧菜单，或关闭当前界面"],
	[["J", "M", "C", "K", "U"], "任务、地图、角色行囊、武学、生活技能"],
]
const MOBILE_CONTROLS := [
	[&"joystick", "左手摇杆", "拖动左下角罗盘行走，也可轻点地面移动"],
	[&"interact_talk", "互动按钮", "靠近人物、房门或采集点时点击，也可直接点人物"],
	[&"menu", "功能菜单", "点右下角菜单图标展开角色、武学、任务与系统"],
	[&"back", "返回手势", "系统侧滑返回可关闭界面，或开关右侧菜单"],
]

var _dialog: FormalConfirmDialog


func _ready() -> void:
	layer = 100
	_dialog = CONFIRM.instantiate() as FormalConfirmDialog
	# The shared notice already supplies input handling. This guide has its own
	# taller layout, so the automatic confirmation layout must not reposition it.
	_dialog.scene_file_path = ""
	add_child(_dialog)
	_dialog.show_notice("江湖初行", "", "记下")
	_dialog.confirmed.connect(_dismiss)
	var panel: TextureRect = _dialog.get_node("%ConfirmPanelArt")
	ART.use_frame(panel)
	var is_mobile := PlatformBridge.is_mobile_runtime()
	var title: Label = _dialog.get_node("%ConfirmTitle")
	var action: Button = _dialog.get_node("%ConfirmAction")
	if is_mobile:
		# 手机端采用大画布近全屏布局：雕花框保持原图舒适比例，字号与图标全面放大，清晰易读
		var half_w := 680.0
		var half_h := 390.0
		panel.offset_left = -half_w
		panel.offset_right = half_w
		panel.offset_top = -half_h
		panel.offset_bottom = half_h
		panel.size = Vector2(half_w * 2.0, half_h * 2.0)

		title.position = Vector2(72.0, 52.0)
		title.size = Vector2(half_w * 2.0 - 144.0, 56.0)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 40)
		title.add_theme_color_override("font_color", Color("#f2d89b"))

		action.size = Vector2(280.0, 74.0)
		action.custom_minimum_size = Vector2(280.0, 74.0)
		action.position = Vector2(half_w - 140.0, half_h * 2.0 - 122.0)
		action.add_theme_font_size_override("font_size", 28)
		BUTTONS.install_choice(action)

		var layout := VBoxContainer.new()
		layout.position = Vector2(104.0, 146.0)
		layout.size = Vector2(half_w * 2.0 - 208.0, half_h * 2.0 - 290.0)
		layout.add_theme_constant_override("separation", 26)
		panel.add_child(layout)
		for row: Array in MOBILE_CONTROLS:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 24)
			line.alignment = BoxContainer.ALIGNMENT_BEGIN
			layout.add_child(line)

			var badge := HBoxContainer.new()
			badge.custom_minimum_size = Vector2(268.0, 72.0)
			badge.add_theme_constant_override("separation", 16)
			line.add_child(badge)

			var icon_shell := PanelContainer.new()
			icon_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon_shell.custom_minimum_size = Vector2(72.0, 72.0)
			icon_shell.add_theme_stylebox_override("panel", ART.surface(ART.Shape.CELL, 1))
			badge.add_child(icon_shell)

			var icon := MOBILE_ICONS.make_icon_control(row[0], Vector2(48.0, 48.0))
			icon_shell.add_child(icon)

			var name_lbl := Label.new()
			name_lbl.text = String(row[1])
			name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			name_lbl.custom_minimum_size = Vector2(172.0, 72.0)
			name_lbl.add_theme_font_size_override("font_size", 30)
			name_lbl.add_theme_color_override("font_color", Color("#f4d8a1"))
			badge.add_child(name_lbl)

			var description := Label.new()
			description.text = String(row[2])
			description.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			description.custom_minimum_size = Vector2(720.0, 72.0)
			description.add_theme_font_size_override("font_size", 28)
			description.add_theme_color_override("font_color", Color("#efe8d8"))
			line.add_child(description)

		ART.fit_mobile_modal(panel, 0.90, 0.92, 1.38)
	else:
		panel.offset_left = -380.0
		panel.offset_right = 380.0
		panel.offset_top = -183.0
		panel.offset_bottom = 183.0
		title.offset_right = 698.0
		action.position = Vector2(290, 288)
		BUTTONS.install_choice(action)
		var layout := VBoxContainer.new()
		layout.position = Vector2(72, 83)
		layout.add_theme_constant_override("separation", 5)
		panel.add_child(layout)
		for row: Array in CONTROLS:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 14)
			layout.add_child(line)
			var keys := HBoxContainer.new()
			keys.custom_minimum_size = Vector2(320, 34)
			keys.add_theme_constant_override("separation", 3)
			line.add_child(keys)
			for key: String in row[0]:
				var shell := PanelContainer.new()
				shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
				shell.add_theme_stylebox_override("panel", ART.surface(ART.Shape.CELL, 1))
				keys.add_child(shell)
				var cap := Label.new()
				cap.text = key
				cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				cap.custom_minimum_size = Vector2(36 if key.length() == 1 else (102 if key == "鼠标左键" else 62), 32)
				cap.add_theme_font_size_override("font_size", 16)
				cap.add_theme_color_override("font_color", Color("#f4d8a1"))
				shell.add_child(cap)
			var description := Label.new()
			description.text = row[1]
			description.add_theme_font_size_override("font_size", 17)
			description.add_theme_color_override("font_color", Color("#e7e1d3"))
			line.add_child(description)


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_dialog) or not _dialog.is_open() or not event is InputEventKey or not event.is_pressed():
		return
	get_viewport().set_input_as_handled()
	if not event.is_echo() and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")):
		_dismiss()


func _dismiss() -> void:
	_dialog.close_dialog()
	dismissed.emit()
	queue_free()
