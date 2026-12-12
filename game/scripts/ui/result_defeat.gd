extends Control

const UI_THEME := preload("res://scripts/ui/wuxia_theme.gd")
const LACQUER := preload("res://scripts/ui/lacquer_ui.gd")
const FORMAL_BACKGROUND_PATH := "res://art/ui/system/ui_result_panel_formal_v1.png"
const TITLE_ART_PATH := "res://art/ui/title/title_defeat_v1.png"
const DEFEAT_MUSIC := "res://art/audio/bgm/result_defeat_zither_20261209.wav"
const BTN_NORMAL := preload("res://art/ui/button/btn_menu_frame_normal.png")
const BTN_HOVER := preload("res://art/ui/button/btn_menu_frame_hover.png")
const BTN_PRESSED := preload("res://art/ui/button/btn_menu_frame_pressed.png")
const INPUT_GUARD_SECONDS := 1.0

@onready var bg: ColorRect = $Bg
@onready var title: Label = $Title
@onready var subtitle: RichTextLabel = $Subtitle
@onready var btn_back: Button = %BtnBack

var _formal_background_active: bool = false
var _elapsed: float = 0.0
var _exiting: bool = false
var _is_sparring: bool = false


func _ready() -> void:
	_install_formal_background()
	_install_title_art()
	var payload := SceneRouter.get_result_payload()
	var mode := StringName(payload.get("battle_mode", &""))
	_is_sparring = mode == &"sparring"

	_play_defeat_audio()
	_fill_subtitle(payload, mode)
	_apply_visual_style()
	btn_back.pressed.connect(_on_safe_retreat_pressed)
	call_deferred("_polish_lacquer_layout")

	# 优雅淡入动画，确保玩家清晰感知战斗失败
	modulate = Color(1, 1, 1, 0)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.42).set_trans(Tween.TRANS_SINE)


func _process(delta: float) -> void:
	_elapsed += minf(delta, 0.05)


func _is_en() -> bool:
	var loc := get_node_or_null("/root/LocalizationManager")
	return loc != null and loc.has_method("is_chinese_locale") and not bool(loc.call("is_chinese_locale"))


func _play_defeat_audio() -> void:
	if not _is_sparring:
		AudioManager.play_music_sting(DEFEAT_MUSIC)


