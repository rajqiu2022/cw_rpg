extends "res://scripts/autoload/dialog_player.gd"

const SEAL := preload("res://scripts/story/alliance_seal.gd")
const IMPERIAL_CANAL := preload("res://scripts/story/imperial_canal_story.gd")
const LINXI_ENDING := "res://data/dialogs/ch8_linxi_final_return.tres"
const LETTERS := &"ch8_letters_home"
const TOGETHER := &"ch8_relationship_together"
const PICK_TOGETHER := &"ch8_relationship_pick"
const GROUP_REPLIES := {
	"shen_qinghe": "我愿意。药棚照开，晚归的人也有碗热汤。说定了，谁先到家，谁替大家点灯。",
	"yuewuheng": "我愿意。只是亲近归亲近，谁也不替谁拿主意。我要远行时，会记得给你们留信。",
	"zhao_siying": "我愿意。往后案子照查，话也要照旧摊开说。哪天谁有心事，别等我从账上找出来。",
	"qi_yunsheng": "我也愿意。各自答应外头的事，仍由各自去做。回到这间屋里，咱们只说自己的话。",
}
const DISCLOSURE_DIALOGS := [&"ch8_truth_disclosure_full", &"ch8_truth_disclosure_staged", &"ch8_truth_disclosure_joint"]
var _seal_at_linxi := false
var _invited: Array[String] = []

# City inquiry graphs receive new instance and node IDs on each conversation.
# Match both the final displayed line and the actor before playing a recorded take.
const RUNTIME_QUEST_PREFIXES := [
	"region27d_culture_", "region27d_feedback_", "luoyang_culture_x_",
	"culture_x_feedback_", "runtime_followup_", "warrant_",
	"ch8_alliance_seal",
]


func _start_play_script(script: DialogScript) -> void:
	super._start_play_script(IMPERIAL_CANAL.expand(script))


func play_at(script: DialogScript, node_id: StringName) -> void:
	super.play_at(IMPERIAL_CANAL.expand(script) if script != null else null, node_id)


func _apply_choice_investigation_effects(choice: Dictionary) -> void:
	if choice.has("personal_answer"):
		InvestigationState.record_personal_answer(choice.personal_answer)
	super._apply_choice_investigation_effects(choice)


func _ready() -> void:
	super._ready()
	EventBus.scene_entered.connect(_restore_unanswered_invitation, CONNECT_DEFERRED)


func _restore_unanswered_invitation(scene_id: StringName) -> void:
	if is_playing():
		return
	if scene_id == SEAL.PLATFORM and _seal_is_pending():
		_offer_alliance_seal()
	elif _awaiting_invitation():
		if _seal_is_pending():
			_offer_alliance_seal()
		else:
			_offer_invitations()


func _resolve_action(action: String) -> void:
	var source := _current_script.dialog_id if _current_script != null else &""
	var node := _current_node.node_id if _current_node != null else &""
	if action == "ch8_together:invite" and source == LETTERS and node == &"start":
		_end_dialog()
		if _together_available(InvestigationState.relationship_candidates()):
			_invited.clear()
			_show_group_picker()
		elif _awaiting_invitation():
			_offer_invitations()
		return
	if source == PICK_TOGETHER and node == &"pick" and action.begins_with("ch8_together:"):
		_handle_group_picker(action)
		return
	if source == TOGETHER and node == &"answer":
		if action == "ch8_together:back":
			_end_dialog()
			_show_group_picker()
			return
		if action == "ch8_together:confirm":
			if _can_confirm_group():
				_show_node(_current_script.find_node_by_id(&"promise"))
			else:
				_end_dialog()
				_show_group_picker()
			return
	if source in DISCLOSURE_DIALOGS and node == &"end" and action == "end" and _seal_is_pending():
		_end_dialog()
		_offer_alliance_seal()
		return
	if source == SEAL.DIALOG_ID and node == &"choice" and action.begins_with("ch8_alliance_seal:"):
		_choose_alliance_seal(action.get_slice(":", 1))
		return
	if source == SEAL.DIALOG_ID and node == &"reply" and action == "end":
		_end_dialog()
		if _seal_at_linxi:
			_seal_at_linxi = false
			_play_life_ending(SEAL.life_path_for(_seal_decision()))
		elif _awaiting_invitation():
			_offer_invitations()
		return
	if source == &"ch8_linxi_final_return" and node == &"master" and action == "next:calling":
		var role := SEAL.life_path_for(_seal_decision())
		if not role.is_empty() or _seal_is_pending():
			_end_dialog()
			if role.is_empty():
				_offer_alliance_seal(true)
			else:
				_play_life_ending(role)
			return
	if action == "resolve_ch8_relationship_if_ready":
		_end_dialog()
		if _awaiting_invitation() and _seal_is_pending():
			_offer_alliance_seal()
		elif _awaiting_invitation():
			_offer_invitations()
		return
	if action.begins_with("ch8_life:"):
		_end_dialog()
		_play_life_ending(action.get_slice(":", 1))
		return
	var source_id := String(_current_script.dialog_id) if _current_script != null else ""
	super._resolve_action(action)
	if action.get_slice(":", 0) in ["battle", "battle_group", "battle_then", "battle_group_then", "battle_solo", "battle_solo_then"] and source_id.match("ch?_*") and source_id.substr(2, 1).is_valid_int():
		SceneRouter.get_battle_payload()["story_battle"] = true


