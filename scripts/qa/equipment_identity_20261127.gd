extends SceneTree

const IDENTITY := preload("res://scripts/ui/equipment_identity.gd")
var failures := 0
var report := "F:/Code/RPG_GAME/reports/equipment_identity_20261127"

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	if not ok:
		failures += 1

func _run() -> void:
	print("QA_ENV executable=", OS.get_executable_path(), " editor=", OS.has_feature("editor"), " debug=", OS.is_debug_build())
	if "expect_release" in OS.get_cmdline_user_args():
		check(not OS.has_feature("editor") and not OS.is_debug_build(), "independent Windows release template")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("report="):
			report = argument.trim_prefix("report=")
	DirAccess.make_dir_recursive_absolute(report)
	var inventory := root.get_node("Inventory")
	var state := root.get_node("GameState")
	state._init_default_player()
	inventory.from_dict({})
	var artifact: Equipment = inventory.load_item_by_id(&"jinhe_duanyue_blade")
	var rare: Equipment = inventory.load_item_by_id(&"east_tidesound_blade")
	var ordinary: Equipment = inventory.load_item_by_id(&"iron_sword").duplicate(true)
	check(IDENTITY.kind(artifact) == "神器", "named artifact")
	check(IDENTITY.kind(rare) == "珍稀名器", "quest purple heirloom")
	ordinary.quality = Item.Quality.LEGENDARY
	ordinary.forge_rank = 3
	check(IDENTITY.kind(ordinary).is_empty(), "quality/forging does not invent provenance")
	check(IDENTITY.kind(null).is_empty(), "empty slot")
	for id in IDENTITY.ARTIFACTS + IDENTITY.HEIRLOOMS:
		var item: Item = inventory.load_item_by_id(id)
		check(item != null and not IDENTITY.lore(item).is_empty(), "catalog " + String(id))
	for id in IDENTITY.LORE:
		check(inventory.load_item_by_id(id) != null, "flavor source exists " + String(id))
	var lore_count := 0
	for file in DirAccess.get_files_at("res://data/equipment"):
		if not file.ends_with(".tres"):
			continue
		var equipment := load("res://data/equipment/" + file) as Equipment
		if equipment != null:
			check(not IDENTITY.lore(equipment).is_empty(), "equipment provenance " + file)
			lore_count += 1
	print("EQUIPMENT_LORE_COUNT ", lore_count)
	for path in [IDENTITY.ARTIFACT_ICON, IDENTITY.HEIRLOOM_ICON]:
		var texture := load(path) as Texture2D
		check(texture != null, "badge texture " + path)
		if texture != null:
			check(texture.get_image().get_pixel(0, 0).a == 0, "transparent badge corners")
	var background := ColorRect.new()
	background.color = Color("#142530")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(background)
	var panel := load("res://scripts/ui/character_panel.gd").new() as Control
	root.add_child(panel)
	inventory.add_item(&"jinhe_duanyue_blade", 1)
	inventory.add_item(&"east_tidesound_blade", 1)
	inventory.add_item(&"ch1_mine_ward_blade", 1)
	inventory.equip(&"jinhe_duanyue_blade")
	panel.open()
	await process_frame
	await process_frame
	var slot: Button
	for child in panel.get("_equipment_list").get_children():
		if not child.is_queued_for_deletion() and child.get("equipment_item") == artifact:
			slot = child
			break
	check(slot != null, "actual character equipment slot")
	if slot != null:
		check(slot.find_child("EquipmentIdentityBadge", true, false) != null, "equipped name badge")
		var tooltip: Control = slot._make_custom_tooltip(slot.tooltip_text)
		root.add_child(tooltip)
		tooltip.position = Vector2(1450, 60)
		for frame in range(15):
			await process_frame
		for descendant in tooltip.find_children("*", "Control", true, false):
			print("LAYOUT ", descendant.name, " ", descendant.size, " min=", descendant.get_combined_minimum_size())
		check(tooltip.find_child("EquipmentTooltipLore", true, false) != null, "tooltip footer")
		check(tooltip.size.y < 900 and tooltip.size.x < 700, "tooltip fitted size " + str(tooltip.size))
		if DisplayServer.get_name() != "headless":
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(report.path_join("character-artifact.png"))
		tooltip.queue_free()
	var detail := panel.get("_inventory_detail_label") as RichTextLabel
	check(detail != null and detail.get_theme_font("italics_font") is FontVariation, "real Chinese italic font")
	panel.queue_free()
	await process_frame
	var tooltip_script := load("res://scripts/ui/equipment_tooltip_button.gd")
	for index in range(3):
		var item: Equipment = [artifact, rare, ordinary][index]
		var button: Button = tooltip_script.new()
		root.add_child(button)
		button.equipment_item = item
		button.set_quality_color(Color(["#ff9b38", "#b56cff", "#c0c8d0"][index]))
		button.set_stat_rows(preload("res://scripts/ui/equipment_stat_presentation.gd").rows(item))
		var no_lines: Array[String] = []
		var tip: Control = button._make_custom_tooltip(tooltip_script.compose_text(item.display_name, no_lines))
		root.add_child(tip)
		tip.position = Vector2(70 + 570 * index, 100)
		await process_frame
		check((tip.find_child("EquipmentIdentityBadge", true, false) != null) == (index < 2), "tooltip identity " + item.display_name)
		check(tip.find_child("EquipmentTooltipLore", true, false) != null, "lore " + item.display_name)
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(report.path_join("tooltip-three-identities.png"))
	for child in root.get_children():
		if child is Control and child != background:
			child.queue_free()
	await process_frame
	var item_tip := load("res://scripts/ui/item_detail_tip.gd").new() as ItemDetailTip
	root.add_child(item_tip)
	item_tip.position = Vector2(70, 100)
	item_tip.show_item(artifact)
	var reward_tip := load("res://scripts/ui/quest_reward_detail_tip.gd").new() as ItemDetailTip
	root.add_child(reward_tip)
	reward_tip.position = Vector2(550, 100)
	reward_tip.size = Vector2(420, 500)
	reward_tip.show_item(rare)
	check(reward_tip.get("_identity_badge").visible, "reward named badge")
	reward_tip.show_item(inventory.load_item_by_id(&"healing_pill_minor"))
	check(not reward_tip.get("_identity_badge").visible, "reward badge clears for consumables")
	reward_tip.show_item(rare)
	var old_inventory := load("res://scenes/ui/inventory_panel.tscn").instantiate() as Control
	root.add_child(old_inventory)
	old_inventory._show_detail(rare, 1)
	check("[i]" in old_inventory.get("_detail_label").text and IDENTITY.HEIRLOOM_ICON in old_inventory.get("_detail_label").text, "legacy inventory badge and flavor")
	old_inventory.queue_free()
	check(load("res://scripts/ui/result_victory.gd") != null, "victory UI inheritance compiles")
	for frame in range(15):
		await process_frame
	check(item_tip.size.y < 750, "common detail grows for complete flavor " + str(item_tip.size))
	check("[i]" in item_tip.get("_text").text and "燃锋" in item_tip.get("_text").text, "common detail retains effects and flavor")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(report.path_join("reward-and-detail.png"))
	print("EQUIPMENT_IDENTITY_DONE failures=", failures)
	quit(1 if failures else 0)
