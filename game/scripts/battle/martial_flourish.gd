extends Node2D
## One action, in BattleVfxLayer coordinates. No damage callbacks, timers on the
## combatants, screen transforms or random numbers from the combat RNG.
enum Form { SWORD, EDGE, SPIRAL, PILLAR, PALM, MIST, RAIN, CLAW, WARD, THRUST }

# Several enemy moves reuse an atlas but have no weapon restriction. Classify
# the action itself, not the atlas (a shield bash also uses heavy_swing).
static func attack_style(move: Skill) -> StringName:
	match move.skill_id:
		&"animal_tiger_pounce", &"animal_eagle_dive", &"animal_lion_sweep", &"animal_bear_rake", &"wolf_rending_bite", &"wolf_king_pounce":
			return &"claw"
		&"animal_serpent_strike", &"militia_level_spear", &"huashan_xixian", &"ch7_wrist_tap":
			return &"thrust"
		&"wanderer_surging_rod", &"ch5_false_banner_signal":
			return &"staff"
		&"tomb_guard_shield_bash", &"imperial_pei_bind", &"wanderer_shatter_palm":
			return &"palm"
		&"mingwu_counterseal_needles", &"ch8_xueying_shadow_fan":
			return &"hidden"
		&"wanderer_armor_breaker", &"gufeng_kouguan", &"gufeng_kaishan_yidao", &"heavy_swing", &"lieyun_break_formation", &"fake_liuyun_ambush_slash", &"fake_liuyun_return_cut", &"masked_crosscut":
			return &"blade"
	return move.get_martial_category()
var form := Form.SWORD
var ink := Color("53cdff")
var glint := Color("fff6cb")
var caster: BattleActor
var skill_id: StringName
var foe := false
var age := 0.0
var origin := Vector2.ZERO
var foot := Vector2.ZERO
var trail := PackedVector2Array()
var destinations: Array[Vector2] = []
var floors: Array[Vector2] = []
var flight := 0.0
var released := false
var linger := 0.49

func _attach(actor: BattleActor) -> void:
	caster = actor
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive
	_follow()

func begin(actor: BattleActor, move: Skill, hostile: bool) -> void:
	_attach(actor)
	skill_id = move.skill_id
	foe = hostile
	match skill_id:
		&"ch8_su_teapot_meridian_rain":
			form = Form.RAIN
			ink = Color("48e5cf")
		&"wanderer_vajra_mind":
			form = Form.WARD
			ink = Color("ffb83a")
		&"wolf_king_pounce", &"wolf_rending_bite":
			form = Form.CLAW
			ink = Color("ff6336")
		&"wudang_taiji_liangyi", &"wudang_taiji_sword", &"wanderer_wandering_dragon":
			form = Form.SPIRAL
			ink = Color("54edd9")
		&"lingyue_hanshuang_wan_zhen", &"heaven_pillar_staff", &"examiner_staff_press", &"examiner_staff_sweep":
			form = Form.PILLAR
			ink = Color("89caff") if skill_id == &"lingyue_hanshuang_wan_zhen" else Color("ffc54c")
		&"mingwu_yinying_duoming", &"ch8_xueying_shadow_fan", &"mingwu_wuyin_sanshi", &"mingwu_saofeng", &"toxic_needle", &"mingwu_counterseal_needles":
			form = Form.MIST
			ink = Color("b787ff") if skill_id != &"toxic_needle" else Color("89d748")
		&"canghai_zhenyue_palms", &"secret_five_venom_palm", &"wanderer_shatter_palm":
			form = Form.PALM
			ink = Color("85e234") if skill_id == &"secret_five_venom_palm" else Color("ffb537")
		_:
			if move.kind in [Skill.Kind.BUFF, Skill.Kind.HEAL]:
				form = Form.WARD
				ink = Color("cd82ff") if skill_id == &"huashan_zixia_shengong" else Color("60e4c5")
			elif attack_style(move) == &"palm":
				form = Form.PALM
				ink = Color("ffa546")
			elif attack_style(move) == &"staff":
				form = Form.PILLAR
				ink = Color("ffb14c")
			elif hostile or attack_style(move) == &"blade":
				form = Form.EDGE
				ink = Color("ff5327") if hostile else Color("ffa528")
			elif skill_id == &"huashan_jianduan_qianshan":
				ink = Color("c5a0ff")
	glint = ink.lerp(Color.WHITE, 0.74)

