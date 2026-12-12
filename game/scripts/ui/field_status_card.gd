extends Control

const COUNTER := preload("res://scripts/ui/field_status_counter.gd")
const LACQUER := preload("res://scripts/ui/lacquer_ui.gd")
const BUST := preload("res://art/characters/protagonist_bust.tres")
const SIZE := Vector2(466, 194)
const BAR_WIDTH := 152.0
const FACTIONS := {"huashan":"华山派", "wudang":"武当派", "lingyue":"凌月派", "gufeng":"古月峰", "mingwu":"茗雾山庄"}


static func make_bar_gradient(kind: String) -> GradientTexture2D:
	var pigment := Gradient.new()
	pigment.offsets = PackedFloat32Array([0.0, 0.20, 0.48, 1.0])
	match kind:
		"hp":
			pigment.colors = PackedColorArray([Color("#ffca9a"), Color("#e88965"), Color("#b85243"), Color("#7e322c")])
		"mp":
			pigment.colors = PackedColorArray([Color("#c1e9cc"), Color("#70b9aa"), Color("#38877f"), Color("#205750")])
		_:
			pigment.colors = PackedColorArray([Color("#fff0b3"), Color("#e8be5a"), Color("#b88930"), Color("#78551b")])
	var strip := GradientTexture2D.new()
	strip.width = 2
	strip.height = 16
	strip.fill_to = Vector2.DOWN
	strip.gradient = pigment
	return strip


static func install(hud: FieldPrimaryHud) -> void:
	var panel := hud.get_node("PlayerInfoPanel") as Control
	if panel.has_node("StatusCard"):
		return
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var safe := PlatformBridge.get_safe_margins() if PlatformBridge != null else Vector4.ZERO
	panel.position = Vector2(14.0 + safe.x, 14.0 + safe.y) - hud.position
	panel.size = SIZE
	panel.modulate = Color.WHITE
	for legacy in ["Portrait","PanelArt","HpBg","MpBg","GoldLabel"]:
		panel.get_node(legacy).hide()
	var backing := new()
	backing.name = "StatusCard"
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backing.size = SIZE
	panel.add_child(backing)
	panel.move_child(backing,0)
	backing.layout(hud, panel)
	# 状态卡因新增经验条略高 22px，同步下移左侧任务追踪框避免重叠
	hud._base_quest_pos.y += 22.0
	if is_instance_valid(hud._quest_panel):
		hud._quest_panel.position.y += 22.0

func layout(hud: FieldPrimaryHud, panel: Control) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	style_label(panel.get_node("NameLabel"), Rect2(138,8,179,40), 31, Color("#ffe9ae"))
	style_label(panel.get_node("LevelLabel"), Rect2(338,15,46,28), 23, Color("#ffe6ad"), HORIZONTAL_ALIGNMENT_RIGHT)
	caption(panel,"级", Rect2(390,15,31,28), 18, Color("#e1cca6"))
	var faction := panel.get_node("menpai") as Label
	style_label(faction,Rect2(8,144,109,30),18,Color("#f2e7cc"),HORIZONTAL_ALIGNMENT_CENTER)
	var coins := COUNTER.new()
	coins.name = "GoldCounter"
	add_child(coins)
	coins.configure(true,Rect2(135,144,193,30))
	var renown := COUNTER.new()
	renown.name = "ReputationCounter"
	add_child(renown)
	renown.configure(false,Rect2(340,144,105,30))
	GameState.gold_changed.connect(coins.set_amount)
	var refresh_identity := func() -> void:
		coins.set_amount(GameState.gold)
		renown.set_amount(GameState.reputation)
		faction.text = FACTIONS.get(String(GameState.player_faction), "无门派")
	GameState.player_changed.connect(refresh_identity)
	tree_exiting.connect(func() -> void: GameState.player_changed.disconnect(refresh_identity), CONNECT_ONE_SHOT)
	refresh_identity.call()
	# 若面板尚无经验条节点，按与气血/内力完全一致的结构动态创建
	if panel.get_node_or_null("ExpClip") == null:
		var exp_clip := Control.new()
		exp_clip.name = "ExpClip"
		exp_clip.clip_contents = true
		exp_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(exp_clip)
		var exp_fill := TextureRect.new()
		exp_fill.name = "ExpFill"
		exp_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		exp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		exp_clip.add_child(exp_fill)
	if panel.get_node_or_null("ExpText") == null:
		var exp_text := Label.new()
		exp_text.name = "ExpText"
		panel.add_child(exp_text)
	for spec in [["Hp","气血",54,Color("#edd1ad"),"hp"],["Mp","内力",82,Color("#badccf"),"mp"],["Exp","经验",110,Color("#efd797"),"exp"]]:
		var key: String = spec[0]
		var y: int = spec[2]
		caption(panel,spec[1],Rect2(136,y,48,24),17,spec[3])
		var clip := panel.get_node(key+"Clip") as Control
		clip.position = Vector2(186,y+7)
		var fill := clip.get_child(0) as TextureRect
		fill.position = Vector2.ZERO
		fill.texture = make_bar_gradient(spec[4])
		fill.stretch_mode = TextureRect.STRETCH_SCALE
		fill.size = Vector2(BAR_WIDTH,11)
		clip.size = fill.size
		style_label(panel.get_node(key+"Text"),Rect2(342,y-2,103,26),16,Color("#edf1df"),HORIZONTAL_ALIGNMENT_RIGHT)
	hud._hp_bar_width = BAR_WIDTH
	hud._mp_bar_width = BAR_WIDTH
	hud._exp_bar_width = BAR_WIDTH
	hud.set_player_stats(GameState.player, GameState.gold)

