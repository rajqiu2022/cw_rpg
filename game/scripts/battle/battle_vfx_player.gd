class_name BattleVfxPlayer
extends Control

const DRAGON_SHEET := "res://art/characters/combat_forms_20261112/dragon.png"
const DRAGON_FRAMES := [Rect2(0, 0, 768, 512), Rect2(768, 0, 768, 512), Rect2(0, 512, 815, 512), Rect2(815, 512, 721, 512)]
const DRAGON_EDGE := preload("res://art/characters/combat_forms_20261112/dragon_edge.gdshader")
const ANIMAL_CONTACT := "res://art/battle_vfx/basic_weapon_v1/vfx_basic_blade_4frame_v1.png"
const ANIMAL_IMPACT := "res://art/battle_vfx/basic_weapon_v1/vfx_basic_palm_4frame_v1.png"

const EFFECTS: Dictionary = {
	&"buff": {"sheet": "res://art/battle_vfx/vfx_taiji_4frame_v1.png", "size": Vector2(390, 390), "frame_seconds": 0.10, "tint": Color.WHITE, "delivery": "self"},
	&"wanderer_vajra_mind": {"sheet": "res://art/battle_vfx/skill_unique_v1/vfx_jingang_tempered_meridians_4frame_v1.png", "size": Vector2(440, 440), "frame_seconds": 0.115, "tint": Color.WHITE, "delivery": "self"},
	&"wanderer_heaven_earth_art": {"sheet": "res://art/battle_vfx/skill_unique_v1/vfx_wudang_xuanwu_xinjing_4frame_v1.png", "size": Vector2(440, 440), "frame_seconds": 0.115, "tint": Color.WHITE, "delivery": "self"},
	&"secret_five_venom_palm": {"sheet": "res://art/battle_vfx/skill_unique_v1/vfx_palm_strike_4frame_v1.png", "size": Vector2(435, 435), "frame_seconds": 0.105, "tint": Color(0.53, 1.0, 0.42), "delivery": "melee"},
	&"wanderer_shatter_palm": {"sheet": "res://art/battle_vfx/weapon_tiers_v1/vfx_palm_tier3_4frame_v1.png", "size": Vector2(485, 485), "frame_seconds": 0.11, "tint": Color.WHITE, "delivery": "melee"},
	&"wanderer_wandering_dragon": {"sheet": "res://art/battle_vfx/vfx_tidesound_dragon_4frame_v1.png", "size": Vector2(500, 500), "frame_seconds": 0.115, "tint": Color.WHITE, "delivery": "melee"},
	&"wolf_rending_bite": {"sheet": ANIMAL_CONTACT, "size": Vector2(210, 210), "frame_seconds": 0.065, "tint": Color(0.94, 0.83, 0.74), "delivery": "melee"},
	&"animal_tiger_pounce": {"sheet": ANIMAL_CONTACT, "size": Vector2(250, 250), "frame_seconds": 0.072, "tint": Color(1.0, 0.82, 0.60), "delivery": "melee"},
	&"animal_bear_rake": {"sheet": ANIMAL_IMPACT, "size": Vector2(260, 260), "frame_seconds": 0.087, "tint": Color(0.84, 0.89, 0.96), "delivery": "melee"},
	&"animal_lion_sweep": {"sheet": ANIMAL_CONTACT, "size": Vector2(285, 285), "frame_seconds": 0.080, "tint": Color(1.0, 0.80, 0.47), "delivery": "melee"},
	&"animal_serpent_strike": {"sheet": ANIMAL_CONTACT, "size": Vector2(215, 215), "frame_seconds": 0.072, "tint": Color(0.69, 0.85, 0.57), "delivery": "melee"},
	&"animal_eagle_dive": {"sheet": ANIMAL_CONTACT, "size": Vector2(205, 205), "frame_seconds": 0.065, "tint": Color(0.81, 0.93, 1.0), "delivery": "melee"},
	&"linxi_sword_one": {
		"sheet": "res://art/battle_vfx/vfx_linxi_sword_one_4frame_v1.png",
		"size": Vector2(360, 360),
		"frame_seconds": 0.10,
		"tint": Color(0.62, 0.90, 1.0, 1.0),
		"delivery": "melee",
	},
	&"sword_arc": {
		"sheet": "res://art/battle_vfx/vfx_sword_arc_4frame_v1.png",
		"size": Vector2(320, 320),
		"frame_seconds": 0.085,
		"tint": Color(0.72, 0.92, 1.0, 1.0),
		"delivery": "melee",
	},
	&"heavy_cleave": {
		"sheet": "res://art/battle_vfx/vfx_heavy_cleave_4frame_v1.png",
		"size": Vector2(420, 420),
		"frame_seconds": 0.12,
		"tint": Color(1.0, 0.76, 0.38, 1.0),
		"delivery": "melee",
	},
	&"frost_needle": {
		"sheet": "res://art/battle_vfx/vfx_frost_needle_4frame_v1.png",
		"size": Vector2(280, 280),
		"frame_seconds": 0.075,
		"tint": Color(0.55, 0.88, 1.0, 1.0),
		"delivery": "projectile",
	},
	&"taiji": {
		"sheet": "res://art/battle_vfx/vfx_taiji_4frame_v1.png",
		"size": Vector2(360, 360),
		"frame_seconds": 0.11,
		"tint": Color(0.82, 0.94, 1.0, 1.0),
		"delivery": "melee",
	},
	&"shadow": {
		"sheet": "res://art/battle_vfx/vfx_shadow_4frame_v1.png",
		"size": Vector2(340, 340),
		"frame_seconds": 0.09,
		"tint": Color(0.72, 0.52, 1.0, 1.0),
		"delivery": "projectile",
	},
	&"inner_aura": {
		"sheet": "res://art/battle_vfx/vfx_inner_aura_4frame_v1.png",
		"size": Vector2(380, 380),
		"frame_seconds": 0.13,
		"tint": Color(0.45, 0.96, 0.86, 1.0),
		"delivery": "self",
	},
	&"crimson_palm": {
		"sheet": "res://art/battle_vfx/vfx_crimson_palm_4frame_v2.png",
		"size": Vector2(430, 430),
		"frame_seconds": 0.115,
		"tint": Color.WHITE,
		"delivery": "melee",
	},
	&"gufeng_liedi": {
		"sheet": "res://art/battle_vfx/skill_unique_v1/vfx_gufeng_liedi_4frame_v2.png",
		"size": Vector2(500, 500),
		"frame_seconds": 0.12,
		"tint": Color.WHITE,
		"delivery": "melee",
	},
	&"sword_tier_1": {"sheet": "res://art/battle_vfx/weapon_tiers_v1/vfx_sword_tier1_4frame_v1.png", "size": Vector2(300, 300), "frame_seconds": 0.085, "tint": Color.WHITE, "delivery": "melee"},
	&"sword_tier_2": {"sheet": "res://art/battle_vfx/weapon_tiers_v1/vfx_sword_tier2_4frame_v1.png", "size": Vector2(370, 370), "frame_seconds": 0.095, "tint": Color.WHITE, "delivery": "melee"},
	&"sword_tier_3": {"sheet": "res://art/battle_vfx/weapon_tiers_v1/vfx_sword_tier3_4frame_v1.png", "size": Vector2(460, 460), "frame_seconds": 0.11, "tint": Color.WHITE, "delivery": "melee"},
	&"dao_tier_1": {"sheet": "res://art/battle_vfx/weapon_tiers_v1/vfx_dao_tier1_4frame_v1.png", "size": Vector2(320, 320), "frame_seconds": 0.095, "tint": Color.WHITE, "delivery": "melee"},
	&"dao_tier_2": {"sheet": "res://art/battle_vfx/weapon_tiers_v1/vfx_dao_tier2_4frame_v1.png", "size": Vector2(400, 400), "frame_seconds": 0.105, "tint": Color.WHITE, "delivery": "melee"},
	&"dao_tier_3": {"sheet": "res://art/battle_vfx/weapon_tiers_v1/vfx_dao_tier3_4frame_v1.png", "size": Vector2(480, 480), "frame_seconds": 0.12, "tint": Color.WHITE, "delivery": "melee"},
	&"staff_tier_1": {"sheet": "res://art/battle_vfx/weapon_tiers_v1/vfx_staff_tier1_4frame_v1.png", "size": Vector2(320, 320), "frame_seconds": 0.10, "tint": Color.WHITE, "delivery": "melee"},
	&"staff_tier_2": {"sheet": "res://art/battle_vfx/weapon_tiers_v1/vfx_staff_tier2_4frame_v1.png", "size": Vector2(410, 410), "frame_seconds": 0.11, "tint": Color.WHITE, "delivery": "melee"},
	&"staff_tier_3": {"sheet": "res://art/battle_vfx/weapon_tiers_v1/vfx_staff_tier3_4frame_v1.png", "size": Vector2(500, 500), "frame_seconds": 0.125, "tint": Color.WHITE, "delivery": "melee"},
	&"palm_tier_1": {"sheet": "res://art/battle_vfx/weapon_tiers_v1/vfx_palm_tier1_4frame_v1.png", "size": Vector2(310, 310), "frame_seconds": 0.09, "tint": Color.WHITE, "delivery": "projectile"},
	&"palm_tier_2": {"sheet": "res://art/battle_vfx/weapon_tiers_v1/vfx_palm_tier2_4frame_v1.png", "size": Vector2(390, 390), "frame_seconds": 0.105, "tint": Color.WHITE, "delivery": "projectile"},
	&"palm_tier_3": {"sheet": "res://art/battle_vfx/weapon_tiers_v1/vfx_palm_tier3_4frame_v1.png", "size": Vector2(480, 480), "frame_seconds": 0.12, "tint": Color.WHITE, "delivery": "projectile"},
	# Ordinary attacks deliberately use restrained contact effects instead of the
	# named-skill sheets.  The controller resolves one of these ids from the
	# combatant's equipped weapon or fixed weapon specialty.
	&"basic_sword": {"sheet": "res://art/battle_vfx/basic_weapon_v1/vfx_basic_sword_4frame_v1.png", "size": Vector2(285, 285), "frame_seconds": 0.075, "tint": Color.WHITE, "delivery": "melee"},
	&"basic_blade": {"sheet": "res://art/battle_vfx/basic_weapon_v1/vfx_basic_blade_4frame_v1.png", "size": Vector2(310, 310), "frame_seconds": 0.080, "tint": Color.WHITE, "delivery": "melee"},
	&"basic_staff": {"sheet": "res://art/battle_vfx/basic_weapon_v1/vfx_basic_staff_4frame_v1.png", "size": Vector2(300, 300), "frame_seconds": 0.080, "tint": Color.WHITE, "delivery": "melee"},
	&"basic_palm": {"sheet": "res://art/battle_vfx/basic_weapon_v1/vfx_basic_palm_4frame_v1.png", "size": Vector2(260, 260), "frame_seconds": 0.075, "tint": Color.WHITE, "delivery": "melee"},
	&"basic_hidden": {"sheet": "res://art/battle_vfx/basic_weapon_v1/vfx_basic_hidden_4frame_v1.png", "size": Vector2(240, 240), "frame_seconds": 0.070, "tint": Color.WHITE, "delivery": "projectile"},
	# 后期首领机制与东大陆绝学专属 4 帧 VFX
	&"poison_tea_rain": {"sheet": "res://art/battle_vfx/vfx_poison_tea_rain_4frame_v1.png", "size": Vector2(480, 480), "frame_seconds": 0.11, "tint": Color.WHITE, "delivery": "projectile"},
	&"su_poison_tea_rain": {"sheet": "res://art/battle_vfx/vfx_poison_tea_rain_4frame_v1.png", "size": Vector2(500, 500), "frame_seconds": 0.115, "tint": Color.WHITE, "delivery": "projectile"},
	&"shadow_meridian": {"sheet": "res://art/battle_vfx/vfx_shadow_meridian_4frame_v1.png", "size": Vector2(440, 440), "frame_seconds": 0.095, "tint": Color.WHITE, "delivery": "projectile"},
	&"ch7_wrist_tap": {"sheet": "res://art/battle_vfx/vfx_shadow_meridian_4frame_v1.png", "size": Vector2(360, 360), "frame_seconds": 0.090, "tint": Color.WHITE, "delivery": "melee"},
	&"iron_armor_gold": {"sheet": "res://art/battle_vfx/vfx_iron_armor_gold_4frame_v1.png", "size": Vector2(450, 450), "frame_seconds": 0.11, "tint": Color.WHITE, "delivery": "self"},
	&"tidesound_dragon": {"sheet": "res://art/battle_vfx/vfx_tidesound_dragon_4frame_v1.png", "size": Vector2(480, 480), "frame_seconds": 0.11, "tint": Color.WHITE, "delivery": "melee"},
	&"ch7_current_cut": {"sheet": "res://art/battle_vfx/vfx_tidesound_dragon_4frame_v1.png", "size": Vector2(400, 400), "frame_seconds": 0.095, "tint": Color.WHITE, "delivery": "melee"},
	&"militia_level_spear": {"sheet": "res://art/battle_vfx/weapon_tiers_v1/vfx_staff_tier2_4frame_v1.png", "size": Vector2(360, 360), "frame_seconds": 0.090, "tint": Color.WHITE, "delivery": "melee"},
}

