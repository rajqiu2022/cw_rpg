extends "res://scripts/ui/dialog_box.gd"
## Shared dialogue presentation. DialogPlayer continues to own all story actions.

const ART := preload("res://scripts/ui/lacquer_ui.gd")
const GOLD := Color("#efd39a")
const FRAME_CAPS := Vector2(134, 137)
# Ordinary dialogue does not signal approval or rejection. Alternate two close
# glass tones: top, base, top edge, side edge and bottom edge.
const CHOICE_GLASS := [
	[Color("#354c61bb"), Color("#192b3fbb"), Color("#91acc7b0"), Color("#6a859a96"), Color("#506a84ae")],
	[Color("#3c504eae"), Color("#23312fbf"), Color("#9baea8a0"), Color("#738d8499"), Color("#5d726bb0")],
]
static var _normal_glass: Array[StyleBoxTexture] = []
static var _hover_glass: Array[StyleBoxTexture] = []
# Sample the three vertical bands on one quad so viewport scaling cannot
# expose a gap between them. The corner artwork keeps its aspect ratio.
const FRAME_SHADER := """
shader_type canvas_item;

uniform vec4 source_rect_px;
uniform vec2 cap_source_px;
uniform vec2 cap_screen_uv;
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

void fragment() {
	float bottom_start = 1.0 - cap_screen_uv.y;
	float y;
	if (UV.y < cap_screen_uv.x) {
		y = UV.y / cap_screen_uv.x * cap_source_px.x;
	} else if (UV.y > bottom_start) {
		y = source_rect_px.w - (1.0 - UV.y) / cap_screen_uv.y * cap_source_px.y;
	} else {
		float progress = (UV.y - cap_screen_uv.x) / (bottom_start - cap_screen_uv.x);
		y = mix(cap_source_px.x, source_rect_px.w - cap_source_px.y, progress);
	}
	vec2 source_px = source_rect_px.xy + vec2(UV.x * source_rect_px.z, y);
	COLOR = texture(TEXTURE, source_px * TEXTURE_PIXEL_SIZE) * vertex_tint;
}
"""

@onready var _frame: Control = $Frame
var _frame_material: ShaderMaterial
var _frame_source_size: Vector2
const BUSTS := preload("res://scripts/ui/dialog_busts.gd")
var _speaker_left := false
var _raw_speaker := ""
var _nameplate: Panel
var _nameplate_aspect := 0.275
var _continue_button: TextureButton
var _continue_arrow: Control
var _scroll: ScrollContainer
var _decision_row: BoxContainer
var _decision_buttons: Array[Button] = []
var _has_portrait := false
var _speaker_given := false
var _layout_pending := false
var _layout_revision := 0


func _ready() -> void:
	var action_tex := ART.control_texture(ART.Shape.ACTION)
	if action_tex != null and action_tex.get_width() > 0:
		_nameplate_aspect = action_tex.get_height() / float(action_tex.get_width())
	_nameplate = Panel.new()
	_nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nameplate.add_theme_stylebox_override("panel", ART.surface(ART.Shape.ACTION, 0, Vector4(15, 6, 15, 6)))
	_frame.add_child(_nameplate)
	_frame.move_child(_nameplate, speaker_label.get_index())
	_continue_button = TextureButton.new()
	_continue_button.name = "ContinueButton"
	_continue_button.focus_mode = Control.FOCUS_NONE
	_continue_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_continue_button.tooltip_text = "继续"
	_continue_arrow = _ContinueDownArrow.new()
	_continue_arrow.name = "ContinueDownArrow"
	_continue_button.add_child(_continue_arrow)
	_continue_arrow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_continue_button.mouse_entered.connect(func(): _continue_arrow.set("hovered", true))
	_continue_button.mouse_exited.connect(func(): _continue_arrow.set("hovered", false))
	_continue_button.button_down.connect(func(): _continue_arrow.set("pressed_down", true))
	_continue_button.button_up.connect(func(): _continue_arrow.set("pressed_down", false))
	_continue_button.pressed.connect(DialogPlayer.advance)
	continue_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	continue_hint.text = ""
	continue_hint.hide()
	_frame.add_child(_continue_button)
	_frame.move_child(_continue_button, continue_hint.get_index())

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_frame.add_child(_scroll)
	choices_container.reparent(_scroll, false)
	choices_container.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	choices_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices_container.add_theme_constant_override("separation", 6)
	$Frame/TextPlaceholder.hide()
	super._ready()
	resized.connect(_schedule_layout)