func _follow() -> void:
	var inv := get_global_transform_with_canvas().affine_inverse()
	origin = inv * caster.effect_anchor(false)
	foot = inv * caster.effect_anchor(true)
	if trail.is_empty() or trail[-1].distance_to(origin) > 8:
		trail.append(origin)
	if trail.size() > 9:
		trail.remove_at(0)

func release(targets: Array[Control], seconds: float) -> void:
	_follow()
	var inv := get_global_transform_with_canvas().affine_inverse()
	for unit in targets:
		if unit is BattleActor:
			destinations.append(inv * unit.effect_anchor(false))
			floors.append(inv * unit.effect_anchor(true))
	flight = seconds
	age = 0.0
	released = true

func _process(delta: float) -> void:
	age += delta
	if not is_instance_valid(caster) or age > (flight + linger if released else 4.0):
		queue_free()
		return
	if not released:
		_follow()
	queue_redraw()

# Tapered brushstroke, with a coloured penumbra and a fine hot edge.
func _stroke(a: Vector2, b: Vector2, bend: Vector2, width: float, alpha: float) -> void:
	if alpha <= 0.01 or a.distance_squared_to(b) < 36.0:
		return
	# Keep both edges monotone along the chord, even when the first frame
	# of a sweep is shorter than its width.
	var normal := (b-a).normalized().orthogonal()
	bend = normal * clampf(bend.dot(normal), -a.distance_to(b)*0.45, a.distance_to(b)*0.45)
	var points := PackedVector2Array()
	var other := PackedVector2Array()
	var spine := PackedVector2Array()
	for i in 17:
		var u := i / 16.0
		var mid := a.lerp(b,u) + bend * (4.0 * u * (1.0-u))
		var w := width * sin(PI*u) * (0.35 + u)
		points.append(mid + normal*w)
		other.append(mid - normal*w)
		spine.append(mid)
	other.reverse()
	points.append_array(other.slice(1,16))
	draw_polyline(spine, Color(ink, 0.045*alpha), width*5.0, true)
	draw_polyline(spine, Color(ink, 0.14*alpha), width*2.6, true)
	draw_colored_polygon(points, Color(ink, 0.56*alpha))
	draw_polyline(spine, Color(glint, 0.84*alpha), 1.7, true)

func _orbit(center: Vector2, radius: float, height: float, angle: float, alpha: float) -> void:
	if radius < 1.0: return
	var pts := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 37:
		var u := float(i)/36.0
		pts.append(center + Vector2.from_angle(angle + u*4.6) * Vector2(radius,height))
		colors.append(Color(ink.lerp(glint,u), alpha*u))
	draw_polyline_colors(pts,colors,3.5,true)
	draw_polyline_colors(pts,colors,2.0,true)

func _draw() -> void:
	if trail.size() >= 2 and (not released or age < 0.15):
		var colors := PackedColorArray()
		for i in trail.size():
			colors.append(Color(ink,0.44*i/trail.size() * (1.0-age/0.15 if released else 1.0)))
		draw_polyline_colors(trail,colors,11.0,true)
		draw_polyline_colors(trail,colors,2.0,true)
	if not released:
		var power := smoothstep(0.0,0.26,age)
		var spin := age * (-6.0 if foe else 6.0)
		if caster.combat_clip != "fast_leap":
			_orbit(foot, 112.0*power, 24.0*power, spin, power*0.51)
			_orbit(foot-Vector2(0,8), 87.0*power, 18.0*power, PI-spin, power*0.30)
		for i in 3:
			var theta := spin * 0.42 + TAU*i/3.0
			var rim := Vector2.from_angle(theta)
			var sweep := rim.orthogonal()
			var center := origin + rim*(170.0-56.0*power)
			if form == Form.SWORD or form == Form.MIST:
				_stroke(center+rim*74,center-rim*54,Vector2.ZERO,5,power*0.74)
			else:
				_stroke(center-sweep*93,center+sweep*93,rim*41,5,power*0.63)
		for i in 22:
			var u := fmod(age*1.45+i*0.618,1.0)
			var dir := Vector2.from_angle(i*1.72 + u*1.2)
			var pos := origin + dir * (155.0 - u*119.0)
			draw_line(pos,pos + dir.rotated(-0.48)*14,Color(ink,power*sin(PI*u)),2.2,true)
		return
	for i in destinations.size():
		var end := destinations[i]
		if flight > 0.0 and age < flight:
			_cast(end, age/flight)
		elif age >= flight:
			_bloom(end, floors[i], (age-flight)/0.49)

