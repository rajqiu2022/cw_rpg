extends RefCounted

## Reuses the native town's physical XY, visual elevation and stair layer masks.
const PORTAL_MARGIN := 20.0
const RAMP_APPROACH := 24.0

var _terrain: Node
var _ramps: Array[Dictionary] = []


func _init(terrain: Node) -> void:
	_terrain = terrain
	var layout: Dictionary = terrain.get("data")
	var half_width := float(layout.get("portal_half_width", 0.0)) - PORTAL_MARGIN
	for data: Dictionary in terrain.get("ramps"):
		var top := Vector2(data.top[0], data.top[1])
		var bottom := Vector2(data.bottom[0], data.bottom[1])
		_ramps.append({"top": top, "bottom": bottom, "half_width": half_width,
			"high": int(data.high), "low": int(data.low),
			"top_height": _height(int(data.high)), "bottom_height": _height(int(data.low))})


func ground_from_projection(point: Vector2) -> Vector2:
	for ramp in _ramps:
		var top_y: float = ramp.top.y - ramp.top_height
		var bottom_y: float = ramp.bottom.y - ramp.bottom_height
		if absf(point.x - ramp.top.x) <= ramp.half_width and point.y >= top_y and point.y <= bottom_y:
			var fraction := inverse_lerp(top_y, bottom_y, point.y)
			return Vector2(point.x, lerpf(ramp.top.y, ramp.bottom.y, fraction))
	var heights: Array = _terrain.get("heights")
	for level in range(heights.size() - 1, -1, -1):
		var candidate := point + Vector2(0, float(heights[level]))
		if _level(candidate) == level:
			return candidate
	return Vector2.INF


func collision_mask(point: Vector2) -> int:
	var ramp := _ramp_at(point)
	if ramp.is_empty():
		return 8 | _layer(_level(point))
	return 8 | _layer(ramp.low) | _layer(ramp.high)


func visual_height(point: Vector2) -> float:
	var ramp := _ramp_at(point)
	if ramp.is_empty():
		return _height(_level(point))
	var fraction := clampf(inverse_lerp(ramp.top.y, ramp.bottom.y, point.y), 0.0, 1.0)
	return lerpf(ramp.top_height, ramp.bottom_height, fraction)


func connects(from: Vector2, to: Vector2) -> bool:
	var a := _ramp_at(from)
	var b := _ramp_at(to)
	if _level(from) != _level(to):
		return not a.is_empty() and a == b
	if a == b:
		return true
	# The native actor may enter or leave a staircase through its ends only.
	var ramp := b if a.is_empty() else a
	var outside := from if a.is_empty() else to
	return outside.y <= ramp.top.y - 1.0 or outside.y >= ramp.bottom.y + 1.0


func _ramp_at(point: Vector2) -> Dictionary:
	for ramp in _ramps:
		if absf(point.x - ramp.top.x) <= ramp.half_width and point.y >= ramp.top.y - RAMP_APPROACH and point.y <= ramp.bottom.y + RAMP_APPROACH:
			return ramp
	return {}


func _level(point: Vector2) -> int:
	return _terrain.call("level_at", point)


func _layer(level: int) -> int:
	return _terrain.call("layer", level)


func _height(level: int) -> float:
	return _terrain.call("elevation", level)
