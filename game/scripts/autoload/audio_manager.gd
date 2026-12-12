extends Node

## 全局音频管理 autoload。
##
## 职责：
##   - BGM 播放/停止/淡入淡出（专用 AudioStreamPlayer）
##   - SFX 池化播放（8 个 AudioStreamPlayer 轮转，避免重叠音效互相打断）
##   - 监听 EventBus.scene_entered，自动读取 SceneScript.bgm_path 切 BGM
##   - 音量控制（BGM / SFX / UI 三路独立，线段 0~1）
##
## Audio Bus 要求在编辑器中手动创建（Audio 面板）：
##   Master → BGM / SFX / UI
## 若对应 bus 不存在，自动 fallback 到 Master。

const BGM_BUS := &"BGM"
const SFX_BUS := &"SFX"
const UI_BUS  := &"UI"
const VOICE_BUS := &"Voice"
const SFX_POOL_SIZE := 8
const VOICE_CACHE_LIMIT := 32
const SFX_CACHE_LIMIT := 128
const FIELD_SCENE_DIR := "res://data/scenes/"
const MUSIC_CATALOG := preload("res://scripts/audio/music_catalog.gd")
const DEFAULT_FIELD_BGM := "res://art/audio/bgm/bgm_village_day_v4.ogg"
const DEFAULT_BATTLE_BGM := "res://art/audio/bgm/wuxia_20261011/battle_default.ogg"
const DEFAULT_ATTACK_SFX := "res://art/audio/free/sfx_blade_light_wuxia_v2.wav"
const DEFAULT_SKILL_SFX := "res://art/audio/free/sfx_palm_burst_wuxia_v2.wav"
const DEFAULT_HIT_SFX := "res://art/audio/free/sfx_hit_body_wuxia_v2.wav"
const SWORD_ATTACK_SFX := "res://art/audio/free/sfx_blade_light_wuxia_v2.wav"
const BLADE_ATTACK_SFX := "res://art/audio/free/sfx_blade_whoosh_wuxia_v2.wav"
const STAFF_ATTACK_SFX := "res://art/audio/free/sfx_staff_whoosh_wuxia_v2.wav"
const PALM_ATTACK_SFX := "res://art/audio/free/sfx_palm_burst_wuxia_v2.wav"
const METAL_HIT_SFX := "res://art/audio/free/sfx_hit_metal_wuxia_v2.wav"
const BASIC_SFX_DIR := "res://art/audio/battle/"
const BASIC_WEAPON_SFX := {
	&"sword": {&"attack": BASIC_SFX_DIR + "basic_sword_swing.wav", &"hit": BASIC_SFX_DIR + "basic_sword_hit.wav"},
	&"blade": {&"attack": BASIC_SFX_DIR + "basic_blade_swing.wav", &"hit": BASIC_SFX_DIR + "basic_blade_hit.wav"},
	&"staff": {&"attack": BASIC_SFX_DIR + "basic_staff_swing.wav", &"hit": BASIC_SFX_DIR + "basic_staff_hit.wav"},
	&"palm": {&"attack": BASIC_SFX_DIR + "basic_palm_swing.wav", &"hit": BASIC_SFX_DIR + "basic_palm_hit.wav"},
	&"hidden": {&"attack": BASIC_SFX_DIR + "basic_hidden_throw.wav", &"hit": BASIC_SFX_DIR + "basic_hidden_hit.wav"},
}
const DEFAULT_DEFEND_SFX := "res://art/audio/free/sfx_defend_free_v1.wav"
const DEFAULT_CONFIRM_SFX := "res://art/audio/free/sfx_ui_confirm_free_v1.wav"
const DEFAULT_VICTORY_SFX := "res://art/audio/free/sfx_victory_free_v1.wav"
const DEFAULT_VICTORY_MUSIC := "res://art/audio/bgm/bgm_victory_v4_approved.ogg"