func _cast(end: Vector2, t: float) -> void:
	var side := signf(end.x-origin.x)
	var from := origin + Vector2(side*50.0,0)
	if form == Form.RAIN:
		# Three rising streams fan out and break into a shower over each slot.
		for i in 3:
			var crest := end + Vector2(98.0*(i-1), -365.0)
			var head := smoothstep(0,0.59,t)
			var tail := smoothstep(0.17,0.79,t)
			var arch := Vector2(0,-140.0-i*32.0)
			var a := from.lerp(crest,tail)+arch*4.0*tail*(1.0-tail)
			var b := from.lerp(crest,head)+arch*4.0*head*(1.0-head)
			_stroke(a,b,arch*pow(head-tail,2),5,0.78)
		for i in 13:
			var drop := smoothstep(0.46+0.035*(i%4),1.0,t)
			var start := end + Vector2(side*(i*22.0-166.0),-350.0-i%4*20.0)
			var to := start + Vector2(side*60.0,430.0)
			_stroke(start.lerp(to,maxf(0,drop-0.29)),start.lerp(to,drop),Vector2.ZERO,2.7,0.92)
		return
	if form == Form.WARD:
		return
	if form == Form.PILLAR:
		from = end + Vector2(0,-480)
	if form in [Form.EDGE, Form.PALM, Form.CLAW]:
		var axis := (end-from).normalized()
		var across := axis.orthogonal() * (66.0+78.0*t)
		var front := from.lerp(end,t)
		_stroke(front-across,front+across,axis*80,14,0.92)
		_stroke(front-across*0.8-axis*31,front+across*0.8-axis*31,axis*56,6,0.48)
	var count := 3 if form in [Form.MIST,Form.SWORD,Form.SPIRAL] else 1
	for i in count:
		var spread := i-1 if count == 3 else 0
		var offset := Vector2(0,spread*76.0)
		var head := from.lerp(end,t) + offset*sin(t*PI)
		var k := maxf(t-0.66,0.0)
		var tail := from.lerp(end,k) + offset*sin(k*PI)
		if head.distance_to(tail)>6:
			_stroke(tail,head,offset*0.38*t,7 if count==3 else 15,0.88)

func _bloom(end: Vector2, ground: Vector2, t: float) -> void:
	var alpha := 1.0-smoothstep(0.14,1.0,t)
	var burst := 1.0-pow(1.0-t,3.0)
	var side := -1.0 if foe else 1.0
	var reach := 72.0+burst*135.0
	match form:
		Form.EDGE, Form.CLAW, Form.SWORD, Form.MIST:
			var count := 3 if form != Form.EDGE else 1
			if skill_id == &"wanxiang_breaking_sword":
				count = 9
			for i in count:
				var phase := t-i*0.049
				if phase <= 0: continue
				var angle := 0.94 if form == Form.EDGE else i*2.42-0.51
				var offset := Vector2.ZERO
				if form == Form.CLAW:
					angle = 1.0
					offset = Vector2((i-1)*44,0)
				if skill_id in [&"zhao_black_wind_sweep",&"zhao_wrist_cut"]:
					angle = -0.21
				var axis := Vector2(cos(angle)*side,sin(angle))
				var center := end+offset
				var bow := axis.orthogonal() * (70.0 if form==Form.EDGE else 24.0)
				var a := center-axis*reach
				var b := center+axis*reach
				_stroke(a,a.lerp(b,smoothstep(0,0.16,phase)),bow*burst,16 if form==Form.EDGE else 6,alpha*(1.0-smoothstep(0.19,0.6,phase)))
		Form.PILLAR, Form.PALM, Form.RAIN:
			_orbit(ground, 225*burst, 52*burst, t*5,alpha)
			_orbit(ground, 164*burst, 33*burst, PI+t*5,alpha)
			if form == Form.PILLAR:
				for i in 3:
					var base := ground+Vector2((i-1)*68,0)
					_stroke(base,base-Vector2(0,reach*(1.68 if i==1 else 1.0)),Vector2.ZERO,10,alpha)
		Form.SPIRAL, Form.WARD:
			for i in 3:
				_orbit(end,reach*0.72,reach*0.72,TAU*i/3+t*7,alpha*0.67)
			_orbit(ground,reach,reach*0.23,-t*6,alpha)
	for i in 23:
		var ray := Vector2.from_angle(i*2.4)
		var particle := end + ray * (18.0+burst*(65.0 + i%7*26.0)) + Vector2(0,60*t*t)
		draw_line(particle,particle-ray*(3.0+(1.0-t)*26.0),Color(glint,alpha*0.87),1.8,true)
