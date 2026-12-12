extends Label


func _init() -> void:
	text = "?"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_settings = LabelSettings.new()
	label_settings.font_size = 38
	label_settings.font_color = Color("ffda81")
	label_settings.outline_size = 8
	label_settings.outline_color = Color("352314")
	label_settings.shadow_size = 3
	label_settings.shadow_color = Color(0.08, 0.06, 0.035, 0.85)
	label_settings.shadow_offset = Vector2(0, 2)

