extends RefCounted

## Shared art for the eight modal interfaces. Atlas crops keep the original pixels.
const FRAME := preload("res://art/ui/lacquer_20261112/frame.png")
const TITLES := preload("res://art/ui/lacquer_20261112/titles.png")
const CONTROLS := preload("res://art/ui/lacquer_20261112/controls.png")
const CAPTIONS := preload("res://art/ui/lacquer_20261112/captions.png")
const CAPTION_FORGE := preload("res://art/ui/lacquer_20261112/caption_forge.png")
const CAPTION_UPGRADE := preload("res://art/ui/lacquer_20261112/caption_upgrade.png")
const MARTIAL_TABS := preload("res://art/ui/lacquer_20261112/martial_tabs.png")
const LIFE_TABS := preload("res://art/ui/lacquer_20261112/life_tabs.png")
const RESULT_BACKDROP := preload("res://art/ui/lacquer_20261112/result_bg.png")
const INK_DIM := Color(0.016, 0.026, 0.039, 0.56)
const IVORY := Color("#f2e7cf")
const PALE_JADE := Color("#a4c4bc")
const MUTED := Color("#adb8bf")
const CLOSE_INSET := Vector2(72.0 / 1536.0, 93.0 / 1004.0)
enum Heading { SYSTEM, CHARACTER, QUEST, SKILL, LIFE, SHOP, VICTORY, DEFEAT }
enum Shape { ACTION, CLOSE, CARD, CELL }
enum Caption { MOVE, MIND, SETTINGS, SAVE, LOAD, RETURN, BUY, SELL, FORGE, UPGRADE }

static var _back_arrow_cache: ImageTexture = null

const TITLE_Y := [61, 294, 540, 771]
const MARTIAL_TAB_ROWS := [97, 253, 410, 564, 706, 851]
const LIFE_TAB_ROWS := [224, 439, 672]
const CAPTION_REGIONS := [
	Rect2(188, 44, 431, 221), Rect2(921, 45, 439, 211),
	Rect2(187, 304, 419, 204), Rect2(806, 314, 686, 185),
	Rect2(61, 543, 667, 195), Rect2(821, 549, 665, 192),
	Rect2(202, 785, 426, 202), Rect2(936, 776, 394, 221),
]
const REGIONS := [
	[Rect2(34, 92, 472, 128), Rect2(532, 92, 472, 128), Rect2(1030, 92, 472, 128)],
	[Rect2(177, 289, 190, 193), Rect2(673, 289, 190, 193), Rect2(1170, 289, 190, 193)],
	[Rect2(33, 540, 474, 193), Rect2(531, 540, 474, 193), Rect2(1029, 540, 474, 193)],
	[Rect2(182, 786, 180, 184), Rect2(677, 786, 182, 184), Rect2(1173, 786, 183, 184)],
]

static func _atlas(texture: Texture2D, region: Rect2) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = region
	atlas.filter_clip = true
	return atlas

static func control_texture(shape: Shape, state: int = 0) -> AtlasTexture:
	return _atlas(CONTROLS, REGIONS[shape][state])

static func frame_texture() -> AtlasTexture:
	return _atlas(FRAME, Rect2(12, 37, 1512, 941))

static func use_frame(rect: TextureRect) -> void:
	rect.texture = frame_texture()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.modulate = Color.WHITE

static func _loc_node() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("LocalizationManager")

static func _is_en() -> bool:
	var loc := _loc_node()
	return loc != null and loc.has_method("is_chinese_locale") and not bool(loc.call("is_chinese_locale"))

static func _en_heading_text(heading: Heading) -> String:
	match heading:
		Heading.SYSTEM: return "SYSTEM MENU"
		Heading.CHARACTER: return "CHARACTER"
		Heading.QUEST: return "QUEST JOURNAL"
		Heading.SKILL: return "MARTIAL ARTS"
		Heading.LIFE: return "LIFE SKILLS"
		Heading.SHOP: return "MERCHANT"
		Heading.VICTORY: return "VICTORY"
		Heading.DEFEAT: return "DEFEAT"
	return ""

static func _en_caption_text(word: Caption) -> String:
	match word:
		Caption.MOVE: return "Techniques"
		Caption.MIND: return "Inner Arts"
		Caption.SETTINGS: return "Settings"
		Caption.SAVE: return "Save Game"
		Caption.LOAD: return "Load Game"
		Caption.RETURN: return "Continue"
		Caption.BUY: return "Buy"
		Caption.SELL: return "Sell"
		Caption.FORGE: return "Forge"
		Caption.UPGRADE: return "Upgrade"
	return ""

