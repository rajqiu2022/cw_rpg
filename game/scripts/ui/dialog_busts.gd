extends RefCounted

const INDEX := "res://data/config/dialog_busts.json"
const IDENTITY_ART := preload("res://scripts/field/npc_identity_art.gd")
const LINXI_TEACHER_BUST := preload("res://art/characters/linxi_teacher_20261206/teacher_portrait.tres")
const LUOYANG_MARKET_BUSTS := "res://art/modules/luoyang_field_20261206/market_busts.png"
const ZHUWEI_ROAD_MERCHANT := "res://art/characters/portraits/street_expansion_v1/portrait_street_merchant_v1.png"
const ZHUWEI_INN_LINES: Array[StringName] = [&"ch1_s2_inn_keeper", &"ch1_s2_inn_keeper_repeat", &"ch2_missing_disciple_offer"]
const LUOYANG_BUST_FRAMES := {
	"res://art/characters/npc_zhuwei_merchant_idle_down_25d_4f_v3_runtime.png": Rect2(27, 222, 474, 657),
	"res://art/characters/npc_zhuwei_vegetable_vendor_idle_down_25d_4f_v2_runtime.png": Rect2(545, 251, 453, 628),
	"res://art/characters/npc_zhuwei_innkeeper_v1_idle_down_25d_4f.png": Rect2(1037, 204, 499, 675),
}
const LUOYANG_MATCHING_PORTRAITS := {
	"res://art/modules/redrock_luoyang_standard_20261028b/keeper_portrait.png": "res://art/modules/redrock_luoyang_standard_20261028b/keeper_portrait.png",
	"res://art/characters/portraits/luoyang_docks_roles_20261019ad/portrait_docks_strong_carrier_v1.png": "res://art/characters/portraits/luoyang_docks_roles_20261019ad/portrait_docks_strong_carrier_v1.png",
	"res://art/characters/portraits/street_expansion_v1/portrait_inn_waiter_v1.png": "res://art/characters/portraits/street_expansion_v1/portrait_inn_waiter_v1.png",
	"res://art/characters/portraits/street_expansion_v1/portrait_street_merchant_v1.png": "res://art/characters/portraits/street_expansion_v1/portrait_street_merchant_v1.png",
	"res://art/characters/portraits/portrait_linxi_farmer_v1.png": "res://art/modules/luoyang_field_20261206/petitioner.png",
}
# Authored conversations belonging to bystanders. Keep identities local to their
# dialogue: an inn guest and a quest witness can have the same displayed name.
const AMBIENT_CONVERSATIONS: Array[StringName] = [
	&"linxi_center_farmer", &"linxi_center_granny", &"linxi_center_herb_gatherer",
	&"linxi_center_apothecary_apprentice", &"linxi_center_peddler",
	&"linxi_scrollmap_porter", &"linxi_scrollmap_guard", &"linxi_scrollmap_veteran",
	&"interior_inn_guest_chatter", &"interior_inn_traveler_chatter",
	&"ch1_s2_inn_waiter", &"east_tea_ridge_farmer",
	&"ch4_docks_roles_20261019ad_carrier_daily", &"ch4_docks_roles_20261019ad_west_porter_daily",
	&"ch4_docks_roles_20261019ad_store_attendant_daily", &"ch4_docks_roles_20261019ad_rope_seller_daily",
]
static var _index: Dictionary
static var _role_patterns: Array[RegEx] = []

static func is_protagonist(speaker: String) -> bool:
	return speaker == "冷孤云" or (GameState.player != null and speaker == GameState.player.display_name)

static func is_party_speaker(speaker: String) -> bool:
	if is_protagonist(speaker):
		return true
	for member in GameState.party:
		if member != null and member.display_name == speaker:
			return true
	return false

