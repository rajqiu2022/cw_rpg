extends Node2D

const WATER_RING := preload("res://art/ui/field_hud/click_walk_water_ring.png")
const WATER_DROP := preload("res://art/ui/field_hud/click_walk_water_drop.png")
const PERSPECTIVE := 0.47
const VISIBLE_SECONDS := 2.0
const FALL_SECONDS := 0.16
const FADE_SECONDS := 0.7


func play(reachable: bool) -> void:
	z_index = 500
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var lifetime := create_tween()
	if reachable:
		var drop := Sprite2D.new()
		drop.name = "WaterDrop"
		drop.texture = WATER_DROP
		drop.scale = Vector2.ONE * (19.0 / WATER_DROP.get_height())
		drop.position.y = -36.0
		add_child(drop)
		lifetime.tween_property(drop, "position:y", -8.0, FALL_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		lifetime.tween_callback(drop.queue_free)
		lifetime.tween_callback(_splash)
		lifetime.tween_interval(VISIBLE_SECONDS - FALL_SECONDS)
	else:
		_ripple(52.0, 35.0, Color(0.88, 0.44, 0.34, 0.88), 0.0)
		lifetime.tween_interval(VISIBLE_SECONDS)
	lifetime.tween_callback(queue_free)


func _splash() -> void:
	_ripple(21.0, 99.0, Color(0.96, 0.84, 0.69), FALL_SECONDS)
	_spray_drop(Vector2(-21.0, -3.0), 11.0, 7.0)
	_spray_drop(Vector2(15.0, -9.0), 15.0, 8.0)
	_spray_drop(Vector2(25.0, 4.0), 8.0, 6.0)


func _ripple(from: float, to: float, tint: Color, elapsed: float) -> void:
	var ring := Sprite2D.new()
	ring.name = "WaterRing"
	ring.texture = WATER_RING
	ring.scale = _ring_scale(from)
	ring.modulate = tint
	add_child(ring)
	var spread := ring.create_tween()
	spread.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	spread.tween_property(ring, "scale", _ring_scale(to), 0.46)
	if to > from:
		spread.tween_property(ring, "scale", _ring_scale(to * 0.65), 0.37)
		spread.tween_property(ring, "scale", _ring_scale(to * 1.06), 0.40)
		spread.tween_property(ring, "scale", _ring_scale(to * 0.73), 0.30)
		spread.tween_property(ring, "scale", _ring_scale(to * 0.95), VISIBLE_SECONDS - elapsed - 1.53)
	ring.create_tween().tween_property(ring, "modulate:a", 0.0, FADE_SECONDS).set_delay(
		VISIBLE_SECONDS - elapsed - FADE_SECONDS
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _spray_drop(landing: Vector2, height: float, size: float) -> void:
	var bead := Sprite2D.new()
	bead.texture = WATER_DROP
	bead.scale = Vector2.ONE * (size / WATER_DROP.get_height())
	bead.rotation = landing.x * 0.022
	add_child(bead)
	var arc := bead.create_tween()
	arc.tween_method(func(progress: float) -> void:
		bead.position = landing * progress
		bead.position.y -= height * 4.0 * progress * (1.0 - progress)
		bead.modulate.a = 1.0 - progress * progress
	, 0.0, 1.0, 0.35)
	arc.tween_callback(bead.queue_free)


func _ring_scale(diameter: float) -> Vector2:
	return Vector2(1.0, PERSPECTIVE) * (diameter / WATER_RING.get_width())
