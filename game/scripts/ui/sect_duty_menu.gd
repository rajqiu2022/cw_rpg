extends Button

const DUTY := preload("res://scripts/domain/sect_duties.gd")
const DUELS := preload("res://scripts/domain/sect_duels.gd")
const CHALLENGE := preload("res://scripts/domain/challenge_opponent.gd")
const ROW := preload("res://scripts/ui/sect_choice_style.gd")
const MENU := preload("res://scenes/ui/formal_choice_menu.tscn")
const WANDERER := preload("res://scripts/domain/wanderer_and_secrets.gd")
const SECT_STORY := preload("res://scripts/domain/sect_storylines.gd")
const MINGWU := preload("res://scripts/domain/mingwu_undercover.gd")

var book: FormalChoiceMenu
var selected := ""
var selected_bout := ""
var selected_secret_art := &""
var selected_mingwu_order := ""
var skill_panel: Control


func install(content: Control, panel: Control) -> void:
	skill_panel = panel
	name = "SectDutyButton"
	position = Vector2(282, 80)
	size = Vector2(218, 64)
	add_theme_font_size_override("font_size", 24)
	content.add_child(self)
	preload("res://scripts/ui/lacquer_ui.gd").style_button(self)
	book = MENU.instantiate()
	panel.add_child(book)
	var frame := book.get_node("PanelArt") as Control
	frame.offset_left = -430
	frame.offset_right = 430
	frame.offset_top = -300
	frame.offset_bottom = 300
	var grid := book.get_node("%ChoiceGrid") as GridContainer
	grid.columns = 1
	grid.offset_right = 798
	book.get_node("%ChoiceTitle").offset_right = 790
	book.item_selected.connect(_choose)
	book.cancelled.connect(grab_focus)
	pressed.connect(_home)
	panel.visibility_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var is_sect := DUTY.is_member()
	var is_wand := WANDERER.is_wanderer()
	visible = is_sect or is_wand
	if is_wand:
		text = "江湖行迹"
		tooltip_text = "散修自由之路 · 秘闻录（%d/%d）与四位奇人传艺" % [WANDERER.collected_rumor_count(), WANDERER.RUMORS.size()]
	elif is_sect:
		text = "师门与秘闻"
		tooltip_text = "%s · %s（含专属任务与秘闻绝学）" % [DUTY.school()[0], DUTY.RANKS[DUTY.rank_index(DUTY.record().standing)]]
	if not is_visible_in_tree():
		book.close_menu()


func _home() -> void:
	if WANDERER.is_wanderer():
		_wanderer_home()
		return
	var data := DUTY.record()
	if data.is_empty():
		return
	var opts: Array[Dictionary] = []
	for duty: String in DUTY.DUTIES:
		var state := "可接"
		if duty in data.done:
			state = "已交差"
		elif duty == data.active:
			state = "可交差" if DUTY.ready_to_report(data) else "进行中"
		var label := _title(duty)
		opts.append({"id": duty, "label": "%s　·　%s" % [label, state]})
	opts.append({"id": "duels", "label": "门内较艺 · 称号与传功"})
	if SECT_STORY.is_four_righteous_sect():
		opts.append({"id": "sect_story", "label": "本门主支线 · %s专属密令" % DUTY.school()[0], "color": Color("#f2d492")})
	elif MINGWU.is_mingwu():
		opts.append({"id": "mingwu_orders", "label": "茗雾暗令 · 潜伏抉择与护师线（高难）", "color": Color("#f3b08e")})
	opts.append({"id": "secrets_hub", "label": "江湖秘闻与绝学（已收 %d/%d · 门派兼修须散功）" % [WANDERER.collected_rumor_count(), WANDERER.RUMORS.size()], "color": Color("#9fd6c0")})
	if DUTY.has_chief_trial():
		opts.append({"id": "chief", "label": "首席考验　·　" + ("已授衔" if GameState.get_flag(DUTY.chief_flag("claimed")) else "查看考帖")})
	opts.append({"id": "back", "label": "返回武学"})
	_show("%s · %s　师门声望 %d" % [DUTY.school()[0], DUTY.RANKS[DUTY.rank_index(data.standing)], data.standing], opts)


