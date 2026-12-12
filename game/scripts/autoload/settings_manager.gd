extends Node
## 全局系统设置管理（音频、语音对话开关、画质/显示、语言地区自动检测）。
##
## 统一持久化至 `user://settings.cfg`，启动时自动恢复并实时生效。

signal settings_changed

const SETTINGS_PATH := "user://settings.cfg"

const RESOLUTIONS := [
	Vector2i(1920, 1080),
	Vector2i(1600, 900),
	Vector2i(1280, 720),
	Vector2i(1280, 800),
	Vector2i(2560, 1440),
]

const FPS_OPTIONS := [60, 120, 30, 0] # 0 = 不限

# 音频
var bgm_volume: float = 0.40
var sfx_volume: float = 1.00
var dialog_voice_enabled: bool = true

# 画质与显示
var display_mode: String = "windowed" # windowed / fullscreen / exclusive_fullscreen
var resolution: Vector2i = Vector2i(1920, 1080)
var vsync_enabled: bool = true
var fps_limit: int = 60
var quality_preset: String = "high" # high / medium / low

# 语言（默认跟随当前系统/地区）
var language_mode: String = "auto" # auto / zh_CN / en


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	apply_all()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	bgm_volume = clampf(float(cfg.get_value("audio", "bgm_volume", 0.40)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 1.00)), 0.0, 1.0)
	dialog_voice_enabled = bool(cfg.get_value("audio", "dialog_voice_enabled", true))

	display_mode = String(cfg.get_value("graphics", "display_mode", "windowed"))
	if display_mode not in ["windowed", "fullscreen", "exclusive_fullscreen"]:
		display_mode = "windowed"
	var res_w := int(cfg.get_value("graphics", "res_w", 1920))
	var res_h := int(cfg.get_value("graphics", "res_h", 1080))
	resolution = Vector2i(maxi(800, res_w), maxi(600, res_h))
	vsync_enabled = bool(cfg.get_value("graphics", "vsync_enabled", true))
	fps_limit = int(cfg.get_value("graphics", "fps_limit", 60))
	if fps_limit not in FPS_OPTIONS:
		fps_limit = 60
	quality_preset = String(cfg.get_value("graphics", "quality_preset", "high"))
	if quality_preset not in ["high", "medium", "low"]:
		quality_preset = "high"

	language_mode = String(cfg.get_value("locale", "language_mode", "auto"))
	if language_mode not in ["auto", "zh_CN", "zh_TW", "en"]:
		language_mode = "auto"


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("audio", "bgm_volume", bgm_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "dialog_voice_enabled", dialog_voice_enabled)

	cfg.set_value("graphics", "display_mode", display_mode)
	cfg.set_value("graphics", "res_w", resolution.x)
	cfg.set_value("graphics", "res_h", resolution.y)
	cfg.set_value("graphics", "vsync_enabled", vsync_enabled)
	cfg.set_value("graphics", "fps_limit", fps_limit)
	cfg.set_value("graphics", "quality_preset", quality_preset)

	cfg.set_value("locale", "language_mode", language_mode)
	cfg.set_value("locale", "language", resolve_effective_locale())
	cfg.save(SETTINGS_PATH)


func reset_to_defaults() -> void:
	bgm_volume = 0.40
	sfx_volume = 1.00
	dialog_voice_enabled = true
	display_mode = "windowed"
	resolution = Vector2i(1920, 1080)
	vsync_enabled = true
	fps_limit = 60
	quality_preset = "high"
	language_mode = "auto"
	apply_all()
	save_settings()


func resolve_effective_locale() -> String:
	if language_mode in ["zh_CN", "zh_TW", "en"]:
		return language_mode
	var os_loc := OS.get_locale().to_lower()
	if os_loc.begins_with("zh"):
		if "tw" in os_loc or "hk" in os_loc or "mo" in os_loc or "hant" in os_loc:
			return "zh_TW"
		return "zh_CN"
	return "en"


func get_ambient_density_multiplier() -> float:
	match quality_preset:
		"low":
			return 0.40
		"medium":
			return 0.70
		_:
			return 1.00


func apply_all() -> void:
	apply_audio()
	apply_graphics()
	apply_language()
	settings_changed.emit()


func apply_audio() -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.call("set_bgm_volume", bgm_volume)
		audio.call("set_sfx_volume", sfx_volume)
		if audio.has_method("set_dialog_voice_enabled"):
			audio.call("set_dialog_voice_enabled", dialog_voice_enabled)


func apply_graphics() -> void:
	Engine.max_fps = fps_limit
	var is_mobile := OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or "--mobile-preview" in OS.get_cmdline_user_args()
	if DisplayServer.get_name() != "headless" and not is_mobile:
		DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
		)
		match display_mode:
			"fullscreen":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			"exclusive_fullscreen":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
			_:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				DisplayServer.window_set_size(resolution)
				var screen_idx := DisplayServer.window_get_current_screen()
				var screen_rect := DisplayServer.screen_get_usable_rect(screen_idx)
				var centered := screen_rect.position + (screen_rect.size - resolution) / 2
				DisplayServer.window_set_position(Vector2i(maxi(screen_rect.position.x, centered.x), maxi(screen_rect.position.y, centered.y)))

	var vp := get_viewport()
	if vp != null:
		match quality_preset:
			"low":
				vp.msaa_2d = Viewport.MSAA_DISABLED
				vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
			"medium":
				vp.msaa_2d = Viewport.MSAA_DISABLED if is_mobile else Viewport.MSAA_2X
				vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
			_:
				vp.msaa_2d = Viewport.MSAA_DISABLED if is_mobile else Viewport.MSAA_4X
				vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR


func apply_language() -> void:
	var target := resolve_effective_locale()
	var loc := get_node_or_null("/root/LocalizationManager")
	if loc != null and loc.has_method("set_locale"):
		loc.call("set_locale", target, false)
	else:
		TranslationServer.set_locale(target)
