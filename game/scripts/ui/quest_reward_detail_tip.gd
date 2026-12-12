extends "res://scripts/ui/item_detail_tip.gd"

var _title: Label
var _category: Label
var _identity_badge: TextureRect


func _ready() -> void:
	super._ready()
	custom_minimum_size = Vector2(410, 176)
	var frame := get_theme_stylebox("panel").duplicate() as StyleBoxTexture
	frame.content_margin_left = 28
	frame.content_margin_right = 28
	frame.content_margin_top = 23
	frame.content_margin_bottom = 21
	add_theme_stylebox_override("panel", frame)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	add_child(stack)
	_title = Label.new()
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	stack.add_child(title_row)
	_identity_badge = EQUIPMENT_IDENTITY.badge(null)
	title_row.add_child(_identity_badge)
	_title.custom_minimum_size.y = 29
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.add_theme_font_size_override("font_size", 20)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(_title)

	_category = Label.new()
	_category.add_theme_font_size_override("font_size", 13)
	_category.add_theme_color_override("font_color", Color("#a0b1bb"))
	_category.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_category)

	_text.reparent(stack, false)
	_text.fit_content = false
	_text.custom_minimum_size = Vector2.ZERO
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.scroll_active = true


func use_as_hover_tip() -> void:
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_text.fit_content = true
	_text.scroll_active = false


func show_summary(title: String, description: String, color: Color) -> void:
	_title.text = title
	_title.add_theme_color_override("font_color", color)
	_category.hide()
	_identity_badge.hide()
	_text.text = description
	show()
	move_to_front()


func show_item(item: Item, count: int = 1) -> void:
	if item == null:
		hide_tip()
		return
	super.show_item(item, count)
	var path := EQUIPMENT_IDENTITY.icon_path(item)
	_identity_badge.texture = load(path) as Texture2D if not path.is_empty() else null
	_identity_badge.visible = _identity_badge.texture != null
	_title.text = item.display_name
	_title.add_theme_color_override("font_color", Color(QUALITY_COLORS.get(item.quality, "#c0c8d0")))
	_category.text = "%s · ×%d" % [_category_name(item), count]
	_category.show()
	# Reuse the common formatter for effects, equipment stats and description.
	var lines := _text.text.split("\n", true, 2)
	_text.text = lines[2] if lines.size() == 3 else ""
	_text.scroll_to_line(0)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var mouse_click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var tap: bool = event is InputEventScreenTouch and event.pressed
	if mouse_click or tap:
		var local_position: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if not Rect2(Vector2.ZERO, size).has_point(local_position):
			hide_tip()