func _wanderer_home() -> void:
	var rumors_n := WANDERER.collected_rumor_count()
	var truth := "已提前揭穿茗雾阴谋！" if bool(GameState.get_flag(&"wanderer_early_mingwu_truth", false)) else "集齐 3 份可提前识破茗雾阴谋"
	var opts: Array[Dictionary] = [
		{"id": "info_w", "label": "散修无门墙拘束 · 江湖秘闻 %d/%d（%s）" % [rumors_n, WANDERER.RUMORS.size(), truth], "enabled": false},
		{"id": "rumors_list", "label": "《江湖秘闻录》 · 访查五路秘闻（%d/%d）" % [rumors_n, WANDERER.RUMORS.size()], "color": Color("#9fd6c0")},
		{"id": "mentors_list", "label": "拜会江湖奇能异士 · 散修专属七门武学心法", "color": Color("#f2d492")},
		{"id": "secret_arts_list", "label": "研习秘闻绝学 · 五毒蚀骨掌 / 分心双运诀（无冲突直学）", "color": Color("#f3c57a")},
		{"id": "back", "label": "返回武学"},
	]
	_show("江湖散修 · 自由行迹", opts)


func _secrets_hub() -> void:
	var rumors_n := WANDERER.collected_rumor_count()
	var opts: Array[Dictionary] = [
		{"id": "info_sh", "label": "门派弟子亦可收集秘闻并学习绝学，但须自废一门冲突旧功（阅历不退）", "enabled": false},
		{"id": "rumors_list", "label": "《江湖秘闻录》 · 访查五路秘闻（%d/%d）" % [rumors_n, WANDERER.RUMORS.size()], "color": Color("#9fd6c0")},
		{"id": "secret_arts_list", "label": "秘闻绝学参悟 · 五毒蚀骨掌 / 分心双运诀", "color": Color("#f2d492")},
		{"id": "home", "label": "返回上层"},
	]
	_show("江湖秘闻与绝学参悟", opts)


func _rumors_list() -> void:
	var opts: Array[Dictionary] = []
	for r: Dictionary in WANDERER.RUMORS:
		var got := WANDERER.is_rumor_collected(String(r.id))
		var status := "【已收入】" if got else ("【可访查 · %d级】" % int(r.min_level))
		opts.append({
			"id": "rumor:" + String(r.id),
			"label": "%s %s（%s）" % [status, r.title, r.region],
			"enabled": not got,
			"color": Color("#88b8a4") if got else Color("#f2e5c6"),
		})
	opts.append({"id": "home", "label": "返回上层"})
	_show("《江湖秘闻录》（已收集 %d/%d）" % [WANDERER.collected_rumor_count(), WANDERER.RUMORS.size()], opts)


func _mentors_list() -> void:
	var opts: Array[Dictionary] = []
	for m: Dictionary in WANDERER.MENTORS:
		var done := bool(GameState.get_flag(StringName(m.flag), false))
		var tag := "【已得真传】" if done else "【%d级 · 需%d秘闻】" % [int(m.min_level), int(m.require_rumors)]
		opts.append({
			"id": "mentor:" + String(m.id),
			"label": "%s %s — %s" % [tag, m.name, m.title],
			"enabled": not done,
			"color": Color("#88b8a4") if done else Color("#f2d492"),
		})
	opts.append({"id": "home", "label": "返回江湖行迹"})
	_show("散修奇遇 · 四位江湖奇能异士", opts)


func _secret_arts_list() -> void:
	var opts: Array[Dictionary] = []
	var rumors_n := WANDERER.collected_rumor_count()
	for a: Dictionary in WANDERER.SECRET_ARTS:
		var sid := StringName(a.id)
		var known := GameState.player != null and sid in GameState.player.skills
		var tag := "【已领悟】" if known else "【需 %d 份秘闻】" % int(a.require_rumors)
		opts.append({
			"id": "secret:" + String(sid),
			"label": "%s 《%s》— %s" % [tag, a.name, a.summary],
			"enabled": not known,
			"color": Color("#88b8a4") if known else Color("#f3c57a"),
		})
	opts.append({"id": "info_sa", "label": "当前已集秘闻：%d / %d" % [rumors_n, WANDERER.RUMORS.size()], "enabled": false})
	opts.append({"id": "home", "label": "返回上层"})
	_show("江湖秘闻绝学参悟", opts)


