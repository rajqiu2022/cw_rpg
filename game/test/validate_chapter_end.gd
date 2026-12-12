extends SceneTree

const CHAPTER_END_SCENE := "res://scenes/chapter_end.tscn"
const ART := preload("res://scripts/ui/lacquer_ui.gd")

var _failed: int = 0


func _initialize() -> void:
	set_meta("skip_chapter_end_autosave", true)
	await process_frame
	var router := root.get_node_or_null("SceneRouter")
	if router != null:
		router.set("_result_payload", {"chapter": 1})
	var packed := load(CHAPTER_END_SCENE) as PackedScene
	_check(packed != null, "chapter end scene cannot load")
	if packed == null:
		quit(1)
		return
	var screen := packed.instantiate() as Control
	root.add_child(screen)
	await process_frame
	await process_frame

	var buttons: Array[Button] = []
	_collect_visible_buttons(screen, buttons)
	_check(buttons.size() == 2, "chapter 1 must show exactly two buttons")
	var texts: Array[String] = []
	for button: Button in buttons:
		texts.append(button.text)
		_check(_has_formal_button_skin(button), "%s does not use the formal three-state skin" % button.name)
		_check(screen.get_global_rect().encloses(button.get_global_rect()), "%s leaves the viewport" % button.name)
	_check(texts.has("继续探索"), "missing explore button")
	_check(texts.has("进入第 2 章"), "missing next chapter button")
	_check((screen.get_node("Frame").texture as AtlasTexture).atlas == ART.FRAME, "missing shared lacquer frame")
	_check(screen.get_node("Landscape").texture == ART.RESULT_BACKDROP, "missing result landscape")
	_check(screen.get_node("%ChapterLabel").text.begins_with("第一章"), "wrong chapter title")
	_check(not screen.get_node("%AutoSaveLabel").visible, "reported a save while autosave was skipped")
	if buttons.size() == 2:
		_check(not buttons[0].get_global_rect().intersects(buttons[1].get_global_rect()), "chapter buttons overlap")

	screen.queue_free()
	await process_frame
	if router != null:
		router.set("_result_payload", {"chapter": 8})
	var final_screen := packed.instantiate() as Control
	root.add_child(final_screen)
	await process_frame
	await process_frame
	var final_buttons: Array[Button] = []
	_collect_visible_buttons(final_screen, final_buttons)
	_check(final_buttons.size() == 1, "chapter 8 must have one explore button")
	if final_buttons.size() == 1:
		_check(final_buttons[0].text == "继续探索", "chapter 8 single button has wrong text")

	print("[ChapterEndCheck] buttons=%d failed=%d" % [buttons.size(), _failed])
	final_screen.queue_free()
	quit(1 if _failed > 0 else 0)


func _has_formal_button_skin(button: Button) -> bool:
	for state in ["normal", "hover", "pressed"]:
		var box := button.get_theme_stylebox(state) as StyleBoxTexture
		if box == null or not box.texture is AtlasTexture:
			return false
		var tex := box.texture as AtlasTexture
		var index := ["normal", "hover", "pressed"].find(state)
		if tex.atlas != ART.CONTROLS or tex.region != ART.REGIONS[ART.Shape.ACTION][index]:
			return false
	return button.has_theme_stylebox_override("focus")


func _collect_visible_buttons(node: Node, result: Array[Button]) -> void:
	for child: Node in node.get_children():
		if child is Button and (child as Button).is_visible_in_tree():
			result.append(child as Button)
		_collect_visible_buttons(child, result)


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failed += 1
	push_error("[ChapterEndCheck] %s" % message)