func caption(panel: Control, value: String, box: Rect2, pixels: int, tint: Color) -> void:
	var label := Label.new()
	label.text = value
	panel.add_child(label)
	style_label(label,box,pixels,tint)

func style_label(label: Label, box: Rect2, pixels: int, tint: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = box.position
	label.size = box.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",tint)
	label.add_theme_color_override("font_shadow_color",Color("#081313"))

# Nine-slice the actual lacquer and cast corners at HUD scale.
var frame := StyleBoxTexture.new()
var nameplate := LACQUER.control_texture(LACQUER.Shape.ACTION)

func _ready() -> void:
	frame.texture = LACQUER.frame_texture()
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		frame.set_texture_margin(side, 138)

func _draw() -> void:
	draw_set_transform(Vector2(21,2),0,Vector2.ONE*0.24)
	draw_style_box(frame, Rect2(Vector2.ZERO,Vector2(443,185)/0.24))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	draw_texture_rect(nameplate, Rect2(327,10,109,38),false)
	draw_line(Vector2(135,50),Vector2(439,50),Color("#887657"),1.2)
	draw_line(Vector2(135,138),Vector2(439,138),Color("#756b51"),1.2)
	for y in [61,89,117]:
		draw_rect(Rect2(184,y-2,BAR_WIDTH+4,15),Color("#080f13"))
		draw_rect(Rect2(184,y-2,BAR_WIDTH+4,15),Color("#a58b59"),false,1)
		draw_rect(Rect2(186,y,BAR_WIDTH,11),Color("#202c30"))
	var center := Vector2(63,80)
	draw_circle(center+Vector2(1,3),59,Color("#10161be8"),true,-1,true)
	draw_circle(center,59,Color("#6c5034"),true,-1,true)
	draw_circle(center,56,Color("#c9ab75"),true,-1,true)
	draw_circle(center,54,Color("#344a48"),true,-1,true)
	draw_circle(center,51,Color("#c9b484"),true,-1,true)
	draw_circle(center,49,Color("#152a32"),true,-1,true)
	var crop: Rect2 = BUST.get_meta("face_region")
	crop.position += BUST.region.position
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 64:
		var dir := Vector2.from_angle(i*TAU/64)
		points.append(center + dir*48)
		uvs.append((crop.position+(dir+Vector2.ONE)*0.5*crop.size)/BUST.atlas.get_size())
	draw_polygon(points,PackedColorArray([Color.WHITE]),uvs,BUST.atlas)
	for i in 4:
		var start := PI * (0.25 + i * 0.5)
		draw_arc(center,57.6,start+0.035,start+0.45*PI,36,Color("#e3c992"),1.4,true)
		var radial := Vector2.from_angle(start)
		draw_line(center + radial*52,center + radial*58,Color("#e5d1a0"),2,true)
	draw_texture_rect(nameplate,Rect2(2,139,122,40),false)