func _secret_conflict_prompt(secret_id: StringName, conflicts: Array[StringName]) -> void:
	selected_secret_art = secret_id
	var sname := WANDERER.skill_display_name(secret_id)
	var opts: Array[Dictionary] = [
		{"id": "c_warn", "label": "【经脉冲突警告】门派武学与《%s》劲路相冲！须自废一门旧功（已耗阅历不返还）" % sname, "enabled": false, "color": Color("#f3a080")},
	]
	for cid: StringName in conflicts:
		var lv := GameState.get_skill_mastery(cid)
		opts.append({
			"id": "abandon:" + String(cid),
			"label": "自废散功「%s」（当前 %d 重 · 阅历不退）并领悟《%s》" % [WANDERER.skill_display_name(cid), lv, sname],
			"color": Color("#f2c87d"),
		})
	opts.append({"id": "secret_arts_list", "label": "暂不散功，返回绝学录"})
	_show("自废散功确认 · 《%s》" % sname, opts)


func _sect_story_list() -> void:
	var data := SECT_STORY.current_sect_data()
	if data.is_empty():
		_home()
		return
	var opts: Array[Dictionary] = [
		{"id": "ss_flavor", "label": String(data.main_flavor), "enabled": false, "color": Color("#b7d8ce")},
	]
	for q: Dictionary in data.quests:
		var done := bool(GameState.get_flag(StringName(q.flag), false))
		var tag := "【已完成】" if done else "【推荐 %d 级】" % int(q.min_level)
		opts.append({
			"id": "sect_q:" + String(q.id),
			"label": "%s %s — 赏 %d 两 · %d 阅历" % [tag, q.title, int(q.reward_gold), int(q.reward_tp)],
			"enabled": not done,
			"color": Color("#88b8a4") if done else Color("#f2d492"),
		})
	opts.append({"id": "home", "label": "返回师门簿"})
	_show("%s · 门派专属主支线" % data.sect_name, opts)


func _mingwu_orders_list() -> void:
	var opts: Array[Dictionary] = [
		{"id": "mw_stat", "label": "当前潜伏态势：%s" % MINGWU.status_summary(), "enabled": false, "color": Color("#f3c57a")},
	]
	for row: Dictionary in MINGWU.ORDERS:
		var done := MINGWU.is_order_resolved(String(row.id))
		var mode := String(GameState.get_flag(StringName(row.choice_flag), ""))
		var tag := "【待抉择 · %s · %d级】" % [row.chapter, int(row.min_level)]
		if done:
			tag = "【已暗度陈仓】" if mode == "counter" else "【已照令挑拨】"
		opts.append({
			"id": "mw_order:" + String(row.id),
			"label": "%s %s" % [tag, row.title],
			"enabled": not done,
			"color": Color("#88b8a4") if done else Color("#f3b08e"),
		})
	var can_uprise := bool(GameState.get_flag(&"master_xing_saved", false)) and not bool(GameState.get_flag(&"mingwu_special_ending_clear", false))
	var uprising_done := bool(GameState.get_flag(&"mingwu_special_ending_clear", false))
	opts.append({
		"id": "mw_uprising",
		"label": "【特殊终局就绪】已联手正义弟子布阵「清雾守道」" if uprising_done else "发动「清雾守道」· 联手封砚秋与正义弟子掀翻苏雾笙（须先护下刑樊天）",
		"enabled": can_uprise,
		"color": Color("#9fd6c0") if uprising_done else Color("#f2d492"),
	})
	opts.append({"id": "home", "label": "返回师门簿"})
	_show("茗雾山庄 · 暗令抉择与护师线", opts)


