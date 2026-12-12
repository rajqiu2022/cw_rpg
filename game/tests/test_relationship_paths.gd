extends SceneTree

var failures := 0
var dialogue: Node
var history: Node
var state: Node

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	if not value:
		push_error(message)
		failures += 1

func speak(id: String, node: String) -> void:
	dialogue.play_at(load("res://data/dialogs/%s.tres" % id), StringName(node))

func run() -> void:
	await process_frame
	dialogue = root.get_node("DialogPlayer")
	history = root.get_node("InvestigationState")
	state = root.get_node("GameState")
	var meetings := [
		["shen_qinghe", "linxi_companion_shen_qinghe", "qinghe_red_thread", 8],
		["yuewuheng", "ch2_lingyue_arrival", "yue_watch", 6],
		["zhao_siying", "ch4_canal_result", "zhao_hands", 6],
		["qi_yunsheng", "ch7_qi_yunsheng_meeting", "qi_signature", 6],
		["shen_qinghe", "ch5_mine_hunter_victory", "qinghe_lamplight", 6],
	]
	state.reset_for_new_game()
	history.reset_for_new_game()
	for i in range(1, 8):
		state.set_flag("chapter%d_complete" % i, true)
	for row: Array in meetings:
		var before := int(history.companion_trust.get(row[0], 0))
		speak(row[1], row[2])
		dialogue.choose(0)
		check(int(history.companion_trust.get(row[0], 0)) == before + int(row[3]), "warm answer " + str(row))
		check(dialogue._current_node.speaker == history.HEROINES[row[0]], "reply speaker")
		speak(row[1], row[2])
		dialogue.choose(1)
		check(int(history.companion_trust.get(row[0], 0)) == before + int(row[3]), "repeat answer " + str(row))
	speak("linxi_companion_shen_qinghe_offer", "qinghe_red_thread")
	dialogue.choose(0)
	check(history.companion_trust.shen_qinghe == 14, "same recruitment through second entry")
	var saved: Dictionary = history.to_dict()
	history.from_dict({"companion_trust": {"zhao_siying": 11}})
	check(history.relationship_candidates() == ["zhao_siying"], "old save with no new fields")
	check(history.battle_affection_tenths.is_empty(), "old save combat baseline")
	var healer := load("res://data/companions/shen_qinghe.tres") as CharacterStats
	history.adjust_companion_trust(&"shen_qinghe", 7)
	for battle in 7:
		history.record_shared_victory([healer], false)
	check("shen_qinghe" not in history.relationship_candidates(), "fractional gain below threshold")
	history.record_shared_victory([healer], true)
	check("shen_qinghe" in history.relationship_candidates(), "story victory completes one affection point")
	history.from_dict({"companion_trust": {"zhao_siying": 11}})
	speak("ch4_canal_result", "zhao_hands")
	dialogue.choose(2)
	check(history.relationship_candidates().is_empty(), "explicit friendship respected")
	history.from_dict(saved)
	for pursue: bool in [false, true]:
		speak("ch8_aftermath_zhuwei", "ferry_knock")
		dialogue.choose(0 if pursue else 1)
		var count := 0
		while dialogue._current_node != null and dialogue._current_node.node_id != &"end" and count < 8:
			dialogue.advance()
			count += 1
		check(history.has_evidence(&"ev_ch8_split_ferry_tag") == pursue, "optional clue")
		check(dialogue._current_node.node_id == &"end" and state.get_flag("ch8_aftermath_zhuwei_done"), "both routes finish visit")
		dialogue.advance()
	for who: String in history.HEROINES:
		history.companion_trust[who] = 12
	state.set_flag("ch8_aftermath_luoyang_done", true)
	state.set_flag("ch8_aftermath_lieyun_done", true)
	var snapshot: Dictionary = history.to_dict()
	var flags: Dictionary = state.flags.duplicate(true)
	var endings := {}
	for partner in ["shen_qinghe", "yuewuheng", "zhao_siying", "qi_yunsheng", "independent"]:
		for path_index in 3:
			history.from_dict(snapshot)
			state.flags = flags.duplicate(true)
			speak("ch8_aftermath_zhuwei", "end")
			dialogue.advance()
			check(dialogue._current_script.dialog_id == &"ch8_letters_home" and dialogue._current_node.choices.size() == 5, "all qualified invitations and independent")
			var partner_index: int = history.HEROINES.keys().find(partner)
			dialogue.choose(partner_index if partner_index >= 0 else 4)
			dialogue.advance()
			if partner_index >= 0:
				dialogue.choose(0)
			check(history.get_city_outcome("jianghu", "relationship_epilogue") == partner, "chosen partner")
			dialogue.advance()
			dialogue._restore_unanswered_invitation(&"linxi_tutorial")
			check(not dialogue.is_playing(), "committed partner survives return")
			speak("ch8_linxi_final_return", "master")
			dialogue.advance()
			dialogue.choose(path_index)
			var path: String = history.LIFE_PATHS.keys()[path_index]
			check(dialogue._current_node.node_id == StringName(path + "_" + partner), "combination " + path + "/" + partner)
			endings[dialogue._current_node.text] = true
			dialogue.advance()
			check(dialogue._current_node.on_end == "chapter_end:8", "chapter settlement reachable")
	check(endings.size() == 15, "15 distinct texts")
	print("[AffectionEpilogues] endings=", endings.size(), " failures=", failures)
	quit(1 if failures else 0)
