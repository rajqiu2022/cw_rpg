extends RefCounted

const DIALOG_ID := &"ch8_alliance_seal"
const PLATFORM := &"ch8_s5_alliance_ceremonial_platform"
const ACCEPT := "accept"
const DECLINE := "decline"


static func is_pending(flags: Dictionary, decision: String) -> bool:
	return decision.is_empty() and bool(flags.get("ch8_truth_disclosure_settled", false)) \
		and bool(flags.get("ch8_evidence_multi_copy", false)) \
		and not bool(flags.get("chapter8_complete", false)) \
		and not bool(flags.get("ch8_linxi_final_return_done", false))


static func life_path_for(decision: String) -> String:
	match decision:
		ACCEPT: return "alliance_leader"
		DECLINE: return "inquest"
	return ""


static func endorsements(flags: Dictionary, methods: Dictionary) -> Array[Dictionary]:
	# Each valid witness plan has a different proposer; none loses the offer.
	# People speak for the work they saw, not reputation, sect or affection.
	var rows: Dictionary = {}
	var witness_plan := String(methods.get("ch7_witness_protection_method", ""))
	match witness_plan:
		"split_network":
			rows["yixing"] = _line("行义帮代表", "那晚两名证人分路走。我们护住民路，烈云接另一人。你肯让不同的人各担一份，我推你。")
		"public_lieyun":
			rows["qi"] = _line("戚云笙", "证人留在聚义厅，你让我们当众署名，也让外人知道烈云该担什么责。我推你；这规矩也得约束你。")
		"luoyang_custody":
			rows["yamen"] = _line("洛阳府衙代表", "你先把证人交给官卷保护，又没把裁定权一并交给府衙。我愿替见过这道边界的人提名。")
		_:
			if bool(flags.get("ch7_witness_plan_split", false)):
				rows["yixing"] = _line("行义帮代表", "我们随烈云分路护证，谁都不能一手扣下两份供词。行义帮愿推你。")
			elif bool(flags.get("ch7_witness_plan_public", false)):
				rows["qi"] = _line("戚云笙", "当日聚义厅已为证人公开署名。如今我也愿在推举帖上署名，但外人仍得能查我们的账。")
			elif bool(flags.get("ch7_witness_plan_luoyang", false)):
				rows["yamen"] = _line("洛阳府衙代表", "你曾让官卷护住证人，却没让官卷独断案情。府衙愿见证这次推举。")
			else:
				rows["yixing"] = _line("行义帮代表", "我们见过这些副卷怎样分到各处。哪一家反悔，都还有别人能把原页拿出来。行义帮愿推你。")

	var disclosure := String(methods.get("ch8_truth_disclosure_method", ""))
	if disclosure == "full_verified_record" or bool(flags.get("ch8_disclosure_full_published", false)):
		rows["yue"] = _line("悦无姮", "你把已经查明的事公开，却没把证人的落脚处交出去。真相要见光，活人也要有路可走。我愿推你。")
	elif disclosure == "staged_with_deadlines" or bool(flags.get("ch8_disclosure_staged_published", false)):
		rows["zhao"] = _line("赵思颖", "缓公开最怕拖成不公开。你把待核的页码和期限也写进卷里，我愿署名，也会来问下一期。")
	elif not rows.has("yamen"):
		rows["yamen"] = _line("洛阳府衙代表", "联合会审的原卷各自有印，府衙也不能独断。拿印的人若肯守这一条，我们愿作见证。")
	else:
		rows["five_sects"] = _line("五派会审代表", "府衙护着证人，五派也留着另一份卷。现在我们都愿推你，但哪一份账有出入，谁都能叫停重审。")

	if bool(methods.get("ch2_rescue_first", false)) and not rows.has("yue"):
		rows["yue"] = _line("悦无姮", "竹尾那晚你先回去找被绑的人，没让他们只剩卷上的几行字。今日这帖，我也署一笔。")
	if bool(methods.get("ch4_rescue_witness_first", false)):
		rows["boatman"] = _line("洛阳脚夫", "码头那夜你留下来救我，我才有今天亲口说话的机会。各位有各位的印，我没有，就在推举帖上按手印。")
	elif bool(methods.get("ch4_pursue_courier_first", false)) and not rows.has("zhao"):
		rows["zhao"] = _line("赵思颖", "你去截信使时把伤者交给我，回来又让文书与口供互校。能分担、也能让别人查问，我愿署名。")
	var result: Array[Dictionary] = []
	for row: Dictionary in rows.values():
		result.append(row)
	return result


static func _line(speaker: String, content: String) -> Dictionary:
	return {"speaker": speaker, "text": content}