func _fill_subtitle(payload: Dictionary, mode: StringName) -> void:
	var en := _is_en()
	var enemy_name := String(payload.get("enemy_name", "")).replace("[", "[lb]")

	if _is_sparring:
		var training := int(payload.get("training", 0))
		var opponent := String(payload.get("opponent_name", "江湖同道")).replace("[", "[lb]")
		var name_text := "[color=#c5e5ff]%s[/color]" % opponent
		if en:
			subtitle.text = ("Defeated in sparring by %s.\n[color=#83dec1]Gained %d Insight[/color]" % [name_text, training]) if training > 0 else ("Defeated in sparring by %s.\nRefine your martial arts and challenge again." % name_text)
		elif training > 0:
			subtitle.text = "与 %s 切磋落败，有所领悟\n[color=#83dec1]获得阅历 %d 点[/color]\n[color=#adb8bf][font_size=19]见识奖励仅首次落败可得[/font_size][/color]" % [name_text, training]
		else:
			subtitle.text = "与 %s 切磋落败\n本次没有额外奖励，可调整招式后再试" % name_text
		return

	var lines: Array[String] = []
	if mode == &"bounty":
		var escape: Variant = payload.get("bounty_escape", {})
		var msg := String((escape as Dictionary).get("message", "通缉犯趁乱脱身，需重查线报后再追。")) if escape is Dictionary else "通缉犯趁乱脱身，需重查线报后再追。"
		lines.append("[color=#f5d99e][font_size=22]%s[/font_size][/color]" % msg.replace("[", "[lb]"))
	else:
		if en:
			var lead := ("Overwhelmed by %s — retreat safely to recover." % enemy_name) if not enemy_name.is_empty() else "Defeated in battle — retreat safely and grow stronger."
			lines.append("[color=#f5d99e][font_size=21]%s[/font_size][/color]" % lead)
		else:
			var lead := ("力战「%s」不敌，大侠暂且退避疗伤。" % enemy_name) if not enemy_name.is_empty() else "一时失利，胜败乃兵家常事，大侠暂且退避疗伤。"
			lines.append("[color=#f5d99e][font_size=22]%s[/font_size][/color]" % lead)

	if enemy_name == "赵无忌":
		if en:
			lines.append("[font_size=17][color=#e8c57c]• Break his armor:[/color] Open with Linxi Sword Form II, then follow up while his guard is down.")
			lines.append("[color=#e8c57c]• Build up first:[/color] Train in the Linxi bandit cave or on the Zhuwei Hunting Trail; practice Breathwork and bring armor and medicine.[/font_size]")
		else:
			lines.append("[font_size=18][color=#e8c57c]• 破甲后追击：[/color]先用林西剑法二式挑开铁甲，再趁隙出剑。")
			lines.append("[color=#e8c57c]• 暂避历练：[/color]先去林西山道洞窟或竹尾猎径练功，研习吐纳术，换护具、备伤药再来。[/font_size]")
	elif en:
		lines.append("[font_size=17][color=#e8c57c]• Level Up:[/color] Defeat roadside bandits or spar to boost HP, Qi & stats.")
		lines.append("[color=#e8c57c]• Martial Arts (K):[/color] Spend Insight to upgrade skills, and guard when health is low.")
		lines.append("[color=#e8c57c]• Gear & Medicine (C):[/color] Equip/forge better weapons & armor, and stock healing salves.[/font_size]")
	else:
		lines.append("[font_size=18][color=#e8c57c]• 历练练级：[/color]可于山道野外清匪、做支线或切磋同道积攒经验提升气血根骨。")
		lines.append("[color=#e8c57c]• 精进武功（K）：[/color]消耗阅历研习招式与心法，气血吃紧时可先防御减伤。")
		lines.append("[color=#e8c57c]• 整备装备与丹药（C）：[/color]穿戴强化兵器甲胄与饰品，并赴药铺备足金创药。[/font_size]")

	var dynamic_hint := _build_dynamic_player_hint(en)
	if not dynamic_hint.is_empty():
		lines.append("[font_size=17][color=#7ee8c4]★ %s[/color][/font_size]" % dynamic_hint)

	subtitle.text = "\n".join(lines)


func _build_dynamic_player_hint(en: bool) -> String:
	var hints: Array[String] = []
	if GameState != null:
		var pts: int = GameState.training_points_available
		if pts >= 15:
			hints.append(("Unused Insight: %d pts — upgrade skills!" % pts) if en else ("当前有 %d 点可用阅历，可先研习升级武功！" % pts))
	if Inventory != null:
		if Inventory.get_equipped(Equipment.Slot.WEAPON) == null:
			hints.append("No weapon equipped — open Bag (C)!" if en else "尚未装备兵器，请先打开角色行囊穿戴！")
		elif Inventory.get_equipped(Equipment.Slot.ARMOR) == null:
			hints.append("No armor equipped — gear up first!" if en else "尚未穿戴护甲，建议先整备衣甲！")
	return " ".join(hints)


func _polish_lacquer_layout() -> void:
	if not is_instance_valid(self):
		return
	var en := _is_en()
	var frame := get_node_or_null("LacquerResultFrame") as Control
	if _is_sparring or frame == null:
		return
	# 正式战败将文字设为柔和行距并居中显示，避免超出卷框
	subtitle.add_theme_font_size_override("normal_font_size", 19)
	subtitle.add_theme_constant_override("line_spacing", 5)

	# 将底部的「返回」按钮与新增的「返回主菜单 / 读档」并排摆放，先清除 ART.caption 挂载的旧贴图子标签避免叠字
	for child in btn_back.get_children():
		child.queue_free()
	btn_back.icon = null
	btn_back.text = "Recover & Retreat" if en else "疗伤退回安全处"
	btn_back.add_theme_font_size_override("font_size", 19)
	btn_back.add_theme_color_override("font_color", Color("#f8e6b8"))
	btn_back.position = Vector2(215, 523)
	btn_back.size = Vector2(275, 62)

	var btn_menu := Button.new()
	btn_menu.name = "BtnReturnMenu"
	btn_menu.text = "Title / Load Save" if en else "返回主菜单 / 读档"
	btn_menu.custom_minimum_size = Vector2(275, 62)
	btn_menu.position = Vector2(530, 523)
	btn_menu.size = Vector2(275, 62)
	LACQUER.style_button(btn_menu)
	btn_menu.add_theme_font_size_override("font_size", 19)
	btn_menu.pressed.connect(_on_main_menu_pressed)
	frame.add_child(btn_menu)


