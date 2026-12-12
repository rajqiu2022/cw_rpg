extends RefCounted
## Region selection is tied to live portal coordinates, not to the player level
## or the particular revision of the overland map art.

const STEP_DISTANCE := 760.0
const ARRIVAL_GRACE := 1200.0
const MAX_WALK_DELTA := 128.0
const GATE_RADIUS := 240.0

const EARLY := [&"training_wolf_young_lv2", &"central_road_raider", &"bandit_mountain"]
const BAMBOO := [&"central_road_scout", &"training_wolf_pack_lv4", &"bamboo_feral_dog"]
const CENTRAL := [&"central_road_raider", &"central_road_scout", &"training_wolf_mountain_lv7"]
const MOUNTAIN := [&"gufeng_bandit", &"training_wolf_mountain_lv7", &"gufeng_snow_bear"]
const SNOW := [&"ch5_snow_pass_pursuer", &"yanmen_eagle", &"gufeng_snow_bear"]
const RIVER := [&"training_wolf_mountain_lv7", &"jinling_reed_tiger", &"reed_smuggler"]
const EAST := [&"central_road_raider", &"training_wolf_mountain_lv7", &"reed_smuggler"]

const AREAS := {
	&"linxi_village_scrollmap": ["village", EARLY, &"outskirts_road"],
	&"linxi_village_center": ["village", EARLY, &"outskirts_road"],
	&"ch1_s1_road": ["village", EARLY, &"outskirts_road"],
	&"ch1_s2_qingfeng": ["village", BAMBOO, &"bamboo_platforms"],
	&"ch2_s1_zhuwei_market": ["town", BAMBOO, &"river_skirmish"],
	&"openworld_qinghe_town": ["town", CENTRAL, &"outskirts_road"],
	&"ch4_s0_luoyang_gate": ["city", CENTRAL, &"outskirts_road"],
	&"openworld_bianzhou_city": ["city", CENTRAL, &"outskirts_road"],
	&"openworld_jinling_city": ["city", RIVER, &"river_skirmish"],
	&"openworld_xiangzhou_city": ["city", MOUNTAIN, &"outskirts_road"],
	&"openworld_bailu_ferry": ["town", RIVER, &"river_skirmish"],
	&"openworld_east_sea_port": ["town", RIVER, &"river_skirmish"],
	&"openworld_huashan_forecourt": ["town", CENTRAL, &"outskirts_road"],
	&"openworld_wudang_gate": ["town", CENTRAL, &"outskirts_road"],
	&"ch2_s4_lingyue_gate": ["town", BAMBOO, &"bamboo_platforms"],
	&"openworld_yanmen_pass": ["wild", SNOW, &"snow_peak"],
	&"ch5_s1_relief_road": ["wild", SNOW, &"snow_peak"],
	&"ch7_s1_lieyun_valley_ferry": ["wild", MOUNTAIN, &"outskirts_road"],
	&"ch7_s2_mingwu_tea_town": ["town", MOUNTAIN, &"outskirts_road"],
	&"openworld_lanxi_zhai": ["village", BAMBOO, &"outskirts_road"],
	&"openworld_redrock_town": ["town", MOUNTAIN, &"outskirts_road"],
	&"openworld_desert_city": ["city", [&"western_sand_fox", &"western_feral_dog", &"gufeng_bandit"], &"outskirts_road"],
	&"east_tidegate_port": ["town", EAST, &"river_skirmish"],
	&"east_cangpu_city": ["city", EAST, &"outskirts_road"],
	&"east_salt_bay_village": ["village", EAST, &"river_skirmish"],
	&"east_tea_ridge_village": ["village", [&"training_wolf_mountain_lv7", &"gufeng_bandit", &"reed_smuggler"], &"outskirts_road"],
}

# [safe radius, patrol reach, base roll per step]
const COVERAGE := {
	"city": [570.0, 1850.0, 0.03],
	"town": [400.0, 1450.0, 0.05],
	"village": [290.0, 1120.0, 0.07],
	"wild": [GATE_RADIUS, 0.0, 0.085],
}

var _anchors: Array[Dictionary] = []
var _grace := ARRIVAL_GRACE
var _distance := 0.0
var _last_position := Vector2.ZERO
var rng := RandomNumberGenerator.new()


func configure(portals: Array, world_size: Vector2, spawn: Vector2) -> void:
	_anchors.clear()
	_grace = ARRIVAL_GRACE
	_distance = 0.0
	_last_position = spawn
	for portal: Dictionary in portals:
		var id := StringName(portal.get("target_scene", ""))
		if portal.get("id") == "lieyun_valley":
			id = &"ch7_s1_lieyun_valley_ferry"
		if AREAS.has(id):
			_anchors.append({"position": Vector2(portal.pos) * world_size, "area": AREAS[id]})


func risk_at(position: Vector2) -> Dictionary:
	var nearest := INF
	var area: Array = ["wild", CENTRAL, &"outskirts_road"]
	for anchor: Dictionary in _anchors:
		var distance: float = position.distance_to(anchor.position)
		var coverage: Array = COVERAGE[anchor.area[0]]
		# Any doorstep is safe, even when another nearby region is closer.
		if distance <= float(coverage[0]):
			return {"chance": 0.0, "size": anchor.area[0], "pool": anchor.area[1], "arena": anchor.area[2]}
		if distance < nearest:
			nearest = distance
			area = anchor.area
	var bounds: Array = COVERAGE[area[0]]
	var chance := float(bounds[2])
	if area[0] != "wild" and nearest > float(bounds[1]):
		chance = minf(0.095, chance + 0.025)
	return {"chance": chance, "size": area[0], "pool": area[1], "arena": area[2]}


func walk(position: Vector2, inhibited: bool = false) -> bool:
	var travelled := position.distance_to(_last_position)
	_last_position = position
	if inhibited or travelled > MAX_WALK_DELTA:
		_distance = 0.0
		return false
	if _grace > 0.0:
		_grace = maxf(0.0, _grace - travelled)
		return false
	_distance += travelled
	if _distance < STEP_DISTANCE:
		return false
	_distance -= STEP_DISTANCE
	return true


func roll_at(position: Vector2) -> Dictionary:
	var risk := risk_at(position)
	if float(risk.chance) <= 0.0 or rng.randf() >= float(risk.chance):
		return {}
	var pool: Array = risk.pool
	var ids: Array[StringName] = [pool[rng.randi_range(0, pool.size() - 1)]]
	var pair_chance := 0.18 if risk.size in ["city", "town"] else 0.26
	if rng.randf() < pair_chance:
		ids.append(ids[0])
	return {"ids": ids, "arena": risk.arena}
