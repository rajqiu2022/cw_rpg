extends SceneTree
## Capture current, registered, assembled field; never substitute SceneScript.background_path.
func _initialize() -> void:
	shoot.call_deferred()

func shoot() -> void:
	var args := OS.get_cmdline_user_args()
	var id := StringName(args[0])
	var dest := args[1]
	var def := load("res://data/scenes/%s.tres" % id)
	var dimensions: Vector2i = def.map_layout.design_size
	root.get_node("PlatformBridge").set_checkpoint_saves_suspended(true)
	if not root.get_node("SceneRouter").go_field_smart(id):
		printerr("route rejected ", id); quit(2); return
	var started := Time.get_ticks_msec()
	var f: Node
	var ready := false
	while Time.get_ticks_msec() - started < 80000:
		await process_frame
		f = current_scene
		if f and f.has_method("get_field_loading_state"):
			var state: Dictionary = f.get_field_loading_state()
			if state.get("complete",false) and str(state.get("scene_id","")) == str(id):
				ready = true
				break
	if not ready:
		printerr("no completed field ",id); quit(3); return
	for j in 10: await process_frame
	var world: Node2D = f.get("world_container")
	var vp := SubViewport.new()
	vp.size = dimensions
	vp.world_2d = root.world_2d
	root.add_child(vp)
	for npc in f.get("_npc_nodes"):
		if is_instance_valid(npc): npc.hide()
	for n in world.find_children("*","",true,false):
		var key := str(n.name).to_lower()
		if n is Label or n is RichTextLabel or n is CharacterBody2D or n is Area2D or (key.contains("arrow") and n is CanvasItem):
			n.hide()
	vp.canvas_transform = world.global_transform.affine_inverse()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for j in 5: await RenderingServer.frame_post_draw
	var err := vp.get_texture().get_image().save_png(dest)
	print("LIVE_PLATE ",id," host=",f.scene_file_path," layout=",def.map_layout.resource_path," objects=",def.map_layout.visual_objects.size()," pixels=",dimensions," saved=",err)
	quit(0 if err == OK else 4)
