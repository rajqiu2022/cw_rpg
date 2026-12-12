extends Control

## Two fixed columns. Align the reputation emblem and its value as one unit.
var _label := Label.new()
var _is_gold: bool
var _icon_center := Vector2.ZERO

func configure(is_gold: bool, bounds: Rect2) -> void:
	_is_gold = is_gold
	position = bounds.position
	size = bounds.size
	mouse_filter = Control.MOUSE_FILTER_PASS
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_color_override("font_color", Color("#f1d494") if is_gold else Color("#c4e2d5"))
	add_child(_label)

func set_amount(amount: int) -> void:
	var digits := str(amount)
	var display := digits
	for i in range(digits.length() - 3, 0, -3):
		display = display.insert(i, ",")
	tooltip_text = ("%s　" % ("金币" if _is_gold else "江湖声望")) + display
	var font := _label.get_theme_font("font")
	var pixels := 21
	var available := size.x - 29.0
	if font.get_string_size(display, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > available:
		display = _compact(amount)
	while pixels > 12 and font.get_string_size(display, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > available:
		pixels -= 1
	var width := ceilf(font.get_string_size(display, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x)
	var left := 0.0 if _is_gold else size.x - width - 29.0
	_icon_center = Vector2(left + 12, size.y / 2.0)
	_label.add_theme_font_size_override("font_size", pixels)
	_label.text = display
	_label.position = Vector2(left + 29, 0)
	_label.size = Vector2(width, size.y)
	queue_redraw()

static func _compact(amount: int) -> String:
	var units := [[1000000000000, "万亿"], [100000000, "亿"], [10000, "万"]]
	for tier in units:
		var unit: int = tier[0]
		if amount >= unit:
			@warning_ignore("integer_division")
			var whole := amount / unit
			@warning_ignore("integer_division")
			var tenth := (amount % unit) / (unit / 10)
			return ("%d.%d" % [whole, tenth] if tenth else str(whole)) + String(tier[1])
	return str(amount)

func _draw() -> void:
	draw_set_transform(_icon_center)
	if _is_gold:
		# Cast brass cash with a square hole, a raised rim, and a lit upper edge.
		draw_circle(Vector2(0,1),11,Color("#49361d"),true,-1,true)
		draw_circle(Vector2.ZERO,10,Color("#eac580"),true,-1,true)
		draw_circle(Vector2.ZERO,8,Color("#a6793e"),true,-1,true)
		draw_arc(Vector2.ZERO,8.8,PI,1.8*PI,20,Color("#fff0bd"),1.5,true)
		draw_rect(Rect2(-3.5,-3.5,7,7),Color("#f3d191"))
		draw_rect(Rect2(-2.5,-2.5,5,5),Color("#152127"))
	else:
		# A jade commendation badge suspended above a pair of silk ribbons.
		draw_colored_polygon(PackedVector2Array([Vector2(-6,4),Vector2(-1,6),Vector2(-3,12),Vector2(-5,9),Vector2(-8,10)]),Color("#7da89b"))
		draw_colored_polygon(PackedVector2Array([Vector2(0,6),Vector2(5,4),Vector2(8,10),Vector2(5,9),Vector2(3,12)]),Color("#59847e"))
		var rim := PackedVector2Array([Vector2(0,-12),Vector2(9,-6),Vector2(9,2),Vector2(0,8),Vector2(-9,2),Vector2(-9,-6)])
		draw_colored_polygon(rim,Color("#d9bb82"))
		draw_set_transform(_icon_center,0,Vector2.ONE*0.80)
		draw_colored_polygon(rim,Color("#477872"))
		draw_polyline(PackedVector2Array([Vector2(-6,1),Vector2(-1,-5),Vector2(1,-2),Vector2(3,-4),Vector2(6,1)]),Color("#d7ebca"),1.4,true)