func _mingwu_order_detail(order_id: String) -> void:
	selected_mingwu_order = order_id
	var row := MINGWU.get_order(order_id)
	if row.is_empty():
		_mingwu_orders_list()
		return
	var opts: Array[Dictionary] = [
		{"id": "mw_d1", "label": "【照令执行】" + String(row.obey_desc), "enabled": false},
		{"id": "mw_d2", "label": "【将计就计】" + String(row.counter_desc), "enabled": false, "color": Color("#f2d492")},
		{"id": "mw_do_counter", "label": "选择【将计就计 · 暗度陈仓】（高难战，护正派与师父）", "color": Color("#9fd6c0")},
		{"id": "mw_do_obey", "label": "选择【照令执行】（免战领赏，加速正道伤亡）", "color": Color("#e89a84")},
		{"id": "mingwu_orders", "label": "返回暗令列表"},
	]
	_show(String(row.title), opts)


func _title(duty: String) -> String:
	match duty:
		"supply": return DUTY.school()[1]
		"spar": return "以武会友"
	return "沿路巡访"


func _detail() -> void:
	var data := DUTY.record()
	var opts: Array[Dictionary] = []
	var route: Array = data.route if data.active == "visit" else DUTY.route()
	var hint: String
	match selected:
		"supply":
			var item := StringName(DUTY.school()[2])
			hint = "递交%s两份　·　持有 %d" % [Inventory.load_item_by_id(item).display_name, Inventory.count_of(item)]
		"spar": hint = "接令后赢一场切磋或实战，胜后回簿交差"
		_: hint = "到%s，打开师门课业验牌交差" % route[1]
	opts.append({"id": "info", "label": hint, "enabled": false})
	opts.append({"id": "reward", "label": "赏师门声望 10、阅历 15", "enabled": false})
	if data.active == selected:
		opts.append({"id": "report", "label": "验牌交差" if selected == "visit" else "交差", "enabled": DUTY.ready_to_report(data)})
		opts.append({"id": "cancel", "label": "搁下这项课业"})
	else:
		var label := "接下课业"
		if selected in data.done:
			label = "本轮已交差"
		elif data.active != "":
			label = "手中另有课业"
		opts.append({"id": "accept", "label": label, "enabled": data.active == "" and selected not in data.done})
	opts.append({"id": "home", "label": "返回课业簿"})
	_show(_title(selected), opts)


func _close_for_battle() -> void:
	var field := get_tree().current_scene
	if field != null and field.has_method("_remember_interaction_spawn"):
		field.call("_remember_interaction_spawn")
	skill_panel.call("close")


