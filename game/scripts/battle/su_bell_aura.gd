extends Node2D

# 钟波贴着脚下石板扩散。用确定性相位，演出不影响命中和暴击随机序列。
var _time := 0.0
var _wave := 1.0
var _strength := 0.48
var _ink := Color("#ffbe63")


func advance(unleashed: bool) -> void:
	_wave = 0.0
	_strength = 1.0 if unleashed else 0.78
	if unleashed:
		_ink = Color("#ff5626")


func _process(delta: float) -> void:
	_time += delta
	_wave = minf(1.0, _wave + delta * 1.2)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.22))
	for i in range(5):
		draw_circle(Vector2.ZERO, 145 - i * 21, Color(_ink, 0.075 * _strength))
	for i in range(3):
		var start := _time * (0.38 if i != 1 else -0.55) + i * TAU / 3
		draw_arc(Vector2.ZERO, 125 + i * 9, start, start + 4.2, 48, Color(_ink, _strength * 0.85), 3.0, true)
	if _wave < 1.0:
		draw_arc(Vector2.ZERO, 118 + 178 * _wave, 0, TAU, 96, Color("#ffdf99", 1.0 - _wave), 7.0, true)
	draw_set_transform(Vector2.ZERO)
	for i in range(44):
		var t := fposmod(_time * (0.38 + 0.04 * (i % 5)) + i * 0.617, 1.0)
		var x := sin(i * 18.3) * (132.0 - 38.0 * t) + 13.0 * sin(7.0 * t + i)
		var pos := Vector2(x, -t * (145 + 88 * _strength))
		var alpha := sin(PI * t) * _strength
		var tail := Vector2(3.0 * sin(i + 4.0 * t), (3.0 + i % 8) * _strength)
		draw_line(pos, pos + tail, Color(_ink, alpha * 0.8), 1.3, true)
		draw_circle(pos, 3.0, Color(_ink, alpha * 0.2))
		draw_circle(pos, 1.25, Color("#ffedaf", alpha))