static func place_close_button(button: BaseButton, frame: TextureRect, inset: Vector2 = CLOSE_INSET) -> void:
	if button is TextureButton:
		style_texture_button(button, Shape.CLOSE)
	elif button is Button:
		style_button(button, Shape.CLOSE)
	button.tooltip_text = "Close" if _is_en() else "关闭"
	var side := minf(roundf(frame.size.x / 24.0), 64.0)
	var top_right := Vector2(frame.size.x, 0.0)
	var frame_position := top_right + frame.size * Vector2(-inset.x, inset.y) - Vector2(side, 0.0)
	var parent := button.get_parent_control()
	var position_in_parent := parent.get_global_transform().affine_inverse() * (frame.get_global_transform() * frame_position)
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	button.size = Vector2(side, side)
	button.position = position_in_parent.round()

static func title(parent: Control, heading: Heading, bounds: Rect2) -> TextureRect:
	var art := TextureRect.new()
	art.name = "LacquerTitle"
	var zh_tex := _atlas(TITLES, Rect2(18 + (heading % 2) * 768, TITLE_Y[heading >> 1], 733, 194))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := Label.new()
	lbl.name = "EnTitleLabel"
	lbl.text = _en_heading_text(heading)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 36 if heading == Heading.VICTORY or heading == Heading.DEFEAT else 30)
	lbl.add_theme_color_override("font_color", Color("#f5dfab"))
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.09, 0.92))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.65))
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	art.add_child(lbl)
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(art)
	art.position = bounds.position
	art.size = bounds.size
	var sync_title := func(_locale: String = "") -> void:
		if not is_instance_valid(art) or not is_instance_valid(lbl):
			return
		var en := _is_en()
		art.texture = null if en else zh_tex
		lbl.visible = en
	sync_title.call()
	var loc := _loc_node()
	if loc != null and loc.has_signal("locale_changed"):
		loc.locale_changed.connect(sync_title)
		art.tree_exiting.connect(func() -> void:
			if is_instance_valid(loc) and loc.locale_changed.is_connected(sync_title):
				loc.locale_changed.disconnect(sync_title)
		, CONNECT_ONE_SHOT)
	return art

static func caption_texture(word: Caption) -> Texture2D:
	if word == Caption.FORGE:
		return CAPTION_FORGE
	if word == Caption.UPGRADE:
		return CAPTION_UPGRADE
	return _atlas(CAPTIONS, CAPTION_REGIONS[word])

static func back_arrow_icon() -> ImageTexture:
	## 统一通用的金色漆面返回箭头图标（64×64 抗锯齿矢量栅格，风格与关闭按钮 X 一致）
	if _back_arrow_cache != null:
		return _back_arrow_cache
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var tip := Vector2(15.0, 32.0)
	var upper := Vector2(31.0, 17.0)
	var lower := Vector2(31.0, 47.0)
	var tail := Vector2(49.0, 32.0)
	var half_w := 3.2
	for y in size:
		for x in size:
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			var d_shaft := _seg_dist(p, tip + Vector2(2.0, 0.0), tail)
			var d_up := _seg_dist(p, tip, upper)
			var d_dn := _seg_dist(p, tip, lower)
			var d := minf(d_shaft, minf(d_up, d_dn))
			var cov := clampf((half_w + 1.1 - d) / 1.6, 0.0, 1.0)
			# 柔和暗影偏移 (0, 2)
			var ps := p - Vector2(0.0, 2.0)
			var ds := minf(_seg_dist(ps, tip + Vector2(2.0, 0.0), tail), minf(_seg_dist(ps, tip, upper), _seg_dist(ps, tip, lower)))
			var scov := clampf((half_w + 1.8 - ds) / 2.4, 0.0, 1.0) * 0.65
			if cov <= 0.0 and scov <= 0.0:
				continue
			# 暖金渐变（与关闭按钮 X 同色系）
			var t := clampf((float(y) - 16.0) / 32.0, 0.0, 1.0)
			var gold := Color("#f5e3b0").lerp(Color("#c49a4c"), t)
			var out_a := cov + scov * (1.0 - cov)
			var out_rgb := (gold * cov + Color(0.04, 0.05, 0.06) * scov * (1.0 - cov)) / maxf(out_a, 0.001)
			img.set_pixel(x, y, Color(out_rgb.r, out_rgb.g, out_rgb.b, out_a))
	_back_arrow_cache = ImageTexture.create_from_image(img)
	return _back_arrow_cache