func _seal_decision() -> String:
	return String(InvestigationState.get_city_outcome(&"jianghu", &"alliance_seal", ""))


func _seal_is_pending() -> bool:
	return SEAL.is_pending(GameState.flags, _seal_decision())


func _offer_alliance_seal(at_linxi: bool = false) -> void:
	_seal_at_linxi = at_linxi
	var council := DialogScript.new()
	council.dialog_id = SEAL.DIALOG_ID
	council.entry_node_id = &"start"
	var opener := DialogNode.new()
	opener.node_id = &"start"
	if SceneRouter.get_current_field_id() == SEAL.PLATFORM:
		opener.speaker = "会盟总录"
		opener.text = "公示已落印，原卷不能再由一家收回。会盟还缺一位肯受各方查问的执印人。有人愿推冷少侠；请诸位把缘由当面说清。"
	else:
		opener.speaker = "旁白"
		opener.text = "会盟祭台的推举帖送到了。总录请冷孤云亲自答复；信后还录着各人签名时说的话。"
	council.nodes.append(opener)
	var previous := opener
	for row: Dictionary in SEAL.endorsements(GameState.flags, InvestigationState.method_flags):
		var speech := DialogNode.new()
		speech.node_id = StringName("endorsement_%d" % council.nodes.size())
		speech.speaker = row.speaker
		speech.text = row.text
		previous.on_end = "next:" + String(speech.node_id)
		council.nodes.append(speech)
		previous = speech
	var choice := DialogNode.new()
	choice.node_id = &"choice"
	choice.speaker = "会盟总录"
	choice.text = "接印便要召集各派、护住证人与副卷，自己也不得独断。不接，这些规矩仍由各方照办。冷少侠，你可愿接印？"
	choice.choices.assign([
		{"text": "接下盟印，出任武林盟主", "action": "ch8_alliance_seal:accept"},
		{"text": "辞去盟印，仗剑游历江湖", "action": "ch8_alliance_seal:decline"},
	])
	previous.on_end = "next:choice"
	council.nodes.append(choice)
	play(council)


func _choose_alliance_seal(decision: String) -> void:
	var role := SEAL.life_path_for(decision)
	if role.is_empty() or not _seal_is_pending():
		return
	var signatories: Array[String] = []
	for row: Dictionary in SEAL.endorsements(GameState.flags, InvestigationState.method_flags):
		signatories.append(row.speaker)
	InvestigationState.set_city_outcome(&"jianghu", &"alliance_seal_endorsers", signatories)
	InvestigationState.set_city_outcome(&"jianghu", &"life_path", role)
	InvestigationState.set_city_outcome(&"jianghu", &"alliance_seal", decision)
	var reply := DialogNode.new()
	reply.node_id = &"reply"
	reply.speaker = "冷孤云"
	reply.text = "印我接，但它只用来召集，不用来遮丑。哪天该查的是我，也请诸位照样摊开原卷。" if decision == SEAL.ACCEPT else \
		"印留在这里，卷不能跟着哪一个人走。我带剑和酒上路；有人无处递状，就让他来找我。"
	_show_node(reply)


