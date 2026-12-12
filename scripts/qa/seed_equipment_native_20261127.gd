extends SceneTree

func _initialize() -> void:
	_seed.call_deferred()

func _seed() -> void:
	var state := root.get_node("GameState")
	var inventory := root.get_node("Inventory")
	var router := root.get_node("SceneRouter")
	state.reset_for_new_game()
	inventory.reset_for_new_game()
	root.get_node("QuestManager").reset_for_new_game()
	router.reset_for_new_game()
	for id in [&"tiger_roar_blade", &"jinhe_duanyue_blade", &"east_tidesound_blade", &"ch1_mine_ward_blade"]:
		inventory.add_item(id, 1)
	inventory.equip(&"tiger_roar_blade")
	router._current_field_id = router.START_FIELD_SCENE
	var saved: bool = root.get_node("SaveManager").save_to_slot(0)
	print("NATIVE_ISOLATED_SEED saved=", saved, " user_dir=", OS.get_user_data_dir())
	quit(0 if saved else 1)
