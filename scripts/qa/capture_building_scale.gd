extends SceneTree

# Real scene routing, fixed observation feet, no player save input/output.
const SPOTS := [
	["openworld_xiangzhou_city", "xiangzhou-office", Vector2(1905, 740) / Vector2(5632, 4096)],
	["openworld_xiangzhou_city", "xiangzhou-home", Vector2(4615, 714) / Vector2(5632, 4096)],
	["east_cangpu_city", "cangpu-home", Vector2(0.766, 0.841)],
	["east_tea_ridge_village", "tea-ridge-house", Vector2(0.366, 0.715)],
	["ch7_s6_mingwu_inner_court", "mingwu-archive", Vector2(0.878, 0.519)],
	["openworld_qinghe_town", "qinghe-home", Vector2(1885, 680) / Vector2(4096, 3072)],
	["openworld_jinling_city", "jinling-home", Vector2(3615, 810) / Vector2(5632, 4096)],
	["ch1_s2_qingfeng", "zhuwei-home", Vector2(1105, 765) / Vector2(4200, 3200)],
	["openworld_lanxi_zhai", "lanxi-granary", Vector2(6195, 635) / Vector2(7600, 5200)],
]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		quit(2)
		return
	var destination := String(args[0])
	var router := root.get_node("SceneRouter")
	var state := root.get_node("GameState")
	var loading := root.get_node("LoadingManager")
	state.reset_for_new_game()
	# These fixed positions are observation points, not portal/access tests.
	var entered := 0
	for row in SPOTS:
		var id := StringName(row[0])
		var label := String(row[1])
		var filters := args.slice(1)
		if not filters.is_empty() and not filters.has(label):
			continue
		while loading.get("_transition_active"):
			await process_frame
		var former := current_scene
		var same_field := is_instance_valid(former) and former.has_method("get_field_loading_state") and (former.get("_current_scene") as SceneScript).scene_id == id
		if not same_field and not router.go_field_smart(id):
			print("SCALE_VIEW refused ", id, " ", label)
			continue
		var deadline := Time.get_ticks_msec() + 28000
		var field: Node = null
		while Time.get_ticks_msec() < deadline:
			await process_frame
			if not is_instance_valid(current_scene) or (current_scene == former and not same_field):
				continue
			if current_scene.has_method("get_field_loading_state") and current_scene.get_field_loading_state().get("complete", false):
				var loaded: SceneScript = current_scene.get("_current_scene")
				if loaded != null and loaded.scene_id == id:
					field = current_scene
					break
		if not is_instance_valid(field):
			print("SCALE_VIEW timeout ", id, " ", label)
			continue
		var player: Node2D = field.get("_player")
		var world_size: Vector2 = field.get("_world_size")
		var world: Node2D = field.get("world_container")
		player.global_position = world.to_global(Vector2(row[2]) * world_size)
		await create_timer(0.65).timeout
		await RenderingServer.frame_post_draw
		var result := root.get_texture().get_image().save_jpg(destination.path_join(label + ".jpg"), 0.9)
		if result == OK:
			entered += 1
		print("SCALE_VIEW ", label, " save=", result, " player=", field.get("_player").global_position)
	print("SCALE_VIEW_DONE captures=", entered)
	quit(0 if entered == (SPOTS.size() if args.size() == 1 else args.size() - 1) else 1)