func _choose(id: StringName) -> void:
	var key := String(id)
	if key.begins_with("rumor:"):
		var msg := WANDERER.collect_rumor(key.substr(6))
		if not msg.is_empty():
			_refresh()
		_rumors_list.call_deferred()
		return
	if key.begins_with("mentor:"):
		var res := WANDERER.visit_or_challenge_mentor(key.substr(7))
		if bool(res.get("started_battle", false)):
			_close_for_battle()
			return
		if not bool(res.get("ok", false)) and not String(res.get("reason", "")).is_empty():
			EventBus.toast_requested.emit(String(res.reason))
		_mentors_list.call_deferred()
		return
	if key.begins_with("secret:"):
		var sid := StringName(key.substr(7))
		var res := WANDERER.learn_secret_art(sid)
		if bool(res.get("needs_abandon", false)):
			_secret_conflict_prompt.call_deferred(sid, res.get("conflicts", []))
			return
		if not bool(res.get("ok", false)) and not String(res.get("reason", "")).is_empty():
			EventBus.toast_requested.emit(String(res.reason))
		_secret_arts_list.call_deferred()
		return
	if key.begins_with("abandon:"):
		var cid := StringName(key.substr(8))
		var res := WANDERER.learn_secret_art(selected_secret_art, cid)
		if not bool(res.get("ok", false)) and not String(res.get("reason", "")).is_empty():
			EventBus.toast_requested.emit(String(res.reason))
		_secret_arts_list.call_deferred()
		return
	if key.begins_with("sect_q:"):
		var res := SECT_STORY.start_sect_quest(key.substr(7))
		if bool(res.get("started_battle", false)):
			_close_for_battle()
			return
		if not bool(res.get("ok", false)) and not String(res.get("reason", "")).is_empty():
			EventBus.toast_requested.emit(String(res.reason))
		_sect_story_list.call_deferred()
		return
	if key.begins_with("mw_order:"):
		_mingwu_order_detail.call_deferred(key.substr(9))
		return

	match key:
		"secrets_hub": _secrets_hub.call_deferred()
		"rumors_list": _rumors_list.call_deferred()
		"mentors_list": _mentors_list.call_deferred()
		"secret_arts_list": _secret_arts_list.call_deferred()
		"sect_story": _sect_story_list.call_deferred()
		"mingwu_orders": _mingwu_orders_list.call_deferred()
		"mw_do_obey":
			var res := MINGWU.execute_obey(selected_mingwu_order)
			if not bool(res.get("ok", false)) and not String(res.get("reason", "")).is_empty():
				EventBus.toast_requested.emit(String(res.reason))
			_mingwu_orders_list.call_deferred()
		"mw_do_counter":
			var res := MINGWU.start_counter_scheme(selected_mingwu_order)
			if bool(res.get("started_battle", false)):
				_close_for_battle()
				return
			if not bool(res.get("ok", false)) and not String(res.get("reason", "")).is_empty():
				EventBus.toast_requested.emit(String(res.reason))
			_mingwu_order_detail.call_deferred(selected_mingwu_order)
		"mw_uprising":
			var res := MINGWU.launch_inner_uprising()
			if not bool(res.get("ok", false)) and not String(res.get("reason", "")).is_empty():
				EventBus.toast_requested.emit(String(res.reason))
			_mingwu_orders_list.call_deferred()
		"duels": _duels.call_deferred()
		"senior", "master3", "master5":
			selected_bout = key
			_invitation.call_deferred()
		"fight":
			_close_for_battle()
			DUELS.start(selected_bout)
		"chief": _chief.call_deferred()
		"take_chief":
			DUTY.take_chief_trial()
			_chief.call_deferred()
		"claim_chief":
			if DUTY.claim_chief_trial():
				EventBus.toast_requested.emit("%s掌门授予你首席弟子称号！" % DUTY.school()[0])
			_refresh()
			_chief.call_deferred()
		"back": grab_focus()
		"home": _home.call_deferred()
		"accept":
			DUTY.accept(selected)
			_detail.call_deferred()
		"cancel":
			DUTY.cancel()
			_home.call_deferred()
		"report":
			var msg := DUTY.report()
			_refresh()
			if msg != "":
				EventBus.toast_requested.emit(msg)
				var receipt: Array[Dictionary] = [{"id": "receipt", "label": msg.get_slice("。", 0), "enabled": false}]
				if msg.contains("。"):
					receipt.append({"id": "rank_receipt", "label": msg.get_slice("。", 1), "enabled": false})
				receipt.append({"id": "home", "label": "返回课业簿"})
				_show.call_deferred("师门回执", receipt)
			else:
				_detail.call_deferred()
		"ranks":
			var opts: Array[Dictionary] = []
			for i in range(1, DUTY.RANKS.size()):
				opts.append({"id": "rank", "label": "%d 声望　%s　·　%s" % [DUTY.THRESHOLDS[i], DUTY.RANKS[i], DUTY.reward_label(i)], "enabled": false})
			opts.append({"id": "schedule", "label": "每日北京时间八时或推进章节换新，手中课业可续做", "enabled": false})
			opts.append({"id": "home", "label": "返回课业簿"})
			_show.call_deferred("师门传功簿", opts)
		_:
			selected = key
			_detail.call_deferred()


func _show(title_text: String, opts: Array[Dictionary]) -> void:
	book.show_choices(title_text, opts)
	_layout_rows.call_deferred(opts)


func _layout_rows(opts: Array[Dictionary]) -> void:
	var grid := book.get_node("%ChoiceGrid") as GridContainer
	if grid != null:
		grid.columns = 1
	var row := 0
	var focused := false
	var normal := ROW.face(Color("#15272f"), Color("#927d52"), Color("#c5a975"))
	var hover := ROW.face(Color("#24443f"), Color("#cbb17a"), Color("#f1dca2"))
	var pressed_face := ROW.face(Color("#0e302e"), Color("#b59860"), Color("#dfbc7a"))
	var focus := ROW.face(Color.TRANSPARENT, Color("#9fd6c0"), Color.TRANSPARENT, true)
	for child in book.get_node("%ChoiceGrid").get_children():
		var button := child as Button
		if button == null or button.is_queued_for_deletion():
			continue
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 20)
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", pressed_face)
		button.add_theme_stylebox_override("hover_pressed", pressed_face)
		button.add_theme_stylebox_override("focus", focus)
		if button.disabled:
			button.add_theme_color_override("font_disabled_color", Color("#d0d9d4"))
			button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		if CHALLENGE.SKULL in button.text:
			CHALLENGE.use_skull_font(button)
		if row < opts.size() and opts[row].has("color"):
			for state in ["font_color", "font_focus_color", "font_pressed_color", "font_hover_color", "font_disabled_color"]:
				button.add_theme_color_override(state, opts[row].color)
		row += 1
		if not button.disabled and not focused:
			focused = true
			button.grab_focus()