var bgm_player: AudioStreamPlayer
var _bgm_player_a: AudioStreamPlayer
var _bgm_player_b: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_index: int = 0
var _ambience_player: AudioStreamPlayer
var _music_sting_player: AudioStreamPlayer
var _music_sting_request_id := 0

var bgm_volume: float = 0.4
var sfx_volume: float = 1.0
var ui_volume: float = 1.0
var dialog_voice_enabled: bool = true

var _current_bgm_path: String = ""
var _current_bgm_context: String = ""
var _voice_cache: Dictionary = {}
var _voice_cache_order: Array[String] = []
var _sfx_cache_order: Array[String] = []
var _bgm_request_id: int = 0
var _bgm_stop_pending := false
var _bgm_fade_tweens: Dictionary = {}
var _web_audio_unlocked := true
var _pending_bgm_path := ""
var _pending_bgm_crossfade := 0.18
var _pending_bgm_context := ""
var _current_ambience_path := ""
var _pending_ambience_path := ""
var _pending_ambience_volume_db := -14.0
var _ambience_request_id := 0
var _ambience_tween: Tween = null
var _platform_paused := false
var _story_dialog_id: StringName = &""
var _story_bgm_path := ""
var _story_restore_path := ""
var _story_restore_context := ""
var _story_restore_position: float = -1.0

func _ready() -> void:
	_web_audio_unlocked = not OS.has_feature("web")
	_bgm_player_a = _create_bgm_player("BgmPlayerA")
	_bgm_player_b = _create_bgm_player("BgmPlayerB")
	bgm_player = _bgm_player_a

	var sfx_bus := SFX_BUS if _has_bus(SFX_BUS) else &"Master"
	for _i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = sfx_bus
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_sfx_pool.append(p)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.name = "AmbiencePlayer"
	_ambience_player.bus = sfx_bus
	_ambience_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ambience_player)

	_music_sting_player = _create_bgm_player("MusicStingPlayer")

	_voice_player = AudioStreamPlayer.new()
	_voice_player.bus = VOICE_BUS if _has_bus(VOICE_BUS) else &"Master"
	_voice_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_voice_player)

	_narrator_player = AudioStreamPlayer.new()
	_narrator_player.bus = VOICE_BUS if _has_bus(VOICE_BUS) else &"Master"
	_narrator_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_narrator_player)

	# 预热音频设备，避免首次播放延迟
	# WebAudio由PlatformBridge的首次用户手势解锁。AudioStreamGenerator在
	# Web导出中无法走sample播放路径，强行预热会产生无意义警告。
	if not OS.has_feature("web"):
		_warmup_audio_device()

	EventBus.scene_entered.connect(_on_scene_entered)
	EventBus.dialog_started.connect(_on_dialog_music_started)
	EventBus.dialog_ended.connect(_on_dialog_music_ended)
	EventBus.sfx_requested.connect(_on_sfx_requested)
	var platform := get_node_or_null("/root/PlatformBridge")
	if platform != null and platform.has_signal("user_gesture_detected"):
		platform.user_gesture_detected.connect(unlock_from_user_gesture)
	_preload_core_battle_sfx()


func _create_bgm_player(node_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.bus = BGM_BUS if _has_bus(BGM_BUS) else &"Master"
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)
	return player


func _warmup_audio_device() -> void:
	# 以零音量播放一帧静音脉冲，初始化 AudioServer 管线
	var pulse := AudioStreamGenerator.new()
	pulse.mix_rate = 44100
	pulse.buffer_length = 0.01
	_voice_player.stream = pulse
	_voice_player.volume_db = -80.0
	_voice_player.play()
	await get_tree().process_frame
	_voice_player.stop()
	_voice_player.stream = null
	_voice_player.volume_db = 0.0

# --- BGM ---