const UNIQUE_EFFECT_ROOT := "res://art/battle_vfx/skill_unique_v1"
const UNIQUE_EFFECT_IDS: Array[StringName] = [
	&"basic_attack", &"bamboo_rain_piercing_shot", &"canglong_three_turns", &"canghai_zhenyue_palms", &"defend", &"examiner_staff_sweep",
	&"huilan_redirecting_art", &"jingang_tempered_meridians",
	&"gufeng_fuhu", &"gufeng_jingang_buhuai", &"gufeng_jingang_li", &"gufeng_kaishan_yidao", &"gufeng_liedi",
	&"heavy_swing", &"huashan_jianduan_qianshan", &"huashan_poyun", &"huashan_yijian",
	&"huashan_zixia_ninggang", &"huashan_zixia_shengong",
	&"lingyue_hanshuang_wan_zhen", &"lingyue_hanshuang_zhen", &"lingyue_lingbo_yizhi",
	&"lingyue_tayue_lingbo", &"lingyue_yuehua_yin", &"linxi_basic_sword_one", &"linxi_basic_sword_two",
	&"linxi_inner_breath", &"mingwu_mingwu_bu", &"mingwu_saofeng", &"mingwu_wuyin_sanshi",
	&"mingwu_yinying_duoming", &"mingwu_yinying_jue", &"palm_strike", &"qinghe_jade_guard",
	&"qinghe_returning_breath", &"qinghe_swallow_sword", &"rolling_cloud_staff_storm", &"tang_staff_breaker", &"tang_staff_sweep",
	&"toxic_needle", &"wanxiang_breaking_sword", &"wudang_mianzhang", &"wudang_taiji_chushi", &"wudang_taiji_liangyi", &"wudang_taiji_sixiang",
	&"wudang_xuanwu_ge", &"wudang_xuanwu_xinjing", &"zhao_black_wind_sweep", &"zhao_broken_gate_strike",
	&"zhuwei_bamboo_guard_art", &"snow_pass_returning_blade", &"cold_ridge_guard_breath",
	&"blood_shadow_scattering_darts", &"circling_breath_palm", &"heaven_pillar_staff", &"herbal_breathing_guide",
	&"linxi_guarded_breath", &"luoshui_returning_origin", &"shadow_swallow_piercing_sword", &"xuanshuang_hidden_current",
]
const UNIQUE_PROJECTILE_IDS: Array[StringName] = [
	&"bamboo_rain_piercing_shot", &"mingwu_yinying_duoming", &"toxic_needle",
	&"blood_shadow_scattering_darts", &"circling_breath_palm",
]
const UNIQUE_SELF_IDS: Array[StringName] = [
	&"defend", &"gufeng_jingang_buhuai", &"gufeng_jingang_li", &"huashan_zixia_ninggang",
	&"huashan_zixia_shengong", &"huilan_redirecting_art", &"jingang_tempered_meridians", &"lingyue_tayue_lingbo", &"lingyue_yuehua_yin", &"linxi_inner_breath",
	&"mingwu_mingwu_bu", &"mingwu_yinying_jue", &"qinghe_jade_guard", &"qinghe_returning_breath",
	&"wudang_xuanwu_ge", &"wudang_xuanwu_xinjing", &"zhuwei_bamboo_guard_art",
	&"cold_ridge_guard_breath",
	&"herbal_breathing_guide", &"linxi_guarded_breath", &"luoshui_returning_origin", &"xuanshuang_hidden_current",
]
const UNIQUE_LARGE_IDS: Array[StringName] = [
	&"canglong_three_turns", &"canghai_zhenyue_palms", &"gufeng_liedi", &"huashan_jianduan_qianshan", &"lingyue_hanshuang_wan_zhen",
	&"mingwu_wuyin_sanshi", &"mingwu_yinying_duoming", &"wudang_taiji_liangyi", &"wudang_taiji_sixiang",
	&"rolling_cloud_staff_storm", &"wanxiang_breaking_sword", &"zhao_black_wind_sweep", &"zhao_broken_gate_strike",
	&"heaven_pillar_staff", &"shadow_swallow_piercing_sword",
]


