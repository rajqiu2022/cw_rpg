extends "res://scripts/autoload/story_dialog_player.gd"

const ENDING := preload("res://scripts/demo/ending.gd")
const END_FLAG := &"steam_demo_finished"


func _ready() -> void:
	super._ready()
	EventBus.scene_entered.connect(_restore_pending_ending, CONNECT_DEFERRED)


func play(script: DialogScript) -> void:
	if script == null:
		return
	if script.dialog_id == &"ch2_hideout_intro":
		return
	if not PlatformBridge.is_dialog_allowed(String(script.dialog_id)) or script.nodes.any(_has_closed_quest):
		var local_line := DialogNode.new()
		local_line.node_id = &"notice"
		local_line.text = "若为悬赏而来，请看城里的缉捕榜。拿到物证后，去府衙正堂交验。"
		var local_script := DialogScript.new()
		local_script.dialog_id = &"demo_luoyang_local_notice"
		local_script.entry_node_id = local_line.node_id
		local_script.nodes.assign([local_line])
		super.play(local_script)
		return
	super.play(script)


func _has_closed_quest(node: DialogNode) -> bool:
	return not PlatformBridge.is_quest_allowed(node.accept_quest) or not PlatformBridge.is_quest_allowed(node.complete_quest)


func _restore_pending_ending(scene_id: StringName) -> void:
	# A window focus change can save while the last voiced line is on screen.
	# The quest has already completed by then; do not strand that save at the end.
	if scene_id == &"ch2_s3_forest_ambush" and not is_playing() \
			and GameState.get_flag(&"ch2_rescue_complete") \
			and QuestManager.get_status(&"q_ch2_main_02_rescue_yue") == QuestDef.Status.COMPLETED:
		_show_demo_ending()


func _resolve_action(action: String) -> void:
	if action == "scene:ch2_s3_forest_ambush" and _current_script != null \
			and _current_script.dialog_id == &"ch2_rescue_victory" \
			and _current_node != null and _current_node.node_id == &"spoils" \
			and GameState.get_flag(&"ch2_rescue_complete") \
			and QuestManager.get_status(&"q_ch2_main_02_rescue_yue") == QuestDef.Status.COMPLETED:
		_end_dialog()
		_show_demo_ending()
		return
	super._resolve_action(action)


func _show_demo_ending() -> void:
	if GameState.get_flag(END_FLAG):
		return
	GameState.set_flag(END_FLAG, true)
	var saved := PlatformBridge.request_checkpoint_save()
	var ending := ENDING.new()
	ending.checkpoint_saved = saved
	get_tree().current_scene.add_child(ending)