func play_bgm(path: String, crossfade: float = 0.18, context: String = "", start_position: float = -1.0) -> void:
	if path.is_empty():
		return
	path = _normalized_audio_path(path)
	# A battle, scene restore or explicit music action wins over dialogue music.
	if _story_dialog_id != &"" and (path != _story_bgm_path or context != _story_music_context()):
		_clear_story_music()
	stop_music_sting()
	if not _web_audio_unlocked:
		_pending_bgm_path = path
		_pending_bgm_crossfade = crossfade
		_pending_bgm_context = context
		return
	# Scene context selects an entry phrase only on an actual track change.
	# The same song must continue through rooms, loading and scene refreshes.
	if path == _current_bgm_path and (bgm_player.playing or bgm_player.stream_paused):
		_current_bgm_context = context
		_cancel_pending_bgm_stop()
		return
	if not ResourceLoader.exists(path):
		push_warning("[AudioManager] BGM not found: %s" % path)
		return

	var stream := load(path) as AudioStream
	if stream == null:
		return
	if (bgm_player.playing or bgm_player.stream_paused) and bgm_player.stream != null and (
		stream == bgm_player.stream or _normalized_audio_path(stream.resource_path) == _normalized_audio_path(bgm_player.stream.resource_path)
	):
		_current_bgm_path = path
		_current_bgm_context = context
		_cancel_pending_bgm_stop()
		return
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		# Imported WAVs default loop_end to 0. Enabling LOOP_FORWARD without
		# defining the end creates a zero-frame loop and `playing` becomes false
		# immediately on both WASAPI and release builds.
		wav.loop_begin = 0
		wav.loop_end = maxi(1, int(round(wav.get_length() * float(wav.mix_rate))))
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true

	_bgm_request_id += 1
	var previous := bgm_player
	_bgm_stop_pending = false
	var incoming := _bgm_player_b if bgm_player == _bgm_player_a else _bgm_player_a
	incoming.stop()
	incoming.stream = stream
	incoming.stream_paused = false
	incoming.volume_db = -30.0
	var seek_pos: float = 0.0 if MUSIC_CATALOG.is_adopted_loop(path) else _contextual_start_position(stream, context)
	if start_position >= 0.0:
		var total_len := stream.get_length()
		seek_pos = fposmod(start_position, total_len) if total_len > 0.5 else 0.0
	incoming.play(seek_pos)
	bgm_player = incoming
	_current_bgm_path = path
	_current_bgm_context = context
	_fade_to(incoming, _linear2db(bgm_volume), maxf(0.06, crossfade))
	if previous != null and previous != incoming and previous.playing:
		_fade_to(previous, -40.0, maxf(0.08, crossfade))
		_stop_outgoing_bgm_after_fade(previous, maxf(0.08, crossfade))
	EventBus.bgm_changed.emit(path)


func _normalized_audio_path(path: String) -> String:
	var normalized := path.strip_edges().replace("\\", "/")
	if normalized.begins_with("uid://"):
		var uid := ResourceUID.text_to_id(normalized)
		if ResourceUID.has_id(uid):
			normalized = ResourceUID.get_id_path(uid)
	normalized = normalized.simplify_path()
	if normalized.ends_with(".wav") and normalized.contains("/audio/bgm/"):
		var ogg_candidate := normalized.get_basename() + ".ogg"
		if ResourceLoader.exists(ogg_candidate):
			return ogg_candidate
	return normalized


func _cancel_pending_bgm_stop() -> void:
	if not _bgm_stop_pending:
		return
	_bgm_stop_pending = false
	_bgm_request_id += 1
	_fade_to(bgm_player, _linear2db(bgm_volume), 0.08)


func unlock_from_user_gesture() -> void:
	if _web_audio_unlocked:
		return
	_web_audio_unlocked = true
	if not _pending_bgm_path.is_empty():
		var requested := _pending_bgm_path
		var requested_crossfade := _pending_bgm_crossfade
		var requested_context := _pending_bgm_context
		_pending_bgm_path = ""
		_pending_bgm_context = ""
		play_bgm(requested, requested_crossfade, requested_context)
	if not _pending_ambience_path.is_empty():
		var ambience_path := _pending_ambience_path
		var ambience_volume := _pending_ambience_volume_db
		_pending_ambience_path = ""
		play_ambience(ambience_path, ambience_volume)