# Contact point painted in each cell of the three ground-strike sheets.
# Several named moves use the same artwork under different asset names.
const STAFF_FLOOR_PINS := [
	[Vector2(.50,.68), Vector2(.49,.71), Vector2(.49,.65), Vector2(.50,.59)],
	[Vector2(.49,.60), Vector2(.46,.52), Vector2(.49,.57), Vector2(.50,.53)],
	[Vector2(.46,.62), Vector2(.49,.58), Vector2(.46,.59), Vector2(.50,.60)],
]
const FLOOR_SHEETS := {
	&"wanderer_surging_rod":2,
	&"tang_staff_sweep":0, &"lingyue_lingbo_yizhi":0, &"staff_tier_1":0,
	&"tang_staff_breaker":1, &"lingyue_hanshuang_zhen":1, &"staff_tier_2":1,
	&"examiner_staff_sweep":2, &"heaven_pillar_staff":2, &"lingyue_hanshuang_wan_zhen":2, &"staff_tier_3":2,
}


const SHEET_ALIASES := {
	&"wanderer_surging_rod": &"staff_tier_3",
	&"wanderer_armor_breaker": &"dao_tier_3",
	&"wanderer_canglang_art": &"zhuwei_bamboo_guard_art",
}

static func has_effect(animation_id: StringName) -> bool:
	return EFFECTS.has(animation_id) or animation_id in UNIQUE_EFFECT_IDS or SHEET_ALIASES.has(animation_id)

