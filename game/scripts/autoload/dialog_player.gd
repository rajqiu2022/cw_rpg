extends Node

## 全局对话播放器。
## 用法：
##   var script = load("res://data/dialogs/ch1_road_intro.tres")
##   DialogPlayer.play(script)
##   await DialogPlayer.dialog_ended

signal text_displayed(speaker: String, text: String, has_choices: bool, portrait_path: String)
signal choices_displayed(choices: Array)
signal dialog_ended(dialog_id: StringName)

const DIALOG_BOX_SCENE_PATH := "res://scenes/ui/dialog_box.tscn"
const SPEAKER_PORTRAITS := {
	"悦无姮": "res://art/characters/portrait_yuewuheng_rescue.png",
	"冷孤云": "res://art/characters/protagonist_portrait.png",
}

const STORY_CINEMATICS := preload("res://scripts/data/story_cinematic_catalog.gd")
const DRY_VOICE_ROOT := "res://art/audio/voices/dry_v20261209"
## New text has no matching recording. Do not play the old script over it.
const REWRITTEN_TEXT_ONLY := [
	"ch1_s3_ruin_boss", "ch1_s3_ruin_after_boss", "ch1_s3_ruin_after_escape",
	"ch1_s2_patrol_scout", "ch1_s2_patrol_scout_waiting", "ch1_s2_patrol_scout_turnin",
	"ch1_s3_ruin_watch_roster", "ch1_env_ruin_drying_rack",
]
const DRY_VOICE_ACTORS := {
	"linxi_center_granny": "晒药婆婆",
	"interior_inn_traveler_chatter": "行脚客",
	"ch1_s2_vegetable_vendor": "卖菜大婶",
	"ch1_s2_vegetable_vendor_waiting": "卖菜大婶",
	"ch1_s2_vegetable_vendor_turnin": "卖菜大婶",
	"ch1_s2_vegetable_vendor_done": "卖菜大婶",
	"ch1_s2_crying_woman": "焦急妇人",
	"ch1_s2_crying_woman_waiting": "焦急妇人",
	"ch1_s2_crying_woman_turnin": "焦急妇人",
	"ch1_s2_crying_woman_done": "焦急妇人",
}
var _current_script: DialogScript = null
var _current_node: DialogNode = null
var _is_playing: bool = false
var _default_portrait: String = ""
var _default_speaker: String = ""
var _current_raw_speaker: String = ""
var _voice_sequence_id: int = 0
var _applied_node_effects: Dictionary = {}
var _pending_side_offer_id: StringName = &""
var _pending_side_offer_node: DialogNode = null
var _confirmed_choice_quest: StringName = &""

var _box: Node = null


func _ready() -> void:
	if ResourceLoader.exists(DIALOG_BOX_SCENE_PATH):
		var scn: PackedScene = load(DIALOG_BOX_SCENE_PATH)
		_box = scn.instantiate()
		add_child(_box)


# --- 公开 API ---

func is_playing() -> bool:
	return _is_playing


func set_default_portrait(path: String) -> void:
	_default_portrait = path


func set_default_speaker(npc_name: String) -> void:
	_default_speaker = npc_name


func get_current_raw_speaker() -> String:
	return _current_raw_speaker


func play(script: DialogScript) -> void:
	if script == null:
		push_warning("[DialogPlayer] null script")
		return
	if not can_play_script(script):
		play(_early_visit_dialog(script))
		return
	var pre_cin: StringName = STORY_CINEMATICS.get_pre_dialog_cinematic(script.dialog_id)
	if pre_cin != &"":
		var seen_key := "cinematic_seen_" + String(pre_cin)
		if not bool(GameState.get_flag(seen_key, false)):
			GameState.set_flag(seen_key, true)
			if SceneRouter.has_method("play_cinematic") and SceneRouter.play_cinematic(pre_cin, func() -> void: _start_play_script(script)):
				return
	_start_play_script(script)


func _start_play_script(script: DialogScript) -> void:
	_current_script = script
	_is_playing = true
	_applied_node_effects.clear()
	_pending_side_offer_id = &""
	_pending_side_offer_node = null
	_confirmed_choice_quest = &""
	EventBus.dialog_started.emit(script.dialog_id)
	_show_node(_conversation_entry(script))
	_prewarm_voices.call_deferred()


