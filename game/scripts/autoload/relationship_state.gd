extends "res://scripts/autoload/investigation_state.gd"

const HEROINES := {"shen_qinghe": "沈青禾", "yuewuheng": "悦无姮", "zhao_siying": "赵思颖", "qi_yunsheng": "戚云笙"}
const TOGETHER_ENDING := "together"
const TOGETHER_MEMBERS := ["shen_qinghe", "yuewuheng", "zhao_siying"]
const EPILOGUE_MEMBERS := &"relationship_epilogue_members"
const LIFE_PATHS := {"school": "林西授徒", "inquest": "江湖游侠", "ferry": "守渡护送", "alliance_leader": "武林盟主"}
const RELATIONSHIP_THRESHOLD := 8

var battle_affection_tenths: Dictionary = {}


func record_personal_answer(answer: Dictionary) -> void:
	var who := String(answer.get("who", ""))
	var moment := String(answer.get("moment", ""))
	if not HEROINES.has(who) or moment.is_empty():
		return
	var key := "personal_answer_" + moment
	if method_flags.has(key):
		return
	set_method_flag(key, true)
	if answer.has("invite"):
		set_method_flag("welcome_invitation_" + who, bool(answer.invite))
	adjust_companion_trust(who, int(answer.get("delta", 0)))


func record_shared_victory(members: Array, is_story: bool) -> void:
	for member: CharacterStats in members:
		var who := member.character_id
		if not HEROINES.has(who):
			continue
		battle_affection_tenths[who] = mini(int(battle_affection_tenths.get(who, 0)) + (3 if is_story else 1), TRUST_MAX * 10)
	state_changed.emit()


func relationship_candidates() -> Array[String]:
	var eligible: Array[String] = []
	var scores := get_relationship_epilogue_scores()
	for who: String in HEROINES:
		if int(scores[who]) >= RELATIONSHIP_THRESHOLD and bool(method_flags.get("welcome_invitation_" + who, true)):
			eligible.append(who)
	return eligible


func epilogue_members() -> Array[String]:
	var outcome := String(get_city_outcome(&"jianghu", &"relationship_epilogue", "independent"))
	if HEROINES.has(outcome):
		return [outcome]
	if outcome != TOGETHER_ENDING:
		return []
	# The first version's "together" always meant this exact trio. Do not
	# infer partners from recruits or re-score a completed ending on load.
	var saved: Variant = get_city_outcome(&"jianghu", EPILOGUE_MEMBERS, TOGETHER_MEMBERS)
	return canonical_epilogue_members(saved) if saved is Array else []


func canonical_epilogue_members(members: Array) -> Array[String]:
	var canonical: Array[String] = []
	for who: String in HEROINES:
		if members.has(who):
			canonical.append(who)
	return canonical


func epilogue_names(members: Array[String]) -> String:
	var names := PackedStringArray()
	for who: String in members:
		names.append(HEROINES[who])
	return "、".join(names)


func get_relationship_epilogue_scores() -> Dictionary:
	var scores := super.get_relationship_epilogue_scores()
	var events: Array = bond_events.get("shen_qinghe", [])
	scores["shen_qinghe"] = int(companion_trust.get("shen_qinghe", 0)) + events.size() * 4
	for who: String in HEROINES:
		scores[who] += floori(int(battle_affection_tenths.get(who, 0)) / 10.0)
	return scores


func to_dict() -> Dictionary:
	var data := super.to_dict()
	data["battle_affection_tenths"] = battle_affection_tenths.duplicate()
	return data


func from_dict(data: Dictionary) -> void:
	battle_affection_tenths.clear()
	var saved := _dictionary_value(data, "battle_affection_tenths")
	for who: String in HEROINES:
		if saved.has(who):
			battle_affection_tenths[who] = clampi(int(saved[who]), 0, TRUST_MAX * 10)
	super.from_dict(data)


func reset_for_new_game() -> void:
	battle_affection_tenths.clear()
	super.reset_for_new_game()