static func has_dragon_wave(animation_id: StringName) -> bool:
	return animation_id == &"canghai_zhenyue_palms" and ResourceLoader.exists(DRAGON_SHEET)


static func get_effect_config(animation_id: StringName) -> Dictionary:
	animation_id = SHEET_ALIASES.get(animation_id, animation_id)
	if EFFECTS.has(animation_id):
		return EFFECTS[animation_id]
	if animation_id not in UNIQUE_EFFECT_IDS:
		return {}
	var delivery := "melee"
	if animation_id in UNIQUE_PROJECTILE_IDS:
		delivery = "projectile"
	elif animation_id in UNIQUE_SELF_IDS:
		delivery = "self"
	return {
		"sheet": "%s/vfx_%s_4frame_v1.png" % [UNIQUE_EFFECT_ROOT, animation_id],
		"size": Vector2(460, 460) if animation_id in UNIQUE_LARGE_IDS else Vector2(380, 380),
		"frame_seconds": 0.105 if animation_id in UNIQUE_LARGE_IDS else 0.09,
		"tint": Color.WHITE,
		"delivery": delivery,
	}


const Flourish := preload("res://scripts/battle/martial_flourish.gd")
const Technique := preload("res://scripts/battle/technique_flourish.gd")
var _signature: Flourish

