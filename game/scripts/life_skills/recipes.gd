extends RefCounted
## 配方目录（纯数据）。
## - 所有随身制药配方均不消耗银两（gold = 0），同一成品绝不重复列项；
## - 基础药方默认掌握；后期高级药方通过 require_flag 特殊获取后解锁。
const DATA := [
	# --- 基础常备药方（零银两，野外常见药草即可配制） ---
	{"id":"healing_pill_minor","station":"medicine","group":"basic","output":"healing_pill_minor","count":1,"ingredients":{"field_herb_peony":1},"gold":0,"min_level":1,"require_stock":false},
	{"id":"inner_breath_pill","station":"medicine","group":"basic","output":"inner_breath_pill","count":1,"ingredients":{"field_herb_licorice":1},"gold":0,"min_level":1,"require_stock":false},
	{"id":"antidote_pill","station":"medicine","group":"basic","output":"antidote_pill","count":1,"ingredients":{"field_herb_honeysuckle":1,"field_herb_plantain":1},"gold":0,"min_level":1,"require_stock":false},
	# --- 临战基础药方（零银两，店铺不出售） ---
	{"id":"clear_sight_powder","station":"medicine","group":"combat","output":"clear_sight_powder","count":1,"ingredients":{"field_herb_mint":1,"field_herb_plantain":1},"gold":0,"min_level":1,"require_stock":false},
	{"id":"field_edge_pill","station":"medicine","group":"combat","output":"field_edge_pill","count":1,"ingredients":{"field_herb_licorice":1,"field_herb_danshen":1},"gold":0,"min_level":1,"require_stock":false},
	{"id":"field_focus_pill","station":"medicine","group":"combat","output":"field_focus_pill","count":1,"ingredients":{"field_herb_mint":1,"field_herb_danshen":1},"gold":0,"min_level":1,"require_stock":false},
	{"id":"field_guard_powder","station":"medicine","group":"combat","output":"field_guard_powder","count":1,"ingredients":{"field_herb_perilla":1,"field_herb_mugwort":1},"gold":0,"min_level":1,"require_stock":false},
	{"id":"field_breath_pill","station":"medicine","group":"combat","output":"field_breath_pill","count":1,"ingredients":{"field_herb_mint":1,"field_herb_astragalus":1},"gold":0,"min_level":1,"require_stock":false},
	# --- 后期高级药方（需通过秘方/支线/奇遇特殊获取解锁，零银两） ---
	{"id":"blood_activator","station":"medicine","group":"advanced","output":"blood_activator","count":1,"ingredients":{"field_herb_peony":2,"field_herb_danshen":1},"gold":0,"min_level":5,"require_stock":false,"require_flag":"recipe_blood_activator"},
	{"id":"mana_pill","station":"medicine","group":"advanced","output":"mana_pill","count":1,"ingredients":{"field_herb_licorice":2,"field_herb_astragalus":1},"gold":0,"min_level":5,"require_stock":false,"require_flag":"recipe_mana_pill"},
	{"id":"healing_pill_major","station":"medicine","group":"advanced","output":"healing_pill_major","count":1,"ingredients":{"field_herb_peony":2,"field_herb_astragalus":2,"field_herb_danshen":1},"gold":0,"min_level":8,"require_stock":false,"require_flag":"recipe_healing_pill_major"},
	# --- 铁匠铺基础锻造 ---
	{"id":"iron_sword","station":"blacksmith","output":"iron_sword","count":1,"ingredients":{"iron_ore":6},"gold":20,"min_level":1,"require_stock":false},
	{"id":"iron_helmet","station":"blacksmith","output":"iron_helmet","count":1,"ingredients":{"iron_ore":3},"gold":12,"min_level":1,"require_stock":false},
	{"id":"iron_knuckles","station":"blacksmith","output":"iron_knuckles","count":1,"ingredients":{"iron_ore":4},"gold":18,"min_level":1,"require_stock":false},
	# --- 铁匠铺高阶锻造（需对应铁铺库存与等级） ---
	{"id":"iron_staff","station":"blacksmith","output":"iron_staff","count":1,"ingredients":{"iron_ore":10},"gold":50,"min_level":5,"require_stock":true},
	{"id":"iron_great_blade","station":"blacksmith","output":"iron_great_blade","count":1,"ingredients":{"iron_ore":12},"gold":55,"min_level":5,"require_stock":true},
	{"id":"iron_mail","station":"blacksmith","output":"iron_mail","count":1,"ingredients":{"iron_ore":8},"gold":32,"min_level":5,"require_stock":true},
]

static func is_unlocked(row: Dictionary) -> bool:
	var req_flag := String(row.get("require_flag", ""))
	if req_flag.is_empty():
		return true
	var tree := Engine.get_main_loop() as SceneTree
	var gs := tree.root.get_node_or_null("GameState") if tree != null and tree.root != null else null
	if gs == null or not gs.has_method("get_flag"):
		return false
	return bool(gs.call("get_flag", StringName(req_flag)))

static func for_station(station: String, stock: Array = []) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Dictionary in DATA:
		if String(row.station) != station:
			continue
		if not is_unlocked(row):
			continue
		if bool(row.require_stock) and not stock_has(stock, String(row.output)):
			continue
		result.append(row.duplicate(true))
	return result

static func find(id: String) -> Dictionary:
	for row: Dictionary in DATA:
		if String(row.id) == id:
			return row.duplicate(true)
	return {}

static func stock_has(stock: Array, output: String) -> bool:
	# ShopDef.stock is Array[StringName]; String is accepted for value-only UI/QA.
	for entry: Variant in stock:
		if (entry is String or entry is StringName) and String(entry) == output:
			return true
	return false
