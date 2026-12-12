extends Node

## 微信小游戏 / Web 运行时最小平台桥。
##
## 这里不直接依赖微信 JS SDK，保持桌面与普通 Web 仍可运行。微信官方
## 通用引擎转换工具负责触摸事件、屏幕和 WASM 胶水适配；本桥负责游戏
## 自己必须统一处理的生命周期、首次用户手势、暂停存档和安全区信息。

signal user_gesture_detected
signal application_paused
signal application_resumed
signal safe_area_changed(rect: Rect2i)

const WECHAT_TRIAL_MAX_CHAPTER := 3
const UI_FONT_PATH := "res://art/fonts/LXGWWenKaiLite-Regular.ttf"
const OVERSEAS_UNLOCK_SCRIPT := preload("res://scripts/platform/overseas_unlock_manager.gd")
const UNLOCK_DIALOG_SCRIPT := preload("res://scripts/ui/full_game_unlock_dialog.gd")

var _user_gesture_seen := false
var _last_safe_area := Rect2i()
var _pause_save_in_progress := false
var _checkpoint_saves_suspended := false
var _bundled_ui_font: Font = null
var _bundled_ui_font_bold: FontVariation = null
var _overseas_unlock: Node = null


func _init() -> void:
	# Web/小游戏没有可依赖的中文系统字体。ThemeDB fallback会覆盖所有
	# 没有显式字体的Label、Button和RichTextLabel。
	_bundled_ui_font = load(UI_FONT_PATH) as Font
	if _bundled_ui_font != null:
		# The bundled WenKai face has only a Regular master. A restrained synthetic
		# embolden keeps Chinese strokes clear on bright battle art; for Latin/English
		# locales use a lighter embolden so English text remains crisp and readable.
		_bundled_ui_font_bold = FontVariation.new()
		_bundled_ui_font_bold.base_font = _bundled_ui_font
		_bundled_ui_font_bold.variation_embolden = 0.55 if TranslationServer.get_locale().begins_with("zh") else 0.15
		ThemeDB.fallback_font = _bundled_ui_font_bold


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(true)
	_last_safe_area = get_safe_area()
	get_tree().root.size_changed.connect(_on_viewport_size_changed)
	get_tree().node_added.connect(_on_node_added)
	_update_responsive_aspect()
	_apply_font_recursive(get_tree().root)
	_overseas_unlock = OVERSEAS_UNLOCK_SCRIPT.new()
	add_child(_overseas_unlock)
	var loc_mgr := get_node_or_null("/root/LocalizationManager")
	if loc_mgr != null and loc_mgr.has_signal("locale_changed"):
		loc_mgr.locale_changed.connect(_on_locale_changed)


func _update_responsive_aspect() -> void:
	## 适配 16:10（Steam Deck 1280x800）与 21:9 超宽屏，消除黑边；极端比例保持 KEEP 避免裁切。
	var win := get_tree().root
	if win == null:
		return
	var sz := Vector2(win.size)
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	var ratio := sz.x / sz.y
	if ratio >= 1.55 and ratio <= 2.45:
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	else:
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP


func _on_locale_changed(new_locale: String) -> void:
	if _bundled_ui_font_bold != null:
		_bundled_ui_font_bold.variation_embolden = 0.55 if new_locale.begins_with("zh") else 0.15
	_apply_font_recursive(get_tree().root)


func _on_node_added(node: Node) -> void:
	if node is Control:
		_apply_font_to_control(node as Control)


func _apply_font_recursive(node: Node) -> void:
	if node is Control:
		_apply_font_to_control(node as Control)
	for child in node.get_children():
		_apply_font_recursive(child)


func _apply_font_to_control(control: Control) -> void:
	if _bundled_ui_font_bold == null:
		return
	control.add_theme_font_override("font", _bundled_ui_font_bold)
	if control is RichTextLabel:
		for font_name in [&"normal_font", &"bold_font", &"italics_font", &"bold_italics_font", &"mono_font"]:
			(control as RichTextLabel).add_theme_font_override(font_name, _bundled_ui_font_bold)


func _input(event: InputEvent) -> void:
	if _user_gesture_seen:
		return
	var pressed_pointer: bool = (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventScreenTouch and event.pressed)
	var pressed_key: bool = event is InputEventKey and event.pressed and not event.echo
	if pressed_pointer or pressed_key:
		_user_gesture_seen = true
		user_gesture_detected.emit()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_handle_application_paused()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			_handle_application_resumed()


func is_web_runtime() -> bool:
	return OS.has_feature("web")


func is_mobile_runtime() -> bool:
	return (
		OS.has_feature("mobile")
		or OS.has_feature("android")
		or OS.has_feature("ios")
		or "--mobile-preview" in OS.get_cmdline_user_args()
	)


func is_wechat_trial_build() -> bool:
	return OS.has_feature("wechat_trial")


func ambient_animation_density() -> float:
	## Environment animation is decorative. Preserve gameplay and UI budgets on
	## Web/WeChat/Mobile and honor the user's graphics quality preset on desktop.
	var base := 1.0
	if is_wechat_trial_build():
		base = 0.55
	elif is_web_runtime():
		base = 0.70
	elif is_mobile_runtime():
		base = 0.75
	var sm := get_node_or_null("/root/SettingsManager")
	if sm != null and sm.has_method("get_ambient_density_multiplier"):
		base *= float(sm.call("get_ambient_density_multiplier"))
	return clampf(base, 0.25, 1.0)


func has_user_gesture() -> bool:
	return _user_gesture_seen or not is_web_runtime()


func get_overseas_unlock() -> Node:
	return _overseas_unlock


