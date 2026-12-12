class_name WandererAndSecrets
extends RefCounted

## 散修奇遇、江湖秘闻录（5 份）与秘闻绝学经脉冲突（门派弟子须自废散功）系统。

const RUMORS: Array[Dictionary] = [
	{
		"id": "rumor_01_linxi_teabox",
		"title": "秘闻一 · 林西焦茶匣",
		"region": "林西村 / 竹尾一带",
		"min_level": 6,
		"flag": "rumor_found_01_linxi_teabox",
		"summary": "茶棚旧掌柜私下透露，灭门夜现场曾拾获半枚焦茶火漆，竟与茗雾山庄内库封泥同出一炉。",
	},
	{
		"id": "rumor_02_luoyang_ink",
		"title": "秘闻二 · 洛阳双印帖",
		"region": "洛阳府 / 运河码头",
		"min_level": 8,
		"flag": "rumor_found_02_luoyang_ink",
		"summary": "洛阳书坊老刻工证实：街面流传的烈云盟挑衅帖，其纸纹与茗雾外院采购的宣纸完全一致。",
	},
	{
		"id": "rumor_03_snow_banner",
		"title": "秘闻三 · 雪岭伪旗单",
		"region": "雪岭关 / 护粮营",
		"min_level": 11,
		"flag": "rumor_found_03_snow_banner",
		"summary": "雪路伤卒缝在棉袄里的采买单据，记明有人在茗雾山脚连夜印制三十面假烈云赤旗。",
	},
	{
		"id": "rumor_04_bounty_ledger",
		"title": "秘闻四 · 州府暗通录",
		"region": "州府通缉榜 / 恶名山寨",
		"min_level": 13,
		"flag": "rumor_found_04_bounty_ledger",
		"summary": "江湖重犯与山寨账簿里夹着暗号水单，揭露苏雾笙与薛影暗中纵容山匪消耗四大门派战力。",
	},
	{
		"id": "rumor_05_ferry_oath",
		"title": "秘闻五 · 旧渡残碑铭",
		"region": "烈云旧渡 / 茗雾山脚",
		"min_level": 15,
		"flag": "rumor_found_05_ferry_oath",
		"summary": "老船夫秘藏十五年前的旧盟残册：刑樊天当年正是识破苏雾笙暗害前代盟主，才被迫隐居林西。",
	},
]

const MENTORS: Array[Dictionary] = [
	{
		"id": "mentor_angler",
		"name": "沧浪钓叟 · 沈老渔",
		"title": "江畔散人 · 起步传艺",
		"min_level": 6,
		"require_rumors": 0,
		"trial_enemy": &"",
		"flag": "wanderer_mentor_angler_done",
		"rewards": [&"wanderer_canglang_art", &"wanderer_surging_rod"],
		"desc": "不问师承、不拘兵器。赠散修筑基心法《沧浪归元诀》与外功《惊涛一竿》。",
	},
	{
		"id": "mentor_blade",
		"name": "独臂刀客 · 陆断崖",
		"title": "荒驿破甲手 · 试刀传艺",
		"min_level": 10,
		"require_rumors": 1,
		"trial_enemy": &"wanderer_trial_blade",
		"flag": "wanderer_mentor_blade_done",
		"rewards": [&"wanderer_armor_breaker"],
		"desc": "切磋胜过陆断崖（重甲守势），习得无兵器限制破甲绝技《无门破锋斩》。",
	},
	{
		"id": "mentor_monk",
		"name": "古碑盲僧 · 觉尘",
		"title": "残碑宗师 · 试掌传艺",
		"min_level": 14,
		"require_rumors": 2,
		"trial_enemy": &"wanderer_trial_monk",
		"flag": "wanderer_mentor_monk_done",
		"rewards": [&"wanderer_vajra_mind", &"wanderer_shatter_palm"],
		"desc": "以破气或毒伤胜过觉尘禅师（真气护体），习得《金刚不动意》与群攻内功《伏魔碎碑掌》。",
	},
	{
		"id": "mentor_hermit",
		"name": "绝壁剑隐 · 顾苍溟",
		"title": "无门大宗师 · 绝巅试心",
		"min_level": 18,
		"require_rumors": 3,
		"trial_enemy": &"wanderer_trial_hermit",
		"flag": "wanderer_mentor_hermit_done",
		"rewards": [&"wanderer_wandering_dragon", &"wanderer_heaven_earth_art"],
		"desc": "于绝壁试剑胜过双修宗师顾苍溟，获传散修封顶绝学《逍遥游龙式》与《天地同流诀》。",
	},
]