func _conversation_entry(script: DialogScript) -> DialogNode:
	var entry := script.get_entry_node()
	# Older field and region builders prepend this presentation-only node.
	# Follow its link so the real opening (including a selected rumor) plays
	# with the original script identity, choices, and node IDs for voice lookup.
	if entry == null or entry.node_id != &"npc_opening_20261024b_hero":
		return entry
	if entry.text not in ["打扰了，想向你请教几句。", "劳驾，近来街坊有什么新鲜事？"] or not entry.on_end.begins_with("next:"):
		return entry
	var next := script.find_node_by_id(StringName(entry.on_end.trim_prefix("next:")))
	return next if next != null else entry


func play_at(script: DialogScript, node_id: StringName) -> void:
	if script == null: return
	if not can_play_script(script):
		play(_early_visit_dialog(script))
		return
	_current_script = script
	_is_playing = true
	_applied_node_effects.clear()
	_pending_side_offer_id = &""
	_pending_side_offer_node = null
	_confirmed_choice_quest = &""
	EventBus.dialog_started.emit(script.dialog_id)
	_show_node(script.find_node_by_id(node_id))
	_prewarm_voices.call_deferred()


func can_play_script(script: DialogScript) -> bool:
	if script == null:
		return false
	if script.required_free_inventory_slots > 0 and Inventory.bag_slot_count() + script.required_free_inventory_slots > Inventory.MAX_SLOTS:
		return false
	if script.blocked_story_flag != &"" and bool(GameState.flags.get(String(script.blocked_story_flag), false)):
		return false
	if script.required_story_flag != &"" and not bool(GameState.flags.get(String(script.required_story_flag), false)):
		return false
	if script.required_completed_quest != &"" and not QuestManager.is_completed(script.required_completed_quest):
		return false
	return true


func _early_visit_dialog(blocked_script: DialogScript) -> DialogScript:
	if blocked_script.fallback_dialog_id != &"":
		var path := "res://data/dialogs/%s.tres" % String(blocked_script.fallback_dialog_id)
		if ResourceLoader.exists(path):
			var fallback := load(path) as DialogScript
			if fallback != blocked_script and can_play_script(fallback):
				return fallback
	# Always finish a real dialogue so NPC/field input is released normally.
	var fallback := DialogScript.new()
	fallback.dialog_id = &"openworld_early_visit"
	var line := DialogNode.new()
	line.node_id = &"start"
	line.text = "眼下这里并无与你有关的新消息。可以先在附近游历、拜访江湖同道，待有确切线索再来。"
	if blocked_script.required_free_inventory_slots > 0 and Inventory.bag_slot_count() + blocked_script.required_free_inventory_slots > Inventory.MAX_SLOTS:
		line.text = "行囊已经放不下了。先腾出一个空位，再来取走箱中物品；东西会留在原处。"
	if blocked_script.blocked_story_flag != &"" and bool(GameState.flags.get(String(blocked_script.blocked_story_flag), false)):
		line.text = "这里的事情已经办妥，所得也已收好。不妨继续到别处游历。"
	fallback.nodes.assign([line])
	return fallback


func advance() -> void:
	if _current_node == null: return
	if _current_node.has_choices() or _pending_side_offer_id != &"":
		return
	_cancel_node_audio()
	_resolve_action(_current_node.on_end)


func choose(idx: int) -> void:
	if _current_node == null: return
	if _pending_side_offer_id != &"":
		if idx < 0 or idx > 1: return
		_cancel_node_audio()
		var offer_id := _pending_side_offer_id
		var offer_node := _pending_side_offer_node
		_pending_side_offer_id = &""
		_pending_side_offer_node = null
		if idx == 0:
			QuestManager.accept(offer_id)
			_resolve_action(offer_node.on_end if offer_node != null else "end")
		else:
			_end_dialog()
		return
	if not _current_node.has_choices(): return
	if idx < 0 or idx >= _current_node.choices.size(): return
	_cancel_node_audio()

	var c: Dictionary = _current_node.choices[idx]
	if c.has("set_flag"):
		var flag_dict: Dictionary = c.get("set_flag", {})
		@warning_ignore("untyped_declaration")
		for key in flag_dict:
			_set_dialog_flag(StringName(key), flag_dict[key])
	if c.has("weather"):
		WeatherManager.set_weather(StringName(c.get("weather", "clear")), float(c.get("weather_strength", 1.0)))
	_apply_choice_investigation_effects(c)
	_confirmed_choice_quest = StringName(c.get("accept_quest", ""))
	var direct_action: String = String(c.get("action", ""))
	if not direct_action.is_empty():
		_resolve_action(direct_action)
		return

	var next_id: String = String(c.get("next", ""))
	if next_id == "" or next_id == "end":
		_end_dialog()
	else:
		_show_node(_current_script.find_node_by_id(StringName(next_id)))