static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq <= 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func style_back_button(button: BaseButton, tip: String = "返回") -> void:
	## 统一通用的漆面返回箭头按钮（可用于打造、子面板等任意返回场景）
	if button is TextureButton:
		style_texture_button(button, Shape.CELL)
	elif button is Button:
		button.text = ""
		style_button(button, Shape.CELL)
	button.tooltip_text = tip
	button.accessibility_name = tip
	button.focus_mode = Control.FOCUS_NONE
	var old_icon := button.get_node_or_null("LacquerBackArrow")
	if old_icon != null:
		old_icon.queue_free()
	var icon := TextureRect.new()
	icon.name = "LacquerBackArrow"
	icon.texture = back_arrow_icon()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 7
	icon.offset_right = -7
	icon.offset_top = 7
	icon.offset_bottom = -7

static func place_back_button(button: BaseButton, frame: TextureRect, inset: Vector2 = CLOSE_INSET) -> void:
	style_back_button(button, "Back" if _is_en() else "返回")
	var side := minf(roundf(frame.size.x / 24.0), 54.0)
	var top_right := Vector2(frame.size.x, 0.0)
	var frame_position := top_right + frame.size * Vector2(-inset.x, inset.y) - Vector2(side, 0.0)
	var parent := button.get_parent_control()
	var position_in_parent := parent.get_global_transform().affine_inverse() * (frame.get_global_transform() * frame_position)
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	button.size = Vector2(side, side)
	button.position = position_in_parent.round()

static func martial_tab(button: Button, index: int, selected: Callable) -> void:
	button.self_modulate = Color.WHITE
	button.text = ""
	if button.get_node_or_null("LacquerCaption") == null:
		caption(button, Caption.MOVE if index == 0 else Caption.MIND)
		var cap := button.get_node_or_null("LacquerCaption") as Control
		if cap != null:
			cap.offset_left = 24
			cap.offset_right = -24
			cap.offset_top = 8
			cap.offset_bottom = -8
	var update := func() -> void:
		if not is_instance_valid(button):
			return
		var is_sel := bool(selected.call())
		if bool(button.get_meta(&"_martial_tab_last_sel", !is_sel)) != is_sel or not button.has_meta(&"_lacquer_tab_hover_hooked"):
			button.set_meta(&"_martial_tab_last_sel", is_sel)
			style_tab(button, is_sel, false)
	button.draw.connect(update)
	update.call()

static func life_tab(button: Button, index: int) -> void:
	if _is_en():
		const LIFE_EN := ["Medicine", "Gathering", "Smithing"]
		button.text = LIFE_EN[index] if index >= 0 and index < LIFE_EN.size() else button.text
		button.add_theme_font_size_override("font_size", 22)
		var update_life := func() -> void:
			var is_sel := button.button_pressed
			if bool(button.get_meta(&"_life_tab_last_sel", !is_sel)) != is_sel or not button.has_meta(&"_lacquer_tab_hover_hooked"):
				button.set_meta(&"_life_tab_last_sel", is_sel)
				style_side_tab(button, is_sel)
		button.draw.connect(update_life)
		update_life.call()
		return
	var normal := _atlas(LIFE_TABS, Rect2(53, LIFE_TAB_ROWS[index], 685, 152))
	var active := _atlas(LIFE_TABS, Rect2(798, LIFE_TAB_ROWS[index], 685, 152))
	_illustrated_button(button, [normal, active, active], func() -> bool: return button.button_pressed)