static func for_speaker(speaker: String, portrait: String, scene: Node, conversation: DialogScript = null, line: DialogNode = null) -> Texture2D:
	if speaker.strip_edges().is_empty() or speaker in ["旁白", "旧船单"]:
		return null
	if speaker == "裴照":
		return load("res://art/characters/imperial_canal_20261211/pei_portrait.tres") as Texture2D
	if speaker == "陆廷章":
		return load("res://art/characters/imperial_canal_20261211/lu_portrait.png") as Texture2D
	if conversation != null and not is_party_speaker(speaker) and _ambient_speaker(conversation, scene, speaker):
		return null
	if line != null and conversation != null:
		var reaction := preload("res://scripts/ui/companion_reactions.gd").for_line(speaker, conversation.dialog_id, line)
		if reaction != null:
			return reaction
	if is_protagonist(speaker) and portrait.begins_with("res://art/characters/hero_dialogue/"):
		return load(portrait) as Texture2D
	if speaker == "村塾先生":
		return LINXI_TEACHER_BUST
	if speaker in ["牡丹诗会主持", "诗会执事"]:
		return IDENTITY_ART.poetry_host_bust()
	if speaker in IDENTITY_ART.WARRANT_OFFICERS and conversation != null and String(conversation.dialog_id).begins_with("warrant_report_"):
		return load(IDENTITY_ART.PAPER_SCHOLAR) as Texture2D
	if speaker == "蒙面人" and conversation != null and conversation.dialog_id == &"ch2_forest_ambush_intro":
		return load(IDENTITY_ART.FOREST_MASKED) as Texture2D
	if conversation != null:
		if conversation.dialog_id == &"ch1_s2_merchant" and speaker in ["神秘商人", "行商"]:
			return load(ZHUWEI_ROAD_MERCHANT) as Texture2D
		if conversation.dialog_id in ZHUWEI_INN_LINES and speaker in ["客栈老板", "客栈掌柜"]:
			return _market_bust(LUOYANG_BUST_FRAMES["res://art/characters/npc_zhuwei_innkeeper_v1_idle_down_25d_4f.png"])
	var actor := _speaking_actor(scene, speaker)
	if actor != null:
		var matching_bust := IDENTITY_ART.for_actor(actor)
		if matching_bust == null:
			matching_bust = _luoyang_actor_bust(actor)
		if matching_bust != null:
			return matching_bust
	if _index.is_empty():
		_index = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
		for rule in _index.rules:
			_role_patterns.append(RegEx.create_from_string(rule[0]))
	var id := _portrait_id(speaker.strip_edges(), portrait, scene)
	var row: Array = _index.regions[id]
	if row.size() == 1:
		return load(row[0]) as Texture2D
	var bust := AtlasTexture.new()
	bust.atlas = load(row[0]) as Texture2D
	bust.region = Rect2(row[1], row[2], row[3], row[4])
	bust.filter_clip = true
	return bust

static func _speaking_actor(scene: Node, speaker: String) -> NPCNode:
	if scene == null or not "_active_dialog_npc" in scene:
		return null
	var npc := scene.get("_active_dialog_npc") as NPCNode
	if not is_instance_valid(npc):
		return null
	if npc.npc_name == speaker:
		return npc
	for part in npc.npc_name.split("·"):
		if part.strip_edges() == speaker:
			return npc
	return null


static func _luoyang_actor_bust(npc: NPCNode) -> Texture2D:
	if npc.npc_id == "district_life_yamen_clerk":
		return null # Their field poses follow their existing illustrated dialogue portraits.
	var in_luoyang := npc.has_meta("region27d_logical_id") or npc.interaction_action == "indoor_service25h"
	in_luoyang = in_luoyang or npc.npc_id.begins_with("harbour_life_") or npc.npc_id == "canal_work_chief"
	if not in_luoyang:
		return null
	if LUOYANG_BUST_FRAMES.has(npc.sprite_path) and ResourceLoader.exists(LUOYANG_MARKET_BUSTS):
		return _market_bust(LUOYANG_BUST_FRAMES[npc.sprite_path])
	var path: String = LUOYANG_MATCHING_PORTRAITS.get(npc.portrait_path, "")
	return load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null


static func _market_bust(region: Rect2) -> Texture2D:
	var bust := AtlasTexture.new()
	bust.atlas = load(LUOYANG_MARKET_BUSTS) as Texture2D
	bust.region = region
	bust.filter_clip = true
	return bust


static func _ambient_speaker(conversation: DialogScript, scene: Node, speaker: String) -> bool:
	if conversation.dialog_id in AMBIENT_CONVERSATIONS:
		return true
	if scene == null or not "_active_dialog_npc" in scene:
		return false
	var npc := scene.get("_active_dialog_npc") as NPCNode
	if not is_instance_valid(npc):
		return false
	var action := npc.interaction_action.get_slice(":", 0)
	var role := npc.interaction_action.get_slice(":", 1)
	if action in ["bianzhou_ambient", "jinling_ambient", "settlement_ambient"] and speaker in [npc.npc_name, role]:
		return true
	if npc.npc_name != speaker:
		return false
	# These markers are assigned by the city's dedicated ambient NPC providers.
	var yihong_background := npc.npc_id.begins_with("yihongyuan27n_") and npc.portrait_path.is_empty()
	return yihong_background or npc.npc_id.begins_with("luoyang26a_pawn_") or npc.get_meta("ambient25i_exact_identity", false) or npc.get_meta("ap_daily_exact_identity", false) or npc.get_meta("ap_quarter_daily_exact_identity", false)

static func _portrait_id(speaker: String, portrait: String, scene: Node) -> int:
	if GameState.player != null and speaker == GameState.player.display_name:
		return _index.names["冷孤云"]
	if _index.names.has(speaker):
		return _index.names[speaker]
	for part in speaker.split("·", false):
		if _index.names.has(part.strip_edges()):
			return _index.names[part.strip_edges()]
	for i in _role_patterns.size():
		if _role_patterns[i].search(speaker):
			return _index.rules[i][1]
	if _index.paths.has(portrait):
		return _index.paths[portrait]
	if scene != null and scene.has_method("_on_player_interacted"):
		for npc in scene.get("_npc_nodes"):
			if is_instance_valid(npc) and npc.npc_name == speaker:
				return _index.paths.get(npc.sprite_path, _index.fallback)
	return _index.fallback
