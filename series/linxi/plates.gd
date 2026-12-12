extends SceneTree
## Off-game production camera. Load the registered host, not SceneScript.background_path.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var id := StringName(args[0])
	var dest := args[1]
	root.get_node("PlatformBridge").set_checkpoint_saves_suspended(true)
	root.get_node("GameState").flags["seen_ch1_road_intro"] = true
	root.get_node("SceneRouter").go_field_smart(id)
	var start := Time.get_ticks_msec()
	var f: Node
	while Time.get_ticks_msec()-start < 80000:
		await process_frame
		f = current_scene
		if f and f.has_method("get_field_loading_state") and f.get_field_loading_state().get("complete",false) and str(f.get_field_loading_state().get("scene_id")) == str(id):
			break
	if not f or not f.has_method("get_field_loading_state") or not f.get_field_loading_state().get("complete",false):
		printerr("Missing runtime host ",id);quit(2);return
	for j in 10: await process_frame
	var world: Node2D = f.get("world_container")
	var vp := SubViewport.new()
	vp.size = Vector2i(1280,1440)
	vp.world_2d = root.world_2d
	root.add_child(vp)
	for npc in f.get("_npc_nodes"):
		if is_instance_valid(npc): npc.hide()
	for n in world.find_children("*","",true,false):
		if n is Label or n is RichTextLabel or n is CharacterBody2D or n is Area2D or (str(n.name).to_lower().contains("arrow") and n is CanvasItem):
			n.hide()
	var targets := {"linxi_tutorial":{"yard":Vector2(1290,995),"gate":Vector2(1470,1770),"forge":Vector2(1790,1285)}, "ch1_s1_road":{"road":Vector2(2300,2180),"bend":Vector2(2670,2110)}, "linxi_village_center":{"village":Vector2(2790,1400),"lane":Vector2(2340,1550)}}
	DirAccess.make_dir_recursive_absolute(dest)
	for key in targets[str(id)]:
		var center: Vector2 = targets[str(id)][key]
		var scale_factor := 1.33
		var local_camera := Transform2D(0.0,Vector2.ONE*scale_factor,0.0,Vector2(vp.size)*0.5-center*scale_factor)
		vp.canvas_transform = local_camera * world.global_transform.affine_inverse()
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for j in 3: await RenderingServer.frame_post_draw
		var err := vp.get_texture().get_image().save_png(dest+"/"+key+".png")
		print("PLATE ",key," ",f.scene_file_path," ",center," ",err)
		if err != OK: quit(3);return
	quit()