static func _illustrated_button(button: Button, states: Array[AtlasTexture], selected: Callable) -> void:
	# Keep the original control and input wiring. Its old skin can be rebuilt by its owner.
	button.self_modulate.a = 0.0
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var art := TextureRect.new()
	art.name = "IllustratedButtonArt"
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bar := ColorRect.new()
	bar.name = "IllustratedActiveBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.color = Color("#ffd978")
	button.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	bar.offset_left = 4
	bar.offset_right = 9
	bar.offset_top = 10
	bar.offset_bottom = -10
	var update := func() -> void:
		var mode := button.get_draw_mode()
		var down := mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED
		var is_sel := bool(selected.call())
		var hovered := mode == BaseButton.DRAW_HOVER or button.has_focus()
		var highlighted := hovered or is_sel
		art.texture = states[2 if down else int(highlighted)]
		bar.visible = is_sel
		if button.disabled:
			art.modulate = Color(0.55, 0.58, 0.60, 0.72)
		elif is_sel:
			art.modulate = Color(1.08, 1.05, 0.96, 1.0)
		elif hovered:
			art.modulate = Color(0.86, 0.88, 0.90, 0.94)
		else:
			art.modulate = Color(0.56, 0.60, 0.64, 0.80)
	button.draw.connect(update)
	update.call()

static func caption(button: BaseButton, word: Caption) -> void:
	if button is Button:
		button.accessibility_name = _en_caption_text(word) if _is_en() else button.text
		button.tooltip_text = ""
		button.text = ""
	var legacy := button.get_node_or_null("Caption") as Label
	if legacy != null:
		legacy.hide()
	var zh_tex := caption_texture(word)
	var glyphs := TextureRect.new()
	glyphs.name = "LacquerCaption"
	glyphs.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyphs.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyphs.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	glyphs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := Label.new()
	lbl.name = "EnCaptionLabel"
	lbl.text = _en_caption_text(word)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 21)
	lbl.add_theme_color_override("font_color", Color("#f2e3bc"))
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.08, 0.9))
	lbl.add_theme_constant_override("outline_size", 2)
	glyphs.add_child(lbl)
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.add_child(glyphs)
	glyphs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glyphs.offset_left = 10
	glyphs.offset_right = -10
	glyphs.offset_top = 6
	glyphs.offset_bottom = -6
	var sync_cap := func(_locale: String = "") -> void:
		if not is_instance_valid(glyphs) or not is_instance_valid(lbl):
			return
		var en := _is_en()
		glyphs.texture = null if en else zh_tex
		lbl.visible = en
		glyphs.offset_left = 8 if en else 18
		glyphs.offset_right = -8 if en else -18
		glyphs.offset_top = 4 if en else 12
		glyphs.offset_bottom = -4 if en else -12
	sync_cap.call()
	var loc := _loc_node()
	if loc != null and loc.has_signal("locale_changed"):
		loc.locale_changed.connect(sync_cap)
		glyphs.tree_exiting.connect(func() -> void:
			if is_instance_valid(loc) and loc.locale_changed.is_connected(sync_cap):
				loc.locale_changed.disconnect(sync_cap)
		, CONNECT_ONE_SHOT)

static func surface(shape: Shape = Shape.CARD, state: int = 0, padding: Vector4 = Vector4.ZERO) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = control_texture(shape, state)
	var corner := 17.0 if shape == Shape.CARD else 0.0
	box.texture_margin_left = corner
	box.texture_margin_top = corner
	box.texture_margin_right = corner
	box.texture_margin_bottom = corner
	box.content_margin_left = padding.x
	box.content_margin_top = padding.y
	box.content_margin_right = padding.z
	box.content_margin_bottom = padding.w
	return box

static func section(parent: Control, bounds: Rect2, index: int = 1) -> Panel:
	var panel := Panel.new()
	panel.name = "LacquerSection"
	panel.position = bounds.position
	panel.size = bounds.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	panel.add_theme_stylebox_override("panel", surface())
	parent.add_child(panel)
	parent.move_child(panel, index)
	return panel