func _insert_art(texture: Texture2D, before: Control) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(rect)
	_frame.move_child(rect, before.get_index())
	return rect


func _load_frame_textures() -> void:
	var region := ART.frame_texture().region
	_frame_source_size = region.size
	var shader := Shader.new()
	shader.code = FRAME_SHADER
	_frame_material = ShaderMaterial.new()
	_frame_material.shader = shader
	_frame_material.set_shader_parameter("source_rect_px", Vector4(
		region.position.x, region.position.y, region.size.x, region.size.y))
	_frame_material.set_shader_parameter("cap_source_px", FRAME_CAPS)
	frame_art.texture = ART.FRAME
	frame_art.stretch_mode = TextureRect.STRETCH_SCALE
	frame_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	frame_art.material = _frame_material


func _set_narration_layout(is_narration: bool) -> void:
	_has_portrait = not is_narration
	portrait_placeholder.hide()
	speaker_label.visible = true
	if speaker_label.text.is_empty() or not _speaker_given:
		var loc := get_node_or_null("/root/LocalizationManager")
		speaker_label.text = String(loc.call("t", "旁白")) if loc != null and loc.has_method("t") else "旁白"


func _on_text_displayed(speaker: String, text: String, has_choices: bool, portrait_path: String) -> void:
	_speaker_given = not speaker.is_empty()
	_raw_speaker = DialogPlayer.get_current_raw_speaker() if DialogPlayer.has_method("get_current_raw_speaker") else ""
	var bust_speaker := _raw_speaker if not _raw_speaker.is_empty() else speaker
	_speaker_left = BUSTS.is_protagonist(bust_speaker)
	super._on_text_displayed(speaker, text, has_choices, "")
	portrait.texture = BUSTS.for_speaker(bust_speaker, portrait_path, get_tree().current_scene, DialogPlayer._current_script, DialogPlayer._current_node)
	portrait.visible = portrait.texture != null
	_has_portrait = portrait.visible
	if continue_hint != null:
		continue_hint.text = ""
		continue_hint.hide()
	_continue_button.visible = not has_choices
	if is_instance_valid(_continue_arrow):
		_continue_arrow.set("hovered", false)
		_continue_arrow.set("pressed_down", false)
	_scroll.visible = has_choices
	_scroll.scroll_vertical = 0
	_schedule_layout()


func _choice_summary(text: String) -> String:
	return text


func _apply_visual_style() -> void:
	UI_THEME.style_label(speaker_label, 26, GOLD)
	speaker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speaker_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	speaker_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	continue_hint.text = ""
	continue_hint.hide()
	text_label.add_theme_color_override("default_color", ART.IVORY)
	text_label.add_theme_constant_override("line_separation", 6)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.scroll_active = true
	text_label.mouse_filter = Control.MOUSE_FILTER_PASS
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait_placeholder.color = Color.TRANSPARENT


func _on_choices_displayed(choices: Array) -> void:
	_clear_choices()
	_scroll.show()
	choices_container.show()
	continue_hint.hide()
	_continue_button.hide()
	# Only an accept/decline pair for the same quest uses these buttons.
	# Mixed menus, investigations and story route choices keep the option list.
	if _is_quest_decision(choices):
		_show_decision_buttons(choices)
		_schedule_layout()
		return
	_ensure_choice_glass()
	for i in choices.size():
		var row := PanelContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.custom_minimum_size.y = 46
		row.add_theme_stylebox_override("panel", _normal_glass[i % CHOICE_GLASS.size()])
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.text = "%d  ·  %s" % [i + 1, str(choices[i].get("text", ""))]
		UI_THEME.style_label(label, 20, ART.IVORY)
		row.add_child(label)
		choices_container.add_child(row)
		_choice_rows.append(row)
		_choice_labels.append(label)
	_schedule_layout()


static func _ensure_choice_glass() -> void:
	if not _normal_glass.is_empty():
		return
	for palette: Array in CHOICE_GLASS:
		_normal_glass.append(_glass_card(palette, false))
		_hover_glass.append(_glass_card(palette, true))