func is_overseas_trial_gate_active() -> bool:
	return _overseas_unlock != null and bool(_overseas_unlock.call("is_trial_gate_enabled")) and not bool(_overseas_unlock.call("is_full_game_unlocked"))


func is_full_game_unlocked() -> bool:
	if _overseas_unlock != null:
		return bool(_overseas_unlock.call("is_full_game_unlocked"))
	return true


func open_full_game_unlock_modal(on_unlocked: Callable = Callable()) -> void:
	if get_tree() == null or get_tree().root == null:
		return
	var existing := get_tree().root.get_node_or_null("FullGameUnlockDialog")
	if existing != null:
		return
	request_checkpoint_save()
	var dlg := UNLOCK_DIALOG_SCRIPT.new()
	dlg.set("on_unlocked_callback", on_unlocked)
	get_tree().root.add_child(dlg)


func max_playable_chapter() -> int:
	var cap := WECHAT_TRIAL_MAX_CHAPTER if is_wechat_trial_build() else 999
	if is_overseas_trial_gate_active():
		cap = mini(cap, int(_overseas_unlock.call("max_playable_chapter")))
	return cap


func is_chapter_allowed(chapter: int) -> bool:
	return chapter <= max_playable_chapter()


func is_scene_allowed(scene_id: String) -> bool:
	if scene_id.is_empty():
		return true
	if not is_wechat_trial_build() and not is_overseas_trial_gate_active():
		return true
	var chapter_pattern := RegEx.new()
	chapter_pattern.compile("^ch([0-9]+)_")
	var matched := chapter_pattern.search(scene_id)
	if matched != null:
		return is_chapter_allowed(int(matched.get_string(1)))
	# 海外前两章试玩拦截进入第3章及以后的大型开放城市/东大陆区域
	if is_overseas_trial_gate_active():
		for locked_prefix in ["openworld_bianzhou", "openworld_xiangzhou", "openworld_jinling", "openworld_bailu", "openworld_wudang", "east_mainland"]:
			if scene_id.begins_with(locked_prefix):
				return false
	return true


func is_action_allowed(action: String) -> bool:
	if (not is_wechat_trial_build() and not is_overseas_trial_gate_active()) or action.is_empty():
		return true
	if action.begins_with("scene:"):
		return is_scene_allowed(action.trim_prefix("scene:"))
	return true


func get_safe_area() -> Rect2i:
	var viewport_size := get_viewport().get_visible_rect().size
	var full := Rect2i(Vector2i.ZERO, Vector2i(roundi(viewport_size.x), roundi(viewport_size.y)))
	# 桌面端模拟刘海/挖孔与底部手势条，便于 20:9 手机横屏实机验收。
	if "--simulate-notch" in OS.get_cmdline_user_args() and full.size.x > 200 and full.size.y > 200:
		var side_inset := 72
		var bottom_inset := 24
		return Rect2i(side_inset, 0, full.size.x - side_inset * 2, full.size.y - bottom_inset)
	# 桌面端（Windows / macOS / Linux）无手机刘海安全区；DisplayServer.get_display_safe_area()
	# 在多显示器或高分缩放桌面下会返回全局屏幕偏移（如 2160, 768），导致左上角 HUD 错位。
	if not is_mobile_runtime():
		return full
	var platform_rect := DisplayServer.get_display_safe_area()
	if platform_rect.size.x <= 0 or platform_rect.size.y <= 0:
		return full
	var win_size := DisplayServer.window_get_size()
	if win_size.x > 0 and win_size.y > 0 and full.size.x > 0 and full.size.y > 0:
		var sx := float(full.size.x) / float(win_size.x)
		var sy := float(full.size.y) / float(win_size.y)
		var mapped := Rect2i(
			roundi(float(platform_rect.position.x) * sx),
			roundi(float(platform_rect.position.y) * sy),
			roundi(float(platform_rect.size.x) * sx),
			roundi(float(platform_rect.size.y) * sy)
		)
		var clipped := mapped.intersection(full)
		if clipped.size.x > 0 and clipped.size.y > 0:
			return clipped
	if platform_rect.size.x > full.size.x * 2 or platform_rect.size.y > full.size.y * 2:
		return full
	return platform_rect.intersection(full)


func get_safe_margins() -> Vector4:
	var full_size := Vector2i(roundi(get_viewport().get_visible_rect().size.x), roundi(get_viewport().get_visible_rect().size.y))
	var safe := get_safe_area()
	return Vector4(
		float(safe.position.x),
		float(safe.position.y),
		float(maxi(0, full_size.x - safe.end.x)),
		float(maxi(0, full_size.y - safe.end.y))
	)


func set_checkpoint_saves_suspended(suspended: bool) -> void:
	_checkpoint_saves_suspended = suspended


func is_checkpoint_saves_suspended() -> bool:
	return _checkpoint_saves_suspended


func request_checkpoint_save() -> bool:
	if _checkpoint_saves_suspended:
		return false
	if _pause_save_in_progress:
		return false
	if not is_instance_valid(GameState.player):
		return false
	if String(SceneRouter.get_current_field_id()).is_empty():
		return false
	_pause_save_in_progress = true
	var ok := SaveManager.save_to_slot(SaveManager.active_slot)
	_pause_save_in_progress = false
	return ok


func _handle_application_paused() -> void:
	request_checkpoint_save()
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("pause_for_platform"):
		audio.call("pause_for_platform")
	application_paused.emit()


func _handle_application_resumed() -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("resume_after_platform"):
		audio.call("resume_after_platform")
	application_resumed.emit()


func _on_viewport_size_changed() -> void:
	_update_responsive_aspect()
	var current := get_safe_area()
	if current == _last_safe_area:
		return
	_last_safe_area = current
	safe_area_changed.emit(current)