func pause_for_platform() -> void:
	_platform_paused = true
	for player in [_bgm_player_a, _bgm_player_b]:
		if player != null and player.playing:
			player.stream_paused = true
	if _music_sting_player != null and _music_sting_player.playing:
		_music_sting_player.stream_paused = true
	if _ambience_player != null and _ambience_player.playing:
		_ambience_player.stream_paused = true
	stop_dialog_audio()


func resume_after_platform() -> void:
	if not _platform_paused:
		return
	_platform_paused = false
	if not _web_audio_unlocked:
		return
	var resumed := false
	for player in [_bgm_player_a, _bgm_player_b]:
		if player != null and (player.playing or player.stream_paused):
			player.stream_paused = false
			resumed = true
	if _music_sting_player != null and _music_sting_player.playing:
		_music_sting_player.stream_paused = false
		resumed = true
	if _ambience_player != null and _ambience_player.playing:
		_ambience_player.stream_paused = false
	if not resumed and not _current_bgm_path.is_empty():
		var restart_path := _current_bgm_path
		var restart_context := _current_bgm_context
		_current_bgm_path = ""
		play_bgm(restart_path, 0.08, restart_context)


func _contextual_start_position(stream: AudioStream, context: String) -> float:
	## Keep the approved original wuxia themes, but enter them at a stable phrase
	## per scene/encounter so every village and fight does not replay the same
	## opening bars.  Four quarter points are deliberate musical phrase seams in
	## the v4 arrangements, not random per-frame seeking.
	if context.is_empty():
		return 0.0
	var length := stream.get_length()
	if length < 24.0:
		return 0.0
	var phrase_entries: Array[float] = [0.0, length * 0.25, length * 0.50, length * 0.75]
	var phrase_hash: int = 2166136261
	for index in context.length():
		# Mix all characters and use middle bits.  Modulo-four on a simple rolling
		# sum over scene IDs collapsed common even suffixes onto the same seam.
		phrase_hash = ((phrase_hash ^ context.unicode_at(index)) * 16777619) & 0x7fffffff
	var phrase_slot := (phrase_hash >> 8) % phrase_entries.size()
	return minf(phrase_entries[phrase_slot], length - 4.0)


func _stop_outgoing_bgm_after_fade(player: AudioStreamPlayer, duration: float) -> void:
	await get_tree().create_timer(duration + 0.02).timeout
	if player != null and player != bgm_player:
		player.stop()
		player.stream = null


func ensure_bgm_for_scene(scene_id: StringName) -> void:
	var path := "%s%s.tres" % [FIELD_SCENE_DIR, String(scene_id)]
	var legacy := ""
	if ResourceLoader.exists(path):
		var scene := load(path) as SceneScript
		legacy = scene.bgm_path if scene != null else ""
	var requested := MUSIC_CATALOG.scene_bgm(scene_id, _normalized_audio_path(legacy))
	if requested.is_empty() or not ResourceLoader.exists(requested):
		# 未单独配置曲目的程序化室内/过渡场景，若当前已有非战斗场景曲在播，保持续播不强行切歌重头
		if not _current_bgm_path.is_empty() and not _current_bgm_context.begins_with("battle:") and bgm_player != null and (bgm_player.playing or bgm_player.stream_paused):
			return
		requested = DEFAULT_FIELD_BGM
	play_bgm(requested, 0.12, String(scene_id))

