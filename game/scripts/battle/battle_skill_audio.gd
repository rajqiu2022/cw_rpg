extends RefCounted

const DIRECTORY := "res://art/audio/battle/skills/"
const FULLSCREEN_WAVE := DIRECTORY + "fullscreen_wave.wav"
const INTERNAL_RECOVERY := DIRECTORY + "recovery_proc.wav"
const WEAPON_FAMILIES := [&"sword", &"blade", &"staff", &"palm", &"hidden", &"inner"]
const LEGACY_WEAPONS := {
	&"ch5_false_banner_signal": &"inner",
	&"ch7_current_cut": &"sword",
	&"ch7_wrist_tap": &"inner",
	&"ch8_su_teapot_meridian_rain": &"hidden",
	&"ch8_xueying_shadow_fan": &"inner",
	&"fake_liuyun_ambush_slash": &"blade",
	&"fake_liuyun_return_cut": &"blade",
	&"lieyun_break_formation": &"blade",
	&"masked_crosscut": &"blade",
	&"mingwu_counterseal_needles": &"hidden",
	&"tomb_guard_shield_bash": &"staff",
}
const LEGACY_BENEFITS := {
	&"defend": &"guard",
	&"gufeng_jingang_buhuai": &"guard",
	&"huashan_zixia_ninggang": &"burst",
	&"huashan_zixia_shengong": &"burst",
}


static func release(skill: Skill) -> String:
	if skill == null or skill.is_passive:
		return ""
	if not skill.cast_sfx_path.is_empty():
		return skill.cast_sfx_path
	if skill.kind not in [Skill.Kind.HEAL, Skill.Kind.BUFF]:
		return _strike(skill, "release")
	match _benefit(skill):
		&"heal", &"heal_guard": return DIRECTORY + "healing_cast.wav"
		&"guard", &"redirect": return DIRECTORY + "protect_cast.wav"
		&"initiative": return DIRECTORY + "movement_cast.wav"
		&"burst":
			if skill.skill_id == &"lingyue_tayue_lingbo":
				return DIRECTORY + "movement_cast.wav"
	return DIRECTORY + "focus_cast.wav"


static func impact(skill: Skill) -> String:
	if skill == null or skill.is_passive:
		return ""
	if not skill.impact_sfx_path.is_empty():
		return skill.impact_sfx_path
	if skill.kind not in [Skill.Kind.HEAL, Skill.Kind.BUFF]:
		return _strike(skill, "contact")
	var group := skill.target == Skill.Target.ALLY_ALL
	match _benefit(skill):
		&"heal": return DIRECTORY + ("healing_group_finish.wav" if group else "healing_finish.wav")
		&"heal_guard": return DIRECTORY + ("heal_guard_group_finish.wav" if group else "heal_guard_finish.wav")
		&"guard": return DIRECTORY + ("guard_group_finish.wav" if group else "guard_finish.wav")
		&"redirect": return DIRECTORY + "redirect_finish.wav"
		&"burst", &"damage_boost": return DIRECTORY + "burst_finish.wav"
		&"initiative": return DIRECTORY + "initiative_finish.wav"
	return DIRECTORY + "focus_finish.wav"


static func _benefit(skill: Skill) -> StringName:
	if skill.active_effect_type != &"":
		return skill.active_effect_type
	if skill.kind == Skill.Kind.HEAL:
		return &"heal"
	return LEGACY_BENEFITS.get(skill.skill_id, &"")


static func _strike(skill: Skill, phase: String) -> String:
	var family: StringName = LEGACY_WEAPONS.get(skill.skill_id, skill.get_martial_category())
	if skill.required_weapon_type != &"":
		family = skill.required_weapon_type
	family = Equipment.normalize_weapon_type(family)
	if family == &"palm" and skill.damage_type == Skill.DamageType.INTERNAL:
		family = &"inner"
	if family not in WEAPON_FAMILIES:
		family = &"inner" if skill.damage_type == Skill.DamageType.INTERNAL else &"palm"
	var scope := "group" if skill.target == Skill.Target.ENEMY_ALL else "single"
	return "%s%s_%s_%s.wav" % [DIRECTORY, family, scope, phase]