func _chief() -> void:
	var data := DUTY.record()
	var opts: Array[Dictionary] = [{"id": "hint", "label": DUTY.chief_hint(), "enabled": false}]
	opts.append({"id": "award", "label": "赏 · 首席弟子称号与阅历 100" if not data.chief_bonus_paid else "首席阅历已入账", "enabled": false})
	if not GameState.get_flag(DUTY.chief_flag("accepted")):
		opts.append({"id": "take_chief", "label": "接下考帖" if data.standing >= 60 else "师门声望 %d / 60" % data.standing, "enabled": data.standing >= 60})
	elif not GameState.get_flag(DUTY.chief_flag("claimed")):
		opts.append({"id": "claim_chief", "label": "呈报师门，受领首席", "enabled": bool(GameState.get_flag(DUTY.chief_flag("resolved")))})
	opts.append({"id": "home", "label": "返回课业簿"})
	_show("古峰 · 负伤同行" if GameState.player_faction == &"gufeng" else "茗雾 · 篓底藏针", opts)


func _bout_option(kind: String) -> Dictionary:
	var rank := DUELS.current_rank()
	var level := DUELS.level_for(rank, kind, GameState.player.level)
	var name_text := "挑战师兄" if kind == "senior" else ("掌门 · 三成功力" if kind == "master3" else "掌门 · 五成功力")
	if kind != "senior":
		level = CHALLENGE.HIDDEN_LEVEL
	var label := "%s　%s" % [name_text, CHALLENGE.level_text(level, true)]
	if kind != "senior":
		label += "　极难"
	return {"id": kind, "label": label, "color": CHALLENGE.difficulty_color(level, GameState.player.level)}


func _duels() -> void:
	var opts: Array[Dictionary] = []
	for kind: String in DUELS.KINDS:
		opts.append(_bout_option(kind))
	opts.append({"id": "ranks", "label": "查看称号与传功"})
	opts.append({"id": "home", "label": "返回课业簿"})
	_show("%s · 门内较艺" % DUTY.school()[0], opts)


func _invitation() -> void:
	var rank := DUELS.current_rank()
	var key := DUELS.stage_key(GameState.player_faction, rank)
	var rewards: Dictionary = GameState.sparring_records.get(key, {})
	var win := 0 if rewards.get("won", false) else 20 + 10 * rank
	var loss := 0 if rewards.get("won", false) or rewards.get("loss_reward_claimed", false) else 5 + 3 * rank
	var hint := "胜后晋为" + String(DUTY.RANKS[mini(3, rank + 1)])
	if rank == 3:
		hint = "首席弟子与同门拆招"
	elif rank == 2 and DUTY.has_chief_trial():
		hint = "达六十声望后完成首席考验，可受首席称号"
	if selected_bout != "senior":
		hint = "掌门指点 · 胜负不改师门身份"
	var details := _bout_option(selected_bout)
	var opts: Array[Dictionary] = [
		{"id": "hint", "label": hint, "enabled": false},
		{"id": "points", "label": "本身份剩余阅历　首胜 %d　首败 %d" % [win, loss], "enabled": false},
		{"id": "rules", "label": "三场共用首奖，复战仍可随时请教", "enabled": false},
		{"id": "fight", "label": "抱拳请教　·　" + String(details.label), "color": details.color},
		{"id": "duels", "label": "返回较艺簿"},
	]
	_show(DUELS.opponent_name(GameState.player_faction, selected_bout) + " · 点到为止", opts)
