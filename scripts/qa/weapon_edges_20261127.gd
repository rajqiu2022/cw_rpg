extends SceneTree

const Carry := preload("res://scripts/appearance/weapon_carry_data.gd")
const Pose := preload("res://scripts/appearance/layered_pose.gd")
const CombatPose := preload("res://art/characters/battle_stances_20261109/combat_pose_data.gd")
var report := "F:/Code/RPG_GAME/reports/weapon_edges_20261127"
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ", message)
	if not ok:
		failures += 1

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("report="):
			report = arg.trim_prefix("report=")
	DirAccess.make_dir_recursive_absolute(report)
	var runtime := root.get_node("LayeredAppearanceRuntime")
	check(runtime._load_assets(), "formal layered assets")
	if failures:
		quit(1)
		return
	var bg := ColorRect.new()
	bg.color = Color("#26343b")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var all_weapons: Dictionary = {}
	var weapon_rows: Array[String] = ["item_id\tname\tstyle\tappearance\tedge_axis"]
	for file in DirAccess.get_files_at("res://data/equipment"):
		if not file.ends_with(".tres"):
			continue
		var equipment := load("res://data/equipment/" + file) as Equipment
		if equipment == null or equipment.slot != Equipment.Slot.WEAPON:
			continue
		var appearance := Carry.equipment_appearance(equipment, &"")
		all_weapons[appearance] = true
		var style := Equipment.normalize_weapon_type(equipment.weapon_type)
		if style == &"blade":
			check(Carry.BLADE_EDGE_SIDES.has(appearance), "every blade has measured edge " + file)
		weapon_rows.append("%s\t%s\t%s\t%s\t%s" % [equipment.item_id, equipment.display_name, style, appearance, Carry.drawn_cross_axis(appearance)])
	var manifest_file := FileAccess.open(report.path_join("weapon-bindings.tsv"), FileAccess.WRITE)
	manifest_file.store_string("\n".join(weapon_rows))
	manifest_file.close()
	print("WEAPON_EQUIPMENT_COUNT ", weapon_rows.size() - 1, " appearances=", all_weapons.keys())
	var verification_pose := Pose.new()
	root.add_child(verification_pose)
	verification_pose.configure(runtime.manifest, runtime.textures)
	var edge_probes := {
		"plain_blade": [Vector2(256, 350), Vector2(217, 350)],
		"tiger_roar_blade": [Vector2(356, 350), Vector2(450, 350)],
		"jinhe_duanyue_blade": [Vector2(422, 600), Vector2(557, 600)],
	}
	var pose_count := 0
	for id in all_weapons:
		var clips: Array[String] = ["idle", "hit", "defeat", "victory", CombatPose.ready_clip(id)]
		if id in edge_probes:
			clips.append_array(["attack_dao", "fast_blade_chop", "fast_blade_group"])
		elif "staff" in id:
			clips.append_array(["attack_staff", "fast_staff", "fast_staff_group"])
		elif id in ["unarmed", "immortal_gauntlets", "suwusheng_teapot"]:
			clips.append_array(["fast_palm", "fast_hidden_single", "fast_hidden_group"])
		else:
			clips.append_array(["attack", "fast_slash", "fast_sword_group"])
		for clip in clips:
			if not runtime.manifest.clips.has(clip):
				continue
			for index in range(runtime.manifest.clips[clip].frames.size()):
				for face in [1, -1]:
					verification_pose.show_pose(id, clip, index, face, 0.6)
					pose_count += 1
					if not verification_pose.socket.visible:
						continue
					var determinant: float = verification_pose.socket.transform.determinant()
					check(signf(determinant) == Carry.drawn_cross_axis(id), "source handedness " + id + "/" + clip)
					if id in edge_probes:
						var edge_delta: Vector2 = edge_probes[id][0] - edge_probes[id][1]
						var actual: Vector2 = verification_pose.socket.global_transform.basis_xform(edge_delta).normalized()
						var expected := Vector2.RIGHT.rotated(deg_to_rad(float(runtime.manifest.clips[clip].frames[index].angle)))
						if clip == "idle":
							expected = Vector2.RIGHT.rotated(deg_to_rad(float(Carry.Legendary.WEAPONS.get(id, {}).get("ready_angle", 25))))
						else:
							expected = Vector2.RIGHT.rotated(deg_to_rad(float(runtime.manifest.clips[clip].frames[index].angle)))
						expected.x *= face
						check(actual.dot(expected) > 0.999, "edge follows authored stroke " + id + "/" + clip + "/" + str(index))
		# Repeated draw/sheath cycles must not accumulate a mirrored Y scale.
		var sheath := Carry.sheath_for(id)
		if not sheath.is_empty():
			for cycle in range(3):
				verification_pose.show_pose(id, "idle", 0, 1, 0.0, true)
				check(verification_pose.socket.transform.determinant() > 0, "unmirrored sheath " + id)
				verification_pose.show_pose(id, CombatPose.ready_clip(id), 0, 1, 0.0)
				check(signf(verification_pose.socket.transform.determinant()) == Carry.drawn_cross_axis(id), "draw after sheath " + id)
	verification_pose.queue_free()
	print("WEAPON_POSE_CASES ", pose_count)
	var weapons := ["plain_blade", "tiger_roar_blade", "jinhe_duanyue_blade"]
	var clips := ["ready_blade", "fast_blade_chop", "fast_blade_chop", "fast_blade_group"]
	var frames := [0, 0, 1, 1]
	for row in range(3):
		for column in range(4):
			var pose := Pose.new()
			root.add_child(pose)
			pose.configure(runtime.manifest, runtime.textures)
			pose.position = Vector2(170 + column * 460, 345 + row * 350)
			pose.scale = Vector2.ONE
			pose.show_pose(weapons[row], clips[column], frames[column], 1, 0.0)
			pose.scale *= 0.36
			# Disable the shader only on this diagnostic view, so the bevel and
			# scalloped spine can be inspected without glow obscuring their shape.
			pose.weapon.material = null
			if pose.star_particles != null:
				pose.star_particles.visible = false
			var label := Label.new()
			label.position = Vector2(15 + column * 460, 10 + row * 350)
			label.text = "%s · %s[%d]" % [weapons[row], clips[column], frames[column]]
			label.add_theme_font_size_override("font_size", 17)
			root.add_child(label)
	for frame in range(5):
		await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(report.path_join("blade-poses.png"))
	for child in root.get_children():
		if child is Pose or child is Label:
			child.queue_free()
	await process_frame
	var display_poses: Array = []
	for id in all_weapons:
		var row := display_poses.size() / 4
		var column := display_poses.size() % 4
		var pose := Pose.new()
		root.add_child(pose)
		pose.configure(runtime.manifest, runtime.textures)
		pose.position = Vector2(190 + column * 460, 250 + row * 265)
		pose.show_pose(id, CombatPose.ready_clip(id), 0, 1, 0.6)
		pose.scale *= 0.29
		display_poses.append([pose, id])
		var label := Label.new()
		label.position = Vector2(15 + column * 460, 10 + row * 265)
		label.text = id
		label.add_theme_font_size_override("font_size", 17)
		root.add_child(label)
	for face in [1, -1]:
		for display in display_poses:
			display[0].show_pose(display[1], CombatPose.ready_clip(display[1]), 0, face, 0.6)
			display[0].scale *= 0.29
		for frame in range(5):
			await process_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(report.path_join("all-weapons-%s.png" % ("right" if face == 1 else "left")))
	print("WEAPON_EDGES_DONE checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
