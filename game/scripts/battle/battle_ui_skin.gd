extends RefCounted

const LACQUER := preload("res://scripts/ui/lacquer_ui.gd")
const CHROME := preload("res://art/ui/battle/battle_chrome.png")
const COMMANDS := preload("res://art/ui/battle/battle_commands.png")
const SKILL_CARD_3D := preload("res://art/ui/battle/skill_card_3d_bg.png")
const BATTLE_LOG_3D := preload("res://art/ui/battle/battle_log_3d_bg.png")

enum Command { ATTACK, SKILL, DEFEND, FLEE, BAG }


static func frame() -> StyleBoxTexture:
	return _surface(Rect2(0, 0, 756, 470), Vector2(105, 64), Vector4.ZERO)


static func log_frame(padding: Vector4) -> StyleBoxTexture:
	## 极简无重框 3D 磨砂琉璃玻璃战斗信息面板（带柔和顶部斜光倒角与微光细边）
	var box := StyleBoxTexture.new()
	box.texture = BATTLE_LOG_3D
	box.texture_margin_left = 28.0
	box.texture_margin_top = 28.0
	box.texture_margin_right = 28.0
	box.texture_margin_bottom = 28.0
	box.content_margin_left = padding.x
	box.content_margin_top = padding.y
	box.content_margin_right = padding.z
	box.content_margin_bottom = padding.w
	return box


static func card(padding: Vector4, state: int = 0) -> StyleBoxTexture:
	return _surface(Rect2(state * 240, 545, 237, 97), Vector2(24, 22), padding)


static func style_command(button: Button, command: Command, mobile_scale: bool = false) -> void:
	_style_button(button, false)
	button.icon = _atlas(COMMANDS, Rect2(command * 44, 0, 44, 44))
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_constant_override("icon_max_width", 52 if mobile_scale else 38)
	button.add_theme_color_override("icon_disabled_color", Color(0.64, 0.66, 0.68, 0.72))


static func style_skill(button: Button) -> void:
	_style_button(button, true)


## 战斗「选择招式」轻盈无框磨砂玻璃卡片（弱化 3D 凸起，保留柔和玻璃反光、通透感与轻柔分类染色）：
## - "offense"：攻击 / 敌方减益（微染暖绛）
## - "buff"：我方增益（微染清靛）
## - "heal"：治疗恢复（微染青竹）
static func style_skill_typed(button: Button, category: String) -> void:
	LACQUER.style_button(button)
	var tint_normal: Color
	var tint_hover: Color
	var tint_focus: Color
	var tint_pressed: Color
	match category:
		"heal":
			tint_normal = Color(0.90, 1.04, 0.98, 1.0)
			tint_focus = Color(0.96, 1.10, 1.04, 1.0)
			tint_hover = Color(1.02, 1.16, 1.10, 1.0)
			tint_pressed = Color(0.80, 0.92, 0.88, 1.0)
		"buff":
			tint_normal = Color(0.92, 1.00, 1.08, 1.0)
			tint_focus = Color(0.98, 1.06, 1.14, 1.0)
			tint_hover = Color(1.04, 1.12, 1.20, 1.0)
			tint_pressed = Color(0.82, 0.90, 0.98, 1.0)
		_:
			tint_normal = Color(1.02, 0.94, 0.96, 1.0)
			tint_focus = Color(1.08, 1.00, 1.02, 1.0)
			tint_hover = Color(1.14, 1.05, 1.07, 1.0)
			tint_pressed = Color(0.88, 0.82, 0.84, 1.0)

	var make_box := func(tint: Color) -> StyleBoxTexture:
		var box := StyleBoxTexture.new()
		box.texture = SKILL_CARD_3D
		box.texture_margin_left = 16.0
		box.texture_margin_top = 16.0
		box.texture_margin_right = 16.0
		box.texture_margin_bottom = 16.0
		box.modulate_color = tint
		return box

	var normal: StyleBoxTexture = make_box.call(tint_normal)
	var focus: StyleBoxTexture = make_box.call(tint_focus)
	var hover: StyleBoxTexture = make_box.call(tint_hover)
	var pressed: StyleBoxTexture = make_box.call(tint_pressed)
	var disabled: StyleBoxTexture = make_box.call(Color(0.66, 0.68, 0.72, 0.82))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", focus)

	var old_bar := button.get_node_or_null("SkillKindAccent")
	if old_bar != null:
		old_bar.queue_free()


static func _style_button(button: Button, skill_row: bool) -> void:
	LACQUER.style_button(button)
	var padding := Vector4.ZERO if skill_row else Vector4(14, 4, 17, 4)
	var normal := _button_surface(skill_row, 0, padding)
	var hover := _button_surface(skill_row, 1, padding)
	var pressed := _button_surface(skill_row, 2, padding)
	var disabled := normal.duplicate() as StyleBoxTexture
	disabled.modulate_color = Color(0.62, 0.66, 0.69)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	var focus := hover.duplicate() as StyleBoxTexture
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)


static func _button_surface(skill_row: bool, state: int, padding: Vector4) -> StyleBoxTexture:
	if skill_row:
		return card(padding, state)
	return _surface(Rect2(state * 240, 475, 236, 64), Vector2(30, 20), padding)


static func _surface(region: Rect2, corners: Vector2, padding: Vector4) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = _atlas(CHROME, region)
	box.texture_margin_left = corners.x
	box.texture_margin_top = corners.y
	box.texture_margin_right = corners.x
	box.texture_margin_bottom = corners.y
	box.content_margin_left = padding.x
	box.content_margin_top = padding.y
	box.content_margin_right = padding.z
	box.content_margin_bottom = padding.w
	return box


static func _atlas(texture: Texture2D, region: Rect2) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = region
	atlas.filter_clip = true
	return atlas
