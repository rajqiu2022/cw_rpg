extends DialogScript

const CAST: JSON = preload("res://data/config/sparring_farewell.json")


func get_entry_node() -> DialogNode:
	var result := SceneRouter.get_result_payload()
	var opponent := String(result.get("opponent_name", "江湖同道"))
	var spar_id := String(SceneRouter.get_battle_payload().get("spar_id", ""))
	const DUELS := preload("res://scripts/domain/sect_duels.gd")
	var bout := DUELS.parse(spar_id)
	var record_key := spar_id if bout.is_empty() else DUELS.stage_key(bout[1], int(bout[2]))
	var record: Dictionary = GameState.sparring_records.get(record_key, {})
	var rematch := int(record.get("attempts", 1)) > 1
	nodes.clear()

	if not bout.is_empty():
		if not result.get("victory", false):
			var advice: Dictionary = {
				"wudang":"你肩头先紧了。松肩，等我掌劲走尽，再递第二掌。",
				"huashan":"别追剑尖，看我前脚。脚一落，下一剑的路便定了。",
				"gufeng":"这一刀吃亏在抢。先稳住桩，等我的刀背露出来再斜切。",
				"lingyue":"长棍扫到身前才退，便迟了。再来时，试试往圈里踏半步。",
				"mingwu":"方才你只看我的右手，可听见左袖那一声轻响？记住它。"}
			return _line(opponent, "sect_loss", advice[bout[1]])
		var salute := _line("冷孤云", "thanks", "承让。")
		var reply_text := "好，今日这一手已经站稳了。" if bout[3] == "senior" else "能在我收势之前抢下这一招，这场算你赢。"
		if not GameState.last_sect_advancement.is_empty():
			reply_text += GameState.last_sect_advancement + "。"
		var reply := _line(opponent, "sect_win", reply_text)
		salute.on_end = "next:" + String(reply.node_id)
		return salute

	if not result.get("victory", false):
		if spar_id == "tang_xingzhou_recruit" and not GameState.get_flag(&"learned_inner_breath"):
			var take := "loss_seek_master" if GameState.get_flag(&"defeated_thug_lone") else "loss_take_road"
			return _line(opponent, take, CAST.data[opponent].lines[take])
		return _line(opponent, "loss_again" if rematch else "loss", "别灰心。歇一歇，咱们再拆几招。")

	var thanks_id := "thanks"
	match opponent:
		"游馆师兄": thanks_id = "thanks_senior"
		"府衙巡捕": thanks_id = "thanks_patrol"
	if rematch:
		thanks_id += "_again"
	var thanks := _line("冷孤云", thanks_id, "承让。")
	var followup := String(result.get("victory_action", ""))
	if not followup.is_empty():
		# Story opponents answer and offer their original follow-up after the salute.
		thanks.on_end = followup
	else:
		var reply := _line(opponent, "win_again" if rematch else "win", "好身手，改日再来领教！")
		thanks.on_end = "next:" + String(reply.node_id)
	return thanks


func _line(actor: String, take: String, fallback: String) -> DialogNode:
	var profile: Dictionary = CAST.data.get(actor, {})
	var lines: Dictionary = profile.get("lines", {})
	var line := DialogNode.new()
	line.node_id = StringName(take)
	line.speaker = actor
	if actor == "冷孤云":
		line.portrait_path = "res://art/characters/hero_dialogue/salute.png"
	line.text = lines.get(take, fallback)
	nodes.append(line)
	return line