const SECRET_ARTS: Array[Dictionary] = [
	{
		"id": &"secret_five_venom_palm",
		"name": "五毒蚀骨掌",
		"require_rumors": 2,
		"min_level": 10,
		"summary": "群攻烈毒绝学：无视防御每回合固定扣血，可叠加至 3 层，克制高防群敌与持久战。",
		"conflict_note": "毒功阴寒走逆脉，五大门派弟子兼修会与本门核心武功/心法相冲，须自废一门旧功重修（已耗阅历不返还）；散修可直接习得！",
	},
	{
		"id": &"split_mind_twin_arts",
		"name": "分心双运诀",
		"require_rumors": 3,
		"min_level": 12,
		"summary": "无上心念绝学：当回合防御 +50%，下回合获得 2 次连续行动机会（冷却 3 回合，用毕即消）。",
		"conflict_note": "一心二用需破除本门既有运劲成法，五大门派弟子研习须自废一门本门绝学或心法（已耗阅历不返还）；散修无门墙束缚可直接领悟！",
	},
]

## 五大门派研习江湖秘闻绝学时的冲突武功优先清单（按高阶到入门排序）
const SECT_CONFLICT_POOLS: Dictionary = {
	&"wudang": [&"wudang_xuanwu_xinjing", &"wudang_taiji_sword", &"wudang_taiji_sixiang", &"wudang_taiji_liangyi", &"wudang_raozhirou_sword", &"wudang_rouyun_sword", &"wudang_mianzhang", &"wudang_taiji_chushi", &"wudang_duty_breath"],
	&"huashan": [&"huashan_zixia_shengong", &"huashan_jianduan_qianshan", &"huashan_zixia_ninggang", &"huashan_qunfeng_luozhao", &"huashan_lanhui_sandie", &"huashan_poyun", &"huashan_yijian", &"huashan_duty_breath"],
	&"gufeng": [&"gufeng_jingang_buhuai", &"gufeng_kaishan_yidao", &"gufeng_huanyue_breath", &"gufeng_liedi", &"gufeng_fuhu", &"gufeng_kouguan", &"gufeng_duty_breath"],
	&"lingyue": [&"lingyue_hanshuang_wan_zhen", &"lingyue_tayue_lingbo", &"lingyue_lingbo_yizhi", &"lingyue_hanshuang_zhen", &"lingyue_lanjiang", &"lingyue_duty_breath"],
	&"mingwu": [&"mingwu_yinying_duoming", &"mingwu_yinying_jue", &"mingwu_wuyin_sanshi", &"mingwu_counterseal_needles", &"mingwu_mingwu_bu", &"mingwu_saofeng", &"mingwu_duty_breath"],
}


static func is_wanderer() -> bool:
	return GameState.player_faction == &"wanderer"


static func has_chosen_path() -> bool:
	return GameState.player_faction != &""


static func collected_rumor_count() -> int:
	var n := 0
	for r: Dictionary in RUMORS:
		if bool(GameState.get_flag(StringName(r.flag), false)):
			n += 1
	return n


static func is_rumor_collected(rumor_id: String) -> bool:
	for r: Dictionary in RUMORS:
		if String(r.id) == rumor_id:
			return bool(GameState.get_flag(StringName(r.flag), false))
	return false


static func can_investigate_rumor(rumor: Dictionary) -> bool:
	if bool(GameState.get_flag(StringName(rumor.flag), false)):
		return false
	if GameState.player == null:
		return false
	return GameState.player.level >= int(rumor.min_level)


