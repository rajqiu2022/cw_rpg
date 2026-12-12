extends StyleBox

# Draw the ends at a fixed width in UI units at every menu width.
var fill := Color("#16272f")
var rim := Color("#927d52")
var accent := Color("#c7af78")
var focus_ring := false


static func face(background: Color, border: Color, trim: Color, focus := false) -> StyleBox:
	var style = new()
	style.fill = background
	style.rim = border
	style.accent = trim
	style.focus_ring = focus
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


func _draw(canvas: RID, rect: Rect2) -> void:
	var inset := 3.0 if focus_ring else 1.5
	var bounds := rect.grow(-inset)
	var l := bounds.position.x
	var r := bounds.end.x
	var t := bounds.position.y
	var b := bounds.end.y
	var bevel := minf(8, bounds.size.y * 0.25)
	var edge := PackedVector2Array([
		Vector2(l + bevel, t), Vector2(r - bevel, t), Vector2(r, t + bevel),
		Vector2(r, b - bevel), Vector2(r - bevel, b), Vector2(l + bevel, b),
		Vector2(l, b - bevel), Vector2(l, t + bevel)])
	if not focus_ring:
		RenderingServer.canvas_item_add_polygon(canvas, edge, PackedColorArray([fill]))
	edge.append(edge[0])
	RenderingServer.canvas_item_add_polyline(canvas, edge, PackedColorArray([rim]), 1.5, true)
	if focus_ring:
		return
	var middle := bounds.get_center().y
	for side in [-1, 1]:
		var x := l if side == 1 else r
		var mark := PackedVector2Array([
			Vector2(x + side * 6, middle - 4), Vector2(x + side * 10, middle),
			Vector2(x + side * 6, middle + 4)])
		RenderingServer.canvas_item_add_polyline(canvas, mark, PackedColorArray([accent]), 1.5, true)