func stop_bgm(fade_out: float = 0.5) -> void:
	_clear_story_music()
	_pending_bgm_path = ""
	_pending_bgm_context = ""
	stop_music_sting()
	if not _bgm_player_a.playing and not _bgm_player_b.playing and not _bgm_player_a.stream_paused and not _bgm_player_b.stream_paused:
		return
	_bgm_request_id += 1
	_bgm_stop_pending = true
	var request_id := _bgm_request_id
	_fade_to(_bgm_player_a, -40.0, fade_out)
	_fade_to(_bgm_player_b, -40.0, fade_out)
	await get_tree().create_timer(fade_out).timeout
	if request_id != _bgm_request_id:
		return
	_bgm_player_a.stop()
	_bgm_player_b.stop()
	_bgm_player_a.stream = null
	_bgm_player_b.stream = null
	_bgm_stop_pending = false
	_current_bgm_path = ""
	_current_bgm_context = ""
	EventBus.bgm_changed.emit("")

func get_current_bgm() -> String:
	return _current_bgm_path


func get_current_bgm_context() -> String:
	return _current_bgm_context


func get_current_bgm_position() -> float:
	if bgm_player != null and (bgm_player.playing or bgm_player.stream_paused):
		return bgm_player.get_playback_position()
	return -1.0


func _story_music_context() -> String:
	return "dialog:%s" % String(_story_dialog_id)


func _clear_story_music() -> void:
	_story_dialog_id = &""
	_story_bgm_path = ""
	_story_restore_path = ""
	_story_restore_context = ""
	_story_restore_position = -1.0


func _begin_dialog_music(dialog_id: StringName, path: String) -> void:
	# Result/battle dialogues cannot replace a fight or its victory sting.
	if _music_sting_player != null and _music_sting_player.playing:
		return
	if _current_bgm_context.begins_with("battle:") or _pending_bgm_context.begins_with("battle:"):
		return
	path = _normalized_audio_path(path)
	if not ResourceLoader.exists(path):
		push_warning("[AudioManager] Dialogue BGM not found: %s" % path)
		return
	if _story_dialog_id == &"":
		_story_restore_path = _pending_bgm_path if not _web_audio_unlocked else _current_bgm_path
		_story_restore_context = _pending_bgm_context if not _web_audio_unlocked else _current_bgm_context
		_story_restore_position = get_current_bgm_position() if _web_audio_unlocked else -1.0
	_story_dialog_id = dialog_id
	_story_bgm_path = path
	play_bgm(path, 0.18, _story_music_context())


func _on_dialog_music_started(dialog_id: StringName) -> void:
	var path := MUSIC_CATALOG.dialog_bgm(dialog_id)
	if path.is_empty():
		# A replacement conversation with no cue releases the earlier cue.
		_restore_dialog_music()
		return
	_begin_dialog_music(dialog_id, path)


func play_dialog_node_music(dialog_id: StringName, node_id: StringName) -> void:
	var path := MUSIC_CATALOG.dialog_node_bgm(dialog_id, node_id)
	if not path.is_empty():
		_begin_dialog_music(dialog_id, path)


func _restore_dialog_music() -> void:
	if _story_dialog_id == &"":
		return
	var owned_context := _story_music_context()
	var owned_path := _story_bgm_path
	var restore_path := _story_restore_path
	var restore_context := _story_restore_context
	var restore_pos := _story_restore_position
	_clear_story_music()
	# Local dialog_ended subscribers may already route, start another dialogue,
	# stop music or begin a battle before EventBus.dialog_ended reaches us.
	var current_path := _pending_bgm_path if not _web_audio_unlocked else _current_bgm_path
	var current_context := _pending_bgm_context if not _web_audio_unlocked else _current_bgm_context
	if current_path != owned_path or current_context != owned_context:
		return
	if restore_path.is_empty():
		restore_path = DEFAULT_FIELD_BGM
		restore_pos = -1.0
	play_bgm(restore_path, 0.22, restore_context, restore_pos)


func _on_dialog_music_ended(dialog_id: StringName) -> void:
	if dialog_id != _story_dialog_id or DialogPlayer.is_playing():
		return
	_restore_dialog_music()