static func style_button(button: Button, shape: Shape = Shape.ACTION, selected: bool = false) -> void:
	var previous := button.get_theme_stylebox("normal")
	var padding := Vector4(
		maxf(previous.content_margin_left, 0), maxf(previous.content_margin_top, 0),
		maxf(previous.content_margin_right, 0), maxf(previous.content_margin_bottom, 0)
	)
	button.flat = false
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_color_override("font_color", IVORY if not selected else PALE_JADE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", IVORY)
	button.add_theme_color_override("font_disabled_color", MUTED.darkened(0.2))
	button.add_theme_stylebox_override("normal", surface(shape, int(selected), padding))
	button.add_theme_stylebox_override("hover", surface(shape, 1, padding))
	button.add_theme_stylebox_override("pressed", surface(shape, 2, padding))
	button.add_theme_stylebox_override("hover_pressed", surface(shape, 2, padding))
	var disabled := surface(shape, 0, padding)
	disabled.modulate_color = Color(0.63, 0.67, 0.70)
	button.add_theme_stylebox_override("disabled", disabled)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = PALE_JADE
	focus.set_border_width_all(1)
	button.add_theme_stylebox_override("focus", focus)

static func style_texture_button(button: TextureButton, shape: Shape = Shape.ACTION, selected: bool = false) -> void:
	button.texture_normal = control_texture(shape, int(selected))
	button.texture_hover = control_texture(shape, 1)
	button.texture_pressed = control_texture(shape, 2)
	button.texture_disabled = control_texture(shape, 0)
	button.texture_focused = null
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## 统一国风顶部 Tab 页签样式：
## - 选中态：上圆下平、顶部 3px 亮金冠线 + 暖青金釉高光底 + 底部无缝融入内容区 + 亮金高对比文字/书法字；
## - 未选中态：深墨暗沉下沉 + 暗灰青细边 + 底部金色基线隔断 + 明显压暗退后的文字/书法字；
## - 同时原生支持 Button 与 TextureButton，保证全游戏所有顶部页签像素级统一。
static func _make_tab_stylebox(selected: bool, hovered: bool, compact: bool, side_tab: bool = false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	if side_tab:
		var r := 5
		box.corner_radius_top_left = r
		box.corner_radius_top_right = r
		box.corner_radius_bottom_left = r
		box.corner_radius_bottom_right = r
		if selected:
			box.bg_color = Color("#24434c")
			box.border_color = Color("#f5cf76")
			box.border_width_left = 4
			box.border_width_top = 2
			box.border_width_right = 2
			box.border_width_bottom = 2
		elif hovered:
			box.bg_color = Color("#1c3542")
			box.border_color = Color("#cfa960")
			box.border_width_left = 3
			box.border_width_top = 1
			box.border_width_right = 1
			box.border_width_bottom = 1
		else:
			# 未选中侧栏菜单项仍保持清晰可点质感，避免显得灰置禁用
			box.bg_color = Color("#142632")
			box.border_color = Color("#6e848c")
			box.set_border_width_all(1)
		box.content_margin_left = 14
		box.content_margin_right = 10
		box.content_margin_top = 4
		box.content_margin_bottom = 4
		return box

	var radius := 5 if compact else 8
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = 0
	box.corner_radius_bottom_right = 0
	if selected:
		# 选中页签：温暖明亮的青金釉底 + 3px 亮金顶边 + 2px 暖金侧边 + 底部无边无缝连接内容区
		box.bg_color = Color("#223c44")
		box.border_color = Color("#f6d27a")
		box.border_width_top = 3
		box.border_width_left = 2
		box.border_width_right = 2
		box.border_width_bottom = 0
	elif hovered:
		box.bg_color = Color("#162831")
		box.border_color = Color("#c8a862")
		box.border_width_top = 2
		box.border_width_left = 1
		box.border_width_right = 1
		box.border_width_bottom = 2
	else:
		# 未选中页签：明显压暗退后的深墨底 + 暗青细边 + 底部被金色基线明确隔开
		box.bg_color = Color(0.050, 0.080, 0.104, 0.88)
		box.border_color = Color(0.32, 0.42, 0.45, 0.62)
		box.border_width_top = 1
		box.border_width_left = 1
		box.border_width_right = 1
		box.border_width_bottom = 2
	box.content_margin_left = 6 if compact else 14
	box.content_margin_right = 6 if compact else 14
	box.content_margin_top = 2 if compact else 4
	box.content_margin_bottom = 2 if compact else 4
	return box


static func _sync_tab_overlays(button: BaseButton, selected: bool, hovered: bool, compact: bool, side_tab: bool) -> void:
	# 1. TextureButton 使用内置底板 Panel 呈现统一 Tab 造型
	if button is TextureButton:
		var tb := button as TextureButton
		tb.texture_normal = null
		tb.texture_hover = null
		tb.texture_pressed = null
		tb.texture_disabled = null
		tb.texture_focused = null
		var bg := tb.get_node_or_null("LacquerTabBg") as Panel
		if bg == null:
			bg = Panel.new()
			bg.name = "LacquerTabBg"
			bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			tb.add_child(bg)
			tb.move_child(bg, 0)
		bg.add_theme_stylebox_override("panel", _make_tab_stylebox(selected, hovered, compact, side_tab))
		# 未选中时略微下沉 3px，选中时升起顶满，强化经典页签高低差
		bg.offset_top = 0.0 if (selected or side_tab) else (2.0 if compact else 4.0)
		bg.offset_bottom = 0.0

	# 2. 顶部柔和金光高光层 + 底部未选中金色隔断线（或侧边金条）
	var glow := button.get_node_or_null("LacquerTabGlow") as ColorRect
	if glow == null:
		glow = ColorRect.new()
		glow.name = "LacquerTabGlow"
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(glow)
		var insert_idx := 1 if button.get_node_or_null("LacquerTabBg") != null else 0
		button.move_child(glow, mini(insert_idx, button.get_child_count() - 1))
	if side_tab:
		glow.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		glow.offset_left = 0
		glow.offset_right = 5
		glow.offset_top = 4
		glow.offset_bottom = -4
		glow.color = Color("#ffe088") if selected else Color(0, 0, 0, 0)
		glow.visible = selected
	else:
		glow.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		glow.offset_left = 3
		glow.offset_right = -3
		glow.offset_top = 3
		glow.offset_bottom = 12 if compact else 18
		glow.color = Color(0.98, 0.84, 0.46, 0.16) if selected else Color(0, 0, 0, 0)
		glow.visible = selected

	# 未选中态底边金色基线，选中态隐藏以无缝融入内容区
	if not side_tab:
		var base_line := button.get_node_or_null("LacquerTabBaseLine") as ColorRect
		if base_line == null:
			base_line = ColorRect.new()
			base_line.name = "LacquerTabBaseLine"
			base_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(base_line)
		base_line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		base_line.offset_left = 0
		base_line.offset_right = 0
		base_line.offset_top = -2
		base_line.offset_bottom = 0
		base_line.color = Color("#b49352") if hovered else Color("#8a703e")
		base_line.visible = not selected

	# 3. 同步书法贴图（LacquerCaption）与自定义文字子节点（Caption）的明暗对比
	var cap_art := button.get_node_or_null("LacquerCaption") as Control
	if cap_art != null:
		if selected:
			cap_art.modulate = Color(1.16, 1.10, 0.95, 1.0)
		elif hovered:
			cap_art.modulate = Color(1.04, 1.01, 0.94, 1.0) if side_tab else Color(0.88, 0.86, 0.80, 0.94)
		else:
			cap_art.modulate = Color(0.92, 0.90, 0.84, 1.0) if side_tab else Color(0.50, 0.55, 0.58, 0.72)
		var en_lbl := cap_art.get_node_or_null("EnCaptionLabel") as Label
		if en_lbl != null:
			var en_idle := Color("#d8e4e6") if side_tab else Color("#7d9096")
			var en_hover := Color("#f5f2e4") if side_tab else Color("#d2d8d4")
			en_lbl.add_theme_color_override("font_color", Color("#fff4cf") if selected else (en_hover if hovered else en_idle))

	var cap_lbl := button.get_node_or_null("Caption") as Label
	if cap_lbl != null:
		var lbl_idle := Color("#d8e4e6") if side_tab else Color("#7f9399")
		var lbl_hover := Color("#f5f2e4") if side_tab else Color("#d8dfdc")
		cap_lbl.add_theme_color_override("font_color", Color("#fff3ca") if selected else (lbl_hover if hovered else lbl_idle))
		cap_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.07, 0.92))
		cap_lbl.add_theme_constant_override("outline_size", 2 if selected else 1)


