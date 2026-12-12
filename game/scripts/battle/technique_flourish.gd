extends "res://scripts/battle/martial_flourish.gd"
## Local accents for green, blue and purple moves. The atlas owns the main silhouette;
## these strokes follow the actor and resolve on the same frame as the atlas.
var epic := false
var light := false
var art: StringName
var recovering_hp := false
var recovering_mp := false
var launch := Vector2.ZERO

func atlas_scale() -> float:
	if light:
		return 0.70 if form == Form.CLAW else 0.51
	return 0.84 if epic else 0.68

func begin(actor: BattleActor, move: Skill, hostile: bool) -> void:
	_attach(actor)
	skill_id = move.skill_id
	foe = hostile
	epic = move.quality == Skill.Quality.EPIC
	light = move.quality == Skill.Quality.UNCOMMON
	linger = 0.21 if light else (0.43 if epic else 0.30)
	if move.kind in [Skill.Kind.BUFF, Skill.Kind.HEAL]:
		form = Form.WARD
		art = move.active_effect_type
		match skill_id:
			&"huashan_zixia_ninggang":
				art = &"burst"
				ink = Color("ca86ff")
			&"gufeng_jingang_buhuai":
				art = &"guard"
				ink = Color("ffb147")
			&"cold_ridge_guard_breath": ink = Color("83caff")
			&"lingyue_tayue_lingbo": ink = Color("97aaff")
			&"mingwu_mingwu_bu": ink = Color("c897ff")
			&"wanderer_canglang_art", &"wudang_xuanwu_ge": ink = Color("58d6ed")
			_: ink = Color("58e9a2")
	else:
		var style := attack_style(move)
		match style:
			&"claw":
				form = Form.CLAW
				ink = Color("ffb472")
				if skill_id == &"animal_serpent_strike": ink = Color("9ed67a")
				if skill_id == &"animal_eagle_dive": ink = Color("daebff")
			&"thrust":
				form = Form.THRUST
				ink = Color("ffdc9d")
			&"staff":
				form = Form.PILLAR
				ink = Color("ffcc6d") if not epic else Color("56ccff")
			&"blade", &"dao":
				form = Form.EDGE
				ink = Color("ff9852") if not epic else Color("ff5c46")
				if skill_id == &"snow_pass_returning_blade": ink = Color("a8dbff")
			&"palm":
				form = Form.PALM
				ink = Color("4ed5dc") if not epic else Color("ffbb43")
			&"hidden", &"throwing":
				form = Form.MIST
				ink = Color("a882ff") if not epic else Color("ff4361")
				if skill_id in [&"toxic_needle", &"mingwu_counterseal_needles"]: ink = Color("96dd50")
			_:
				ink = Color("59ceff") if not epic else Color("b198ff")
	glint = ink.lerp(Color.WHITE, 0.76)

func release(targets: Array[Control], seconds: float) -> void:
	super.release(targets, seconds)
	if seconds > 0 and not destinations.is_empty():
		var side := signf(destinations[0].x - origin.x)
		launch = get_global_transform_with_canvas().affine_inverse() * caster.effect_anchor(false, side)

# A passive proc follows the actor back home, separate from the current cast.
func recover(actor: BattleActor, hp: bool, mp: bool) -> void:
	_attach(actor)
	recovering_hp = hp
	recovering_mp = mp
	released = true
	linger = 0.38

func _draw() -> void:
	if recovering_hp or recovering_mp:
		if is_instance_valid(caster):
			var at := get_global_transform_with_canvas().affine_inverse() * caster.effect_anchor(false)
			if recovering_hp: _wisp(at, -1, Color("5bf39d"))
			if recovering_mp: _wisp(at, 1, Color("59caff"))
		return
	if not released:
		if not light:
			_gather()
		return
	for i in destinations.size():
		var point := destinations[i]
		var side := -1.0 if point.x < origin.x else 1.0
		if age < flight:
			var head := launch.lerp(point, pow(age / flight, 2))
			var tail := head.move_toward(launch, 52.0 if light else (150.0 if epic else 90.0))
			_stroke(tail, head, Vector2.ZERO, 2.0 if light else 4.0, 0.86)
			if epic:
				_stroke(tail + Vector2(0,18), head, Vector2(0,8), 2.3, 0.68)
			continue
		var t := clampf((age - flight) / linger, 0.0, 1.0)
		if light:
			_light_contact(point, floors[i], side, t)
		elif form == Form.WARD:
			_aura(point, floors[i], t)
		else:
			_contact(point, floors[i], side, t)

func _wisp(at: Vector2, side: float, hue: Color) -> void:
	ink = hue
	glint = ink.lightened(0.75)
	var t := clampf(age / linger, 0.0, 1.0)
	var tip := at + Vector2(side * (35 + 25*sin(PI*t)), 72 - 122*t)
	_stroke(tip + Vector2(-22*side, 62), tip, Vector2(14*side,0), 3.8, sin(PI*t))
	draw_circle(tip, 3, Color(glint, sin(PI*t)))

