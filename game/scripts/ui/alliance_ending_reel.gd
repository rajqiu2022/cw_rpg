extends Control

signal finished

const UI_THEME := preload("res://scripts/ui/wuxia_theme.gd")
const ART := preload("res://scripts/ui/lacquer_ui.gd")
const ART_ROOT := "res://art/cinematics/alliance_endings_20261127/"
const ROSTER_ART_ROOT := "res://art/cinematics/alliance_rosters_20261128/"
const TOGETHER_ART_ROOT := "res://art/cinematics/alliance_together_20261128/"
const HOLD_SECONDS := 6.0
const POSTSCRIPT_SECONDS := 4.5
const DISSOLVE_SECONDS := 0.65
const DECKS := {
	"accept": {
		"title": "武林盟主",
		"cards": [
			["leader_01.png", "冷孤云接下盟印。自此召集各派，却不能替各派独断。"],
			["leader_02.png", "证词由各方共存。即便查到执印人，也须当众摊开原卷。"],
		],
	},
	"decline": {
		"title": "江湖游侠",
		"cards": [
			["wanderer_01.png", "冷孤云把盟印留在祭台，只带走一柄剑、一壶酒。"],
			["wanderer_02.png", "山水尚长。若还有人无处递状，江湖路上，自可来寻他。"],
		],
	},
}
const ROSTER_BITS := {"shen_qinghe": 1, "yuewuheng": 2, "zhao_siying": 4, "qi_yunsheng": 8}
const ROSTER_CARDS := {
	1: ["01_qinghe.png", "清晨试药", "青禾叫他猜碗里哪味最苦。冷孤云还没喝，自己倒先笑出了声。"],
	2: ["02_yue.png", "竹窗听雨", "无姮说这阵雨听着像竹叶落在剑鞘上。冷孤云没接话，陪她又听了一会儿。"],
	4: ["03_zhao.png", "灯下对卷", "思颖指出卷里的渡口，冷孤云低头对照舆图。夜已深了，桌上还有两碗热汤。"],
	8: ["04_yunsheng.png", "驿楼望远", "云笙拿着信登上驿楼。等山那头亮起来，两人再决定往哪边走。"],
	3: ["05_qinghe_yue.png", "溪桥晒药", "青禾拣药，无姮拉住布角，冷孤云蹲在另一头。风一来，三人便各腾出一只手。"],
	5: ["06_qinghe_zhao.png", "树下支棚", "青禾理药，思颖收好卷页。冷孤云扶住屏风，等她们喊一声，才敢松手。"],
	9: ["07_qinghe_yunsheng.png", "渡边解缆", "夕照正好。冷孤云收缆，青禾说起沿路的药草，云笙还想在渡口多站一会儿。"],
	6: ["08_yue_zhao.png", "雨歇灯关", "思颖借灯读信，无姮在檐下等雨停。冷孤云把灯提近，三人一时都不急着赶路。"],
	10: ["09_yue_yunsheng.png", "松台听弦", "云笙在松下拨弦，无姮听得入神。冷孤云索性把酒收起来，只留山风和琴声。"],
	12: ["10_zhao_yunsheng.png", "廊灯封卷", "思颖核完最后一页，云笙合上木匣。冷孤云提灯相候，今晚的旧案就到这里。"],
	7: ["11_qinghe_yue_zhao.png", "四人相守", "青禾带药，无姮护路，思颖验卷。清早过桥，四人又一同出发。"],
	11: ["12_qinghe_yue_yunsheng.png", "梅亭分茶", "青禾提壶，无姮捧盏，云笙收起信。冷孤云说只坐片刻，茶已经续到第三盏。"],
	13: ["13_qinghe_zhao_yunsheng.png", "榆院收信", "青禾捡去药里的枯叶，思颖合上卷册，云笙读着新信。冷孤云进院时，灯正亮着。"],
	14: ["14_yue_zhao_yunsheng.png", "风过城楼", "城楼起风。思颖收拢信纸，无姮和云笙望着城外；他们还没说好明早往哪里去。"],
	15: ["15_all_four.png", "五盏茶", "早归的人烧水，晚归的人讲一路见闻。榆树下，五只茶盏各有各的位置。"],
}
const ALL_FOUR := 15
const ORIGINAL_TRIO := 7
const FOOTER_HEIGHT := 145

