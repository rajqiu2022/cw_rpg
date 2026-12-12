extends RefCounted
## Enemy-only travel and body accents. Authored dash, flurry and wolf-king
## sequences bypass these profiles. No independent damage or combat timers.
const Flourish := preload("res://scripts/battle/martial_flourish.gd")
enum Style { NONE, CUT, HEAVE, SWEEP, THRUST, PUSH, BOUND, DIVE, COIL, FLICK, SIGNAL }

static func profile(move: Skill) -> Style:
	if move == null or move.skill_id in [&"basic_attack", &"wolf_king_pounce"] or move.motion_style in [Skill.MotionStyle.DASH_THROUGH, Skill.MotionStyle.SHADOW_FLURRY]:
		return Style.NONE
	match move.skill_id:
		&"animal_eagle_dive": return Style.DIVE
		&"animal_serpent_strike": return Style.COIL
		&"animal_bear_rake", &"zhao_broken_gate_strike", &"gufeng_fuhu", &"gufeng_liedi", &"heavy_swing", &"examiner_staff_press", &"tang_staff_breaker": return Style.HEAVE
		&"animal_lion_sweep", &"lieyun_break_formation", &"zhao_black_wind_sweep", &"tang_staff_sweep", &"examiner_staff_sweep", &"lingyue_duty_form": return Style.SWEEP
		&"ch5_false_banner_signal", &"ch8_su_teapot_meridian_rain", &"huashan_qunfeng_luozhao": return Style.SIGNAL
		&"fake_liuyun_ambush_slash", &"zhao_wrist_cut": return Style.THRUST
	match Flourish.attack_style(move):
		&"claw": return Style.BOUND
		&"thrust", &"staff": return Style.THRUST
		&"palm": return Style.PUSH
		&"hidden", &"throwing": return Style.FLICK
	return Style.CUT

# X is relative to the direction of attack. Y is vertical lift in stage units.
static func _offset(style: Style, t: float, stationary: bool) -> Vector2:
	var wave := sin(PI*t)
	if stationary:
		match style:
			Style.SIGNAL: return Vector2(-12, -29)*wave
			Style.PUSH: return Vector2(-36, 9)*wave
			_: return Vector2(-24*sin(TAU*t), 6*wave)
	match style:
		Style.HEAVE: return Vector2(-29, -50)*wave
		Style.SWEEP: return Vector2(-18*wave, 14*sin(TAU*t))
		Style.THRUST: return Vector2(-50, 6)*wave
		Style.PUSH: return Vector2(-26, 9)*wave
		Style.BOUND: return Vector2(0, -75*wave)
		Style.DIVE: return Vector2(-12*wave, -135*sin(PI*sqrt(t)))
		Style.COIL: return Vector2(-48*wave, 12*sin(TAU*t))
		_: return Vector2(0,-16*wave)

static func strike(actor: BattleActor, destination: Vector2, stationary: bool) -> void:
	var style: Style = actor.enemy_motion
	var side := actor._attack_direction
	var start := actor.position
	var wind := 0.10
	var travel := 0.38
	var draw_back := 20.0
	var lean := 0.09
	match style:
		Style.HEAVE, Style.SIGNAL:
			wind = 0.17
			travel = 0.46
			lean = 0.14
		Style.THRUST, Style.COIL:
			draw_back = 38.0
			wind = 0.13
			travel = 0.29
		Style.FLICK:
			travel = 0.20
			lean = 0.12
		Style.DIVE, Style.BOUND:
			wind = 0.15
			lean = 0.15
		Style.SWEEP:
			draw_back = 28.0
			lean = 0.13
	if stationary and style != Style.FLICK:
		travel = 0.28
	var wind_pos := start + Vector2(-side*draw_back, 6)
	var frames := actor.attack_frames
	var impact := frames.size()/2
	actor._manual_animation = true
	actor._reset_idle_motion()
	actor._set_artwork_texture(actor.artwork.texture)
	var motion := actor.create_tween()
	motion.tween_property(actor, "position", wind_pos, wind*actor._action_time_scale).set_trans(Tween.TRANS_SINE)
	motion.parallel().tween_property(actor.artwork, "rotation", -side*lean, wind*actor._action_time_scale)
	motion.tween_method(func(t: float) -> void:
		var u := t*t if style in [Style.THRUST, Style.COIL, Style.DIVE] else smoothstep(0.0, 1.0, t)
		var offset := _offset(style,t,stationary)
		actor.position = wind_pos.lerp(destination,u) + Vector2(side*offset.x,offset.y)
		actor.artwork.rotation = side*lean*(2.0*smoothstep(0.32,0.87,t)-1.0)
		var pose_start := 0.0 if stationary else 0.58
		if not frames.is_empty() and t >= pose_start:
			var pose := int((t-pose_start)/(1.0-pose_start)*impact)
			actor._set_artwork_texture(frames[mini(pose,impact)])
		elif not actor.move_frames.is_empty() and not stationary:
			var step := int(t*actor.move_frames.size()*2.0) % actor.move_frames.size()
			actor._set_artwork_texture(actor.move_frames[step])
	, 0.0, 1.0, travel*actor._action_time_scale)
	await motion.finished
	actor.position = destination
	actor._reset_idle_motion()
	actor._manual_animation = false
	if frames.is_empty():
		actor.show_ready_pose()
	elif stationary:
		actor._set_visual_state(frames.slice(impact), 0.09*actor._action_time_scale)
		actor._stationary_follow_through = true
	else:
		actor._set_visual_state([frames[impact]], actor.READY_CYCLE_SECONDS)
	actor.strike_reached.emit()

static func retreat(actor: BattleActor) -> void:
	var start := actor.position
	var lift := 10.0
	var duration := 0.29
	match actor.enemy_motion:
		Style.DIVE, Style.BOUND:
			lift = 61.0
			duration = 0.35
		Style.HEAVE, Style.PUSH:
			lift = 0.0
			duration = 0.34
		Style.THRUST, Style.COIL:
			lift = 23.0
			duration = 0.22
	actor._manual_animation = true
	var back := actor.create_tween()
	back.tween_method(func(t: float) -> void:
		actor.position = start.lerp(actor._home_position, smoothstep(0,1,t)) + Vector2.UP*lift*sin(PI*t)
		if not actor.move_frames.is_empty():
			var step := int(t*actor.move_frames.size()*2) % actor.move_frames.size()
			actor._set_artwork_texture(actor.move_frames[-1-step])
	, 0.0, 1.0, duration*actor._action_time_scale)
	await back.finished
	actor.position = actor._home_position
	actor._manual_animation = false