func play_music_sting(path: String = DEFAULT_VICTORY_MUSIC, max_duration: float = 8.0) -> void:
	## Short non-looping celebration used by result screens. It owns a separate
	## BGM-bus player so SFX remain audible and field music can replace it cleanly.
	if path.is_empty() or not ResourceLoader.exists(path) or _music_sting_player == null:
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = false
	_clear_story_music()
	_music_sting_request_id += 1
	var request_id := _music_sting_request_id
	_bgm_request_id += 1
	for player in [_bgm_player_a, _bgm_player_b]:
		if player != null and player.playing:
			_fade_to(player, -40.0, 0.10)
	_stop_regular_bgm_for_sting_after_fade(request_id, 0.10)
	_music_sting_player.stop()
	_music_sting_player.stream = stream
	_music_sting_player.volume_db = _linear2db(bgm_volume)
	_music_sting_player.play(0.0)
	await get_tree().create_timer(minf(maxf(0.5, max_duration), stream.get_length())).timeout
	if request_id != _music_sting_request_id or _music_sting_player == null:
		return
	_fade_to(_music_sting_player, -40.0, 0.30)
	await get_tree().create_timer(0.32).timeout
	if request_id == _music_sting_request_id:
		_music_sting_player.stop()
		_music_sting_player.stream = null


func _stop_regular_bgm_for_sting_after_fade(request_id: int, duration: float) -> void:
	await get_tree().create_timer(duration + 0.02).timeout
	if request_id != _music_sting_request_id:
		return
	for player in [_bgm_player_a, _bgm_player_b]:
		if player != null:
			player.stop()
			player.stream = null
	_current_bgm_path = ""
	_current_bgm_context = ""


func stop_music_sting() -> void:
	_music_sting_request_id += 1
	if _music_sting_player != null:
		_music_sting_player.stop()
		_music_sting_player.stream = null


# --- Environmental ambience ---

func play_ambience(path: String, volume_offset_db: float = -14.0, fade_in: float = 0.35) -> void:
	if path.is_empty():
		stop_ambience(fade_in)
		return
	if not _web_audio_unlocked:
		_pending_ambience_path = path
		_pending_ambience_volume_db = volume_offset_db
		return
	_pending_ambience_volume_db = volume_offset_db
	if path == _current_ambience_path and _ambience_player.playing:
		_fade_ambience_to(_linear2db(sfx_volume) + volume_offset_db, fade_in)
		return
	if not ResourceLoader.exists(path):
		push_warning("[AudioManager] ambience not found: %s" % path)
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	_enable_stream_loop(stream)
	_ambience_request_id += 1
	_ambience_player.stop()
	_ambience_player.stream = stream
	_ambience_player.volume_db = -40.0
	_ambience_player.play(0.0)
	_current_ambience_path = path
	_fade_ambience_to(_linear2db(sfx_volume) + volume_offset_db, maxf(0.06, fade_in))


func stop_ambience(fade_out: float = 0.30) -> void:
	_pending_ambience_path = ""
	if _ambience_player == null or not _ambience_player.playing:
		_current_ambience_path = ""
		return
	_ambience_request_id += 1
	var request_id := _ambience_request_id
	_fade_ambience_to(-40.0, maxf(0.06, fade_out))
	await get_tree().create_timer(maxf(0.06, fade_out) + 0.02).timeout
	if request_id != _ambience_request_id:
		return
	_ambience_player.stop()
	_ambience_player.stream = null
	_current_ambience_path = ""


func ensure_ambience_for_scene(scene_id: StringName) -> void:
	var path := "%s%s.tres" % [FIELD_SCENE_DIR, String(scene_id)]
	if not ResourceLoader.exists(path):
		stop_ambience()
		return
	var scene := load(path) as SceneScript
	if scene == null or scene.ambience_path.is_empty():
		stop_ambience()
		return
	play_ambience(scene.ambience_path, scene.ambience_volume_db)


func get_current_ambience() -> String:
	return _current_ambience_path


