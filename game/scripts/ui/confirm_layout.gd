extends RefCounted

const CHALLENGE := preload("res://scripts/domain/challenge_opponent.gd")
const ART := preload("res://scripts/ui/lacquer_ui.gd")

const BUTTON_PAINTINGS := {
	"取消": preload("res://art/ui/button/confirm/cancel.png"),
	"确认使用": preload("res://art/ui/button/confirm/use.png"),
	"暂不": preload("res://art/ui/button/confirm/decline.png"),
	"开始切磋": preload("res://art/ui/button/confirm/spar.png"),
	"再想想": preload("res://art/ui/button/confirm/reconsider.png"),
	"确认制作": preload("res://art/ui/button/confirm/craft.png"),
	"确认丢弃": preload("res://art/ui/button/confirm/discard.png"),
	"确认升级": preload("res://art/ui/button/confirm/upgrade.png"),
	"确认覆盖": preload("res://art/ui/button/confirm/overwrite.png"),
	"确认读取": preload("res://art/ui/button/confirm/read.png"),
	"暂避": preload("res://art/ui/button/confirm/evade.png"),
	"交战": preload("res://art/ui/button/confirm/engage.png"),
	"先离开": preload("res://art/ui/button/confirm/leave.png"),
	"取出": preload("res://art/ui/button/confirm/take.png"),
	"继续战斗": preload("res://art/ui/button/confirm/fight.png"),
	"确认撤离": preload("res://art/ui/button/confirm/retreat.png"),
	"记下": preload("res://art/ui/button/confirm/note.png"),
	"确定": preload("res://art/ui/button/confirm/ok.png"),
	"确认": preload("res://art/ui/button/confirm/confirm.png"),
	"返回": preload("res://art/ui/button/confirm/back.png"),
}

static func install(dialog: FormalConfirmDialog) -> void:
	var frame := dialog._panel_art
	ART.use_frame(frame)
	dialog.get_node("Dim").color = Color(0.02, 0.045, 0.05, 0.53)
	var save_preview := TextureRect.new()
	save_preview.name = "ConfirmSavePreview"
	save_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	save_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	save_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	save_preview.position = Vector2(431, 97)
	save_preview.size = Vector2(347, 196)
	save_preview.hide()
	frame.add_child(save_preview)
	dialog._title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	dialog._title.position = Vector2(42, 27)
	dialog._title.add_theme_color_override("font_color", Color("#eed8a1"))
	dialog._title.add_theme_font_size_override("font_size", 26)
	dialog._message.position = Vector2(42, 86)
	dialog._message.size = Vector2(576, 139)
	dialog._message.scroll_active = true
	for button in [dialog._confirm_button, dialog._cancel_button]:
		install_choice(button)
		button.focus_mode = Control.FOCUS_ALL
		button.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
		button.add_theme_font_size_override("font_size", 19)
	var rewards := HBoxContainer.new()
	rewards.position = Vector2(42, 83)
	rewards.size = Vector2(576, 71)
	rewards.add_theme_constant_override("separation", 14)
	frame.add_child(rewards)
	for caption in ["首次胜利", "首次落败"]:
		var card := Panel.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", ART.surface())
		rewards.add_child(card)
		var label := Label.new()
		label.text = caption
		label.position = Vector2(16, 9)
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_color", Color("#b9c7bc"))
		card.add_child(label)
		var value := Label.new()
		value.name = "Value"
		value.position = Vector2(16, 29)
		value.add_theme_font_size_override("font_size", 22)
		value.add_theme_color_override("font_color", Color("#efd39a") if caption == "首次胜利" else Color("#cfdfdb"))
		card.add_child(value)
	var field: Node = dialog.get_parent()
	while field and not field.has_method("_show_sparring_confirmation"):
		field = field.get_parent()
	var refresh := func() -> void:
		if not dialog.visible:
			return
		var spar: bool = is_instance_valid(field) and field.get("_sparring_confirm_dialog") == dialog
		var save_slot := dialog._save_slot_confirmation
		var half_size := Vector2(414, 195) if save_slot else Vector2(330, 158)
		frame.offset_left = -half_size.x
		frame.offset_top = -half_size.y
		frame.offset_right = half_size.x
		frame.offset_bottom = half_size.y
		frame.size = half_size * 2.0
		ART.fit_mobile_modal(frame, 0.84, 0.90, 2.25)
		save_preview.texture = dialog._save_slot_preview if save_slot else null
		save_preview.visible = save_preview.texture != null
		dialog._title.add_theme_font_size_override("font_size", 31 if save_slot else 26)
		dialog._message.add_theme_font_size_override("normal_font_size", 23 if save_slot else 18)
		rewards.visible = spar
		dialog._message.position = Vector2(46, 94) if save_slot else Vector2(42, 165 if spar else 81)
		dialog._message.size = Vector2(364 if save_preview.visible else 736, 215) if save_slot else Vector2(576, 69 if spar else 143)
		_paint_choice(dialog._confirm_button)
		_paint_choice(dialog._cancel_button)
		dialog._confirm_button.position = Vector2(596, 315) if save_slot else Vector2(441 if dialog._cancel_button.visible else 240, 239)
		dialog._cancel_button.position = Vector2(395, 315) if save_slot else Vector2(240, 239)
		if spar:
			var parts := String(field.get("_pending_sparring_action")).split(":")
			if parts.size() < 6:
				return
			var level := CHALLENGE.enemy_level(parts[2], true)
			if level == CHALLENGE.HIDDEN_LEVEL:
				CHALLENGE.use_skull_font(dialog._message, &"normal_font")
			var record: Dictionary = GameState.sparring_records.get(parts[1], {})
			var won := bool(record.get("won", false))
			var lost := bool(record.get("loss_reward_claimed", false))
			rewards.get_child(0).get_node("Value").text = "已领取" if won else "%s  阅历" % parts[4]
			rewards.get_child(1).get_node("Value").text = "已领取" if lost else ("已结算" if won else "%s  阅历" % parts[5])
			var note := "复战仅供试招，无阅历、经验、金钱或掉落。" if won else "首败阅历限领一次，之后仍可领取首胜奖励。"
			dialog._message.text = "[font_size=15]对手 [color=#%s]%s[/color]　·　%s[/font_size]\n[color=#c5d7ce]点到为止，战后恢复至切磋前的气血与内力。[/color]" % [CHALLENGE.difficulty_color(level, GameState.player.level).to_html(false), CHALLENGE.level_text(level, true), note]
	dialog.visibility_changed.connect(refresh)
	refresh.call()