var _cards: Array[Dictionary] = []
var _title := ""
var _index := 0
var _elapsed := 0.0
var _closed := false
var _back: TextureRect
var _front: TextureRect
var _heading: Label
var _caption: Label
var _next: Button
var _fade: Tween


func prepare(decision: String, members: Array = []) -> bool:
	var deck: Dictionary = DECKS.get(decision, {})
	if deck.is_empty():
		return false
	_title = deck.title
	_cards.clear()
	if GameState.player_faction == &"mingwu":
		if bool(GameState.get_flag(&"mingwu_special_ending_clear", false)) or bool(GameState.get_flag(&"master_xing_saved", false)):
			_title = "清雾守道 · 茗雾特殊终局"
			var mw_clear_1 := _load_card(ART_ROOT, ["leader_01.png", "暗度陈仓终见天光！封砚秋率茗雾正义弟子倒戈开阵，里应外合当众掀翻苏雾笙伪善面具。"])
			var mw_clear_2 := _load_card(ART_ROOT, ["wanderer_01.png", "林西小院灯火犹明。刑樊天幸免于难，师徒对酌旧茶，笑谈十五年沉冤终雪。"])
			if not mw_clear_1.is_empty():
				mw_clear_1["title"] = "清雾守道 · 掀翻山庄"
				_cards.append(mw_clear_1)
			if not mw_clear_2.is_empty():
				mw_clear_2["title"] = "师徒重逢 · 刑樊天幸存"
				_cards.append(mw_clear_2)
		elif bool(GameState.get_flag(&"mingwu_tragic_ending_late", false)) or bool(GameState.get_flag(&"master_xing_fallen", false)):
			_title = "雾尽残灯 · 遗恨千秋"
			var mw_tragic_1 := _load_card(ART_ROOT, ["leader_02.png", "苏雾笙虽终伏诛，然此前数道离间暗令已令各大正派死伤枕藉，江湖元气大伤。"])
			var mw_tragic_2 := _load_card(ART_ROOT, ["wanderer_02.png", "林西旧坟新土未干。冷孤云长跪刑樊天碑前，誓以余生偿还迟来的觉悟。"])
			if not mw_tragic_1.is_empty():
				mw_tragic_1["title"] = "雾尽残灯 · 醒悟太迟"
				_cards.append(mw_tragic_1)
			if not mw_tragic_2.is_empty():
				mw_tragic_2["title"] = "林西残碑 · 刑樊天殉道"
				_cards.append(mw_tragic_2)
	var opening := _load_card(ART_ROOT, deck.cards[0])
	var closing := _load_card(ART_ROOT, deck.cards[1])
	if opening.is_empty() or closing.is_empty():
		return false
	_cards.append(opening)
	var mask := 0
	for who: String in members:
		mask |= int(ROSTER_BITS.get(who, 0))
	if mask != ORIGINAL_TRIO:
		_cards.append(closing)
	if not ROSTER_CARDS.has(mask):
		return true
	var art: Array = ROSTER_CARDS[mask]
	var portrait := _load_card(ROSTER_ART_ROOT, [art[0], art[2]])
	if portrait.is_empty():
		if mask == ORIGINAL_TRIO:
			_cards.append(closing)
		return true
	portrait["title"] = art[1]
	_cards.append(portrait)
	if mask == ORIGINAL_TRIO:
		# Keep the previously shipped home and ear-pinch scenes for this trio.
		var home := _load_card(TOGETHER_ART_ROOT, ["four_home.png", "药囊、剑和卷宗都有地方放。林西的灯下，四只茶盏日日都在。"])
		if not home.is_empty():
			home["title"] = "四人相守"
			_cards.append(home)
		_append_postscript(TOGETHER_ART_ROOT, "four_postscript.png", "林西小记",
			"青禾：“不是说今天只喝茶？”　孤云：“我就帮葫芦挪个地方。”")
	elif mask == ALL_FOUR:
		_append_postscript(ROSTER_ART_ROOT, "16_laundry_bonus.png", "林西小记 · 溪边洗衣",
			"毽子又飞高了，纸鸢也飞起来了。冷孤云低头看了看木盆：还有最后一件。")
	return true