func _enable_stream_loop(stream: AudioStream) -> void:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_begin = 0
		wav.loop_end = maxi(1, int(round(wav.get_length() * float(wav.mix_rate))))
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true


func _fade_ambience_to(target_db: float, duration: float) -> void:
	if _ambience_tween != null and _ambience_tween.is_valid():
		_ambience_tween.kill()
	_ambience_tween = create_tween()
	_ambience_tween.tween_property(_ambience_player, "volume_db", target_db, duration).set_ease(Tween.EASE_IN_OUT)

# --- SFX ---

var _sfx_cache: Dictionary = {}  ## path → AudioStream
var _voice_player: AudioStreamPlayer  ## 角色对白专用通道，不参与 SFX 池
var _narrator_player: AudioStreamPlayer  ## 旁白独立通道

func play_sfx(path: String, volume_offset: float = 0.0) -> void:
	if path.is_empty():
		return

	var stream: AudioStream = _sfx_cache.get(path)
	if stream == null:
		if not ResourceLoader.exists(path):
			push_warning("[AudioManager] SFX not found: %s" % path)
			return
		stream = load(path) as AudioStream
		if stream == null:
			return
		_sfx_cache[path] = stream

	var player := _sfx_pool[_sfx_index]
	_sfx_index = (_sfx_index + 1) % SFX_POOL_SIZE

	player.stream = stream
	player.volume_db = _linear2db(sfx_volume) + volume_offset
	player.play()


func _preload_core_battle_sfx() -> void:
	for path in [
		DEFAULT_ATTACK_SFX,
		DEFAULT_SKILL_SFX,
		DEFAULT_HIT_SFX,
		SWORD_ATTACK_SFX,
		BLADE_ATTACK_SFX,
		STAFF_ATTACK_SFX,
		PALM_ATTACK_SFX,
		METAL_HIT_SFX,
		DEFAULT_DEFEND_SFX,
		DEFAULT_VICTORY_SFX,
		"res://art/audio/free/sfx_legendary_title_reveal_v2.wav",
	]:
		_load_cached_audio(path)
	for cues: Dictionary in BASIC_WEAPON_SFX.values():
		for path: String in cues.values():
			_load_cached_audio(path)


func _on_sfx_requested(path: String, volume_offset: float) -> void:
	play_sfx(path, volume_offset)

func stop_all_sfx() -> void:
	for p in _sfx_pool:
		if p.playing:
			p.stop()
	_voice_player.stop()
	_narrator_player.stop()

# --- Voice (对话语音专用通道) ---

func play_voice(path: String) -> void:
	play_dialog_voice(path)


func play_dialog_voice(path: String) -> void:
	if not dialog_voice_enabled or path.is_empty(): return
	var stream: AudioStream = _load_cached_voice(path)
	if stream == null: return
	# 不要 await — 直接切换流开始播放
	_voice_player.stop()
	_voice_player.stream = stream
	_voice_player.play(0.0)


func play_narration(path: String) -> void:
	if not dialog_voice_enabled or path.is_empty(): return
	var stream: AudioStream = _load_cached_voice(path)
	if stream == null: return
	_narrator_player.stop()
	_narrator_player.stream = stream
	_narrator_player.play(0.0)


func set_dialog_voice_enabled(enabled: bool) -> void:
	dialog_voice_enabled = enabled
	if not dialog_voice_enabled:
		stop_voice()


func is_dialog_voice_enabled() -> bool:
	return dialog_voice_enabled

func stop_voice() -> void:
	_voice_player.stop()
	_narrator_player.stop()


func stop_dialog_audio() -> void:
	stop_voice()

func is_voice_playing() -> bool:
	return _voice_player.playing


func is_narration_playing() -> bool:
	return _narrator_player.playing


func clear_voice_cache() -> void:
	_voice_cache.clear()
	_voice_cache_order.clear()