static func install_choice(button: Button) -> void:
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# A visible modal can be reused for a new notice or operation.
	button.draw.connect(_paint_choice.bind(button))
	button.resized.connect(_paint_choice.bind(button))
	_paint_choice(button)

static func _paint_choice(button: Button) -> void:
	var caption := button.text
	var locale := TranslationServer.get_locale()
	if button.get_meta(&"painted_caption", "") == caption and button.get_meta(&"painted_size", Vector2.ZERO) == button.size and button.get_meta(&"painted_locale", "") == locale:
		return
	var use_painted := locale.begins_with("zh")
	var painting: Texture2D = BUTTON_PAINTINGS.get(caption) as Texture2D if use_painted else null
	button.set_meta(&"painted_caption", caption)
	button.set_meta(&"painted_size", button.size)
	button.set_meta(&"painted_locale", locale)
	var localized_caption := TranslationServer.translate(caption)
	if not use_painted and localized_caption != caption:
		button.text = localized_caption
		button.set_meta(&"painted_caption", localized_caption)
	button.accessibility_name = button.text
	# 非中文语种或未配图按钮：使用统一漆面底板 + 动态多语文本，避免硬编码中文贴字阻塞出海
	if painting == null:
		var base_box := ART.surface()
		var hover_box := base_box.duplicate() as StyleBoxFlat
		if hover_box != null:
			hover_box.bg_color = hover_box.bg_color.lightened(0.12)
			hover_box.border_color = Color("#e8cf96")
		var down_box := base_box.duplicate() as StyleBoxFlat
		if down_box != null:
			down_box.bg_color = down_box.bg_color.darkened(0.12)
		button.add_theme_stylebox_override("normal", base_box)
		button.add_theme_stylebox_override("hover", hover_box if hover_box != null else base_box)
		button.add_theme_stylebox_override("pressed", down_box if down_box != null else base_box)
		button.add_theme_stylebox_override("hover_pressed", down_box if down_box != null else base_box)
		button.add_theme_stylebox_override("focus", hover_box if hover_box != null else base_box)
		for state in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
			button.add_theme_color_override(state, Color("#f2dfb2"))
		return
	var face := StyleBoxTexture.new()
	face.texture = painting
	# Letterbox the complete painting, including its baked calligraphy.
	var fitted := painting.get_size() * minf(button.size.x / painting.get_width(), button.size.y / painting.get_height())
	var margin := (button.size - fitted) * -0.5
	face.expand_margin_left = margin.x
	face.expand_margin_right = margin.x
	face.expand_margin_top = margin.y
	face.expand_margin_bottom = margin.y
	var rest := face.duplicate() as StyleBoxTexture
	rest.modulate_color = Color(0.80, 0.80, 0.80)
	var down := face.duplicate() as StyleBoxTexture
	down.modulate_color = Color(0.65, 0.65, 0.65)
	var focus := face.duplicate() as StyleBoxTexture
	focus.modulate_color = Color(1, 1, 1, 0.45)
	button.flat = false
	button.add_theme_stylebox_override("normal", rest)
	button.add_theme_stylebox_override("hover", face)
	button.add_theme_stylebox_override("pressed", down)
	button.add_theme_stylebox_override("hover_pressed", down)
	button.add_theme_stylebox_override("focus", focus)
	for state in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color", &"font_outline_color"]:
		button.add_theme_color_override(state, Color.TRANSPARENT)