func _append_postscript(directory: String, filename: String, title: String, caption: String) -> void:
	var card := _load_card(directory, [filename, caption])
	if not card.is_empty():
		card["title"] = title
		card["seconds"] = POSTSCRIPT_SECONDS
		_cards.append(card)


func _load_card(directory: String, card: Array) -> Dictionary:
	if card.is_empty():
		return {}
	var path := directory + String(card[0])
	if not ResourceLoader.exists(path, "Texture2D"):
		return {}
	var texture := load(path) as Texture2D
	return {"texture": texture, "caption": card[1]} if texture != null else {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var matte := ColorRect.new()
	matte.color = Color("#0a1115")
	_add_full(matte)
	_back = _make_photo()
	_front = _make_photo()

	_heading = Label.new()
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI_THEME.style_label(_heading, 30, Color("#eed39a"), false)
	_add_footer(_heading, -139, -98, 56)

	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI_THEME.style_label(_caption, 22, ART.IVORY, false)
	_add_footer(_caption, -98, -51, 56)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 18)
	_add_footer(actions, -47, -9, 40)
	var is_mobile := PlatformBridge.is_mobile_runtime()
	_next = _new_action("下一幕" if is_mobile else "下一幕 · 空格", actions)
	_next.pressed.connect(_advance)
	var skip := _new_action("跳过" if is_mobile else "跳过 · Esc", actions)
	skip.pressed.connect(_show_summary)
	_show_card()


func _make_photo() -> TextureRect:
	var photo := TextureRect.new()
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# Keep the entire original image, including feet near the lower edge.
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_add_full(photo)
	photo.offset_bottom = -FOOTER_HEIGHT
	return photo


func _add_full(child: Control) -> void:
	add_child(child)
	child.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _add_footer(child: Control, top: float, bottom: float, margin: float) -> void:
	add_child(child)
	child.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	child.offset_left = margin
	child.offset_right = -margin
	child.offset_top = top
	child.offset_bottom = bottom
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _new_action(text: String, actions: HBoxContainer) -> Button:
	var button := Button.new()
	button.text = text
	button.flat = true
	button.custom_minimum_size = Vector2(148, 38)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI_THEME.style_button(button, 18)
	actions.add_child(button)
	return button


func _loading() -> bool:
	var loader := get_node_or_null("/root/LoadingManager")
	return loader != null and bool(loader.get("_transition_active"))


func _process(delta: float) -> void:
	if _closed or _loading():
		return
	_elapsed += delta
	if _elapsed >= float(_cards[_index].get("seconds", HOLD_SECONDS)):
		_advance()


func consume_input(event: InputEvent) -> bool:
	var dismiss := event.is_action_pressed("ui_cancel")
	var next: bool = event.is_action_pressed("ui_confirm") or (event is InputEventKey and event.pressed and event.keycode == KEY_RIGHT)
	if not dismiss and not next:
		return false
	if not (_closed or _loading() or event.is_echo()):
		if dismiss:
			_show_summary()
		else:
			_advance()
	return true


func _show_card() -> void:
	var card := _cards[_index]
	_heading.text = String(card.get("title", _title))
	_caption.text = String(card.caption) + "   %d / %d" % [_index + 1, _cards.size()]
	var is_mobile := PlatformBridge.is_mobile_runtime()
	_next.text = ("下一幕" if _index + 1 < _cards.size() else "结算") if is_mobile else ("下一幕 · 空格" if _index + 1 < _cards.size() else "结算 · 空格")
	if _front.texture == null:
		_front.texture = card.texture
		return
	if _fade != null:
		_fade.kill()
	_back.texture = _front.texture
	_front.texture = card.texture
	_front.modulate.a = 0.0
	_fade = create_tween()
	_fade.tween_property(_front, "modulate:a", 1.0, DISSOLVE_SECONDS)


func _advance() -> void:
	if _closed or _loading():
		return
	if _index + 1 >= _cards.size():
		_show_summary()
		return
	_index += 1
	_elapsed = 0.0
	_show_card()


func _show_summary() -> void:
	if _closed or _loading():
		return
	_closed = true
	hide()
	finished.emit()
	queue_free()