static func _ensure_tab_hover_hooks(button: BaseButton) -> void:
	if button.has_meta(&"_lacquer_tab_hover_hooked"):
		return
	button.set_meta(&"_lacquer_tab_hover_hooked", true)
	button.mouse_entered.connect(func() -> void:
		if is_instance_valid(button):
			button.set_meta(&"_lacquer_tab_hovered", true)
			_sync_tab_overlays(
				button,
				bool(button.get_meta(&"_lacquer_tab_selected", false)),
				true,
				bool(button.get_meta(&"_lacquer_tab_compact", false)),
				bool(button.get_meta(&"_lacquer_tab_side", false))
			)
	)
	button.mouse_exited.connect(func() -> void:
		if is_instance_valid(button):
			button.set_meta(&"_lacquer_tab_hovered", false)
			_sync_tab_overlays(
				button,
				bool(button.get_meta(&"_lacquer_tab_selected", false)),
				false,
				bool(button.get_meta(&"_lacquer_tab_compact", false)),
				bool(button.get_meta(&"_lacquer_tab_side", false))
			)
	)


static func style_tab(button: BaseButton, selected: bool, compact: bool = false) -> void:
	if not is_instance_valid(button):
		return
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.focus_mode = Control.FOCUS_NONE
	button.set_meta(&"_lacquer_tab_selected", selected)
	button.set_meta(&"_lacquer_tab_compact", compact)
	button.set_meta(&"_lacquer_tab_side", false)
	var hovered := bool(button.get_meta(&"_lacquer_tab_hovered", false))
	if button is Button:
		var btn := button as Button
		btn.flat = false
		btn.add_theme_color_override("font_color", Color("#fff3ca") if selected else Color("#d8e4e6"))
		btn.add_theme_color_override("font_hover_color", Color("#fff6d6") if selected else Color("#f5f2e4"))
		btn.add_theme_color_override("font_pressed_color", Color("#fff3ca"))
		btn.add_theme_color_override("font_hover_pressed_color", Color("#fff6d6"))
		btn.add_theme_color_override("font_disabled_color", Color("#56666c"))
		var normal_box := _make_tab_stylebox(selected, false, compact, false)
		var hover_box := _make_tab_stylebox(selected, true, compact, false)
		var pressed_box := _make_tab_stylebox(true, false, compact, false)
		btn.add_theme_stylebox_override("normal", normal_box)
		btn.add_theme_stylebox_override("hover", hover_box)
		btn.add_theme_stylebox_override("pressed", pressed_box)
		btn.add_theme_stylebox_override("hover_pressed", pressed_box)
		btn.add_theme_stylebox_override("disabled", _make_tab_stylebox(false, false, compact, false))
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_sync_tab_overlays(button, selected, hovered, compact, false)
	_ensure_tab_hover_hooks(button)


