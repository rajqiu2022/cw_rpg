extends RefCounted

# School standing belongs to this save. Narrative trust and world renown have other consumers.
const SCHOOLS := {
	"wudang": ["武当", "修缮梅桩", "timber_bundle", "openworld_wudang_gate", "武当山门", 3],
	"huashan": ["华山", "整备剑穗", "cloth_roll", "openworld_huashan_forecourt", "华山前庭", 3],
	"gufeng": ["古峰", "修补刀架", "iron_ore", "ch5_s1_relief_road", "赈粮路", 5],
	"lingyue": ["凌月", "备药护山", "herb_bundle", "ch2_s4_lingyue_gate", "凌月山门", 3],
	"mingwu": ["茗雾", "补给茶棚", "grain_sack", "ch7_s2_mingwu_tea_town", "茗雾茶镇", 7],
}
const DUTIES := ["supply", "spar", "visit"]
const RANKS := ["记名弟子", "内门弟子", "亲传弟子", "首席弟子"]
const THRESHOLDS := [0, 10, 30, 60]

static func is_member() -> bool:
	return SCHOOLS.has(String(GameState.player_faction)) and bool(GameState.flags.get("joined_faction", false))

static func school() -> Array:
	return SCHOOLS[String(GameState.player_faction)]

static func rank_index(points: int) -> int:
	var highest := 3
	if has_chief_trial() and not GameState.get_flag(chief_flag("claimed")):
		highest = 2
	for i in range(highest, 0, -1):
		if points >= THRESHOLDS[i]:
			return i
	return 0

static func record() -> Dictionary:
	if not is_member():
		return {}
	var key := "sect_duties_" + String(GameState.player_faction)
	var data: Dictionary = GameState.flags.get(key, {})
	var today := floori(Time.get_unix_time_from_system() / 86400.0)
	if data.is_empty():
		data = {"standing": 0, "active": "", "done": [], "day": today, "chapter": GameState.current_chapter}
	if has_chief_trial() and not data.has("chief_bonus_paid"):
		# The previous rules paid immediately on crossing 60.
		data.chief_bonus_paid = int(data.standing) >= 60
	if today > int(data.day) or GameState.current_chapter > int(data.chapter):
		data.done = []
		data.day = maxi(int(data.day), today)
		data.chapter = maxi(int(data.chapter), GameState.current_chapter)
	GameState.flags[key] = data
	return data

static func route() -> Array:
	var spec := school()
	if GameState.current_chapter < int(spec[5]):
		return ["ch3_s1_wulin_assembly", "武林会场"]
	return [spec[3], spec[4]]

static func accept(duty: String) -> bool:
	var data := record()
	if data.is_empty() or duty not in DUTIES or data.active != "" or duty in data.done:
		return false
	data.active = duty
	data.won = false
	if duty == "visit":
		data.route = route()
	return true

static func cancel() -> void:
	var data := record()
	if not data.is_empty():
		data.active = ""

static func on_battle_ended(victory: bool, fled: bool) -> void:
	if victory and not fled and is_member():
		var data := record()
		if data.active == "spar":
			data.won = true

static func ready_to_report(data: Dictionary) -> bool:
	match data.get("active", ""):
		"supply": return Inventory.count_of(StringName(school()[2])) >= 2
		"spar": return bool(data.get("won", false))
		"visit": return String(SceneRouter.get_current_field_id()) == String(data.route[0])
	return false

static func reward_skill(rank: int) -> StringName:
	return StringName(String(GameState.player_faction) + ("_duty_form" if rank == 1 else "_duty_breath"))

static func reward_label(rank: int) -> String:
	if rank == 3:
		return "通过首席考验" if has_chief_trial() else "额外获阅历 100"
	var id := reward_skill(rank)
	var skill := load("res://data/skills/%s.tres" % id) as Skill
	return skill.display_name

static func report() -> String:
	var data := record()
	if data.is_empty() or not ready_to_report(data):
		return ""
	var duty := String(data.active)
	var previous_points := int(data.standing)
	data.active = ""
	if duty == "supply" and not Inventory.remove_item(StringName(school()[2]), 2):
		data.active = duty
		return ""
	data.done.append(duty)
	data.standing = int(data.standing) + 10
	GameState.add_training_points(15)
	return "交差得师门声望 10、阅历 15" + promotion(data, previous_points)

static func promotion(data: Dictionary, previous_points: int) -> String:
	var rank := rank_index(int(data.standing))
	var previous := rank_index(previous_points)
	var result := ""
	if rank > previous:
		result += "。晋为%s" % RANKS[rank]
		if rank < 3:
			var id := reward_skill(rank)
			GameState.learn_skill(id)
			result += "，%s%s" % [("习得" if id in GameState.player.skills else "待悟"), reward_label(rank)]
		else:
			GameState.add_training_points(100)
			result += "，另获阅历 100"
	if has_chief_trial() and previous_points < 60 and int(data.standing) >= 60:
		result += "。首席考验已开放，可在课业簿接令"
	return result