func _gather() -> void:
	var side := -1.0 if foe else 1.0
	var strength := minf(age * 8, 1.0) * (0.86 if epic else 0.55)
	if form == Form.WARD:
		_orbit(foot, 69, 14, age*11, strength)
		if epic:
			_orbit(origin, 71, 22, -age*9, strength*0.75)
	elif trail.size() > 1:
		var tail := origin.move_toward(trail[0], 315 if epic else 145)
		_stroke(tail, origin, Vector2(0,22), 5.5 if epic else 3.0, strength*0.8)
		if epic:
			_stroke(tail.lerp(origin,0.26)+Vector2(0,24), origin, Vector2(0,26), 2.6, strength*0.56)
	var focus := origin + Vector2(32*side, 10)
	for i in (5 if epic else 3):
		var u := fmod(age*2.8 + i*0.38, 1.0)
		var ray := Vector2.from_angle(i*2.4 + age*3)
		var tip := focus + ray*94*(1-u)
		_stroke(tip+ray*36, tip, ray.orthogonal()*6, 2.4, strength*sin(PI*u))

func _light_contact(point: Vector2, ground: Vector2, side: float, t: float) -> void:
	var fade := 1.0 - t*t
	var r := 36.0 + 46.0*t
	match form:
		Form.CLAW:
			for i in [-1, 0, 1]:
				var p := point + Vector2(i*16,0)
				_stroke(p-Vector2(side*30,52), p+Vector2(side*24,r), Vector2(side*13,0), 2.6, fade)
		Form.PILLAR:
			_orbit(ground, r*1.13, r*0.24, 4*t, fade*0.8)
		Form.PALM:
			_orbit(point, r*0.78, r, 5*t, fade*0.75)
		Form.MIST, Form.THRUST:
			_stroke(point-Vector2(side*89,5), point+Vector2(side*r,0), Vector2.ZERO, 3.4, fade)
		_:
			var axis := Vector2(74*side, 70 if form == Form.EDGE else -59)
			_stroke(point-axis, point+axis*(0.55+t), Vector2(0,30), 4.2, fade)

func _contact(point: Vector2, ground: Vector2, side: float, t: float) -> void:
	var reach := 1.0 if epic else 0.74
	var fade := 1.0 - t*t
	var ease := 1.0 - pow(1.0-t, 3)
	var center := point
	match form:
		Form.THRUST:
			_stroke(point-Vector2(side*162,0), point+Vector2(side*ease*112,0), Vector2.ZERO, 6.0, fade)
		Form.PILLAR:
			center = ground
			var r := (42 + 121*ease)*reach
			_orbit(ground, r, r*0.23, 5*t, fade)
			if epic: _orbit(ground, r*0.77, r*0.17, PI-7*t, fade)
			for s in [-1.0, 1.0]:
				_stroke(ground, ground+Vector2(s*r,-r*0.63), Vector2(0,23), 5*reach, fade)
		Form.PALM:
			var r := (29 + 111*ease)*reach
			_orbit(point, r*0.71, r, 7*t, fade)
			_orbit(point, r, r*0.74, PI-6*t, fade*0.7)
		Form.MIST:
			for i in (5 if epic else 3):
				var line := Vector2(side, (i- (2 if epic else 1))*0.28)
				_stroke(point-line*(138-105*ease), point+line*(27+82*ease), Vector2.ZERO, 3.3*reach, fade)
		_:
			var down := form == Form.EDGE
			var axis := Vector2(side*124, 128 if down else -93)*reach
			var bend := Vector2(42*side, -48 if down else 48)*reach
			_stroke(point-axis, point+axis*(0.38+0.82*ease), bend*(0.3+t), 10*reach, fade)
			if epic:
				var echo := Vector2(axis.x, -axis.y*0.72)
				_stroke(point-echo, point+echo*ease, Vector2(0, -29), 6, fade*minf(t*6,1))
				if skill_id == &"huashan_lanhui_sandie":
					_stroke(point-Vector2(164*side,0), point+Vector2(173*side,0), Vector2(0,26), 5, fade*smoothstep(0.2,0.4,t))
	for i in (11 if epic else 6):
		var ray := Vector2.from_angle(i*2.4+0.45)
		if form == Form.PILLAR: ray.y = -absf(ray.y)
		var tip := center + ray*(20 + (78 + i%4*29)*ease)*reach
		draw_line(tip-ray*(17*fade),tip,Color(glint,fade),1.8,true)

func _aura(point: Vector2, ground: Vector2, t: float) -> void:
	var fade := 1.0-t*t
	var reach := 1.0 if epic else 0.80
	var radius := (74 + 29*sin(PI*t))*reach
	_orbit(ground, radius, radius*0.22, t*7, fade)
	if art in [&"guard", &"heal_guard"]:
		for side in [-1.0, 1.0]:
			var bottom := ground + Vector2(side*20,0)
			var top := point + Vector2(side*18,-105)
			_stroke(bottom, top, Vector2(side*radius*0.8,0), 8*reach, fade)
		_orbit(point, radius, 34, PI-t*5, fade*0.74)
	if art in [&"heal", &"heal_guard"]:
		for i in (12 if epic else 8):
			var angle := i*2.4 + t*1.8
			var petal := ground + Vector2(cos(angle)*radius, -t*170 - (i%4)*17)
			var ray := Vector2.from_angle(angle)*9
			_stroke(petal-ray, petal+ray, ray.orthogonal()*0.32, 3.3, fade)
	elif art == &"initiative":
		for i in 3:
			var at := ground - Vector2(0, 15+i*41+t*46)
			_stroke(at-Vector2(158,25), at+Vector2(87,0), Vector2(0,43), 5, fade)
	elif art == &"burst":
		for i in 7:
			var ray := Vector2.from_angle(PI+(i+1)*PI/8)
			_stroke(ground+ray*36, ground+ray*(102+t*159), ray.orthogonal()*22, 6, fade)
