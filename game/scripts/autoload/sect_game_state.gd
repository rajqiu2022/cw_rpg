extends "res://scripts/autoload/game_state.gd"

const FACTION_ACCESS := {
	"wudang": &"ch3_access_wudang_archive",
	"huashan": &"ch3_access_huashan_wound_records",
	"gufeng": &"ch3_access_gufeng_porters",
	"lingyue": &"ch3_access_lingyue_relics",
	"mingwu": &"ch3_access_mingwu_shadow_corridor",
	"wanderer": &"ch3_access_wanderer_records",
}

func _ready() -> void:
	super()
	EventBus.scene_entered.connect(_attach_chief_escort, CONNECT_DEFERRED)
	EventBus.battle_ended.connect(preload("res://scripts/domain/sect_duties.gd").on_battle_ended)

var last_sect_advancement := ""

func resolve_sparring_result(spar_id: StringName, victory: bool, win_reward: int, loss_reward: int) -> Dictionary:
	const DUELS := preload("res://scripts/domain/sect_duels.gd")
	const DUTY := preload("res://scripts/domain/sect_duties.gd")
	last_sect_advancement = ""
	var parts := DUELS.parse(spar_id)
	if parts.is_empty():
		return super(spar_id, victory, win_reward, loss_reward)
	if not DUTY.is_member() or parts[1] != String(player_faction) or DUELS.current_rank() != int(parts[2]):
		return {"reward":0}
	var rank := int(parts[2])
	var outcome := super(StringName(DUELS.stage_key(parts[1], rank)), victory, win_reward, loss_reward)
	if victory and parts[3] == "senior" and rank < DUTY.RANKS.size() - 1:
		var data := DUTY.record()
		var old_points := int(data.standing)
		data.standing = maxi(old_points, DUTY.THRESHOLDS[rank + 1])
		last_sect_advancement = DUTY.promotion(data, old_points).trim_prefix("。")
	return outcome

func _migrate_faction_path_rework() -> void:
	if player_faction == &"wanderer" and not bool(flags.get("ch3_wanderer_complete", false)):
		return
	super()

func select_faction(faction_id: StringName) -> bool:
	if player_faction != &"" and player_faction == faction_id:
		last_faction_join_error = ""
		if bool(flags.get("joined_faction", false)):
			last_faction_join_error = "你已完成考校。"
			return false
		return true
	if not super(faction_id):
		return false
	var access: StringName = FACTION_ACCESS[String(faction_id)]
	if not bool(InvestigationState.method_flags.get(access, false)):
		InvestigationState.set_method_flag(access, true)
		if faction_id != &"wanderer":
			InvestigationState.adjust_faction_trust(faction_id, 15)
	return true

func _on_flag_set(flag: StringName, value: Variant) -> void:
	super(flag, value)
	if flag == &"chief_gufeng_escorting" and value:
		_attach_chief_escort.call_deferred()
	if flag == &"joined_faction" and _is_truthy(value) and String(player_faction) in FACTION_MATERIAL_REQUIREMENTS:
		var tip := "已列入门墙。从菜单打开武学，可在师门课业簿接令、晋升和领悟传功。" if PlatformBridge.is_mobile_runtime() else "已列入门墙。打开武学（K），可在师门课业簿接令、晋升和领悟传功。"
		EventBus.toast_requested.emit(tip)

func _attach_chief_escort(_scene_id: StringName = &"") -> void:
	if player_faction != &"gufeng" or not get_flag(&"chief_gufeng_escorting") or get_flag(&"chief_gufeng_resolved"):
		return
	var field := get_tree().current_scene
	if field == null or not field.has_method("_setup_scene"):
		return
	var actor := field.get("_player") as Node2D
	if not is_instance_valid(actor) or actor.is_queued_for_deletion() or actor.get_parent().has_node("ChiefWoundedEscort"):
		return
	var pos := actor.global_position
	for npc: NPCNode in field.get("_npc_nodes"):
		if npc.npc_id == "chief_wounded" and npc.global_position.distance_to(pos) < 150:
			pos = npc.global_position
			break
	preload("res://scripts/field/chief_escort.gd").new().start(actor, pos)
	# A quest flag can rebuild the actors without changing maps.
	actor.tree_exiting.connect(_attach_chief_escort, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