static func collect_rumor(rumor_id: String) -> String:
	for r: Dictionary in RUMORS:
		if String(r.id) != rumor_id:
			continue
		if bool(GameState.get_flag(StringName(r.flag), false)):
			return "该秘闻已收入《江湖秘闻录》。"
		if GameState.player != null and GameState.player.level < int(r.min_level):
			return "需达到 %d 级方可在江湖打探到此条秘闻。" % int(r.min_level)
		GameState.set_flag(StringName(r.flag), true)
		GameState.add_reputation(12)
		if GameState.player != null:
			GameState.player.gain_exp(45)
		GameState.add_training_points(20)
		var total := collected_rumor_count()
		if is_wanderer() and QuestManager.get_status(&"q_wanderer_five_rumors") == QuestDef.Status.NOT_STARTED:
			QuestManager.accept(&"q_wanderer_five_rumors")
		var msg := "收入《%s》（%d/%d），阅历 +20、声望 +12！" % [r.title, total, RUMORS.size()]
		if total >= 3 and not bool(GameState.get_flag(&"wanderer_early_mingwu_truth", false)):
			GameState.set_flag(&"wanderer_early_mingwu_truth", true)
			msg += " 线索互相印证，你已提前识破茗雾山庄借烈云之名构陷江湖的阴谋！"
		EventBus.toast_requested.emit(msg)
		return msg
	return ""


static func find_sect_conflicts(secret_skill_id: StringName) -> Array[StringName]:
	## 返回当前角色已学且与江湖秘闻绝学冲突的门派武功/心法列表；散修始终返回空数组。
	var out: Array[StringName] = []
	if is_wanderer() or GameState.player == null:
		return out
	var pool: Array = SECT_CONFLICT_POOLS.get(GameState.player_faction, [])
	for sid_var: Variant in pool:
		var sid := StringName(sid_var)
		if sid in GameState.player.skills and sid != secret_skill_id:
			out.append(sid)
	return out


static func skill_display_name(skill_id: StringName) -> String:
	var path := "res://data/skills/%s.tres" % String(skill_id)
	if ResourceLoader.exists(path):
		var s := load(path) as Skill
		if s != null and not s.display_name.is_empty():
			return s.display_name
	return String(skill_id)


static func learn_secret_art(secret_skill_id: StringName, abandon_skill_id: StringName = &"") -> Dictionary:
	## 研习江湖秘闻绝学：
	## - 散修：无冲突，满足秘闻数量即可直学；
	## - 五大门派弟子：若已学冲突门派武功，必须传入 abandon_skill_id 自废散功（不退阅历），方可重塑经脉习得。
	if GameState.player == null:
		return {"ok": false, "reason": "角色未就绪"}
	if secret_skill_id in GameState.player.skills:
		return {"ok": false, "reason": "你已习得「%s」。" % skill_display_name(secret_skill_id)}
	var cfg: Dictionary = {}
	for row: Dictionary in SECRET_ARTS:
		if StringName(row.id) == secret_skill_id:
			cfg = row
			break
	if cfg.is_empty():
		return {"ok": false, "reason": "未找到对应秘闻绝学。"}
	var need_rumors := int(cfg.require_rumors)
	if collected_rumor_count() < need_rumors:
		return {"ok": false, "reason": "需先收集至少 %d 份《江湖秘闻录》（当前 %d/%d）。" % [need_rumors, collected_rumor_count(), RUMORS.size()]}
	var conflicts := find_sect_conflicts(secret_skill_id)
	var abandoned_name := ""
	if not is_wanderer() and not conflicts.is_empty():
		if abandon_skill_id == &"" or abandon_skill_id not in conflicts:
			return {
				"ok": false,
				"needs_abandon": true,
				"conflicts": conflicts,
				"reason": String(cfg.conflict_note),
			}
		abandoned_name = skill_display_name(abandon_skill_id)
		var lost_lv := GameState.get_skill_mastery(abandon_skill_id)
		GameState.forget_skill(abandon_skill_id)
		GameState.set_flag(StringName("abandoned_for_%s" % String(secret_skill_id)), String(abandon_skill_id))
		EventBus.toast_requested.emit("你强行散去「%s」（原 %d 重，阅历已耗散），经脉重开！" % [abandoned_name, lost_lv])
	# 绕过偶发低悟性卡死，允许已达门槛或满足秘闻条件的玩家正常悟招
	var learned := GameState.learn_skill(secret_skill_id)
	if not learned and secret_skill_id not in GameState.player.skills:
		var updated: Array[StringName] = []
		updated.assign(GameState.player.skills)
		updated.append(secret_skill_id)
		GameState.player.skills = updated
		GameState.pending_skill_unlocks.erase(secret_skill_id)
		GameState.player.refresh_derived_stats(false)
		GameState.player_changed.emit()
		EventBus.skill_learned.emit(secret_skill_id, skill_display_name(secret_skill_id))
		learned = true
	var msg := "领悟江湖秘闻绝学「%s」！" % skill_display_name(secret_skill_id)
	if not abandoned_name.is_empty():
		msg = "已散功弃去「%s」，成功习得「%s」！" % [abandoned_name, skill_display_name(secret_skill_id)]
	EventBus.toast_requested.emit(msg)
	return {"ok": learned, "message": msg, "abandoned": abandoned_name}