func preload_audio(path: String) -> void:
	if path.contains("/voices/"):
		_load_cached_voice(path)
	else:
		_load_cached_audio(path)


func _load_cached_voice(path: String) -> AudioStream:
	var stream: AudioStream = _voice_cache.get(path)
	if stream != null:
		_voice_cache_order.erase(path)
		_voice_cache_order.append(path)
		return stream
	if not ResourceLoader.exists(path):
		return null
	stream = load(path) as AudioStream
	if stream != null:
		_voice_cache[path] = stream
		_voice_cache_order.append(path)
		while _voice_cache_order.size() > VOICE_CACHE_LIMIT:
			var evicted: String = _voice_cache_order.pop_front()
			_voice_cache.erase(evicted)
	return stream


func _load_cached_audio(path: String) -> AudioStream:
	var stream: AudioStream = _sfx_cache.get(path)
	if stream != null:
		return stream
	if not ResourceLoader.exists(path):
		return null
	stream = load(path) as AudioStream
	if stream != null:
		_sfx_cache[path] = stream
		_sfx_cache_order.append(path)
		while _sfx_cache_order.size() > SFX_CACHE_LIMIT:
			var evicted: String = _sfx_cache_order.pop_front()
			_sfx_cache.erase(evicted)
	return stream

# --- Volume ---

func set_bgm_volume(linear: float) -> void:
	bgm_volume = clampf(linear, 0.0, 1.0)
	for player in [_bgm_player_a, _bgm_player_b]:
		if player != null and player.playing:
			player.volume_db = _linear2db(bgm_volume)
	if _music_sting_player != null and _music_sting_player.playing:
		_music_sting_player.volume_db = _linear2db(bgm_volume)
	EventBus.audio_volume_changed.emit(&"bgm", bgm_volume)

func set_sfx_volume(linear: float) -> void:
	sfx_volume = clampf(linear, 0.0, 1.0)
	if _ambience_player != null and _ambience_player.playing:
		_ambience_player.volume_db = _linear2db(sfx_volume) + _pending_ambience_volume_db
	EventBus.audio_volume_changed.emit(&"sfx", sfx_volume)

func set_ui_volume(linear: float) -> void:
	ui_volume = clampf(linear, 0.0, 1.0)
	EventBus.audio_volume_changed.emit(&"ui", ui_volume)

func get_volumes() -> Dictionary:
	return {"bgm": bgm_volume, "sfx": sfx_volume, "ui": ui_volume}

func set_volumes(d: Dictionary) -> void:
	if d.has("bgm"): set_bgm_volume(float(d["bgm"]))
	if d.has("sfx"): set_sfx_volume(float(d["sfx"]))
	if d.has("ui"):  set_ui_volume(float(d["ui"]))

# --- internal ---

func _on_scene_entered(scene_id: StringName) -> void:
	_clear_story_music()
	ensure_bgm_for_scene(scene_id)
	var weather_manager := get_node_or_null("/root/WeatherManager")
	if weather_manager != null and bool(weather_manager.call("has_active_weather_for_scene_id", scene_id)):
		return
	ensure_ambience_for_scene(scene_id)

func play_ui_confirm() -> void:
	EventBus.sfx_requested.emit(DEFAULT_CONFIRM_SFX, -4.0)

func _has_bus(bus_name: StringName) -> bool:
	return AudioServer.get_bus_index(bus_name) != -1

func _linear2db(linear: float) -> float:
	if linear <= 0.0:
		return -80.0
	return linear_to_db(linear)

func _fade_to(player: AudioStreamPlayer, target_db: float, duration: float) -> void:
	if player == null:
		return
	var key := player.get_instance_id()
	var existing: Tween = _bgm_fade_tweens.get(key) as Tween
	if existing != null and existing.is_valid():
		existing.kill()
	var tw := create_tween()
	_bgm_fade_tweens[key] = tw
	tw.tween_property(player, "volume_db", target_db, duration).set_ease(Tween.EASE_IN_OUT)