func _play_node_voice(speaker: String, node_id: String, sequence_id: int) -> void:
	var id := String(_current_script.dialog_id) if _current_script != null else ""
	for prefix: String in RUNTIME_QUEST_PREFIXES:
		if not id.begins_with(prefix):
			continue
		var key := (speaker + "\n" + _current_node.text).sha256_text()
		var take := "res://art/audio/voices/runtime_story/%s.mp3" % key
		if _has_playable_voice(take):
			AudioManager.play_dialog_voice(take)
			return
		break
	await super._play_node_voice(speaker, node_id, sequence_id)


func _play_life_ending(selection: String) -> void:
	var path := SEAL.life_path_for(_seal_decision())
	if path.is_empty():
		path = String(InvestigationState.get_city_outcome(&"jianghu", &"life_path", selection))
	if InvestigationState.LIFE_PATHS.has(path):
		InvestigationState.set_city_outcome(&"jianghu", &"life_path", path)
		var partner := String(InvestigationState.get_city_outcome(&"jianghu", &"relationship_epilogue", "independent"))
		var ending_dialog := load(LINXI_ENDING) as DialogScript
		if partner == InvestigationState.TOGETHER_ENDING and not SEAL.life_path_for(_seal_decision()).is_empty():
			var members := InvestigationState.epilogue_members()
			if members == InvestigationState.TOGETHER_MEMBERS:
				play_at(ending_dialog, StringName(path + "_together"))
				return
			if members.size() >= 2:
				_play_group_farewell(ending_dialog, path, members)
				return
		if not InvestigationState.HEROINES.has(partner):
			partner = "independent"
		play_at(ending_dialog, StringName(path + "_" + partner))


func _play_group_farewell(ending: DialogScript, path: String, members: Array[String]) -> void:
	var group := DialogScript.new()
	group.dialog_id = ending.dialog_id
	group.entry_node_id = &"shared_home"
	var line := DialogNode.new()
	line.node_id = &"shared_home"
	line.speaker = "旁白"
	var opening := "冷孤云把盟印留在公案上。" if path == "alliance_leader" else "冷孤云依旧沿驿路访冤。"
	line.text = opening + "他与%s各有各的事要做。有人出远门，便在榆树下道别；有人赶夜路，林西总会为她留一盏灯。" % InvestigationState.epilogue_names(members)
	line.on_end = "next:end"
	group.nodes.assign([line, ending.find_node_by_id(&"end")])
	play(group)


func _offer_invitations() -> void:
	var eligible := InvestigationState.relationship_candidates()
	if eligible.is_empty():
		GameState.set_flag(&"ch8_relationship_candidate_independent", true)
		play(load("res://data/dialogs/ch8_relationship_independent.tres"))
		return
	var invitations := DialogScript.new()
	invitations.dialog_id = LETTERS
	var line := DialogNode.new()
	line.node_id = &"start"
	line.speaker = "冷孤云"
	line.text = "明日便回林西。往后的日子，我想与谁商量？"
	for who: String in eligible:
		line.choices.append({"text": "写给" + String(InvestigationState.HEROINES[who]), "action": "dialog:ch8_relationship_" + who, "set_flag": {"ch8_relationship_candidate_" + who: true}})
	if _together_available(eligible):
		line.choices.append({"text": "邀几个人，当面谈往后的日子", "action": "ch8_together:invite"})
	line.choices.append({"text": "收起信纸，独自回林西", "action": "dialog:ch8_relationship_independent", "set_flag": {"ch8_relationship_candidate_independent": true}})
	invitations.nodes.assign([line])
	play(invitations)


func _together_available(eligible: Array[String]) -> bool:
	return _awaiting_invitation() and bool(GameState.get_flag(&"ch8_truth_disclosure_settled")) \
		and not SEAL.life_path_for(_seal_decision()).is_empty() \
		and eligible.size() >= 2


func _can_confirm_group() -> bool:
	var eligible := InvestigationState.relationship_candidates()
	if not _together_available(eligible) or _invited.size() < 2:
		return false
	for who: String in _invited:
		if not eligible.has(who):
			return false
	return true


