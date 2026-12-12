class_name MingwuUndercover
extends RefCounted

## 茗雾山庄高难潜伏线、挑拨暗令（照令执行 vs 将计就计/暗度陈仓）、
## 刑樊天生死的抉择与双终局（「清雾守道」特殊好结局 vs 「雾尽残灯」悲剧结局）。

const ORDERS: Array[Dictionary] = [
	{
		"id": "order_01",
		"quest_id": &"q_mingwu_order_01_luoyang",
		"title": "暗令一 · 洛阳离间华山与武当",
		"chapter": "第四章",
		"min_level": 10,
		"resolved_flag": "mingwu_order_01_resolved",
		"choice_flag": "mingwu_order_01_mode",
		"counter_enemy": &"mingwu_enforcer_captain",
		"obey_desc": "按苏雾笙密令将伪造书信投入华山与武当驻点，挑起正派猜忌（免战，领 160 两，但正道裂痕加深）。",
		"counter_desc": "暗中通气封砚秋与两派长老，将计就计反套内署密账！须硬撼察觉异样的【茗雾内署执刑使】（高难战）。",
		"obey_gold": 160,
		"counter_gold": 190,
		"counter_tp": 65,
	},
	{
		"id": "order_02",
		"quest_id": &"q_mingwu_order_02_snowridge",
		"title": "暗令二 · 雪岭焚粮嫁祸烈云盟",
		"chapter": "第五章",
		"min_level": 13,
		"resolved_flag": "mingwu_order_02_resolved",
		"choice_flag": "mingwu_order_02_mode",
		"counter_enemy": &"mingwu_enforcer_captain",
		"obey_desc": "趁夜烧毁古峰护粮信物并遗留假烈云赤旗，坐视古峰与烈云血拼（免战，领 200 两，但烈云旧部死伤惨重）。",
		"counter_desc": "暗度陈仓保下寒冬粮车并反扣假旗采买账簿！迎战【茗雾内署执刑使】并掌握苏雾笙通敌铁证（高难战）。",
		"obey_gold": 200,
		"counter_gold": 240,
		"counter_tp": 85,
	},
	{
		"id": "order_03",
		"quest_id": &"q_mingwu_order_03_master_guard",
		"title": "暗令三 · 林西夜变与刑樊天生死",
		"chapter": "第六章",
		"min_level": 16,
		"resolved_flag": "mingwu_order_03_resolved",
		"choice_flag": "mingwu_order_03_mode",
		"counter_enemy": &"mingwu_shadow_assassin",
		"obey_desc": "顺从山庄调令暂离林西或醒悟太迟：血茶卫先一步夜袭师徒院落，师父刑樊天力护旧卷重伤牺牲！",
		"counter_desc": "凭前两令暗度陈仓截获的密信，抢先伏击【血茶卫首座·冷鸦】（极难战），保下师父刑樊天性命！",
		"obey_gold": 180,
		"counter_gold": 320,
		"counter_tp": 120,
	},
]


static func is_mingwu() -> bool:
	return GameState.player_faction == &"mingwu"


static func awake_score() -> int:
	return int(GameState.get_flag(&"mingwu_awake_score", 0))


static func obey_score() -> int:
	return int(GameState.get_flag(&"mingwu_obey_score", 0))


static func can_save_master() -> bool:
	return awake_score() >= 2


static func get_order(order_id: String) -> Dictionary:
	for row: Dictionary in ORDERS:
		if String(row.id) == order_id:
			return row
	return {}


static func is_order_resolved(order_id: String) -> bool:
	var row := get_order(order_id)
	return not row.is_empty() and bool(GameState.get_flag(StringName(row.resolved_flag), false))


static func execute_obey(order_id: String) -> Dictionary:
	var row := get_order(order_id)
	if row.is_empty():
		return {"ok": false, "reason": "未找到对应暗令。"}
	if is_order_resolved(order_id):
		return {"ok": false, "reason": "该暗令已有定局。"}
	if GameState.player != null and GameState.player.level < int(row.min_level):
		return {"ok": false, "reason": "需达到 %d 级方可接手此暗令。" % int(row.min_level)}
	var qid := StringName(row.quest_id)
	if QuestManager.get_status(qid) == QuestDef.Status.NOT_STARTED:
		QuestManager.accept(qid)
	GameState.set_flag(StringName(row.choice_flag), "obey")
	GameState.set_flag(&"mingwu_obey_score", obey_score() + 1)
	GameState.add_gold(int(row.obey_gold))
	var msg := "你照令执行了「%s」，获赏银两 %d。" % [row.title, int(row.obey_gold)]
	if order_id == "order_03":
		GameState.set_flag(&"master_xing_fallen", true)
		GameState.set_flag(&"master_xing_saved", false)
		GameState.set_flag(&"mingwu_tragic_ending_late", true)
		msg = "醒悟太迟！血茶卫先一步攻入林西，刑樊天为护旧卷力竭牺牲……你决意反水，但正道已伤亡惨重（解锁悲壮终局「雾尽残灯」）。"
	GameState.set_flag(StringName(row.resolved_flag), true)
	EventBus.toast_requested.emit(msg)
	return {"ok": true, "message": msg}