static func style_side_tab(button: BaseButton, selected: bool) -> void:
	if not is_instance_valid(button):
		return
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.focus_mode = Control.FOCUS_NONE
	button.set_meta(&"_lacquer_tab_selected", selected)
	button.set_meta(&"_lacquer_tab_compact", false)
	button.set_meta(&"_lacquer_tab_side", true)
	var hovered := bool(button.get_meta(&"_lacquer_tab_hovered", false))
	if button is Button:
		var btn := button as Button
		btn.flat = false
		btn.add_theme_color_override("font_color", Color("#fff3ca") if selected else Color("#d8e4e6"))
		btn.add_theme_color_override("font_hover_color", Color("#fff6d6") if selected else Color("#f5f2e4"))
		btn.add_theme_color_override("font_pressed_color", Color("#fff3ca"))
		btn.add_theme_color_override("font_hover_pressed_color", Color("#fff6d6"))
		btn.add_theme_stylebox_override("normal", _make_tab_stylebox(selected, false, false, true))
		btn.add_theme_stylebox_override("hover", _make_tab_stylebox(selected, true, false, true))
		btn.add_theme_stylebox_override("pressed", _make_tab_stylebox(true, false, false, true))
		btn.add_theme_stylebox_override("hover_pressed", _make_tab_stylebox(true, false, false, true))
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_sync_tab_overlays(button, selected, hovered, false, true)
	_ensure_tab_hover_hooks(button)


static func add_tab_baseline(parent: Control, pos: Vector2, width: float, node_name: String = "LacquerTabBaseline") -> ColorRect:
	var line := parent.get_node_or_null(node_name) as ColorRect
	if line == null:
		line = ColorRect.new()
		line.name = node_name
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(line)
	line.position = pos
	line.size = Vector2(width, 2.0)
	line.color = Color("#a8894d")
	return line


## 手机端弹窗近全屏等比放大：仅在移动端运行态生效，PC 端完全保持原尺寸与布局。
static func fit_mobile_modal(
	panel: Control,
	target_height_ratio: float = 0.90,
	target_width_ratio: float = 0.92,
	max_scale: float = 2.25
) -> void:
	if not is_instance_valid(panel):
		return
	fit_mobile_modal_group([panel], target_height_ratio, target_width_ratio, max_scale)