# --- 内部 ---

func _show_node(node: DialogNode) -> void:
	if node == null:
		_end_dialog()
		return
	_current_node = node
	AudioManager.play_dialog_node_music(_current_script.dialog_id, node.node_id)
	var side_offer := _side_offer_for(node)
	_apply_node_side_effects_once(node, side_offer != null)
	if node.accept_quest != &"" and node.accept_quest == _confirmed_choice_quest:
		_confirmed_choice_quest = &""
	var spk: String = node.speaker
	if spk == "" and _default_speaker != "":
		spk = _default_speaker
	var pp: String = node.portrait_path
	# The clicked NPC portrait is only a fallback for that NPC's own lines.
	# Reusing it after the speaker switches to the protagonist caused NPC faces
	# to remain visible under protagonist dialogue throughout multi-speaker scripts.
	if pp == "" and _default_portrait != "" and (node.speaker == "" or spk == _default_speaker):
		pp = _default_portrait
	if pp == "" and SPEAKER_PORTRAITS.has(spk):
		pp = String(SPEAKER_PORTRAITS[spk])

	# 播放对话语音 (如果有)
	_voice_sequence_id += 1
	_play_node_voice(spk, String(node.node_id), _voice_sequence_id)

	var offer_choices: Array[Dictionary] = []
	var displayed_text := node.text
	if side_offer != null:
		_pending_side_offer_id = side_offer.quest_id
		_pending_side_offer_node = node
		displayed_text = _build_side_offer_brief(node.text, side_offer)
		offer_choices = [
			{"text": "接受委托", "next": "", "accept_quest": side_offer.quest_id},
			{"text": "暂且不接", "next": "end", "decline_quest": side_offer.quest_id},
		]
	var loc := get_node_or_null("/root/LocalizationManager")
	_current_raw_speaker = spk
	var out_spk := String(loc.call("t_compound", spk)) if loc != null and loc.has_method("t_compound") else (String(loc.call("t", spk)) if loc != null and loc.has_method("t") else spk)
	var out_text := String(loc.call("t", displayed_text)) if loc != null and loc.has_method("t") else displayed_text
	text_displayed.emit(
		out_spk,
		out_text,
		node.has_choices() or not offer_choices.is_empty(),
		pp
	)
	var raw_choices: Array = offer_choices if not offer_choices.is_empty() else (node.choices if node.has_choices() else [])
	if not raw_choices.is_empty():
		var out_choices: Array = []
		for ch in raw_choices:
			if ch is Dictionary:
				var copy: Dictionary = ch.duplicate(false)
				if loc != null and loc.has_method("t") and copy.has("text"):
					copy["text"] = String(loc.call("t", String(copy["text"])))
				out_choices.append(copy)
			else:
				out_choices.append(ch)
		choices_displayed.emit(out_choices)


func _apply_node_side_effects_once(node: DialogNode, skip_side_offer: bool = false) -> void:
	if node == null:
		return
	var script_id: String = String(_current_script.dialog_id) if _current_script != null else ""
	var effect_key: String = "%s:%s" % [script_id, String(node.node_id)]
	if _applied_node_effects.has(effect_key):
		return
	_applied_node_effects[effect_key] = true
	_apply_node_side_effects(node, skip_side_offer)


func _set_dialog_flag(key: StringName, value: Variant) -> void:
	# Conversations are replayable; setting the same flag again is not a new discovery.
	var previous: Variant = GameState.get_flag(key, null)
	if typeof(previous) != typeof(value) or previous != value:
		GameState.set_flag(key, value)


