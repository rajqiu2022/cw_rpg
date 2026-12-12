class_name WorldMapPanel
extends Control

signal closed

const CATALOG := preload("res://scripts/world/world_atlas_catalog.gd")
const ART := preload("res://scripts/ui/lacquer_ui.gd")
const STRONGHOLDS := preload("res://scripts/world/world_strongholds.gd")
const CHOICE_MENU_SCENE := preload("res://scenes/ui/formal_choice_menu.tscn")
const BOUNTY_CITIES := [
	{"id": &"luoyang", "label": "洛阳府缉捕榜（一阶～四阶 · 4～22级）"},
	{"id": &"bianzhou", "label": "汴州府缉捕榜（一阶～三阶 · 2～18级）"},
	{"id": &"xiangzhou", "label": "襄州城缉捕榜（一阶～四阶 · 6～23级）"},
	{"id": &"jinling", "label": "金陵府缉捕榜（二阶～四阶 · 9～24级）"},
	{"id": &"qinghe", "label": "清河镇缉捕榜（一阶 · 5～8级）"},
	{"id": &"redrock", "label": "赤岩镇缉捕榜（一阶 · 4～7级）"},
]

@onready var map_rect: Control = %MapRect
@onready var close_btn: TextureButton = %CloseBtn
@onready var _atlas: Control = %UnifiedTravelChart
@onready var _scope: Label = $Frame/ChartMount/Scope
@onready var _tab: Button = %EastAtlasTab
@onready var _status: Label = %AtlasStatus
var _world_id: StringName
var _bounty_btn: Button
var _stronghold_btn: Button
var _overlay_menu: FormalChoiceMenu
var _overlay_mode: String = ""


func _ready() -> void:
	hide()
	ART.use_frame($Frame/ChartMount)
	ART.style_texture_button(close_btn, ART.Shape.CLOSE)
	close_btn.tooltip_text = "关闭" if PlatformBridge.is_mobile_runtime() else "关闭（Esc / M）"
	close_btn.pressed.connect(close)
	ART.style_button(_tab)
	_tab.pressed.connect(_switch_scope)
	_install_world_activity_buttons()
	if PlatformBridge.is_mobile_runtime():
		var frame := get_node_or_null("Frame") as Control
		if frame != null:
			frame.anchor_left = 0.02
			frame.anchor_top = 0.02
			frame.anchor_right = 0.98
			frame.anchor_bottom = 0.98
	set_process(false)


func _install_world_activity_buttons() -> void:
	var host := $Frame/ChartMount as Control
	if host == null:
		return
	var bar := HBoxContainer.new()
	bar.name = "WorldActivitiesBar"
	bar.add_theme_constant_override("separation", 12)
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.anchor_left = 1.0
	bar.anchor_top = 1.0
	bar.anchor_right = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = -520.0
	bar.offset_top = -95.0
	bar.offset_right = -64.0
	bar.offset_bottom = -45.0
	host.add_child(bar)

	_bounty_btn = Button.new()
	_bounty_btn.name = "BountyDirectoryBtn"
	_bounty_btn.text = "州府通缉榜"
	_bounty_btn.custom_minimum_size = Vector2(180, 44)
	_bounty_btn.add_theme_font_size_override("font_size", 19)
	ART.style_button(_bounty_btn, ART.Shape.ACTION)
	_bounty_btn.pressed.connect(_open_bounty_directory)
	bar.add_child(_bounty_btn)

	_stronghold_btn = Button.new()
	_stronghold_btn.name = "StrongholdDirectoryBtn"
	_stronghold_btn.text = "恶名山寨"
	_stronghold_btn.custom_minimum_size = Vector2(210, 44)
	_stronghold_btn.add_theme_font_size_override("font_size", 19)
	ART.style_button(_stronghold_btn, ART.Shape.ACTION)
	_stronghold_btn.pressed.connect(_open_stronghold_directory)
	bar.add_child(_stronghold_btn)

	_overlay_menu = CHOICE_MENU_SCENE.instantiate() as FormalChoiceMenu
	_overlay_menu.name = "WorldActivityMenu"
	add_child(_overlay_menu)
	var p := _overlay_menu.get_node_or_null("PanelArt") as Control
	if p != null:
		p.offset_left = -460.0
		p.offset_right = 460.0
		p.offset_top = -310.0
		p.offset_bottom = 310.0
	_overlay_menu.item_selected.connect(_on_activity_selected)