## 手机端多同级节点弹窗同步放大（如 Frame 与 Content 分离的场景），保证严格对齐不偏移。
static func fit_mobile_modal_group(
	panels: Array,
	target_height_ratio: float = 0.90,
	target_width_ratio: float = 0.92,
	max_scale: float = 2.25
) -> void:
	var valid_panels: Array[Control] = []
	for item in panels:
		if item is Control and is_instance_valid(item):
			valid_panels.append(item)
	if valid_panels.is_empty():
		return
	var primary: Control = valid_panels[0]
	var refs: Array = []
	for p in valid_panels:
		refs.append(weakref(p))
	var apply_now := func() -> void:
		_apply_mobile_modal_scale(refs, target_height_ratio, target_width_ratio, max_scale)
	apply_now.call()
	apply_now.call_deferred()
	if primary.has_meta(&"_mobile_modal_fit_bound"):
		return
	primary.set_meta(&"_mobile_modal_fit_bound", true)
	var vp := primary.get_viewport()
	if vp != null and vp.has_signal("size_changed"):
		vp.size_changed.connect(apply_now)
	var tree := Engine.get_main_loop() as SceneTree
	var pb: Node = tree.root.get_node_or_null("PlatformBridge") if tree != null and tree.root != null else null
	if pb != null and pb.has_signal("safe_area_changed"):
		var on_safe := func(_rect: Rect2i) -> void: apply_now.call()
		pb.safe_area_changed.connect(on_safe)
		primary.tree_exiting.connect(func() -> void:
			if is_instance_valid(pb) and pb.safe_area_changed.is_connected(on_safe):
				pb.safe_area_changed.disconnect(on_safe)
		, CONNECT_ONE_SHOT)
	primary.visibility_changed.connect(apply_now)
	primary.resized.connect(apply_now)
	if vp != null and vp.has_signal("size_changed"):
		primary.tree_exiting.connect(func() -> void:
			if is_instance_valid(vp) and vp.size_changed.is_connected(apply_now):
				vp.size_changed.disconnect(apply_now)
		, CONNECT_ONE_SHOT)


static func _apply_mobile_modal_scale(
	panel_refs: Array,
	target_height_ratio: float,
	target_width_ratio: float,
	max_scale: float
) -> void:
	var panels: Array[Control] = []
	for wr in panel_refs:
		var ctrl := (wr as WeakRef).get_ref() as Control
		if is_instance_valid(ctrl) and not ctrl.is_queued_for_deletion():
			panels.append(ctrl)
	if panels.is_empty():
		return
	var primary := panels[0]
	if not primary.is_inside_tree():
		return
	var tree := Engine.get_main_loop() as SceneTree
	var pb: Node = tree.root.get_node_or_null("PlatformBridge") if tree != null and tree.root != null else null
	var is_mobile: bool = pb != null and pb.has_method("is_mobile_runtime") and bool(pb.call("is_mobile_runtime"))
	if not is_mobile:
		for p in panels:
			p.scale = Vector2.ONE
		return
	var vp_size: Vector2 = primary.get_viewport_rect().size
	if vp_size.x <= 10.0 or vp_size.y <= 10.0:
		return
	var safe: Vector4 = pb.call("get_safe_margins") if pb.has_method("get_safe_margins") else Vector4.ZERO
	var avail_w := maxf(320.0, vp_size.x - safe.x - safe.z - 28.0)
	var avail_h := maxf(240.0, vp_size.y - safe.y - safe.w - 28.0)
	var base_size := _resolve_panel_base_size(primary)
	if base_size.x <= 10.0 or base_size.y <= 10.0:
		return
	var scale_x := (avail_w * target_width_ratio) / base_size.x
	var scale_y := (avail_h * target_height_ratio) / base_size.y
	var factor := clampf(minf(scale_x, scale_y), 0.72, max_scale)
	for p in panels:
		var p_size := _resolve_panel_base_size(p)
		p.pivot_offset = p_size * 0.5
		p.scale = Vector2(factor, factor)


static func _resolve_panel_base_size(ctrl: Control) -> Vector2:
	var s := ctrl.size
	if s.x > 10.0 and s.y > 10.0:
		return s
	var from_offsets := Vector2(ctrl.offset_right - ctrl.offset_left, ctrl.offset_bottom - ctrl.offset_top)
	if from_offsets.x > 10.0 and from_offsets.y > 10.0:
		return from_offsets
	return ctrl.custom_minimum_size
