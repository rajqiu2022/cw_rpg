extends RefCounted

const Difficulty := preload("res://scripts/domain/challenge_opponent.gd")


## Keep the name in its original map style. Each possible opponent gets a
## separately coloured level so a trainer can offer both easy and hard fights.
class LevelRow extends HBoxContainer:
	var text: String
	var raw_title: String = ""
	var title_label: Label = null
	var labels: Array[Label] = []
	var levels: Array[int] = []
	var hero_level := -1

	func _ready() -> void:
		GameState.player_changed.connect(refresh)
		EventBus.player_leveled_up.connect(_on_level_up)
		var loc := get_node_or_null("/root/LocalizationManager")
		if loc != null and loc.has_signal("locale_changed"):
			loc.locale_changed.connect(_on_locale_changed)
		refresh()

	func _on_level_up(_new_level: int) -> void:
		refresh()

	func _on_locale_changed(_new_locale: String) -> void:
		if is_instance_valid(title_label) and not raw_title.is_empty():
			title_label.text = Difficulty._tr_name(raw_title) + " · "
		for i: int in mini(labels.size(), levels.size()):
			if is_instance_valid(labels[i]):
				labels[i].text = Difficulty.level_text(levels[i])
		text = Difficulty.caption(raw_title, levels)

	func refresh() -> void:
		var current := GameState.player.level if GameState.player else 1
		if current == hero_level:
			return
		hero_level = current
		for i: int in labels.size():
			labels[i].add_theme_color_override("font_color", Difficulty.difficulty_color(levels[i], current))


static func attach_to_npc(npc: NPCNode) -> void:
	var anchor := npc._name_label
	if not is_instance_valid(anchor):
		return
	var levels := Difficulty.field_levels(npc.interaction_action, npc._resolve_dialog_id(), npc.npc_name)
	if levels.is_empty():
		return
	if anchor.get_node_or_null("ChallengeLevels") != null:
		return
	# NPCNode owns this label's size and recenters it as the actor moves.
	# Keep that layout anchor and let its children paint the coloured runs.
	var row := decorate(anchor.duplicate() as Label, npc.npc_name, levels)
	row.name = "ChallengeLevels"
	anchor.self_modulate.a = 0.0
	anchor.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func decorate(label: Label, title: String, levels: Array[int]) -> Control:
	var shown_title := Difficulty._tr_name(title)
	label.text = shown_title
	if levels.is_empty():
		return label
	var row := LevelRow.new()
	row.raw_title = title
	row.title_label = label
	row.levels = levels
	row.text = Difficulty.caption(title, levels)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.position = label.position
	row.size = label.size
	row.z_index = label.z_index
	row.z_as_relative = label.z_as_relative
	label.position = Vector2.ZERO
	label.z_index = 0
	label.z_as_relative = true
	label.text = shown_title + " · "
	row.add_child(label)
	for i: int in levels.size():
		var number := label.duplicate() as Label
		number.text = Difficulty.level_text(levels[i])
		if levels[i] == Difficulty.HIDDEN_LEVEL:
			Difficulty.use_skull_font(number)
		row.labels.append(number)
		row.add_child(number)
		if i + 1 < levels.size():
			var separator := label.duplicate() as Label
			separator.text = " / "
			row.add_child(separator)
	return row