static func start_counter_scheme(order_id: String) -> Dictionary:
	var row := get_order(order_id)
	if row.is_empty():
		return {"ok": false, "reason": "未找到对应暗令。"}
	if is_order_resolved(order_id):
		return {"ok": false, "reason": "该暗令已有定局。"}
	if GameState.player != null and GameState.player.level < int(row.min_level):
		return {"ok": false, "reason": "需达到 %d 级方可暗度陈仓应战。" % int(row.min_level)}
	if order_id == "order_03" and not can_save_master():
		return {
			"ok": false,
			"reason": "前两次暗令未坚持暗度陈仓（当前识破度 %d/2），未能截获血茶卫密信，已来不及提前设伏护师！" % awake_score(),
		}
	var qid := StringName(row.quest_id)
	if QuestManager.get_status(qid) == QuestDef.Status.NOT_STARTED:
		QuestManager.accept(qid)
	SceneRouter.go_battle({
		"enemy_ids": [StringName(row.counter_enemy)],
		"battle_title": "茗雾暗度陈仓（高难）· %s" % row.title,
		"allow_flee": true,
		"victory_action": "mingwu_counter_victory:" + order_id,
	})
	return {"ok": true, "started_battle": true}


static func resolve_counter_victory(order_id: String) -> Dictionary:
	var row := get_order(order_id)
	if row.is_empty():
		return {}
	if is_order_resolved(order_id):
		return {"ok": true}
	GameState.set_flag(StringName(row.choice_flag), "counter")
	GameState.set_flag(&"mingwu_awake_score", awake_score() + 1)
	GameState.add_gold(int(row.counter_gold))
	GameState.add_training_points(int(row.counter_tp))
	GameState.add_reputation(35)
	var msg := "将计就计大胜！识破苏雾笙暗桩布局，银两 +%d、阅历 +%d！" % [int(row.counter_gold), int(row.counter_tp)]
	if order_id == "order_03":
		GameState.set_flag(&"master_xing_saved", true)
		GameState.set_flag(&"master_xing_fallen", false)
		GameState.set_flag(&"mingwu_tragic_ending_late", false)
		if QuestManager.get_status(&"q_mingwu_inner_uprising") == QuestDef.Status.NOT_STARTED:
			QuestManager.accept(&"q_mingwu_inner_uprising")
		msg = "力斩血茶卫首座冷鸦！师父刑樊天化险为夷、幸存归隐，并与封砚秋约定在终章里应外合掀翻苏雾笙！"
	GameState.set_flag(StringName(row.resolved_flag), true)
	EventBus.toast_requested.emit(msg)
	return {"ok": true, "message": msg}


static func launch_inner_uprising() -> Dictionary:
	if not is_mingwu():
		return {"ok": false, "reason": "仅茗雾山庄弟子可发动内院倒戈。"}
	if not bool(GameState.get_flag(&"master_xing_saved", false)) or awake_score() < 2:
		return {"ok": false, "reason": "须在暗令抉择中暗度陈仓并成功护下师父刑樊天，方可联合正义之士里应外合！"}
	if bool(GameState.get_flag(&"mingwu_special_ending_clear", false)):
		return {"ok": false, "reason": "内院正义之士已布阵就绪，终章将触发特殊结局「清雾守道」！"}
	if QuestManager.get_status(&"q_mingwu_inner_uprising") == QuestDef.Status.NOT_STARTED:
		QuestManager.accept(&"q_mingwu_inner_uprising")
	GameState.set_flag(&"mingwu_uprising_ready", true)
	GameState.set_flag(&"mingwu_special_ending_clear", true)
	GameState.add_reputation(60)
	GameState.add_training_points(100)
	var msg := "封砚秋、老药工与茗雾正义弟子全员倒戈！终章已解锁特殊好结局「清雾守道」（刑樊天幸存，阅历 +100）！"
	EventBus.toast_requested.emit(msg)
	return {"ok": true, "message": msg}


static func status_summary() -> String:
	if bool(GameState.get_flag(&"mingwu_special_ending_clear", false)):
		return "特殊终局「清雾守道」已就绪 · 师父刑樊天幸存"
	if bool(GameState.get_flag(&"mingwu_tragic_ending_late", false)) or bool(GameState.get_flag(&"master_xing_fallen", false)):
		return "悲壮终局「雾尽残灯」· 师父刑樊天已牺牲"
	if bool(GameState.get_flag(&"master_xing_saved", false)):
		return "师父刑樊天已护下 · 待发动「清雾守道」内院倒戈"
	return "暗度陈仓 %d 次 · 照令挑拨 %d 次" % [awake_score(), obey_score()]