func _show_group_picker() -> void:
	var eligible := InvestigationState.relationship_candidates()
	if not _together_available(eligible):
		if _awaiting_invitation():
			_offer_invitations()
		return
	var still_eligible: Array[String] = []
	for who: String in eligible:
		if _invited.has(who):
			still_eligible.append(who)
	_invited = still_eligible
	var picker := DialogScript.new()
	picker.dialog_id = PICK_TOGETHER
	picker.entry_node_id = &"pick"
	var line := DialogNode.new()
	line.node_id = &"pick"
	line.speaker = "冷孤云"
	line.text = "想请谁来？至少邀两人。这会儿只定名单，还没定下约定。"
	for who: String in eligible:
		var mark := "已选 · " if _invited.has(who) else "选入 · "
		line.choices.append({"text": mark + InvestigationState.HEROINES[who], "action": "ch8_together:toggle:" + who})
	if _invited.size() >= 2:
		line.choices.append({"text": "请所选之人来见面", "action": "ch8_together:meet"})
	line.choices.append({"text": "回去重写信", "action": "ch8_together:letters"})
	picker.nodes.append(line)
	play(picker)


func _handle_group_picker(action: String) -> void:
	_end_dialog()
	if action == "ch8_together:letters":
		_invited.clear()
		if _awaiting_invitation():
			_offer_invitations()
		return
	if action == "ch8_together:meet" and _can_confirm_group():
		_play_group_meeting()
		return
	if action.begins_with("ch8_together:toggle:"):
		var who := action.get_slice(":", 2)
		if InvestigationState.relationship_candidates().has(who):
			if _invited.has(who):
				_invited.erase(who)
			else:
				_invited.append(who)
	_show_group_picker()


func _play_group_meeting() -> void:
	_invited = InvestigationState.canonical_epilogue_members(_invited)
	var meeting := DialogScript.new()
	meeting.dialog_id = TOGETHER
	meeting.entry_node_id = &"start"
	var opening := DialogNode.new()
	opening.node_id = &"start"
	opening.speaker = "冷孤云"
	opening.text = "%s，我想在林西留一处家。不是请谁放下自己的路，是想以后还能一起过日子。谁要是有顾虑，今天尽管说清楚。" % InvestigationState.epilogue_names(_invited)
	meeting.nodes.append(opening)
	var previous := opening
	for who: String in _invited:
		var reply := DialogNode.new()
		reply.node_id = StringName(who)
		reply.speaker = InvestigationState.HEROINES[who]
		reply.text = GROUP_REPLIES[who]
		previous.on_end = "next:" + who
		meeting.nodes.append(reply)
		previous = reply
	var answer := DialogNode.new()
	answer.node_id = &"answer"
	answer.speaker = "冷孤云"
	answer.text = "那便说定了：各走各的路，也各给彼此留一处可以回去的地方。"
	answer.choices.assign([
		{"text": "就这么约定，一起回林西", "action": "ch8_together:confirm"},
		{"text": "先不定下来，回去改名单", "action": "ch8_together:back"},
	])
	previous.on_end = "next:answer"
	meeting.nodes.append(answer)
	var promise := DialogNode.new()
	promise.node_id = &"promise"
	promise.speaker = "旁白"
	promise.text = "没有盟印，也没有旁人为他们作证。那晚他们自己应下了这句话，天亮以后，便一同踏上回林西的路。"
	promise.city_outcomes.assign([
		{"city": "jianghu", "key": InvestigationState.EPILOGUE_MEMBERS, "value": _invited.duplicate()},
		{"city": "jianghu", "key": "relationship_epilogue", "value": InvestigationState.TOGETHER_ENDING},
	])
	promise.set_flags.assign([
		{"key": "ch8_relationship_together", "value": true},
		{"key": "ch8_relationship_epilogue_done", "value": true},
		{"key": "ch8_linxi_final_return_open", "value": true},
	])
	meeting.nodes.append(promise)
	play(meeting)


func _awaiting_invitation() -> bool:
	if bool(GameState.flags.get("ch8_relationship_epilogue_done", false)):
		return false
	for flag_key: String in ["ch8_aftermath_luoyang_done", "ch8_aftermath_lieyun_done", "ch8_aftermath_zhuwei_done"]:
		if not bool(GameState.flags.get(flag_key, false)):
			return false
	return true
