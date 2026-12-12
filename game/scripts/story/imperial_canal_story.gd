extends RefCounted
## Inserts the canal investigation at existing chapter handoffs. Source graphs
## keep their IDs, quest effects and recorded takes on untouched nodes.

const NIGHT := "ch7_s10_lieyun_night_transfer_station"
const DUEL := "dialog:ch4_pei_seal_duel_result"
const ESCORT := "dialog:ch7_pei_night_victory"
const GATE := "dialog:ch8_mechanism_victory"
const PEI_OUTCOME := &"ch8_pei_outcome"
const HOOKED: Array[StringName] = [
	&"ch4_yamen_intro", &"ch4_canal_battle", &"ch4_canal_result", &"ch5_false_banner_evidence",
	&"ch6_baishui_victory", &"ch7_disclosure_strategy_choice", &"ch7_pei_night_intro", &"ch7_pei_night_victory",
	&"ch8_mechanism_prebattle", &"ch8_mechanism_victory", &"ch8_false_order_victory",
	&"ch8_su_first_confrontation", &"ch8_truth_disclosure_full",
	&"ch8_truth_disclosure_joint", &"ch8_truth_disclosure_staged", &"ch8_aftermath_luoyang",
]


static func expand(source: DialogScript) -> DialogScript:
	if source.dialog_id not in HOOKED:
		return source
	var graph := source.duplicate() as DialogScript
	graph.nodes = source.nodes.duplicate()
	match source.dialog_id:
		&"ch4_yamen_intro":
			_insert(graph, [&"b"], [
				_line(&"pei_first", "裴照", "内廷缉事使裴照。府尹给你查案，我给你开码头。卷首写着《太微经略》，如今只剩个抄本。见着带同一票号的船，留人，我要问活口。"),
			])
		&"ch4_canal_battle":
			_insert(graph, [&"start"], [_line(&"pei_docks", "裴照", "我已叫差役封住东渡。你截眼前这两个，我把脚夫送到赵姑娘手上。")])
		&"ch4_canal_result":
			var transfer := _line(&"pei_transfer", "裴照", "陆廷章有急令，证人和原卷都归内廷转押。你可以验封，当着府尹留底。带原卷走，我就得拦你。")
			transfer.choices = [
				{"text":"请府尹当面封存副簿", "next":"pei_copy"},
				{"text":"这道转押令有疑，我要带走原卷", "action":"battle_solo_then:imperial_pei_zhao:ch4_pei_seal_duel_result"},
			]
			var receipt := _line(&"pei_copy", "府尹", "原卷随裴大人走。府上留下漕票号、收押人的签押和古寺去向。少一样，这交接我便不画押。")
			receipt.add_evidence = [&"ev_ch4_imperial_canal_receipt"]
			receipt.set_flags = [{"key":"ch4_pei_transfer", "value":"clerk_copy"}]
			for id: StringName in [&"zhao_hands1", &"zhao_hands2", &"zhao_hands3"]:
				_edit(graph, id).on_end = "next:pei_transfer"
			transfer.on_end = "next:pei_copy"
			receipt.on_end = "scene:ch4_s4_ancient_temple"
			graph.nodes.append_array([transfer, receipt])
		&"ch5_false_banner_evidence":
			var line := _line(&"pei_banner_stamp", "冷孤云", "旗杆夹着一张随车回执。批号和洛阳封渡留底是一套，运货的人一路都能拿官票过关。")
			line.add_evidence = [&"ev_ch5_imperial_dispatch_stub"]
			_insert(graph, [&"b"], [line])
		&"ch6_baishui_victory":
			var line := _line(&"pei_baishui_stamp", "冷孤云", "这枚旧押记与洛阳副簿上经手房的印式相同。白水驿当年也替同一条漕务线换过车。把这段路签另抄一份。")
			line.add_evidence = [&"ev_ch6_imperial_baishui_stamp"]
			_insert(graph, [&"start"], [line])
		&"ch7_disclosure_strategy_choice":
			if GameState.get_flag(&"ch7_su_signed_directive_checked") and not GameState.get_flag(&"ch7_pei_night_done") and not GameState.get_flag(&"chapter7_complete"):
				var lead := _line(&"pei_night_lead", "戚云笙", "裴照递话来，说有一队官差擅自转押。他在夜航转运栈等你，带上茗雾底令。走这一趟，再回来决定怎样公示。")
				lead.accept_quest = &"q_ch7_main_pei_night_transfer"
				lead.set_flags = [{"key":"ch7_pei_night_pending", "value":true}]
				lead.on_end = "scene:" + NIGHT
				graph.nodes.append(lead)
				graph.entry_node_id = lead.node_id
		&"ch7_pei_night_intro":
			var recollection := ""
			match String(GameState.get_flag(&"ch4_pei_transfer", "")):
				"clerk_copy": recollection = "幸亏当日请府尹留了底。来，先把新旧两份命令摊开。"
				"duel_stood": recollection = "洛阳那回你非要当面验封。我当时嫌你多事。现在，再替我验一回。"
				"duel_lost": recollection = "洛阳那回我拦了你。今晚我把第二道令交出来，你来验。"
			if not recollection.is_empty():
				_insert(graph, [&"start"], [_line(&"pei_remembers_transfer", "裴照", recollection)])
		&"ch7_pei_night_victory":
			var text := "证人都从栈后撤出，随我抄卷的人看见了第二道令的封口。" if GameState.get_flag(&"ch7_pei_witness_together") else "证人分头撤了。先用留下的收件簿核对案号，日后再约他们补口供。"
			_insert(graph, [&"start"], [_line(&"pei_night_outcome", "裴照", text)])
		&"ch8_mechanism_prebattle":
			var lead := _line(&"pei_gate_choice", "裴照", "副本和腰牌都交给押卷人了。你若要带我走，须在四回合内打断那校尉落闸。若我留下压闸，这条命便押在里头。你带证人和原卷走，别回头。")
			var fight := "battle_group_then:imperial_gate_officer,ch8_mist_valve_keeper:ch8_mechanism_victory"
			lead.choices = [
				{"text":"我掩护你，一起过闸", "action":fight, "set_flag":{"ch8_pei_gate_plan":"rescue"}},
				{"text":"你留下守闸，我先送证人和卷匣出去", "action":fight, "set_flag":{"ch8_pei_gate_plan":"hold"}},
			]
			_insert(graph, [&"start"], [lead])
			lead.on_end = "end"
		&"ch8_mechanism_victory":
			var fate := String(GameState.get_flag(PEI_OUTCOME, ""))
			if fate == "alive":
				_insert(graph, [&"start"], [_line(&"pei_gate_lived", "裴照", "人和卷都出来了。去祭台，我当众认签押，陆廷章别想再拿我的腰牌说话。")])
			elif fate == "dead":
				_insert(graph, [&"start"], [_line(&"pei_gate_died", "冷孤云", "闸后没有回音了。押卷人手里有裴照具名的副本和腰牌。把它带到祭台，账上得有他的名字。")])
		&"ch8_false_order_victory":
			match String(GameState.get_flag(PEI_OUTCOME, "")):
				"alive":
					_insert(graph, [&"start"], [_line(&"pei_outer_arrest", "裴照", "我带府衙差役截住了外场的传令者。封赏折在他身上，封皮还钤着陆廷章的押记。拿去，当面问苏雾笙。")])
				"dead":
					_insert(graph, [&"start"], [_line(&"pei_outer_arrest", "行义帮代表", "我和洛阳差役按裴大人的交代，截下了外场传令的人。他身上这份封赏折还有陆廷章的押记。冷少侠，请你带上祭台。")])
		&"ch8_su_first_confrontation":
			var receipt := _line(&"pei_reward_petition", "冷孤云", "府衙的漕票号、你的私印和这份请功折对上了。会盟今日才开，折子却早写好了你平乱夺印的功劳。交出漕口和各派人马，陆廷章便保你做漕务副使，京宅和俸禄都开了单。")
			receipt.add_evidence = [&"ev_ch8_imperial_reward_petition"]
			receipt.verify_evidence = [&"ev_ch8_imperial_reward_petition"]
			receipt.set_flags = [{"key":"ch8_imperial_compact_verified", "value":true}]
			var reply := _line(&"pei_su_admission", "苏雾笙", "盟印够我坐上桌，官印才够我坐稳。京中有人给我留了宅子，我何苦再替这些掌门劝一辈子架？你既把折子带来了，便看看第三声钟响时，他们还认不认你手上的纸。")
			_insert(graph, [&"save", &"evidence", &"motive"], [receipt, reply])
		&"ch8_truth_disclosure_full", &"ch8_truth_disclosure_joint", &"ch8_truth_disclosure_staged":
			if GameState.get_flag(&"ch8_imperial_compact_verified"):
				var proof := _line(&"pei_public_evidence", "会盟公示总录", "另附漕务密约。陆廷章借内廷调令转押证人，与苏雾笙预定平乱封赏。民间、洛阳与五派各有一份副本，此案移交共同看押、共同审理。")
				var fate := String(GameState.get_flag(PEI_OUTCOME, ""))
				if fate == "alive":
					_insert(graph, [&"facts"], [proof, _line(&"pei_public_testimony", "裴照", "第一张转押令是我签的，第二张是陆廷章借我腰牌发的。请把两张都摊开。我作证，也认我经手的那一页。")])
				elif fate == "dead":
					_insert(graph, [&"facts"], [proof, _line(&"pei_public_copy", "终局案卷吏", "裴照留下的具名副本、府衙收件簿与封赏草案互相对得上。录上裴照的姓名，也将他当年经手的押令入案。")])
				else:
					_insert(graph, [&"facts"], [proof])
		&"ch8_aftermath_luoyang":
			if GameState.get_flag(&"ch8_imperial_compact_verified"):
				var fate := String(GameState.get_flag(PEI_OUTCOME, ""))
				var text := "陆廷章已被押审。府衙收件回执与封赏折的押记一并入了正卷。"
				if fate == "alive":
					text = "陆廷章已被押审。裴照当庭交回腰牌，连自己签过的错押也一并呈上。"
				elif fate == "dead":
					text = "陆廷章已被押审。押卷的证人亲来补了收件回执，具名副本入了正卷。"
				_insert(graph, [&"trial"], [
					_line(&"pei_city_trial", "终局案卷吏", text),
					_line(&"pei_lu_answer", "陆廷章", "折是我写的。我许了官位，收的是漕口。至于祭台死多少人，那是苏雾笙的事。"),
					_line(&"pei_lu_rebuttal", "冷孤云", "第二张押令是你发的，连裴照的死因都替他写好了。来作证的人，正是你要转押的人。"),
				])
		_:
			return source
	return graph


static func _line(id: StringName, speaker: String, text: String) -> DialogNode:
	var node := DialogNode.new()
	node.node_id = id
	node.speaker = speaker
	node.text = text
	return node


static func _edit(graph: DialogScript, id: StringName) -> DialogNode:
	var original := graph.find_node_by_id(id)
	assert(original != null, "%s:%s missing canal insertion point" % [graph.dialog_id, id])
	var copied := original.duplicate() as DialogNode
	graph.nodes[graph.nodes.find(original)] = copied
	return copied


static func _insert(graph: DialogScript, after: Array[StringName], nodes: Array[DialogNode]) -> void:
	var continuation := graph.find_node_by_id(after[0]).on_end
	for id: StringName in after:
		_edit(graph, id).on_end = "next:" + String(nodes[0].node_id)
	for i in nodes.size() - 1:
		nodes[i].on_end = "next:" + String(nodes[i + 1].node_id)
	nodes[-1].on_end = continuation
	graph.nodes.append_array(nodes)