func begin_technique(actor: BattleActor, skill: Skill, hostile := false) -> void:
	if skill == null or skill.is_passive or skill.quality not in [Skill.Quality.UNCOMMON, Skill.Quality.RARE, Skill.Quality.EPIC]:
		return
	begin_signature(actor, skill, hostile, true)


func play_recovery(actor: BattleActor, hp: int, mp: int) -> void:
	if not is_instance_valid(actor) or (hp <= 0 and mp <= 0):
		return
	var pulse := Technique.new()
	add_child(pulse)
	pulse.recover(actor, hp > 0, mp > 0)


func begin_signature(actor: BattleActor, skill: Skill, hostile := false, compact := false) -> void:
	if not is_instance_valid(actor) or skill == null or skill.skill_id == &"basic_attack":
		return
	if is_instance_valid(_signature):
		_signature.queue_free()
	_signature = Technique.new() if compact else Flourish.new()
	_signature.name = "MartialFlourish"
	add_child(_signature)
	_signature.begin(actor, skill, hostile)


func play_for_skill(animation_id: StringName, target: Control, source: Control = null) -> void:
	await play_for_skill_group(animation_id, [target], source)


func play_for_skill_group(animation_id: StringName, targets: Array[Control], source: Control = null) -> void:
	var recipients: Array[Control] = []
	for target in targets:
		if is_instance_valid(target):
			recipients.append(target)
	if recipients.is_empty():
		return
	var signature := is_instance_valid(_signature) and _signature.caster == source
	var tea_rain := signature and _signature.skill_id == &"ch8_su_teapot_meridian_rain"
	if signature:
		match _signature.skill_id:
			&"tomb_guard_shield_bash", &"imperial_pei_bind": animation_id = &"basic_palm"
			&"ch5_false_banner_signal": animation_id = &"staff_tier_2"
			&"militia_level_spear": animation_id = &"basic_staff"
	var config := get_effect_config(&"su_poison_tea_rain" if tea_rain else animation_id)
	var dragon := has_dragon_wave(animation_id) and source != null
	var travel: bool = not tea_rain and config.get("delivery", "") == "projectile" and source != null
	if signature and _signature is Technique:
		# Match the existing contact frame; only the atlas projectile takes time.
		if not config.is_empty():
			config = config.duplicate()
			var local := _signature as Technique
			config.size *= local.atlas_scale()
			if local.light:
				config.frame_seconds = minf(config.frame_seconds, 0.068)
				config.tint = Color(config.tint, 0.83)
		_signature.release(recipients, 0.16 if travel else 0.0)
		_signature = null
	elif signature:
		var distance := _anchor(source, false).distance_to(_anchor(recipients[0], false))
		var duration := clampf(distance / 3500.0, 0.08, 0.25)
		if source == recipients[0]:
			duration = 0.0
		elif dragon:
			duration = 0.40
		elif tea_rain:
			duration = 0.46
		elif travel:
			duration = 0.16
		_signature.release(recipients, duration)
		_signature = null
		# Existing projectile and dragon animations already own the flight time.
		if not travel and not dragon and duration > 0.0:
			await get_tree().create_timer(duration).timeout
	if dragon and await _play_dragon_wave(recipients, source):
		return
	if config.is_empty():
		push_warning("[BattleVfx] unknown animation id: %s" % animation_id)
		return
	var sheet := load(String(config.sheet)) as Texture2D
	if sheet == null:
		return
	var floor_sheet := int(FLOOR_SHEETS.get(animation_id, -1))
	var floor_bound := floor_sheet >= 0
	var local_from_canvas := get_global_transform_with_canvas().affine_inverse()
	var centers: Array[Vector2] = []
	var flights: Array[TextureRect] = []
	for target in recipients:
		var destination := _anchor(target, floor_bound)
		var center := local_from_canvas * destination
		centers.append(center)
		if travel and source != target:
			var side := signf(destination.x - _anchor(source, false).x)
			var start := local_from_canvas * _anchor(source, false, side)
			var size_px: Vector2 = config.size * 0.30
			var projectile := _create_layer(sheet, size_px, start, config.tint)
			projectile.flip_h = side < 0.0
			add_child(projectile)
			projectile.create_tween().tween_property(projectile, "position", center - size_px * 0.5, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			flights.append(projectile)
	if not flights.is_empty():
		await get_tree().create_timer(0.16).timeout
		for flight in flights:
			flight.queue_free()
	for center in centers:
		if tea_rain:
			_impact(sheet, config.size * 0.82, Color(0.88, 1.0, 0.96, 0.65), center, floor_sheet, 0.09)
		else:
			_impact(sheet, config.size, config.tint, center, floor_sheet, config.frame_seconds)
	# Attack callers begin the hit/dodge reaction on contact, while the trail
	# finishes independently. A self cast keeps its full preparation beat.
	if config.delivery == "self":
		await get_tree().create_timer(float(config.frame_seconds) * 4.0).timeout


func _anchor(unit: Control, ground: bool, toward := 0.0) -> Vector2:
	if unit is BattleActor:
		return unit.effect_anchor(ground, toward)
	var point := unit.size * Vector2(0.5 + toward * 0.1, 1.0 if ground else 0.5)
	return unit.get_global_transform_with_canvas() * point


func play_staff_plant(animation_id: StringName, source: BattleActor) -> void:
	var config := get_effect_config(animation_id)
	var sheet := load(String(config.sheet)) as Texture2D
	if sheet != null:
		var point := get_global_transform_with_canvas().affine_inverse() * source.effect_anchor(true)
		_impact(sheet, config.size * 0.43, Color(1, 1, 1, 0.72), point, FLOOR_SHEETS[animation_id], 0.06)


func _impact(sheet: Texture2D, size_px: Vector2, tint: Color, point: Vector2, floor_sheet: int, seconds: float) -> void:
	var effect := _create_layer(sheet, size_px, point, tint)
	add_child(effect)
	var frames := effect.create_tween()
	for index in range(4):
		var pin := Vector2(0.5, 0.5)
		if floor_sheet >= 0:
			pin = STAFF_FLOOR_PINS[floor_sheet][index]
		frames.tween_callback(_show_cell.bind(effect, sheet, index, point, pin))
		frames.tween_interval(seconds)
	frames.tween_callback(effect.queue_free)
	# Position frame zero before the next draw, including on a paused tween clock.
	var first_pin: Vector2 = STAFF_FLOOR_PINS[floor_sheet][0] if floor_sheet >= 0 else Vector2(0.5, 0.5)
	_show_cell(effect, sheet, 0, point, first_pin)


func _show_cell(layer: TextureRect, sheet: Texture2D, index: int, point: Vector2, pin: Vector2) -> void:
	var frame := AtlasTexture.new()
	frame.atlas = sheet
	var cell_size := sheet.get_size() * 0.5
	frame.region = Rect2(Vector2(index % 2, index / 2) * cell_size, cell_size)
	frame.filter_clip = true
	layer.texture = frame
	# KEEP_ASPECT_CENTERED may letterbox a rectangular cell inside the control.
	var fitted := cell_size * minf(layer.size.x / cell_size.x, layer.size.y / cell_size.y)
	layer.position = point - (layer.size - fitted) * 0.5 - fitted * pin


func _play_dragon_wave(targets: Array[Control], source: Control) -> bool:
	var sheet := load(DRAGON_SHEET) as Texture2D
	if sheet == null or sheet.get_size() != Vector2(1536, 1024):
		return false
	var center := Vector2.ZERO
	for target in targets:
		center += _anchor(target, false)
	center /= float(targets.size())
	var source_center := _anchor(source, false)
	var facing := -1.0 if center.x < source_center.x else 1.0
	var canvas := get_global_transform_with_canvas().affine_inverse()
	var start := canvas * (source_center + Vector2(facing * 112.0, -10.0))
	var finish := canvas * (center + Vector2(-facing * 92.0, -20.0))
	var dragon := _create_layer(sheet, Vector2(800, 512), start, Color.WHITE)
	dragon.name = "DragonPalmWave"
	dragon.flip_h = facing < 0.0
	dragon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var material := ShaderMaterial.new()
	material.shader = DRAGON_EDGE
	material.set_shader_parameter("layer_size", dragon.size)
	dragon.material = material
	dragon.pivot_offset = dragon.size * 0.5
	dragon.scale = Vector2.ONE * 0.54
	add_child(dragon)
	var travel := dragon.create_tween().set_parallel(true)
	travel.tween_property(dragon, "position", finish - dragon.size * 0.5, 0.40).set_trans(Tween.TRANS_SINE)
	travel.tween_property(dragon, "scale", Vector2.ONE, 0.36)
	for index in DRAGON_FRAMES.size():
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = DRAGON_FRAMES[index]
		frame.filter_clip = true
		dragon.texture = frame
		if index == DRAGON_FRAMES.size() - 1:
			dragon.create_tween().tween_property(dragon, "modulate:a", 0.0, 0.16)
		await get_tree().create_timer(0.16 if index == 3 else 0.115).timeout
	dragon.queue_free()
	return true


func _create_layer(sheet: Texture2D, layer_size: Vector2, center: Vector2, tint: Color) -> TextureRect:
	var layer := TextureRect.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.size = layer_size
	layer.position = center - layer_size * 0.5
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	layer.pivot_offset = layer_size * 0.5
	_show_cell(layer, sheet, 0, center, Vector2(0.5, 0.5))
	layer.modulate = tint
	return layer