func _refresh_activity_buttons() -> void:
	if is_instance_valid(_stronghold_btn):
		var unlocked := STRONGHOLDS.is_unlocked()
		var cleared := STRONGHOLDS.cleared_count()
		_stronghold_btn.text = ("恶名山寨 (%d/%d)" % [cleared, STRONGHOLDS.STRONGHOLDS.size()]) if unlocked else "恶名山寨（三章开放）"
		_stronghold_btn.modulate = Color.WHITE if unlocked else Color(0.70, 0.74, 0.78, 0.85)


func _open_bounty_directory() -> void:
	_overlay_mode = "bounty"
	var opts: Array[Dictionary] = []
	for row: Dictionary in BOUNTY_CITIES:
		var cid: StringName = row.id
		var count := BountyManager.get_board_entries(cid).size()
		opts.append({"id": cid, "label": "%s  ·  %d 案" % [row.label, count]})
	opts.append({"id": &"_close", "label": "返回舆图"})
	_overlay_menu.show_choices("天下州府缉捕榜（择城查榜揭单）", opts)


func _open_stronghold_directory() -> void:
	if not STRONGHOLDS.is_unlocked():
		EventBus.toast_requested.emit("官军尚不敢入恶名山寨，请先于第三章择定门派或散修之路后再前往清剿！")
		return
	_overlay_mode = "stronghold"
	var opts: Array[Dictionary] = []
	for row: Dictionary in STRONGHOLDS.STRONGHOLDS:
		var sid: String = String(row.id)
		var done := STRONGHOLDS.is_cleared(sid)
		var badge := "【已平定 · 可再战】" if done else "【凶险未平】"
		opts.append({
			"id": StringName(sid),
			"label": "%s %s（%s · %s）— %s" % [badge, row.name, row.level_text, row.region, row.unlock_label],
		})
	opts.append({"id": &"_close", "label": "返回舆图"})
	_overlay_menu.show_choices("大世界恶名山寨 · 锄强扶弱（已平定 %d/%d）" % [STRONGHOLDS.cleared_count(), STRONGHOLDS.STRONGHOLDS.size()], opts)


func _on_activity_selected(id: StringName) -> void:
	if id == &"_close":
		return
	if _overlay_mode == "bounty":
		close()
		SceneRouter.go_bounty_board(id)
	elif _overlay_mode == "stronghold":
		close()
		STRONGHOLDS.start_assault(String(id))


func open() -> void:
	_world_id = SceneRouter.get_active_world_map_scene()
	CATALOG.request_preview(_world_id)
	_atlas.call("configure_overview", _world_id)
	_atlas.set("west_only", not bool(_atlas.get("can_unify")))
	_refresh_preview()
	_refresh_scope()
	_refresh_activity_buttons()
	show()
	move_to_front()
	close_btn.grab_focus()


func close() -> void:
	set_process(false)
	hide()
	closed.emit()


func _process(_delta: float) -> void:
	_refresh_preview()


func _refresh_preview() -> void:
	var preview := CATALOG.preview(_world_id)
	_atlas.set("west_preview", preview)
	_atlas.queue_redraw()
	var waiting := preview == null and CATALOG.preview_pending(_world_id)
	_status.visible = preview == null
	_status.text = "舆图载入中……" if waiting else "暂无法载入舆图"
	set_process(waiting)


func _switch_scope() -> void:
	_atlas.set("west_only", not bool(_atlas.get("west_only")))
	_refresh_scope()
	_atlas.queue_redraw()


func _refresh_scope() -> void:
	var west_only := bool(_atlas.get("west_only"))
	_tab.visible = bool(_atlas.get("can_unify"))
	_tab.text = "查看东西总览" if west_only else "查看中原详图"
	_scope.text = "中原详图" if west_only else "中原  ·  外海  ·  东大陆"


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_M)):
		get_viewport().set_input_as_handled()
		close()