func _apply_node_side_effects(node: DialogNode, skip_side_offer: bool = false) -> void:
	for entry in node.give_items:
		var iid: StringName = StringName(entry.get("id", ""))
		var cnt: int = int(entry.get("count", 1))
		if iid == &"":
			continue
		var receipt := StringName(entry.get("once_flag", ""))
		if receipt != &"" and bool(GameState.get_flag(receipt)):
			continue
		if Inventory.add_item(iid, cnt) and receipt != &"":
			_set_dialog_flag(receipt, true)

	if node.give_gold > 0:
		GameState.add_gold(node.give_gold)

	for flag_entry in node.set_flags:
		var key: String = String(flag_entry.get("key", ""))
		var value: Variant = flag_entry.get("value", true)
		if key != "":
			_set_dialog_flag(StringName(key), value)

	for skill_id: StringName in node.learn_skills:
		GameState.learn_skill(skill_id)

	for evidence_id: StringName in node.add_evidence:
		InvestigationState.acquire_evidence(evidence_id, node.node_id)
	for evidence_id: StringName in node.verify_evidence:
		InvestigationState.verify_evidence(evidence_id, StringName(node.speaker))
	for testimony_id: StringName in node.add_testimonies:
		InvestigationState.hear_testimony(testimony_id)
	for testimony_id: StringName in node.verify_testimonies:
		InvestigationState.verify_testimony(testimony_id, StringName(node.speaker))
	_apply_trust_changes(node.faction_trust_changes, true)
	_apply_trust_changes(node.companion_trust_changes, false)
	_apply_bond_events(node.bond_events)
	_apply_city_outcomes(node.city_outcomes)
	_apply_method_flags(node.method_flags)
	if String(node.weather_id) != "":
		WeatherManager.set_weather(node.weather_id, node.weather_strength)

	if String(node.accept_quest) != "" and not skip_side_offer:
		QuestManager.accept(node.accept_quest)

	if String(node.complete_quest) != "":
		QuestManager.complete(node.complete_quest)
	# 同一段对话内可能先写入解锁标记、再完成任务；立即兑现奖励，
	# 避免必须重新进入场景后技能列表才刷新。
	GameState.reconcile_progression_rewards()


func _side_offer_for(node: DialogNode) -> QuestDef:
	if node == null or node.accept_quest == &"" or node.accept_quest == _confirmed_choice_quest or QuestManager.get_status(node.accept_quest) != QuestDef.Status.NOT_STARTED:
		return null
	var quest := QuestManager.load_def(node.accept_quest)
	return quest if quest != null and quest.kind == QuestDef.Kind.SIDE else null


func _build_side_offer_brief(npc_text: String, quest: QuestDef) -> String:
	var loc := get_node_or_null("/root/LocalizationManager")
	var tr_fn := func(s: String) -> String:
		return String(loc.call("t", s)) if loc != null and loc.has_method("t") else s
	var premise := quest.desc_not_started.strip_edges()
	if premise.is_empty():
		premise = quest.desc_in_progress.strip_edges()
	if premise.is_empty():
		return tr_fn.call(npc_text)
	var connector: String = String(tr_fn.call("[i]（对方略作迟疑，才把事情的原委说得更明白。）[/i]"))
	return "%s\n\n%s\n%s" % [String(tr_fn.call(npc_text)), connector, String(tr_fn.call(premise))]


func _apply_choice_investigation_effects(choice: Dictionary) -> void:
	_apply_id_list(choice.get("add_evidence", []), &"evidence")
	_apply_id_list(choice.get("verify_evidence", []), &"verify_evidence")
	_apply_id_list(choice.get("add_testimonies", []), &"testimony")
	_apply_id_list(choice.get("verify_testimonies", []), &"verify_testimony")
	_apply_trust_changes(choice.get("faction_trust_changes", []), true)
	_apply_trust_changes(choice.get("companion_trust_changes", []), false)
	_apply_bond_events(choice.get("bond_events", []))
	_apply_city_outcomes(choice.get("city_outcomes", []))
	_apply_method_flags(choice.get("method_flags", []))


func _apply_id_list(value: Variant, kind: StringName) -> void:
	if not value is Array:
		return
	for raw_id: Variant in value:
		var entry_id: StringName = StringName(String(raw_id))
		match kind:
			&"evidence": InvestigationState.acquire_evidence(entry_id, &"dialog_choice")
			&"verify_evidence": InvestigationState.verify_evidence(entry_id, &"dialog_choice")
			&"testimony": InvestigationState.hear_testimony(entry_id)
			&"verify_testimony": InvestigationState.verify_testimony(entry_id, &"dialog_choice")