static func get_mentor(mentor_id: String) -> Dictionary:
	for m: Dictionary in MENTORS:
		if String(m.id) == mentor_id:
			return m
	return {}


static func visit_or_challenge_mentor(mentor_id: String) -> Dictionary:
	if not is_wanderer():
		return {"ok": false, "reason": "唯有无门无派的江湖散修，方可入此奇人法眼！"}
	var m := get_mentor(mentor_id)
	if m.is_empty():
		return {"ok": false, "reason": "未找到对应江湖奇人。"}
	if bool(GameState.get_flag(StringName(m.flag), false)):
		return {"ok": false, "reason": "你已获%s真传，无需再试。" % m.name}
	if GameState.player == null or GameState.player.level < int(m.min_level):
		return {"ok": false, "reason": "需达到 %d 级方可拜会%s。" % [int(m.min_level), m.name]}
	if collected_rumor_count() < int(m.require_rumors):
		return {"ok": false, "reason": "需先收集 %d 份《江湖秘闻录》以明江湖大势。" % int(m.require_rumors)}
	var enemy_id := StringName(m.trial_enemy)
	if enemy_id == &"":
		return _grant_mentor_rewards(m)
	SceneRouter.go_battle({
		"enemy_ids": [enemy_id],
		"battle_title": "散修奇遇试剑 · %s" % m.name,
		"allow_flee": true,
		"victory_action": "wanderer_mentor_victory:" + mentor_id,
	})
	return {"ok": true, "started_battle": true}


static func resolve_mentor_victory(mentor_id: String) -> Dictionary:
	var m := get_mentor(mentor_id)
	if m.is_empty():
		return {}
	return _grant_mentor_rewards(m)


static func _grant_mentor_rewards(m: Dictionary) -> Dictionary:
	GameState.set_flag(StringName(m.flag), true)
	var names: Array[String] = []
	for sid_var: Variant in m.rewards:
		var sid := StringName(sid_var)
		if not GameState.learn_skill(sid) and GameState.player != null and sid not in GameState.player.skills:
			var updated: Array[StringName] = []
			updated.assign(GameState.player.skills)
			updated.append(sid)
			GameState.player.skills = updated
			GameState.player.refresh_derived_stats(false)
			GameState.player_changed.emit()
		names.append("《%s》" % skill_display_name(sid))
	GameState.add_training_points(35)
	var msg := "%s欣然倾囊相授：%s（阅历 +35）！" % [m.name, "、".join(names)]
	EventBus.toast_requested.emit(msg)
	return {"ok": true, "message": msg, "skills": m.rewards}
