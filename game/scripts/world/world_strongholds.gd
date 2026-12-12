class_name WorldStrongholds
extends RefCounted
## 大世界自由探索「恶名山寨 / 绿林山头」挑战体系：
## - 第三章择定门派（含散修）后正式开放，官兵不敢踏足的 5 座险恶山寨按等级阶梯分布；
## - 拔寨后解锁高阶制药秘方、珍稀装备、大额银两/声望/阅历，并记入世界清平状态与散修奇遇门槛。

const STRONGHOLDS: Array[Dictionary] = [
	{
		"id": "blackwind_ridge",
		"name": "黑风岭山寨",
		"region": "中原北麓山林",
		"level_text": "8～10级",
		"min_level": 8,
		"boss_name": "铁臂阎罗·雷震山",
		"tactic": "重甲护身：先破甲碎防，再以重外功击之（或毒伤磨血）",
		"desc": "盘踞中原北道官兵不敢入的凶险匪寨，劫掠商旅无数。",
		"enemy_ids": [&"stronghold_blackwind_boss", &"bandit_leader", &"bandit_scout"],
		"battle_bg": "res://art/backgrounds/battle_linxi_road_v1.png",
		"reward_gold": 180,
		"reward_reputation": 35,
		"reward_training": 65,
		"reward_exp": 220,
		"reward_items": [{"id": &"heavy_iron_sword", "count": 1}, {"id": &"iron_ore", "count": 6}],
		"unlock_flag": &"recipe_blood_activator",
		"unlock_label": "解锁高阶药方《活血散》",
	},
	{
		"id": "python_cove",
		"name": "青蟒坞水寨",
		"region": "江南芦荡深处",
		"level_text": "12～14级",
		"min_level": 12,
		"boss_name": "翻江蛟·戚横舟",
		"tactic": "罡气护脉＋毒兵：以内功叠内伤震脉破之，宜备解毒丹",
		"desc": "藏身江南水网芦荡的水匪老巢，常以毒镖暗袭过往客船。",
		"enemy_ids": [&"stronghold_python_boss", &"reed_smuggler", &"reed_assassin"],
		"battle_bg": "res://art/backgrounds/battle_linxi_road_v1.png",
		"reward_gold": 280,
		"reward_reputation": 45,
		"reward_training": 90,
		"reward_exp": 310,
		"reward_items": [{"id": &"wind_walker_boots", "count": 1}, {"id": &"antidote_pill", "count": 3}],
		"unlock_flag": &"recipe_mana_pill",
		"unlock_label": "解锁高阶药方《凝气丹》",
	},
	{
		"id": "redcliff_lair",
		"name": "赤煞崖匪巢",
		"region": "赤岩西域戈壁",
		"level_text": "15～17级",
		"min_level": 15,
		"boss_name": "沙狼王·巴图尔",
		"tactic": "重甲护身＋高攻连斩：破甲配外功爆发，注意防高伤重劈",
		"desc": "关外赤岩绝壁上的悍匪据点，官军两次围剿皆折戟而归。",
		"enemy_ids": [&"stronghold_redcliff_boss", &"wild_elite_convoy", &"bandit_leader"],
		"battle_bg": "res://art/backgrounds/battle_linxi_road_v1.png",
		"reward_gold": 420,
		"reward_reputation": 60,
		"reward_training": 120,
		"reward_exp": 420,
		"reward_items": [{"id": &"iron_mail", "count": 1}, {"id": &"iron_ore", "count": 12}],
		"unlock_flag": &"",
		"unlock_label": "获玄铁重甲与大量铁矿",
	},
	{
		"id": "soulvalley_den",
		"name": "断魂谷恶人窟",
		"region": "南疆毒瘴幽谷",
		"level_text": "18～20级",
		"min_level": 18,
		"boss_name": "五毒散人·娄孤煞",
		"tactic": "罡气护脉＋烈毒封脉：内功震脉速破，务必佩戴丹砂佩/冰心玉",
		"desc": "江湖亡命徒与用毒邪徒盘踞的死地，方圆十里无人敢近。",
		"enemy_ids": [&"stronghold_soulvalley_boss", &"wild_elite_mistwood", &"reed_assassin"],
		"battle_bg": "res://art/backgrounds/battle_linxi_road_v1.png",
		"reward_gold": 560,
		"reward_reputation": 80,
		"reward_training": 160,
		"reward_exp": 540,
		"reward_items": [{"id": &"ice_heart_jade", "count": 1}, {"id": &"clarity_dew", "count": 3}],
		"unlock_flag": &"recipe_healing_pill_major",
		"unlock_label": "解锁高阶药方《大还丹》",
	},
	{
		"id": "ghostpeak_fort",
		"name": "鬼哭峰血寨",
		"region": "东海绝险雪崖",
		"level_text": "22～24级",
		"min_level": 22,
		"boss_name": "血刀狂魔·厉沧海",
		"tactic": "双态宗师（重甲/罡气切换）＋毒兵：需多系连招或队友分工破局",
		"desc": "官军三剿皆败的武林第一恶寨，拔除此寨乃锄强扶弱之最高义举。",
		"enemy_ids": [&"stronghold_ghostpeak_boss", &"wild_elite_lieyun", &"wild_elite_gallery"],
		"battle_bg": "res://art/backgrounds/battle_linxi_road_v1.png",
		"reward_gold": 800,
		"reward_reputation": 120,
		"reward_training": 220,
		"reward_exp": 760,
		"reward_items": [{"id": &"tiger_roar_blade", "count": 1}, {"id": &"life_extend_pill", "count": 3}],
		"unlock_flag": &"stronghold_all_hero_title",
		"unlock_label": "获珍稀虎啸刀与百姓立碑传颂",
	},
]