static func _glass_card(palette: Array, hovered: bool) -> StyleBoxTexture:
	# Procedural linear wash; the outer columns and rows form a square 1px
	# bevel at any card width, including wrapped options. No screen blur pass.
	const HEIGHT := 48
	var strip := Image.create_empty(3, HEIGHT, false, Image.FORMAT_RGBA8)
	for y in HEIGHT:
		var amount := smoothstep(0.0, 1.0, float(y) / (HEIGHT - 1))
		var fill: Color = palette[0].lerp(palette[1], amount)
		var rim: Color = palette[2] if y == 0 else (palette[4] if y == HEIGHT - 1 else palette[3])
		if hovered:
			fill = fill.lightened(0.09)
			rim = rim.lightened(0.23)
		strip.set_pixel(0, y, rim)
		strip.set_pixel(1, y, rim if y == 0 or y == HEIGHT - 1 else fill)
		strip.set_pixel(2, y, rim)
	var box := StyleBoxTexture.new()
	box.texture = ImageTexture.create_from_image(strip)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_texture_margin(side, 1.0)
		box.set_content_margin(side, 18.0 if side == SIDE_LEFT or side == SIDE_RIGHT else 10.0)
	return box


func _is_quest_decision(choices: Array) -> bool:
	if choices.size() != 2:
		return false
	var accept: Dictionary = choices[0]
	var decline: Dictionary = choices[1]
	return (accept.has("accept_quest") and accept.get("accept_quest") == decline.get("decline_quest")) \
		or (accept.get("quest_decision") == "accept" and decline.get("quest_decision") == "decline")


func _show_decision_buttons(choices: Array) -> void:
	_decision_row = BoxContainer.new()
	_decision_row.name = "QuestDecisionButtons"
	_decision_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_decision_row.add_theme_constant_override("separation", 12)
	choices_container.add_child(_decision_row)
	for index in choices.size():
		var accept := index == 0
		var button := Button.new()
		button.name = "AcceptQuest" if accept else "DeclineQuest"
		button.text = "%d  ·  %s" % [index + 1, str(choices[index].get("text", ""))]
		button.custom_minimum_size = Vector2(188, 46)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_size_override("font_size", 20)
		button.add_theme_color_override("font_color", Color("#d6e4ce") if accept else Color("#d1d1cc"))
		button.add_theme_color_override("font_hover_color", ART.IVORY)
		button.add_theme_color_override("font_pressed_color", ART.IVORY)
		var normal := _decision_surface(0, Color("#83bf68") if accept else Color("#bf6967"))
		var hover := _decision_surface(1, Color("#9fce7b") if accept else Color("#da8984"))
		var pressed := _decision_surface(2, Color("#73a65f") if accept else Color("#a35553"))
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", pressed)
		button.add_theme_stylebox_override("hover_pressed", pressed)
		var focus := StyleBoxFlat.new()
		focus.draw_center = false
		focus.border_color = Color("#94ad81") if accept else Color("#a5a29b")
		focus.set_border_width_all(1)
		button.add_theme_stylebox_override("focus", focus)
		button.pressed.connect(DialogPlayer.choose.bind(index))
		_decision_row.add_child(button)
		_decision_buttons.append(button)


func _decision_surface(state: int, tint: Color) -> StyleBoxTexture:
	var box := ART.surface(ART.Shape.ACTION, state, Vector4(15, 6, 15, 6))
	box.modulate_color = tint
	return box


