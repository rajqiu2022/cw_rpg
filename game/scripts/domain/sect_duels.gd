extends RefCounted

const DUTY := preload("res://scripts/domain/sect_duties.gd")
const PREFIX := "sect_duel/"
const KINDS := ["senior", "master3", "master5"]
const SENIOR_LEVELS := [10, 16, 22, 25]
# Presentation templates are duplicated per bout. Story enemies retain their own skills and stats.
const SCHOOLS := {
	"wudang": {"master":"玄真道长", "senior_actor":"wudang_disciple", "master_actor":"wudang_disciple", "aura":"wudang_xuanwu_xinjing",
		"forms":["wudang_mianzhang", "wudang_taiji_chushi", "wudang_taiji_liangyi", "wudang_taiji_sixiang"]},
	"huashan": {"master":"霍长空", "senior_actor":"luoyang_patrol", "master_actor":"ch5_mine_tunnel_hunter", "aura":"huashan_zixia_shengong",
		"forms":["huashan_yijian", "huashan_poyun", "huashan_qunfeng_luozhao", "huashan_jianduan_qianshan"]},
	"gufeng": {"master":"古疆雷", "senior_actor":"gufeng_trainee", "master_actor":"wandering_blademaster", "aura":"gufeng_jingang_buhuai",
		"forms":["gufeng_kaishan_yidao", "gufeng_duty_form", "gufeng_fuhu", "gufeng_liedi"]},
	"lingyue": {"master":"凌霜", "senior_actor":"lingyue_guard", "master_actor":"lingyue_guard", "aura":"lingyue_yuehua_yin",
		"forms":["lingyue_lingbo_yizhi", "lingyue_duty_form", "lingyue_hanshuang_zhen", "lingyue_hanshuang_wan_zhen"]},
	"mingwu": {"master":"苏雾笙", "senior_actor":"ch6_convoy_tracker", "master_actor":"ch8_su_wusheng_final", "aura":"mingwu_yinying_jue",
		"forms":["mingwu_duty_form", "mingwu_wuyin_sanshi", "mingwu_counterseal_needles", "mingwu_yinying_duoming"]},
}

static func current_rank() -> int:
	return DUTY.rank_index(int(DUTY.record().standing))

static func stage_key(school: String, rank: int) -> String:
	return "%s%s/%d" % [PREFIX, school, rank]

static func bout_id(kind: String) -> StringName:
	return StringName(stage_key(GameState.player_faction, current_rank()) + "/" + kind)

static func parse(id: StringName) -> PackedStringArray:
	var parts := String(id).split("/")
	if parts.size() != 4 or parts[0] != "sect_duel" or not SCHOOLS.has(parts[1]) or parts[2] not in ["0","1","2","3"] or parts[3] not in KINDS:
		return []
	return parts

static func opponent_name(school: String, kind: String) -> String:
	if kind == "senior":
		return String(DUTY.SCHOOLS[school][0]) + "师兄"
	return SCHOOLS[school].master

static func level_for(rank: int, kind: String, hero_level: int) -> int:
	if kind == "senior":
		return SENIOR_LEVELS[rank]
	return maxi(30, hero_level + 8) + (8 if kind == "master5" else 0)

static func start(kind: String) -> void:
	if not DUTY.is_member() or kind not in KINDS:
		return
	var school := String(GameState.player_faction)
	var spec: Dictionary = SCHOOLS[school]
	var actor := String(spec.senior_actor if kind == "senior" else spec.master_actor)
	var rank := current_rank()
	# All three opponents share this rank's first-win and first-loss allowances.
	SceneRouter.start_sparring(bout_id(kind), opponent_name(school, kind), actor, 20 + 10 * rank, 5 + 3 * rank)

static func configure(opponent: EnemyDef, parts: PackedStringArray, hero_level: int) -> void:
	var rank := parts[2].to_int()
	var kind := parts[3]
	var spec: Dictionary = SCHOOLS[parts[1]]
	var master := kind != "senior"
	opponent.level = level_for(rank, kind, hero_level)
	opponent.display_name = opponent_name(parts[1], kind)
	opponent.skill_ids.assign([&"basic_attack"])
	var count := (4 if kind == "master5" else 3) if master else mini(2 + rank, 4)
	for move: String in spec.forms.slice(0, count):
		opponent.skill_ids.append(StringName(move))
	opponent.aggression = 0.96 if master else 0.72
	opponent.finisher_affliction = "none"
	opponent.breakable_armor = 0
	opponent.evasion_penalty = 0.0
	opponent.poison_weapons = false
	opponent.trait_caption = ""
	var growth := opponent.level - 1
	opponent.max_hp = 121 + 22 * growth
	opponent.attack = 23 + roundi(4.95 * growth)
	opponent.defense = 7 + roundi(3.4 * growth)
	opponent.speed = 12 + 2 * growth
	opponent.max_mp = 55 + 5 * growth
	if master:
		opponent.set_meta(&"conceal_level", true)
		# Both stances draw on the same full-strength reserve at this player level.
		var base := maxi(30, hero_level + 8)
		var power := 0.5 if kind == "master5" else 0.3
		opponent.max_hp = roundi((1800 + 205 * base) * power)
		opponent.attack = roundi((195 + 19 * base) * power)
		opponent.defense = roundi((60 + 8 * base) * power)
		opponent.max_mp = roundi((250 + 18 * base) * power)
		opponent.trait_caption = "五成功力" if kind == "master5" else "三成功力"
		opponent.set_meta("sect_aura", StringName(spec.aura))
		opponent.set_meta("sect_finisher", opponent.skill_ids.back())
