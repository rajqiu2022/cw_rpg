extends Control

const UI_THEME := preload("res://scripts/ui/wuxia_theme.gd")
const ART := preload("res://scripts/ui/lacquer_ui.gd")
const ENDING_REEL := preload("res://scripts/ui/alliance_ending_reel.gd")
const ENDING_LAYER := 230 # Above global HUD/reward overlays, below loading (245).
const GOLD := Color("#eed39a")

@onready var title: Label = %Title
@onready var chapter_label: Label = %ChapterLabel
@onready var auto_save_label: Label = %AutoSaveLabel
@onready var main_stats_value: Label = %MainStatsValue
@onready var side_stats_value: Label = %SideStatsValue
@onready var next_stats_value: Label = %NextStatsValue
@onready var btn_explore: Button = %BtnExplore
@onready var btn_next_chapter: Button = %BtnNextChapter

var _chapter: int = 1
var _ending_reel: Control


func _ready() -> void:
	_apply_visual_style()
	_fill_summary()
	btn_explore.pressed.connect(_on_explore_pressed)
	btn_next_chapter.pressed.connect(_on_next_chapter_pressed)
	# Chapter completion always updates the single automatic save slot. Test and
	# screenshot harnesses opt out so they never touch the player's real save.
	if not get_tree().get_meta("skip_chapter_end_autosave", false):
		if not SaveManager.save_to_slot(0):
			auto_save_label.text = "自动保存失败"
			auto_save_label.add_theme_color_override("font_color", Color("#efac93"))
	else:
		auto_save_label.hide()
	_open_ending_reel()


func _open_ending_reel() -> void:
	if _chapter != 8 or not GameState.get_flag(&"chapter8_complete") or DisplayServer.get_name() == "headless":
		return
	var decision := String(InvestigationState.get_city_outcome(&"jianghu", &"alliance_seal", ""))
	var reel := ENDING_REEL.new()
	if not reel.prepare(decision, InvestigationState.epilogue_members()):
		reel.free()
		return
	_ending_reel = reel
	$Frame.hide()
	var canvas := CanvasLayer.new()
	canvas.layer = ENDING_LAYER
	add_child(canvas)
	reel.finished.connect(func() -> void:
		_ending_reel = null
		$Frame.show()
		canvas.queue_free()
	)
	canvas.add_child(reel)


func _apply_visual_style() -> void:
	ART.use_frame($Frame)
	ART.fit_mobile_modal($Frame, 0.90, 0.94, 1.35)
	UI_THEME.style_label(title, 30, ART.PALE_JADE, false)
	UI_THEME.style_label(chapter_label, 56, GOLD)
	UI_THEME.style_label(auto_save_label, 25, ART.PALE_JADE, false)
	for heading: Label in [%MainStatsTitle, %SideStatsTitle, %NextStatsTitle]:
		UI_THEME.style_label(heading, 27, ART.PALE_JADE, false)
	for value: Label in [main_stats_value, side_stats_value]:
		UI_THEME.style_label(value, 39, ART.IVORY)
	UI_THEME.style_label(next_stats_value, 38, GOLD)
	next_stats_value.add_theme_constant_override("line_spacing", 8)
	for button: Button in [btn_explore, btn_next_chapter]:
		ART.style_button(button)
		button.add_theme_font_size_override("font_size", 29)


func _fill_summary() -> void:
	var payload: Dictionary = SceneRouter.get_result_payload()
	_chapter = int(payload.get("chapter", GameState.current_chapter))
	var chapter_titles := {
		1: "第一章 · 云影初卷",
		2: "第二章 · 竹尾风波",
		3: "第三章 · 入派抉择",
		4: "第四章 · 洛阳奇遇",
		5: "第五章 · 古峰残雪",
		6: "第六章 · 归村问师",
		7: "第七章 · 两盟一局",
		8: "第八章 · 雾散之后",
	}
	chapter_label.text = chapter_titles.get(_chapter, "第 %d 章 · 阶段结算" % _chapter)

	var main_done: int = 0
	var side_done: int = 0
	for qid in QuestManager.states.keys():
		if not String(qid).begins_with("q_ch%d_" % _chapter):
			continue
		if QuestManager.get_status(qid) != QuestDef.Status.COMPLETED:
			continue
		var quest := QuestManager.load_def(qid)
		if quest == null:
			continue
		if quest.kind == QuestDef.Kind.MAIN:
			main_done += 1
		else:
			side_done += 1

	var next_entry := SceneRouter.get_chapter_entry(_chapter + 1)
	var platform := get_node_or_null("/root/PlatformBridge")
	var next_chapter_allowed := platform == null or bool(platform.call("is_chapter_allowed", _chapter + 1))
	btn_next_chapter.visible = next_chapter_allowed and String(next_entry) != "" and ResourceLoader.exists("res://data/scenes/%s.tres" % next_entry)
	btn_explore.text = "继续探索"
	btn_next_chapter.text = "进入第 %d 章" % (_chapter + 1)
	main_stats_value.text = "%d 项" % main_done
	side_stats_value.text = "%d 项" % side_done
	if btn_next_chapter.visible:
		next_stats_value.text = "第 %d 章已解锁" % (_chapter + 1)
	elif _chapter == 8 and GameState.get_flag(&"chapter8_complete"):
		next_stats_value.text = "主线已完结\n可继续自由探索"
		var life := String(InvestigationState.get_city_outcome(&"jianghu", &"life_path", ""))
		if InvestigationState.LIFE_PATHS.has(life):
			%NextStatsTitle.text = "江湖归宿"
			var members := InvestigationState.epilogue_members()
			next_stats_value.text = InvestigationState.LIFE_PATHS[life]
			if members.size() >= 2:
				next_stats_value.add_theme_font_size_override("font_size", 32)
				var roster := InvestigationState.epilogue_names(members)
				if members.size() == 4:
					next_stats_value.add_theme_font_size_override("font_size", 29)
					next_stats_value.add_theme_constant_override("line_spacing", 4)
					roster = InvestigationState.epilogue_names(members.slice(0, 2)) + "\n" + InvestigationState.epilogue_names(members.slice(2))
				var together: Array[String] = ["三人相守", "四人相守", "五人相守"]
				next_stats_value.text += "\n%s\n%s" % [roster, together[members.size() - 2]]
			elif members.size() == 1:
				next_stats_value.text += "\n与%s相守" % InvestigationState.HEROINES[members[0]]
			elif life != "alliance_leader":
				next_stats_value.text += "\n独行江湖"
	elif not next_chapter_allowed:
		next_stats_value.text = "试玩内容已完成\n可继续自由探索"
	else:
		next_stats_value.text = "后续章节\n尚未开放"
	var unlocked_chapter := _chapter + 1 if btn_next_chapter.visible else _chapter
	# The router advances on completion. Cap that provisional value before autosaving.
	var last_chapter := int(SceneRouter.CHAPTER_ENTRIES.keys().max())
	GameState.current_chapter = clampi(maxi(GameState.current_chapter, unlocked_chapter), 1, last_chapter)


func _on_explore_pressed() -> void:
	SceneRouter.resume_current_field()


func _on_next_chapter_pressed() -> void:
	SceneRouter.go_chapter(_chapter + 1)


func _input(event: InputEvent) -> void:
	if is_instance_valid(_ending_reel):
		if _ending_reel.consume_input(event):
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		_on_explore_pressed()