func _apply_trust_changes(value: Variant, faction: bool) -> void:
	if not value is Array:
		return
	for raw_entry: Variant in value:
		if not raw_entry is Dictionary:
			continue
		var entry: Dictionary = raw_entry
		var target_id: StringName = StringName(String(entry.get("id", "")))
		var delta: int = int(entry.get("delta", 0))
		if faction:
			InvestigationState.adjust_faction_trust(target_id, delta)
		else:
			InvestigationState.adjust_companion_trust(target_id, delta)


func _apply_bond_events(value: Variant) -> void:
	if not value is Array:
		return
	for raw_entry: Variant in value:
		if not raw_entry is Dictionary:
			continue
		var entry: Dictionary = raw_entry
		InvestigationState.add_bond_event(
			StringName(String(entry.get("companion", ""))),
			StringName(String(entry.get("event", "")))
		)


func _apply_city_outcomes(value: Variant) -> void:
	if not value is Array:
		return
	for raw_entry: Variant in value:
		if not raw_entry is Dictionary:
			continue
		var entry: Dictionary = raw_entry
		InvestigationState.set_city_outcome(
			StringName(String(entry.get("city", ""))),
			StringName(String(entry.get("key", ""))),
			entry.get("value", true)
		)


func _apply_method_flags(value: Variant) -> void:
	if not value is Array:
		return
	for raw_entry: Variant in value:
		if not raw_entry is Dictionary:
			continue
		var entry: Dictionary = raw_entry
		InvestigationState.set_method_flag(
			StringName(String(entry.get("key", ""))),
			entry.get("value", true)
		)


func _resolve_action(action: String) -> void:
	if action == "" or action == "end":
		_end_dialog()
		return

	var parts: PackedStringArray = action.split(":", true, 1)
	var cmd: String = parts[0]
	var arg: String = parts[1] if parts.size() > 1 else ""

	if cmd == "next":
		_show_node(_current_script.find_node_by_id(StringName(arg)))
		return
	if cmd == "spar":
		EventBus.dialog_spar_requested.emit(arg)
		_end_dialog()
		return

	_end_dialog()
	SceneRouter.resolve_action(action)


func _play_node_voice(speaker: String, node_id: String, sequence_id: int) -> void:
	if _current_script == null: return
	var dialog_id: String = String(_current_script.dialog_id)
	if dialog_id == "" or dialog_id in REWRITTEN_TEXT_ONLY: return
	var ch: String = dialog_id.substr(0, 3)
	var effective_speaker: String = speaker if not speaker.is_empty() else "旁白"
	var dry := _dry_voice_path(dialog_id, effective_speaker, node_id)
	if not dry.is_empty():
		AudioManager.play_dialog_voice(dry)
		return
	var safe_spk: String = effective_speaker.replace("/", "_").replace("\\", "_")
	var emotion: String = _node_emotion(_current_node)
	var segment_kinds: Array[String] = _speech_segment_kinds(String(_current_node.text), effective_speaker)
	var segments: Array[Dictionary] = []
	for index in range(segment_kinds.size()):
		var kind := segment_kinds[index]
		var segment_path := _segment_voice_path(ch, dialog_id, safe_spk, node_id, index, kind)
		if _has_playable_voice(segment_path):
			segments.append({"path": segment_path, "kind": kind})
	if not segments.is_empty() and segments.size() == segment_kinds.size():
		await _play_segment_sequence(segments, sequence_id)
		return
	# 优先带情感后缀，缺失则回退普通
	var path: String = "res://art/audio/voices/%s/%s/%s_%s_e%s.mp3" % [ch, dialog_id, safe_spk, node_id, emotion]
	if not _has_playable_voice(path):
		path = "res://art/audio/voices/%s/%s/%s_%s.mp3" % [ch, dialog_id, safe_spk, node_id]
	var has_voice := _has_playable_voice(path)
	var narr_path: String = "res://art/audio/voices/%s/%s/%s_%s_narr.mp3" % [ch, dialog_id, safe_spk, node_id]
	var has_narration := _has_inline_narration(String(_current_node.text)) and _has_playable_voice(narr_path)
	# An incomplete segmented pack must not silence an available whole line.
	# If only one format contains the speaker, still play the available audio.
	if not has_voice and not segments.is_empty():
		await _play_segment_sequence(segments, sequence_id)
		return
	if effective_speaker == "旁白":
		if has_voice:
			AudioManager.play_narration(path)
		return
	if has_narration and _narration_leads(String(_current_node.text)):
		AudioManager.play_narration(narr_path)
		if has_voice:
			await _play_dialog_after_narration(path, sequence_id)
		return
	if has_voice:
		AudioManager.play_dialog_voice(path)
	if has_narration:
		await _play_narration_after(narr_path, sequence_id)


