class_name SectStorylines
extends RefCounted

## 四大正派（武当、华山、古峰、凌月）专属主线差异节点与八条门派支线任务管理。

const SECT_MAIN_HOOKS: Dictionary = {
	&"wudang": {
		"sect_name": "武当派",
		"main_flavor": "武当重「以静制动、悬脉明理」：第四章洛阳查案时可凭道门脉理识破毒丹来源，第六章可借山门旧录比对十五年前死名活账，最终汇入武林会盟正义主结局。",
		"quests": [
			{
				"id": "wudang_q1",
				"quest_id": &"q_sect_wudang_01_pulse_audit",
				"title": "观脉辨毒 · 擒假道妖人",
				"min_level": 9,
				"enemy_id": &"sect_quest_wudang_foe",
				"flag": "sect_wudang_q1_done",
				"reward_gold": 110,
				"reward_tp": 40,
				"desc": "洛阳外假道士玄尘子兜售毒丹败坏武当声名。胜之（真气护体，宜用内伤/内功破局）即可查明其与茗雾暗桩勾连。",
			},
			{
				"id": "wudang_q2",
				"quest_id": &"q_sect_wudang_02_taiji_guard",
				"title": "太极清源 · 退内署暗探",
				"min_level": 14,
				"enemy_id": &"mingwu_enforcer_captain",
				"flag": "sect_wudang_q2_done",
				"reward_gold": 180,
				"reward_tp": 70,
				"desc": "潜入武当外院窃取旧案密录的茗雾执刑使现身。击败强敌夺回密录，为武林会盟备齐铁证。",
			},
		],
	},
	&"huashan": {
		"sect_name": "华山派",
		"main_flavor": "华山重「剑意凌霄、辨锋识伪」：第四章可一眼辨出伪烈云剑招暗藏华山变式，第五章雪岭可循剑痕追查外叛内应，最终汇入正义主结局。",
		"quests": [
			{
				"id": "huashan_q1",
				"quest_id": &"q_sect_huashan_01_sword_trace",
				"title": "孤峰验剑痕 · 追盗谱剑客",
				"min_level": 10,
				"enemy_id": &"sect_quest_huashan_foe",
				"flag": "sect_huashan_q1_done",
				"reward_gold": 120,
				"reward_tp": 45,
				"desc": "盗谱剑客曲影以华山剑招栽赃同门。先破其重甲再斩剑锋，洗清华山嫌疑。",
			},
			{
				"id": "huashan_q2",
				"quest_id": &"q_sect_huashan_02_stolen_manual",
				"title": "追回紫霞残谱 · 截暗桩头目",
				"min_level": 15,
				"enemy_id": &"sect_quest_lingyue_foe",
				"flag": "sect_huashan_q2_done",
				"reward_gold": 200,
				"reward_tp": 75,
				"desc": "藏经阁失窃的紫霞注疏正被押往茗雾外院。拦截暗桩头目夺回残谱！",
			},
		],
	},
	&"gufeng": {
		"sect_name": "古峰堡",
		"main_flavor": "古峰重「铁肩担义、先锋护民」：第五章雪岭赈粮时可率古峰先锋硬撼重甲，第七章可携古峰信物与烈云旧部当面核账化解宿怨，最终汇入正义主结局。",
		"quests": [
			{
				"id": "gufeng_q1",
				"quest_id": &"q_sect_gufeng_01_iron_convoy",
				"title": "重甲护赈粮 · 破截粮铁骑",
				"min_level": 12,
				"enemy_id": &"sect_quest_gufeng_foe",
				"flag": "sect_gufeng_q1_done",
				"reward_gold": 140,
				"reward_tp": 55,
				"desc": "雪岭断崖截粮铁骑重甲厚盾，须先破甲再以重刀强攻，护送寒冬粮车通关。",
			},
			{
				"id": "gufeng_q2",
				"quest_id": &"q_sect_gufeng_02_mountain_oath",
				"title": "断崖立盟誓 · 斩离间暗使",
				"min_level": 16,
				"enemy_id": &"mingwu_enforcer_captain",
				"flag": "sect_gufeng_q2_done",
				"reward_gold": 210,
				"reward_tp": 80,
				"desc": "击退企图在古峰与烈云旧部会谈时突袭灭口的茗雾执刑使，稳固停火同盟。",
			},
		],
	},
	&"lingyue": {
		"sect_name": "凌月阁",
		"main_flavor": "凌月重「夜影追讯、明察秋毫」：第五至六章可截获伪造凌月印鉴的假信，第七章可率暗桩路线掩护证人突围，最终汇入正义主结局。",
		"quests": [
			{
				"id": "lingyue_q1",
				"quest_id": &"q_sect_lingyue_01_moon_dispatch",
				"title": "月夜追密信 · 截暗桩首领",
				"min_level": 13,
				"enemy_id": &"sect_quest_lingyue_foe",
				"flag": "sect_lingyue_q1_done",
				"reward_gold": 150,
				"reward_tp": 60,
				"desc": "凌月送往洛阳的暗码密信被截。击破截信首领夺回原信，揭穿假讯阴谋。",
			},
			{
				"id": "lingyue_q2",
				"quest_id": &"q_sect_lingyue_02_shadow_purge",
				"title": "清扫暗桩网 · 拔除茗雾眼线",
				"min_level": 16,
				"enemy_id": &"mingwu_enforcer_captain",
				"flag": "sect_lingyue_q2_done",
				"reward_gold": 220,
				"reward_tp": 85,
				"desc": "会盟前拔除潜伏在驿道的茗雾核心暗桩守卫，确保证人安全抵营。",
			},
		],
	},
}