static func is_unlocked() -> bool:
	## 第三章完成门派选择（拜入五派或选定散修）后开放
	if GameState.current_chapter >= 4:
		return true
	return bool(GameState.get_flag(&"joined_faction")) or String(GameState.player_faction) != ""


static func cleared_flag(stronghold_id: String) -> StringName:
	return StringName("stronghold_cleared_" + stronghold_id)


static func is_cleared(stronghold_id: String) -> bool:
	return bool(GameState.get_flag(cleared_flag(stronghold_id)))


static func cleared_count() -> int:
	var n := 0
	for row: Dictionary in STRONGHOLDS:
		if is_cleared(String(row.id)):
			n += 1
	return n


static func find(stronghold_id: String) -> Dictionary:
	for row: Dictionary in STRONGHOLDS:
		if String(row.id) == stronghold_id:
			return row
	return {}


static func start_assault(stronghold_id: String) -> bool:
	if not is_unlocked():
		EventBus.toast_requested.emit("此寨凶名赫赫，官兵尚不敢近；待第三章择定门路、武艺小成后再来清剿。")
		return false
	var row := find(stronghold_id)
	if row.is_empty():
		return false
	var enemies: Array[StringName] = []
	for eid: StringName in row.enemy_ids:
		enemies.append(eid)
	SceneRouter.go_battle({
		"enemy_id": enemies[0],
		"enemy_ids": enemies,
		"battle_bg_path": String(row.battle_bg),
		"can_flee": true,
		"victory_action": "stronghold_victory:" + stronghold_id,
		"encounter_title": "拔寨剿匪 · " + String(row.name),
	})
	return true


static func resolve_victory(stronghold_id: String) -> String:
	var row := find(stronghold_id)
	if row.is_empty():
		return ""
	var first_clear := not is_cleared(stronghold_id)
	GameState.set_flag(cleared_flag(stronghold_id), true)
	var gold_gain: int = int(row.reward_gold) if first_clear else int(round(float(row.reward_gold) * 0.35))
	var rep_gain: int = int(row.reward_reputation) if first_clear else 5
	var train_gain: int = int(row.reward_training) if first_clear else 15
	GameState.add_gold(gold_gain)
	GameState.add_reputation(rep_gain)
	GameState.add_training_points(train_gain)
	var extras: Array[String] = []
	if first_clear:
		for item_row: Dictionary in row.reward_items:
			Inventory.add_item(StringName(item_row.id), int(item_row.count))
		var uf: StringName = row.unlock_flag
		if uf != &"":
			GameState.set_flag(uf, true)
			extras.append(String(row.unlock_label))
	var msg := "平定【%s】！赏银 +%d、声望 +%d、阅历 +%d%s" % [
		String(row.name), gold_gain, rep_gain, train_gain,
		(" · " + "、".join(extras)) if not extras.is_empty() else ""
	]
	EventBus.toast_requested.emit(msg)
	return msg