func _clear_choices() -> void:
	if is_instance_valid(_decision_row):
		choices_container.remove_child(_decision_row)
		_decision_row.queue_free()
	_decision_row = null
	_decision_buttons.clear()
	for row in _choice_rows:
		choices_container.remove_child(row)
		row.queue_free()
	_choice_rows.clear()
	_choice_labels.clear()
	_choice_rects.clear()
	_hovered_idx = -1


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if choices_container.visible and not _decision_buttons.is_empty():
		# Native Buttons own click, touch, hover and focus. Keep the dialogue's
		# numbered shortcuts without forwarding clicks to the generic rows.
		if event is InputEventKey and event.pressed and not event.echo:
			var index: int = event.keycode - KEY_1
			if index >= 0 and index < _decision_buttons.size():
				get_viewport().set_input_as_handled()
				DialogPlayer.choose(index)
		return
	if not choices_container.visible or _choice_rows.is_empty():
		if (_continue_button.is_visible_in_tree() and event is InputEventMouseButton
				and event.button_index == MOUSE_BUTTON_LEFT and _continue_button.get_global_rect().has_point(event.position)):
			# Let the GUI draw the pressed state and activate on release.
			return
		super._input(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var idx: int = event.keycode - KEY_1
		if idx >= 0 and idx < mini(9, _choice_rows.size()):
			get_viewport().set_input_as_handled()
			DialogPlayer.choose(idx)
			return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		# Re-read live row rectangles after scrolling or resizing; outside the
		# clipped option band can never select a scrolled-off choice.
		_refresh_choice_rects()
		if event is InputEventMouseMotion:
			_update_hover(event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			for i in _choice_rects.size():
				if _choice_rects[i].has_point(event.position):
					get_viewport().set_input_as_handled()
					DialogPlayer.choose(i)
					return


func _refresh_choice_rects() -> void:
	_choice_rects.clear()
	var clipped_to := _scroll.get_global_rect()
	for row in _choice_rows:
		_choice_rects.append(clipped_to.intersection(row.get_global_rect()))


func _update_hover(mouse_pos: Vector2) -> void:
	var next := -1
	for i in _choice_rects.size():
		if _choice_rects[i].has_point(mouse_pos):
			next = i
			break
	if _hovered_idx == next:
		return
	if _hovered_idx >= 0 and _hovered_idx < _choice_rows.size():
		_choice_rows[_hovered_idx].add_theme_stylebox_override("panel", _normal_glass[_hovered_idx % CHOICE_GLASS.size()])
		_choice_labels[_hovered_idx].add_theme_color_override("font_color", ART.IVORY)
	if next >= 0:
		_choice_rows[next].add_theme_stylebox_override("panel", _hover_glass[next % CHOICE_GLASS.size()])
		_choice_labels[next].add_theme_color_override("font_color", GOLD)
	_hovered_idx = next


func _schedule_layout() -> void:
	_layout_revision += 1
	if not _layout_pending:
		_layout_pending = true
		_layout_dialog.call_deferred()


func _layout_dialog() -> void:
	_layout_pending = false
	if not visible:
		return
	var revision := _layout_revision
	var options := _scroll.visible
	var is_mobile := PlatformBridge.is_mobile_runtime()
	var safe := PlatformBridge.get_safe_margins() if is_mobile else Vector4.ZERO
	var safe_w := maxf(320.0, size.x - safe.x - safe.z)
	var narrow := (not is_mobile) and size.x < 900.0
	var width := minf(safe_w - 44.0, 1780.0) if is_mobile else minf(size.x - 32.0, 1320.0)
	var pad := 26.0 if narrow else (68.0 if is_mobile else 58.0)
	var bust_width := minf(width * (0.25 if is_mobile else 0.27), 390.0 if is_mobile else 345.0)
	var portrait_column := bust_width + 14.0 if _has_portrait else 0.0
	var content_left := pad + (portrait_column if _speaker_left else 0.0)
	var content_width := maxf(32.0, width - 2.0 * pad - portrait_column)
	var body_top := 63.0 if narrow else (92.0 if is_mobile else 79.0)
	var bottom_pad := 24.0 if narrow else (38.0 if is_mobile else 34.0)
	_frame.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_set_dialog_text_font_size(21 if narrow else (30 if is_mobile else 25))
	text_label.position = Vector2(content_left, body_top)
	text_label.size.x = content_width
	_scroll.position.x = content_left
	_scroll.size.x = content_width
	for label in _choice_labels:
		label.add_theme_font_size_override("font_size", 18 if narrow else (24 if is_mobile else 20))
	if is_instance_valid(_decision_row):
		var side_by_side := content_width >= 350.0
		_decision_row.vertical = not side_by_side
		var base_decision_w := 240.0 if is_mobile else 188.0
		var button_width := minf(base_decision_w, floorf((content_width - 14.0) / 2.0)) if side_by_side else minf(content_width, base_decision_w)
		for button in _decision_buttons:
			button.add_theme_font_size_override("font_size", 18 if narrow else (24 if is_mobile else 20))
			button.custom_minimum_size.x = button_width
	await get_tree().process_frame
	if revision != _layout_revision or not visible:
		return

	var limit := minf(size.y - safe.y - safe.w - 24.0, maxf(260.0, size.y * (0.64 if (is_mobile and options) else (0.58 if options else (0.52 if is_mobile else 0.48)))))
	var body_height := clampf(float(text_label.get_content_height()) + 6.0, 40.0 if is_mobile else 34.0, maxf(40.0 if is_mobile else 34.0, minf(190.0 if (is_mobile and not options) else (145.0 if options else 180.0), limit - body_top - (104.0 if options else 74.0))))
	var options_top := body_top + body_height + (14.0 if is_mobile else 10.0)
	var rows_height := clampf(choices_container.get_combined_minimum_size().y, 54.0 if is_mobile else 46.0, maxf(54.0 if is_mobile else 46.0, limit - options_top - bottom_pad))
	var art_scale := width / _frame_source_size.x
	var frame_minimum := (FRAME_CAPS.x + FRAME_CAPS.y) * art_scale + (60.0 if is_mobile else 48.0)
	var content_height := options_top + rows_height + bottom_pad if options else body_top + body_height + bottom_pad + (54.0 if is_mobile else 44.0)
	var height := maxf(frame_minimum, content_height)
	var frame_x := safe.x + (safe_w - width) * 0.5 if is_mobile else (size.x - width) * 0.5
	var bottom_margin := (safe.w + 18.0) if is_mobile else (16.0 if narrow else 32.0)
	_frame.position = Vector2(frame_x, size.y - height - bottom_margin)
	_frame.size = Vector2(width, height)
	_frame_material.set_shader_parameter("cap_screen_uv", FRAME_CAPS * art_scale / height)
	if _has_portrait:
		var aspect := portrait.texture.get_width() / float(portrait.texture.get_height())
		var short_dialog_height := maxf(frame_minimum, body_top + (40.0 if is_mobile else 34.0) + bottom_pad + (54.0 if is_mobile else 44.0))
		var bust_height := short_dialog_height * 1.30
		var bust_size := Vector2(minf(bust_width, bust_height * aspect), bust_height)
		var bust_x := pad if _speaker_left else width - pad - bust_size.x
		_set_art_rect(portrait, Rect2(Vector2(bust_x, height - bust_height - short_dialog_height / 30.0), bust_size))
	var base_width := 135.0 if narrow else (204.0 if is_mobile else 170.0)
	var base_height := base_width * _nameplate_aspect
	var max_plaque_width := minf(content_width, 280.0 if narrow else (420.0 if is_mobile else 340.0))
	var name_font_size := 20 if narrow else (30 if is_mobile else 26)
	var name_font := speaker_label.get_theme_font("font")
	var measured_w := 0.0
	if name_font != null and not speaker_label.text.is_empty():
		measured_w = name_font.get_string_size(speaker_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_font_size).x
		if measured_w + 36.0 > max_plaque_width:
			name_font_size = 18 if narrow else (25 if is_mobile else 22)
			measured_w = name_font.get_string_size(speaker_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_font_size).x
	var plaque_width := clampf(measured_w + 44.0, base_width, max_plaque_width)
	var plaque_size := Vector2(plaque_width, base_height)
	var ornament_clearance := 176.0 * art_scale
	var name_x := maxf(content_left, ornament_clearance)
	var raw_spk_check := _raw_speaker if not _raw_speaker.is_empty() else speaker_label.text
	if _speaker_given and not _speaker_left and raw_spk_check not in ["旁白", "旧船单", "Narrator"]:
		name_x = minf(content_left + content_width, width - ornament_clearance) - plaque_width
	_set_art_rect(_nameplate, Rect2(Vector2(name_x, 16.0 if narrow else (24.0 if is_mobile else 22.0)), plaque_size))
	speaker_label.add_theme_font_size_override("font_size", name_font_size)
	speaker_label.position = _nameplate.position + Vector2(14, 0)
	speaker_label.size = plaque_size - Vector2(28, 0)
	text_label.size = Vector2(content_width, body_height)
	_scroll.position = Vector2(content_left, options_top)
	_scroll.size = Vector2(content_width, rows_height)
	var action_size := Vector2(54, 48) if narrow else (Vector2(84, 70) if is_mobile else Vector2(66, 54))
	var action_inset := maxf(pad + (38.0 if is_mobile else 30.0), 162.0 * art_scale)
	var action_bottom_lift := 14.0 if is_mobile else 10.0
	_continue_button.position = Vector2(minf(width - action_inset, content_left + content_width) - action_size.x, height - bottom_pad - action_size.y - action_bottom_lift)
	_continue_button.size = action_size
	continue_hint.position = _continue_button.position
	continue_hint.size = action_size
	continue_hint.hide()


func _set_art_rect(control: Control, bounds: Rect2) -> void:
	control.position = bounds.position
	control.size = bounds.size


## 对话继续指示器：金黄色向下按动动画箭头（舒缓下按 → 轻压停顿 → 柔和回弹）
class _ContinueDownArrow extends Control:
	const CYCLE_SEC := 1.48
	var hovered: bool = false
	var pressed_down: bool = false
	var _elapsed: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(true)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_elapsed = fmod(_elapsed + delta, CYCLE_SEC)
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 2.0 or h <= 2.0:
			return
		var t := _elapsed / CYCLE_SEC
		# 非对称按压曲线：0.00~0.42 舒缓下按，0.42~0.58 按实微停，0.58~1.00 柔和回弹
		var press: float = 0.0
		if t < 0.42:
			var u := t / 0.42
			press = u * u * (3.0 - 2.0 * u)
		elif t < 0.58:
			press = 1.0
		else:
			var u := (t - 0.58) / 0.42
			press = 1.0 - (u * u * (3.0 - 2.0 * u))
		if pressed_down:
			press = 1.15

		var unit := minf(w, h)
		var travel := unit * 0.14
		var cx := w * 0.5
		var cy := h * 0.45 + press * travel

		# 按到最低点时轻微纵向压实 + 横向舒展，增强“往下按”的触感
		var sx := 1.0 + 0.06 * clampf(press, 0.0, 1.0)
		var sy := 1.0 - 0.09 * clampf(press, 0.0, 1.0)
		var glow_boost := 0.20 + 0.18 * clampf(press, 0.0, 1.0) + (0.14 if hovered else 0.0)

		# 底部按压微影槽（随下按略微收紧发亮）
		var shadow_y := h * 0.79
		var shadow_rx := unit * (0.23 + 0.04 * clampf(press, 0.0, 1.0))
		draw_line(
			Vector2(cx - shadow_rx, shadow_y),
			Vector2(cx + shadow_rx, shadow_y),
			Color(1.0, 0.84, 0.32, 0.24 + 0.26 * clampf(press, 0.0, 1.0)),
			maxf(2.0, unit * 0.045),
			true
		)

		# 柔和暖金底晕
		draw_circle(Vector2(cx, cy + unit * 0.02), unit * 0.34, Color(1.0, 0.80, 0.22, glow_boost * 0.34))
		draw_circle(Vector2(cx, cy + unit * 0.02), unit * 0.22, Color(1.0, 0.86, 0.36, glow_boost * 0.46))

		# 向下实体箭头多边形（经典厚实带杆向下的尖头，居中平衡）
		var half_stem := unit * 0.105 * sx
		var half_head := unit * 0.275 * sx
		var top_y := cy - unit * 0.24 * sy
		var shoulder_y := cy + unit * 0.01 * sy
		var tip_y := cy + unit * 0.27 * sy

		var pts := PackedVector2Array([
			Vector2(cx - half_stem, top_y),
			Vector2(cx + half_stem, top_y),
			Vector2(cx + half_stem, shoulder_y),
			Vector2(cx + half_head, shoulder_y),
			Vector2(cx, tip_y),
			Vector2(cx - half_head, shoulder_y),
			Vector2(cx - half_stem, shoulder_y),
		])

		# 底层投影（微向下偏，增加立体浮起感）
		var drop_pts := PackedVector2Array()
		drop_pts.resize(pts.size())
		for i in pts.size():
			drop_pts[i] = pts[i] + Vector2(0.0, maxf(1.8, unit * 0.04))
		draw_colored_polygon(drop_pts, Color(0.08, 0.05, 0.02, 0.65))

		# 主体金黄色填充
		var fill_color := Color("#ffe066") if hovered else Color("#ffd23f")
		draw_colored_polygon(pts, fill_color)

		# 上半部淡金高光切面（增强质感）
		var highlight := PackedVector2Array([
			Vector2(cx - half_stem * 0.72, top_y + unit * 0.03 * sy),
			Vector2(cx + half_stem * 0.72, top_y + unit * 0.03 * sy),
			Vector2(cx + half_stem * 0.72, shoulder_y + unit * 0.03 * sy),
			Vector2(cx + half_head * 0.56, shoulder_y + unit * 0.03 * sy),
			Vector2(cx, cy + unit * 0.14 * sy),
			Vector2(cx - half_head * 0.56, shoulder_y + unit * 0.03 * sy),
			Vector2(cx - half_stem * 0.72, shoulder_y + unit * 0.03 * sy),
		])
		draw_colored_polygon(highlight, Color(1.0, 0.97, 0.78, 0.42))

		# 深棕描边，保证在深蓝对话底板上边缘锐利清晰
		var outline := PackedVector2Array()
		outline.append_array(pts)
		outline.append(pts[0])
		draw_polyline(outline, Color("#3a2106"), maxf(2.0, unit * 0.045), true)
