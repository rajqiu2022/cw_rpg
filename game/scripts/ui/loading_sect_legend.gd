extends Control

const SCHOOLS := [
	["武当", "剑掌兼修", Vector2(0.55, 0.36)],
	["华山", "百变剑路", Vector2(0.19, 0.29)],
	["古峰", "重刀破阵", Vector2(0.825, 0.285)],
	["凌月", "轻身长棍", Vector2(0.73, 0.59)],
	["茗雾", "身法暗器", Vector2(0.33, 0.59)],
]
const TYPEFACE := preload("res://art/fonts/LXGWWenKaiLite-Regular.ttf")


func _ready() -> void:
	name = "SectLegend"
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ink := StyleBoxFlat.new()
	ink.bg_color = Color("#0d1b22df")
	ink.border_color = Color("#b59766")
	ink.border_width_top = 2
	ink.content_margin_left = 14
	ink.content_margin_right = 14
	ink.content_margin_bottom = 5
	for school: Array in SCHOOLS:
		var plaque := PanelContainer.new()
		plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plaque.add_theme_stylebox_override("panel", ink)
		add_child(plaque)
		var entry := VBoxContainer.new()
		entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_theme_constant_override("separation", 0)
		plaque.add_child(entry)
		var name_lbl := _caption(school[0], 40, Color("#f5dbaa"))
		name_lbl.set_meta(&"_src_text", school[0])
		var tag_lbl := _caption(school[1], 23, Color("#b8d3cd"))
		tag_lbl.set_meta(&"_src_text", school[1])
		entry.add_child(name_lbl)
		entry.add_child(tag_lbl)
	resized.connect(_place_plaques)
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_signal("locale_changed"):
		loc.locale_changed.connect(func(_l: String) -> void: _refresh_locale_texts())
	_refresh_locale_texts()
	_place_plaques()


func _refresh_locale_texts() -> void:
	var loc := get_node_or_null("/root/LocalizationManager")
	var is_zh := true if loc == null else bool(loc.call("is_chinese_locale"))
	for i in SCHOOLS.size():
		if i >= get_child_count():
			break
		var plaque := get_child(i) as PanelContainer
		var entry := plaque.get_child(0) as VBoxContainer
		var name_lbl := entry.get_child(0) as Label
		var tag_lbl := entry.get_child(1) as Label
		var src_name := String(name_lbl.get_meta(&"_src_text", SCHOOLS[i][0]))
		var src_tag := String(tag_lbl.get_meta(&"_src_text", SCHOOLS[i][1]))
		name_lbl.text = src_name if is_zh else String(loc.call("t", src_name))
		tag_lbl.text = src_tag if is_zh else String(loc.call("t", src_tag))
		name_lbl.add_theme_font_size_override("font_size", 40 if is_zh else 30)
		tag_lbl.add_theme_font_size_override("font_size", 23 if is_zh else 18)
	_place_plaques()


func _place_plaques() -> void:
	# Match the panorama's centered aspect-cover crop. The background's slow zoom
	# then carries the labels and their buildings together.
	var extent := Vector2(16, 9) * maxf(size.x / 16.0, size.y / 9.0)
	var origin := (size - extent) * 0.5
	for i in SCHOOLS.size():
		var plaque := get_child(i) as PanelContainer
		plaque.reset_size()
		plaque.position = (origin + extent * Vector2(SCHOOLS[i][2]) - Vector2(plaque.size.x * 0.5, 0)).round()


func _caption(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", TYPEFACE)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
