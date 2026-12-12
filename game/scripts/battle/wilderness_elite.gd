extends RefCounted

const RARE_ROLL_CHANCE := 0.10
const STANDARD_ROLL_CHANCE := 0.35
const LOOT := {
	&"wild_elite_road": [&"leather_cap", &"hero_hat"],
	&"wild_elite_wolf": [&"deer_leather_boots", &"iron_mail"],
	&"wild_elite_zhuwei": [&"sharp_steel_sword", &"shadow_dagger"],
	&"wild_elite_temple": [&"wooden_staff", &"bronze_ring_staff"],
	&"wild_elite_snow": [&"gufeng_iron_bracer", &"dark_iron_boots"],
	&"wild_elite_hunter": [&"mountain_armor", &"dark_iron_armor"],
	&"wild_elite_convoy": [&"cloud_boots", &"assassin_blade"],
	&"wild_elite_lieyun": [&"dragon_scale_bracers", &"battle_helmet"],
	&"wild_elite_post": [&"wind_walker_boots", &"battle_helmet"],
	&"wild_elite_marsh": [&"cloud_boots", &"assassin_blade"],
	&"wild_elite_mine": [&"mountain_armor", &"dark_iron_armor"],
	&"wild_elite_yanmen": [&"frost_dart", &"dark_iron_boots"],
	&"wild_elite_mistwood": [&"dragon_scale_bracers", &"dark_iron_armor"],
	&"wild_elite_gallery": [&"wind_walker_boots", &"assassin_blade"],
	&"wild_elite_western_lion": [&"mountain_armor", &"dark_iron_armor"],
}

static func is_elite(id: StringName) -> bool:
	return LOOT.has(id)

# Each region has a standard and a rarer upgrade. One roll awards at most one item.
static func equipment_for_roll(id: StringName, roll: float) -> StringName:
	var pool: Array = LOOT.get(id, [])
	if pool.is_empty() or roll >= RARE_ROLL_CHANCE + STANDARD_ROLL_CHANCE:
		return &""
	return pool[1 if roll < RARE_ROLL_CHANCE else 0]