func _dry_voice_path(dialog_id: String, speaker: String, node_id: String) -> String:
	if DRY_VOICE_ACTORS.get(dialog_id, "") != speaker:
		return ""
	var path := "%s/%s/%s.mp3" % [DRY_VOICE_ROOT, dialog_id, node_id]
	return path if _has_playable_voice(path) else ""


func _has_playable_voice(path: String) -> bool:
	if not ResourceLoader.exists(path, "AudioStream"):
		return false
	var stream := load(path) as AudioStream
	return stream != null and stream.get_length() > 0.0


func _speech_segment_kinds(text: String, speaker: String) -> Array[String]:
	var kinds: Array[String] = []
	if speaker == "旁白":
		kinds.append("narr")
		return kinds
	var cursor: int = 0
	while cursor < text.length():
		var open_index: int = text.find("（", cursor)
		var ascii_open_index: int = text.find("(", cursor)
		if open_index < 0 or (ascii_open_index >= 0 and ascii_open_index < open_index):
			open_index = ascii_open_index
		if open_index < 0:
			if not text.substr(cursor).strip_edges().is_empty():
				kinds.append("dialog")
			break
		if open_index > cursor and not text.substr(cursor, open_index - cursor).strip_edges().is_empty():
			kinds.append("dialog")
		var close_index: int = text.find("）", open_index + 1)
		var ascii_close_index: int = text.find(")", open_index + 1)
		if close_index < 0 or (ascii_close_index >= 0 and ascii_close_index < close_index):
			close_index = ascii_close_index
		if close_index < 0:
			kinds.append("dialog")
			break
		var cue := text.substr(open_index + 1, close_index - open_index - 1).strip_edges()
		kinds.append("reaction" if cue in ["呵", "呵呵", "呵……"] else "narr")
		cursor = close_index + 1
	return kinds


func _segment_voice_path(ch: String, dialog_id: String, safe_spk: String, node_id: String, index: int, kind: String) -> String:
	return "res://art/audio/voices/%s/%s/%s_%s_seg%02d_%s.mp3" % [ch, dialog_id, safe_spk, node_id, index + 1, kind]


func _play_segment_sequence(segments: Array[Dictionary], sequence_id: int) -> void:
	for segment: Dictionary in segments:
		if sequence_id != _voice_sequence_id or not _is_playing:
			return
		var path: String = segment.path
		if segment.kind == "narr":
			AudioManager.play_narration(path)
			while AudioManager.is_narration_playing():
				await get_tree().process_frame
				if sequence_id != _voice_sequence_id or not _is_playing:
					return
		else:
			AudioManager.play_dialog_voice(path)
			while AudioManager.is_voice_playing():
				await get_tree().process_frame
				if sequence_id != _voice_sequence_id or not _is_playing:
					return
		for _pause_frame: int in range(2):
			await get_tree().process_frame


func _has_inline_narration(text: String) -> bool:
	var open_index: int = text.find("（")
	if open_index < 0:
		open_index = text.find("(")
	if open_index < 0:
		return false
	var close_index: int = text.find("）", open_index + 1)
	if close_index < 0:
		close_index = text.find(")", open_index + 1)
	return close_index > open_index


func _play_narration_after(narr_path: String, sequence_id: int) -> void:
	# 等主语音完全播完（playing 变 false 后再等 3 帧确保 buffer 清空）
	while AudioManager.is_voice_playing():
		await get_tree().process_frame
		if sequence_id != _voice_sequence_id or not _is_playing:
			return
	for _i in 5:
		await get_tree().process_frame
		if sequence_id != _voice_sequence_id or not _is_playing:
			return
	AudioManager.play_narration(narr_path)