static func has_chief_trial() -> bool:
	return is_member() and GameState.player_faction in [&"gufeng", &"mingwu", &"wudang", &"huashan", &"lingyue"]

static func chief_flag(step: String) -> StringName:
	return StringName("chief_%s_%s" % [GameState.player_faction, step])

static func take_chief_trial() -> bool:
	if not has_chief_trial() or int(record().standing) < 60 or GameState.get_flag(chief_flag("accepted")):
		return false
	GameState.set_flag(chief_flag("accepted"), true)
	evaluate_chief_trial_progress()
	return true

static func evaluate_chief_trial_progress() -> bool:
	## 核验武当/华山/凌月三派首席考验进度（古峰与茗雾由东大陆剧情事件驱动）。
	if not has_chief_trial() or not GameState.get_flag(chief_flag("accepted")) or GameState.get_flag(chief_flag("resolved")):
		return GameState.get_flag(chief_flag("resolved")) == true
	var faction := GameState.player_faction
	if faction == &"wudang":
		# 太和问道试：研习武当玄武格/太极系武学至 7 重以上，或完成任意 3 次正式切磋胜利
		var wins := 0
		for rec: Dictionary in GameState.sparring_records.values():
			if bool(rec.get("won", false)):
				wins += 1
		if int(GameState.skill_mastery.get("wudang_xuanwu_ge", 0)) >= 7 or wins >= 3:
			GameState.set_flag(chief_flag("resolved"), true)
			return true
	elif faction == &"huashan":
		# 孤峰论剑试：研习华山紫霞凝罡或剑断千山至 7 重以上，或于洛阳/考校场切磋胜出 4 场
		var wins := 0
		for rec: Dictionary in GameState.sparring_records.values():
			if bool(rec.get("won", false)):
				wins += 1
		if int(GameState.skill_mastery.get("huashan_zixia_ninggang", 0)) >= 7 or int(GameState.skill_mastery.get("huashan_jianduan_qianshan", 0)) >= 7 or wins >= 4:
			GameState.set_flag(chief_flag("resolved"), true)
			return true
	elif faction == &"lingyue":
		# 寒潭踏月试：研习凌月踏月凌波至 7 重以上，或达成高机敏（>= 24）并胜出 3 场切磋
		var wins := 0
		for rec: Dictionary in GameState.sparring_records.values():
			if bool(rec.get("won", false)):
				wins += 1
		if int(GameState.skill_mastery.get("lingyue_tayue_lingbo", 0)) >= 7 or (GameState.player != null and GameState.player.agility >= 24 and wins >= 3):
			GameState.set_flag(chief_flag("resolved"), true)
			return true
	return false

static func claim_chief_trial() -> bool:
	if not has_chief_trial() or int(record().standing) < 60:
		return false
	evaluate_chief_trial_progress()
	if not GameState.get_flag(chief_flag("accepted")) or not GameState.get_flag(chief_flag("resolved")) or GameState.get_flag(chief_flag("claimed")):
		return false
	var data := record()
	var paid := bool(data.chief_bonus_paid)
	data.chief_bonus_paid = true
	GameState.set_flag(chief_flag("claimed"), true)
	if not paid:
		GameState.add_training_points(100)
	return true

static func chief_hint() -> String:
	evaluate_chief_trial_progress()
	if GameState.get_flag(chief_flag("claimed")):
		return "掌门已授首席，功簿留名。"
	if GameState.get_flag(chief_flag("resolved")):
		return "考验已成，可呈报师门。"
	if GameState.player_faction == &"wudang":
		return "【太和问道试】将「玄武格」研读至七重以上，或于江湖切磋胜出三场，再回山复命。"
	if GameState.player_faction == &"huashan":
		return "【孤峰论剑试】将「紫霞凝罡」或「剑断千山」研读至七重以上，或于江湖切磋胜出四场，再回剑台复命。"
	if GameState.player_faction == &"lingyue":
		return "【寒潭踏月试】将「踏月凌波」研读至七重以上，或身法机敏达 24 且切磋胜出三场，再回月阁复命。"
	if GameState.player_faction == &"gufeng":
		if GameState.get_flag(chief_flag("escorting")):
			return "护送同门至沧浦东仓，破甲后击败拦路人。"
		return "去东大陆盐湾村，在盐仓外接应受伤同门。"
	if GameState.get_flag(chief_flag("ledger")):
		return "潮门港西栈外，找提灯接货人对质。"
	if GameState.get_flag(chief_flag("salt")):
		return "去潮门港找货栈账房，比对交割簿。"
	if GameState.get_flag(chief_flag("tea")):
		return "去盐湾村找晒盐村民，辨清篓上的毒痕。"
	return "去东大陆茶岭村，向茶农查问病倒的脚夫。"