static func is_four_righteous_sect() -> bool:
	return SECT_MAIN_HOOKS.has(GameState.player_faction)


static func current_sect_data() -> Dictionary:
	return SECT_MAIN_HOOKS.get(GameState.player_faction, {})


static func start_sect_quest(entry_id: String) -> Dictionary:
	var data := current_sect_data()
	if data.is_empty():
		return {"ok": false, "reason": "当前非四大正派弟子。"}
	for q: Dictionary in data.quests:
		if String(q.id) != entry_id:
			continue
		if bool(GameState.get_flag(StringName(q.flag), false)):
			return {"ok": false, "reason": "该门派专属任务已完成。"}
		if GameState.player != null and GameState.player.level < int(q.min_level):
			return {"ok": false, "reason": "需达到 %d 级方可领命出战。" % int(q.min_level)}
		var qid := StringName(q.quest_id)
		if QuestManager.get_status(qid) == QuestDef.Status.NOT_STARTED:
			QuestManager.accept(qid)
		SceneRouter.go_battle({
			"enemy_ids": [StringName(q.enemy_id)],
			"battle_title": "%s专属任务 · %s" % [data.sect_name, q.title],
			"allow_flee": true,
			"victory_action": "sect_story_victory:%s:%s" % [String(GameState.player_faction), entry_id],
		})
		return {"ok": true, "started_battle": true}
	return {"ok": false, "reason": "未找到对应门派任务。"}


static func resolve_victory(faction_str: String, entry_id: String) -> Dictionary:
	var data: Dictionary = SECT_MAIN_HOOKS.get(StringName(faction_str), {})
	if data.is_empty():
		return {}
	for q: Dictionary in data.quests:
		if String(q.id) != entry_id:
			continue
		var flag_name := StringName(q.flag)
		var first_clear := not bool(GameState.get_flag(flag_name, false))
		GameState.set_flag(flag_name, true)
		var qid := StringName(q.quest_id)
		if QuestManager.get_status(qid) == QuestDef.Status.NOT_STARTED:
			QuestManager.accept(qid)
		if first_clear:
			GameState.add_gold(int(q.reward_gold))
			GameState.add_training_points(int(q.reward_tp))
			GameState.add_reputation(25)
			var msg := "完成%s专属任务「%s」！银两 +%d、阅历 +%d、声望 +25！" % [
				data.sect_name, q.title, int(q.reward_gold), int(q.reward_tp)
			]
			EventBus.toast_requested.emit(msg)
			return {"ok": true, "message": msg}
		return {"ok": true}
	return {}
