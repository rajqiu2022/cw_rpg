extends Node

## Both the regional and walkable city build a transient dialogue graph. Edit
## the topic introduction once, before playback, leaving action-bearing nodes
## and the conversation lease owned by the original quest coordinator.
const Culture := preload("res://scripts/city/luoyang_cultural_sidequests_coordinator_20261019x.gd")
const RegionDefinition := preload("res://build/luoyang_city_rectification_20261027d_system01/culture_definition.gd")
const CityGround := preload("res://scripts/city/luoyang_enclosure_v11_candidate_contract.gd")
const RECEIPT := "q_ch4_side_08_qiangxiang_receipt"
const NUMBERS := "q_ch4_side_09_luoshu_numbers"
const RUMOURS := {
	RECEIPT: {
		"harbour_life_gate_supply_attendant": "那天我刚卸下担子，递状的两拨人谁先谁后，我看得清。你去府衙外院找候见乡民，他手里还攥着接状的副联。等他肯拿给你看，再回来问我。",
		"district_life_yamen_clerk": "册上有一笔先后，和外头那位乡民说的对不上。他就在府衙外院候见，副联也在他手里。你去问问他，可肯拿出来和我的原册对一对？",
	},
	NUMBERS: {
		"harbour_life_gate_supply_attendant": "南市纸铺的书生教过我这盘九数。我这张纸只画了正中和对面的格子。你先找南市书生看他的题板，记牢哪边朝北，再带着题来找我。",
	},
	"q_ch4_side_10_luoshui_letter": {
		"district_life_market_buyer": "我正等家里一封信。漕渠码头的记货伙计替人收信，他手里有交接条。劳你去问一声。若真有我的信，封上的记号我自会告诉你。",
	},
}
const JUDGMENT := {
	RECEIPT: "副联、证言、原册都核过了。去府衙外院找书办，请他对着原册听你的判断。",
	NUMBERS: "题板和我这张示意都看过了。去南市找纸铺的书生，把算筹照题板摆给他看。",
	"q_ch4_side_10_luoshui_letter": "外封、记号和交接条都对过了。去漕渠码头找记货伙计，和他商量怎样把信交到本人手里。",
}


var _quests: Dictionary = {}
var _copy: Dictionary = {}


func _ready() -> void:
	EventBus.dialog_started.connect(_on_dialog_started)
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is NPCNode and node.npc_id == Culture.BUYER and node.has_meta("culture_x_actual_recipient"):
		# The last map projection has now placed the actual booking clerk.
		# The recipient's own collision shape is ready after this spawn batch.
		node.ready.connect(_place_letter_recipient.bind(node), CONNECT_ONE_SHOT | CONNECT_DEFERRED)


func _place_letter_recipient(buyer: NPCNode) -> void:
	var field := get_tree().current_scene
	if not is_instance_valid(buyer) or not buyer.is_inside_tree() or field == null:
		return
	if field.get("_actor_layer") != buyer.get_parent() or String(field.get("_current_scene").scene_id) != Culture.DOCKS:
		return
	var clerk: NPCNode = field.get("_culture_x")._actor(field, Culture.BOOKING)
	if not is_instance_valid(clerk) or buyer._body_collider == null:
		return
	var shape := buyer._body_collider.get_child(0) as CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape.shape
	query.collision_mask = 1
	query.exclude = [buyer._body_collider.get_rid()]
	var space := buyer.get_world_2d().direct_space_state
	for offset: Vector2 in [Vector2(-76, 0), Vector2(76, 0), Vector2(-60, 38), Vector2(60, 38), Vector2(0, 66), Vector2(0, -66)]:
		var foot := clerk.global_position + offset
		var local_foot: Vector2 = field.world_container.to_local(foot)
		if not CityGround.safe_body(Culture.DOCKS, local_foot) or not field._district_position_safe(local_foot, true):
			continue
		query.transform = shape.global_transform.translated(foot - buyer.global_position)
		if space.intersect_shape(query, 1).is_empty():
			buyer.global_position = foot
			field._update_actor_depth(buyer)
			return


func _on_dialog_started(id: StringName) -> void:
	var is_region := String(id).begins_with("region27d_culture_")
	if not is_region and not String(id).begins_with("luoyang_culture_x_"):
		return
	var graph: DialogScript = DialogPlayer._current_script
	var field := get_tree().current_scene
	if field == null or graph == null:
		return
	var lease: Dictionary
	var builder: RefCounted
	if is_region:
		var bridge: RefCounted = field.get("_region_logic")
		if bridge == null or bridge.get("_builder") == null:
			return
		lease = bridge.get("_conversation")
		builder = bridge.get("_builder")
	else:
		builder = field.get("_culture_x")
		if builder == null:
			return
		lease = builder.get("_session")
	if lease.get("script") != graph:
		return
	var actor_ref: WeakRef = lease.actor if is_region else lease.npc_ref
	var actor := actor_ref.get_ref() as NPCNode
	var scene_id := String(lease.logical_id if is_region else lease.scene_name)
	var topics := graph.find_node_by_id(&"x_1_topics")
	if actor == null or topics == null:
		return
	if _quests.is_empty():
		var ready: Dictionary = RegionDefinition.readiness() if is_region else Culture.readiness()
		if not ready.get("ok", false):
			return
		_quests = ready.quests
		_copy = ready.text_by_id

	# Both builders append one visible option per recorded quest, then Back.
	# The actual quest ID comes from the builder. Validate the association
	# against the authored label as well before touching the linked node.
	var state_by_quest: Dictionary = builder.get("_session").states
	if topics.choices.size() != state_by_quest.size() + 1:
		return
	var quest_ids := state_by_quest.keys()
	for i in quest_ids.size():
		var qid: String = quest_ids[i]
		if not _quests.has(qid) or topics.choices[i].text != _copy[qid].topic_label:
			continue
		var page := graph.find_node_by_id(StringName(topics.choices[i].next))
		if page != null:
			_describe_topic(page, _quests[qid], _copy[qid], state_by_quest[qid], scene_id, actor.npc_id)


func _describe_topic(page: DialogNode, q: Dictionary, copy: Dictionary, state: Dictionary, scene_id: String, npc_id: String) -> void:
	match state.status:
		"not_started":
			page.text = RUMOURS.get(q.id, {}).get(npc_id, page.text)
		"active":
			var missing := ""
			for clue: Dictionary in q.clues:
				if clue.id in state.clues:
					continue
				if clue.scene_id == scene_id and clue.npc_id == npc_id:
					return
				if missing.is_empty():
					missing = String(copy.missing_clue_lines[clue.id])
			if not missing.is_empty():
				page.text = missing
			elif Culture.SOLVERS[q.id].scene_id != scene_id or Culture.SOLVERS[q.id].npc_id != npc_id:
				page.text = JUDGMENT[q.id]
		"solved":
			if q.id == NUMBERS and npc_id != q.reporter.npc_id:
				page.text = "你把九数摆出来啦？回南市告诉纸铺的书生，让他把验过的解法记在题板旁吧。"