func _install_formal_background() -> void:
	if not ResourceLoader.exists(FORMAL_BACKGROUND_PATH):
		return
	var texture: Texture2D = load(FORMAL_BACKGROUND_PATH) as Texture2D
	if texture == null:
		return
	var formal_background: TextureRect = TextureRect.new()
	formal_background.name = "FormalBackground"
	formal_background.texture = texture
	formal_background.modulate = Color.WHITE
	formal_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	formal_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	formal_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	formal_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(formal_background)
	move_child(formal_background, 0)
	_formal_background_active = true


func _install_title_art() -> void:
	if not ResourceLoader.exists(TITLE_ART_PATH) or title == null:
		return
	var title_art := TextureRect.new()
	title_art.name = "TitleArt"
	title_art.texture = load(TITLE_ART_PATH) as Texture2D
	title_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_art.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title_art.position = Vector2(-320, 150)
	title_art.size = Vector2(640, 220)
	title_art.pivot_offset = title_art.size * 0.5
	title_art.modulate = Color(1, 1, 1, 0.98)
	add_child(title_art)
	title.visible = false


func _apply_visual_style() -> void:
	if bg != null:
		bg.visible = not _formal_background_active
	UI_THEME.style_label(title, 112, Color(0.68, 0.24, 0.28, 1.0))
	subtitle.add_theme_color_override("default_color", UI_THEME.MUTED)
	btn_back.add_theme_font_size_override("font_size", 20)
	btn_back.add_theme_color_override("font_color", UI_THEME.TEXT)
	btn_back.add_theme_color_override("font_hover_color", Color.WHITE)
	btn_back.add_theme_color_override("font_pressed_color", UI_THEME.GOLD_LIGHT)
	btn_back.add_theme_stylebox_override("normal", _button_style(BTN_NORMAL))
	btn_back.add_theme_stylebox_override("hover", _button_style(BTN_HOVER))
	btn_back.add_theme_stylebox_override("pressed", _button_style(BTN_PRESSED))
	btn_back.add_theme_stylebox_override("focus", _button_style(BTN_HOVER))
	btn_back.icon = null
	btn_back.alignment = HORIZONTAL_ALIGNMENT_CENTER


func _button_style(texture: Texture2D) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.texture_margin_left = 24.0
	style.texture_margin_top = 12.0
	style.texture_margin_right = 24.0
	style.texture_margin_bottom = 12.0
	style.content_margin_left = 20.0
	style.content_margin_top = 8.0
	style.content_margin_right = 20.0
	style.content_margin_bottom = 8.0
	return style


func _input(event: InputEvent) -> void:
	if _exiting or _elapsed < INPUT_GUARD_SECONDS:
		return
	if event.is_action_pressed("ui_confirm"):
		get_viewport().set_input_as_handled()
		_on_safe_retreat_pressed()


func _on_safe_retreat_pressed() -> void:
	if _exiting or _elapsed < 0.35:
		return
	_exiting = true
	var payload: Dictionary = SceneRouter.get_result_payload()
	if not _is_sparring:
		SceneRouter.recover_party_after_defeat()
		SceneRouter.mark_defeat_safe_retreat(2.5)
	var return_scene: StringName = payload.get("return_scene", &"")
	if String(return_scene) != "":
		var action := "dialog:sparring_farewell" if _is_sparring else ""
		SceneRouter.return_from_battle_payload(payload, action)
	else:
		SceneRouter.go_field_smart(SceneRouter.START_FIELD_SCENE)


func _on_main_menu_pressed() -> void:
	if _exiting or _elapsed < 0.35:
		return
	_exiting = true
	SceneRouter.go_main_menu()