func _play_dialog_after_narration(dialog_path: String, sequence_id: int) -> void:
	while AudioManager.is_narration_playing():
		await get_tree().process_frame
		if sequence_id != _voice_sequence_id or not _is_playing:
			return
	for _i in 3:
		await get_tree().process_frame
		if sequence_id != _voice_sequence_id or not _is_playing:
			return
	if sequence_id == _voice_sequence_id and _is_playing and ResourceLoader.exists(dialog_path):
		AudioManager.play_dialog_voice(dialog_path)


func _narration_leads(text: String) -> bool:
	var plain: String = text.strip_edges()
	while plain.begins_with("[i]") or plain.begins_with("[b]"):
		plain = plain.substr(3).strip_edges()
	return plain.begins_with("（") or plain.begins_with("(")


func _node_emotion(node: DialogNode) -> String:
	if node == null:
		return "normal"
	if node.voice_emotion != "" and node.voice_emotion != "auto":
		return node.voice_emotion
	return _detect_emotion(String(node.text))


func _detect_emotion(text: String) -> String:
	if text.contains("不太平") or text.contains("江湖传言") or text.contains("全死了") or text.contains("出事"):
		return "concerned"
	if text.contains("长叹") or text.contains("是时候了") or text.contains("一字一顿"):
		return "solemn"
	if text.contains("别过来") or text.contains("救命") or text.contains("饶命") or text.contains("放过"):
		return "fear"
	if text.contains("哈哈") or text.contains("太好了") or text.contains("痛快"):
		return "happy"
	if text.contains("对不起") or text.contains("永别") or text.contains("舍不得"):
		return "sad"
	if text.contains("把东西留下") or text.contains("受死") or text.contains("识相"):
		return "threat"
	if text.contains("住手") or text.contains("混账") or text.contains("该死"):
		return "angry"
	return "normal"


func _prewarm_voices() -> void:
	if _current_script == null: return
	var dialog_id: String = String(_current_script.dialog_id)
	if dialog_id == "": return
	var ch: String = dialog_id.substr(0, 3)
	for node in _current_script.nodes:
		var spk: String = node.speaker if node.speaker != "" else _default_speaker
		if spk.is_empty():
			spk = "旁白"
		var dry := _dry_voice_path(dialog_id, spk, String(node.node_id))
		if not dry.is_empty():
			AudioManager.preload_audio(dry)
			continue
		var safe_spk: String = spk.replace("/", "_").replace("\\", "_")
		var emotion: String = _node_emotion(node)
		var path: String = "res://art/audio/voices/%s/%s/%s_%s_e%s.mp3" % [ch, dialog_id, safe_spk, String(node.node_id), emotion]
		if not _has_playable_voice(path):
			path = "res://art/audio/voices/%s/%s/%s_%s.mp3" % [ch, dialog_id, safe_spk, String(node.node_id)]
		if _has_playable_voice(path):
			AudioManager.preload_audio(path)
		var kinds: Array[String] = _speech_segment_kinds(String(node.text), spk)
		for segment_index: int in range(kinds.size()):
			var segment_path: String = _segment_voice_path(ch, dialog_id, safe_spk, String(node.node_id), segment_index, kinds[segment_index])
			if _has_playable_voice(segment_path):
				AudioManager.preload_audio(segment_path)


func _cancel_node_audio() -> void:
	_voice_sequence_id += 1
	AudioManager.stop_dialog_audio()


func _end_dialog() -> void:
	_cancel_node_audio()
	var id: StringName = _current_script.dialog_id if _current_script != null else &""

	_current_script = null
	_current_node = null
	_current_raw_speaker = ""
	_is_playing = false
	_applied_node_effects.clear()
	_pending_side_offer_id = &""
	_pending_side_offer_node = null
	_confirmed_choice_quest = &""
	_default_portrait = ""
	_default_speaker = ""
	dialog_ended.emit(id)
	EventBus.dialog_ended.emit(id)
	var post_cin: StringName = STORY_CINEMATICS.get_post_dialog_cinematic(id)
	if post_cin != &"":
		var seen_key := "cinematic_seen_" + String(post_cin)
		if not bool(GameState.get_flag(seen_key, false)):
			GameState.set_flag(seen_key, true)
			if SceneRouter.has_method("play_cinematic"):
				SceneRouter.call_deferred("play_cinematic", post_cin)
