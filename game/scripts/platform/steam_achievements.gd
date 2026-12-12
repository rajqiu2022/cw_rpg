extends Node

signal cloud_saves_synced(updated_count: int)

const CATALOG_PATH := "res://config/steam_achievements.json"
const DUTIES := preload("res://scripts/domain/sect_duties.gd")
const SYNC := preload("res://scripts/platform/steam_achievement_sync.gd")
const ATLAS := preload("res://scripts/world/east_mainland_atlas.gd")

var catalog: Array = []
var sync := SYNC.new()
var app_id := 0
var refresh_queued := false
var initialized := false
var next_init_attempt := 0
var _overlay_paused_tree := false


func _process(_delta: float) -> void:
	if initialized and Engine.has_singleton("Steam"):
		var steam := Engine.get_singleton("Steam")
		if steam.has_method("run_callbacks"):
			steam.call("run_callbacks")


func _ready() -> void:
	if not OS.has_feature("windows"):
		return
	catalog = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	var runtime_dir := OS.get_executable_path().get_base_dir().path_join("steam_runtime")
	var config_path := runtime_dir.path_join("release.cfg")
	if not FileAccess.file_exists(config_path):
		return
	var settings := ConfigFile.new()
	if settings.load(config_path) == OK:
		app_id = int(settings.get_value("steam", "app_id", 0))
	if app_id <= 0 or app_id == 480:
		push_error("Steam achievements: invalid release App ID")
		return
	if not Engine.has_singleton("Steam"):
		GDExtensionManager.load_extension(runtime_dir.path_join("godotsteam.gdextension"))
	if not Engine.has_singleton("Steam"):
		push_error("Steam achievements: failed to load the Windows GodotSteam extension")
		return
	EventBus.quest_completed.connect(_schedule)
	EventBus.scene_entered.connect(_schedule)
	EventBus.flag_set.connect(_schedule)
	# Cache pickups and optional clue observations update the saved exploration
	# record before emitting their respective pickup or notification events.
	EventBus.item_picked_up.connect(_schedule)
	EventBus.toast_requested.connect(_schedule)
	EastMainlandRuntime.settlement_charted.connect(_schedule)
	GameState.ultimate_mastered.connect(_schedule)
	var retry := Timer.new()
	retry.wait_time = 30.0
	retry.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(retry)
	retry.timeout.connect(_refresh)
	retry.start()
	_schedule()


func _schedule(_first: Variant = null, _second: Variant = null) -> void:
	if not refresh_queued:
		refresh_queued = true
		_refresh.call_deferred()


func _refresh() -> void:
	refresh_queued = false
	var steam := Engine.get_singleton("Steam")
	if not initialized:
		if Time.get_ticks_msec() < next_init_attempt:
			return
		next_init_attempt = Time.get_ticks_msec() + 30000
		var result: Dictionary = steam.call("steamInitEx", app_id, true)
		if result.get("status", -1) != 0:
			return
		initialized = true
		steam.connect("user_stats_stored", sync.stats_stored)
		if steam.has_signal("overlay_toggled"):
			steam.connect("overlay_toggled", _on_overlay_toggled)
		_pull_cloud_saves_once.call_deferred()
	if int(steam.call("getAppID")) != app_id:
		return
	var account := int(steam.call("getSteamID"))
	if account <= 0 or (sync.account != 0 and sync.account != account):
		return
	sync.reconcile(steam, app_id, account, catalog, earned_ids())


func _pull_cloud_saves_once() -> void:
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("sync_from_steam_cloud"):
		var count := int(sm.call("sync_from_steam_cloud"))
		if count > 0:
			cloud_saves_synced.emit(count)


func _on_overlay_toggled(active: bool, _user_initiated: bool = true, _app: int = 0) -> void:
	if active:
		if not get_tree().paused:
			get_tree().paused = true
			_overlay_paused_tree = true
		if has_node("/root/AudioManager"):
			AudioManager.pause_for_platform()
	else:
		if _overlay_paused_tree:
			get_tree().paused = false
			_overlay_paused_tree = false
		if has_node("/root/AudioManager"):
			AudioManager.resume_after_platform()


func is_cloud_available() -> bool:
	if not initialized or not Engine.has_singleton("Steam"):
		return false
	var steam := Engine.get_singleton("Steam")
	if not steam.has_method("isCloudEnabledForAccount") or not steam.has_method("isCloudEnabledForApp"):
		return false
	return bool(steam.call("isCloudEnabledForAccount")) and bool(steam.call("isCloudEnabledForApp"))


func sync_save_to_cloud(slot: int, json_text: String) -> bool:
	if not is_cloud_available() or json_text.is_empty():
		return false
	var steam := Engine.get_singleton("Steam")
	var remote_name := "save_%d.json" % slot
	var bytes := json_text.to_utf8_buffer()
	if steam.has_method("fileWrite"):
		return bool(steam.call("fileWrite", remote_name, bytes, bytes.size()))
	return false


func pull_save_from_cloud(slot: int) -> String:
	if not is_cloud_available():
		return ""
	var steam := Engine.get_singleton("Steam")
	var remote_name := "save_%d.json" % slot
	if not steam.has_method("fileExists") or not bool(steam.call("fileExists", remote_name)):
		return ""
	if steam.has_method("getFileSize") and steam.has_method("fileRead"):
		var fsize := int(steam.call("getFileSize", remote_name))
		if fsize <= 0:
			return ""
		var res: Variant = steam.call("fileRead", remote_name, fsize)
		if res is Dictionary and bool(res.get("ret", false)):
			var buf: PackedByteArray = res.get("buf", PackedByteArray())
			return buf.get_string_from_utf8()
	return ""


func is_dlc_installed(dlc_app_id: int) -> bool:
	if not initialized or dlc_app_id <= 0 or not Engine.has_singleton("Steam"):
		return false
	var steam := Engine.get_singleton("Steam")
	if steam.has_method("isDLCInstalled"):
		return bool(steam.call("isDLCInstalled", dlc_app_id))
	return false


func earned_ids() -> Array[String]:
	var ids: Array[String] = []
	if not is_instance_valid(GameState.player):
		return ids
	var progress: Variant = GameState.get_flag(AdventureRuntime.STATE_KEY, {})
	var viewed: Variant = progress.get("viewed", {}) if progress is Dictionary else {}
	for entry: Dictionary in catalog:
		var earned := false
		match String(entry.rule):
			"quest":
				earned = QuestManager.is_completed(StringName(entry.target))
			"flag":
				earned = GameState.get_flag(StringName(entry.target)) == true
			"member":
				earned = DUTIES.is_member()
			"mastery":
				earned = _has_breakthrough()
			"observations":
				earned = viewed is Dictionary and entry.target.all(func(key: String) -> bool: return viewed.get(key) == true)
			"settlements":
				earned = entry.target.all(func(key: String) -> bool: return GameState.get_flag(ATLAS.visit_flag(key)) == true)
		if earned:
			ids.append(String(entry.id))
	return ids


func _has_breakthrough() -> bool:
	for key: StringName in GameState.player.skills:
		if int(GameState.skill_mastery.get(String(key), 0)) < 9:
			continue
		var skill := GameState._load_skill(key)
		if skill != null and skill.max_level == 10 and skill.self_practice_level_cap == 9:
			if skill.breakthrough_internal_art != &"" or skill.breakthrough_quest != &"" or skill.breakthrough_attribute != "none":
				return true
	return false
