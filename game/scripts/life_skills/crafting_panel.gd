extends Control
## 生活技能打造 / 兵器升级统一弹窗：
## - 铁匠铺拆分为「打造」「升级」双页签，药方保持统一漆面风格；
## - 右上角使用统一通用的金色返回箭头按钮；
## - 顶部信息分色区块清晰呈现，批量打造按钮统一置顶；
## - 材料/工钱不足禁止继续 + 数量，且左侧对应缺料项标红；
## - 每项装备/武器显示图标，点击弹出详情 Tips（含基础属性、强化范围及随机词条池）。

signal closed

const RECIPES := preload("res://scripts/life_skills/recipes.gd")
const SERVICE := preload("res://scripts/life_skills/crafting_service.gd")
const TEMPER := preload("res://scripts/life_skills/weapon_tempering.gd")
const THEME := preload("res://scripts/ui/wuxia_theme.gd")
const ART := preload("res://scripts/ui/lacquer_ui.gd")
const EQUIPMENT_IDENTITY := preload("res://scripts/ui/equipment_identity.gd")
const EQUIPMENT_STATS := preload("res://scripts/ui/equipment_stat_presentation.gd")
const TIP_PANEL_TEXTURE := preload("res://art/ui/quest/detail_panel_v2.png")

const QUALITY_NAMES := ["白品", "绿品", "蓝品", "紫品", "橙品"]
const QUALITY_HEX := {
	Item.Quality.COMMON: "#d8dde2",
	Item.Quality.UNCOMMON: "#65d58a",
	Item.Quality.RARE: "#67b7ff",
	Item.Quality.EPIC: "#b56cff",
	Item.Quality.LEGENDARY: "#f0a43a",
}
const SLOT_NAMES := ["武器", "头饰", "护甲", "护手", "鞋履", "饰品"]
const RED_HEX := "#f26464"
const OK_MAT_HEX := "#9ed4c0"
const GOLD_HEX := "#f5cc66"
const MUTED_HEX := "#95a7ad"

var station: String = "medicine"
var tempering_only := false
var stock: Array = []
var station_valid: Callable

var _active_tab: int = 0 # 0 = 打造, 1 = 升级
var _tab_forge_btn: TextureButton
var _tab_upgrade_btn: TextureButton
var _batch_bar: HBoxContainer
var _batch_summary: RichTextLabel
var _batch_btn: Button
var _resource_bar: HBoxContainer
var _rule_label: RichTextLabel
var rows: VBoxContainer
var status: Label

var quantities: Dictionary = {}
var _confirm: FormalConfirmDialog
var _pending_batch: Array[Dictionary] = []
var _pending_temper_id: String = ""
var _pending_rank: int = 0

var _tip_backdrop: Control
var _tip_panel: PanelContainer
var _tip_icon: TextureRect
var _tip_text: RichTextLabel


static func style_button(button: Button) -> void:
	ART.style_button(button, ART.Shape.CELL if button.text in ["−", "＋", "+"] else ART.Shape.ACTION)
	button.add_theme_font_size_override("font_size", 18)
	button.custom_minimum_size = Vector2(44, 38)
	button.focus_mode = Control.FOCUS_NONE


func _ready() -> void:
	name = "LacquerCraftingPanel"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_active_tab = 1 if (station == "blacksmith" and tempering_only) else 0

	var dim := ColorRect.new()
	dim.color = Color(ART.INK_DIM.r, ART.INK_DIM.g, ART.INK_DIM.b, 0.68)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := Control.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-600, -390)
	panel.size = Vector2(1200, 780)
	add_child(panel)
	ART.fit_mobile_modal(panel, 0.92, 0.94, 1.35)

	var frame := TextureRect.new()
	panel.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ART.use_frame(frame)
	frame.size = panel.size

	ART.section(panel, Rect2(66, 120, 1068, 610))
	ART.title(panel, ART.Heading.LIFE, Rect2(410, 20, 380, 92))

	# 统一通用的金色返回箭头按钮（右上角）
	var back_btn := TextureButton.new()
	back_btn.name = "BackArrowButton"
	panel.add_child(back_btn)
	ART.place_back_button(back_btn, frame)
	back_btn.pressed.connect(close_panel)

	var content := VBoxContainer.new()
	content.position = Vector2(94, 138)
	content.size = Vector2(1012, 574)
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)

	# --- 顶部行：页签（打造 / 升级） + 统一批量制造按钮 ---
	var header_group := VBoxContainer.new()
	header_group.add_theme_constant_override("separation", 0)
	content.add_child(header_group)

	var top_bar := HBoxContainer.new()
	top_bar.custom_minimum_size = Vector2(0, 50)
	top_bar.add_theme_constant_override("separation", 6)
	header_group.add_child(top_bar)

	if station == "blacksmith" and not tempering_only:
		_tab_forge_btn = _make_tab_button(ART.Caption.FORGE, "打造新装备")
		_tab_forge_btn.pressed.connect(_switch_tab.bind(0))
		top_bar.add_child(_tab_forge_btn)

		_tab_upgrade_btn = _make_tab_button(ART.Caption.UPGRADE, "升级已有武器")
		_tab_upgrade_btn.pressed.connect(_switch_tab.bind(1))
		top_bar.add_child(_tab_upgrade_btn)
	else:
		var title_lbl := Label.new()
		title_lbl.text = "兵器升级 · 铁匠锻打" if station == "blacksmith" else "随身药方 · 战斗用药"
		THEME.style_label(title_lbl, 26, THEME.GOLD_LIGHT)
		top_bar.add_child(title_lbl)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(top_spacer)

	_batch_bar = HBoxContainer.new()
	_batch_bar.alignment = BoxContainer.ALIGNMENT_END
	_batch_bar.add_theme_constant_override("separation", 12)
	top_bar.add_child(_batch_bar)

	_batch_summary = RichTextLabel.new()
	_batch_summary.bbcode_enabled = true
	_batch_summary.fit_content = true
	_batch_summary.autowrap_mode = TextServer.AUTOWRAP_OFF
	_batch_summary.scroll_active = false
	_batch_summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_batch_summary.add_theme_font_size_override("normal_font_size", 15)
	_batch_summary.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_batch_bar.add_child(_batch_summary)

	_batch_btn = Button.new()
	_batch_btn.name = "BatchCraftButton"
	_batch_btn.text = "批量制药" if station == "medicine" else "批量打造"
	_batch_btn.custom_minimum_size = Vector2(152, 42)
	_batch_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_batch_btn.focus_mode = Control.FOCUS_NONE
	_batch_btn.add_theme_font_size_override("font_size", 18)
	ART.style_button(_batch_btn, ART.Shape.ACTION)
	_batch_btn.pressed.connect(_ask_batch_craft)
	_batch_bar.add_child(_batch_btn)

	if station == "blacksmith" and not tempering_only:
		var tab_divider := ColorRect.new()
		tab_divider.name = "CraftTabDivider"
		tab_divider.custom_minimum_size = Vector2(0, 2)
		tab_divider.color = Color("#a8894d")
		tab_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header_group.add_child(tab_divider)

	# --- 分色资源状态条 ---
	_resource_bar = HBoxContainer.new()
	_resource_bar.add_theme_constant_override("separation", 10)
	content.add_child(_resource_bar)

	# --- 规则提示条（独立底板 + 重点着色） ---
	var rule_panel := PanelContainer.new()
	var rule_box := StyleBoxFlat.new()
	rule_box.bg_color = Color("#112027")
	rule_box.border_color = Color("#8f7a4d")
	rule_box.border_width_left = 3
	rule_box.border_width_top = 1
	rule_box.border_width_right = 1
	rule_box.border_width_bottom = 1
	rule_box.set_corner_radius_all(4)
	rule_box.content_margin_left = 12
	rule_box.content_margin_right = 12
	rule_box.content_margin_top = 6
	rule_box.content_margin_bottom = 6
	rule_panel.add_theme_stylebox_override("panel", rule_box)
	content.add_child(rule_panel)

	_rule_label = RichTextLabel.new()
	_rule_label.bbcode_enabled = true
	_rule_label.fit_content = true
	_rule_label.scroll_active = false
	_rule_label.add_theme_font_size_override("normal_font_size", 15)
	_rule_label.add_theme_color_override("default_color", Color("#c6d4d8"))
	_rule_label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	rule_panel.add_child(_rule_label)

	# --- 主列表滚动区 ---
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)

	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 10)
	scroll.add_child(rows)

	# --- 底部结果提示 ---
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(0, 26)
	THEME.style_label(status, 17, THEME.JADE)
	content.add_child(status)

	# --- 点击物品弹出的属性 Tips 浮层 ---
	_build_tip_overlay()

	# --- 正式确认弹窗 ---
	_confirm = load("res://scenes/ui/formal_confirm_dialog.tscn").instantiate() as FormalConfirmDialog
	add_child(_confirm)
	_confirm.confirmed.connect(_commit)
	_confirm.cancelled.connect(_clear_pending)

	refresh()


func _make_tab_button(word: ART.Caption, tip: String) -> TextureButton:
	var btn := TextureButton.new()
	btn.custom_minimum_size = Vector2(174, 50)
	btn.size = Vector2(174, 50)
	btn.toggle_mode = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.tooltip_text = tip
	ART.caption(btn, word)
	var cap := btn.get_node_or_null("LacquerCaption") as TextureRect
	if cap != null:
		cap.offset_left = 14
		cap.offset_right = -14
		cap.offset_top = 8
		cap.offset_bottom = -8
	ART.style_tab(btn, false, false)
	return btn


func _switch_tab(tab_index: int) -> void:
	if _active_tab == tab_index:
		return
	_active_tab = tab_index
	_hide_tip()
	status.text = ""
	refresh()


func _update_tab_visuals() -> void:
	if is_instance_valid(_tab_forge_btn):
		ART.style_tab(_tab_forge_btn, _active_tab == 0, false)
		_tab_forge_btn.set_pressed_no_signal(_active_tab == 0)
	if is_instance_valid(_tab_upgrade_btn):
		ART.style_tab(_tab_upgrade_btn, _active_tab == 1, false)
		_tab_upgrade_btn.set_pressed_no_signal(_active_tab == 1)


func refresh() -> void:
	if not is_instance_valid(rows):
		return
	_update_tab_visuals()
	_refresh_resource_bar()
	_refresh_rule_banner()
	for child: Node in rows.get_children():
		rows.remove_child(child)
		child.queue_free()

	var is_upgrade_tab := (station == "blacksmith" and _active_tab == 1)
	_batch_bar.visible = not is_upgrade_tab

	if is_upgrade_tab:
		_populate_upgrade_rows()
	else:
		_clamp_batch_quantities()
		_populate_craft_rows()
		_refresh_batch_bar()


func _refresh_resource_bar() -> void:
	for child: Node in _resource_bar.get_children():
		_resource_bar.remove_child(child)
		child.queue_free()
	if station == "blacksmith":
		_add_resource_pill("铁矿石", str(Inventory.count_of(&"iron_ore")), "#8ad4e8")
		_add_resource_pill("当前银两", "%d 金" % GameState.gold, GOLD_HEX)
	else:
		_add_resource_pill("白芍", str(Inventory.count_of(&"field_herb_peony")), "#7de09e")
		_add_resource_pill("甘草", str(Inventory.count_of(&"field_herb_licorice")), "#7de09e")
		_add_resource_pill("制药工钱", "免费", "#8ad4e8")
	var bag_used := Inventory.bag_slot_count()
	var bag_max := Inventory.MAX_SLOTS
	var bag_color := RED_HEX if bag_used >= bag_max else "#9dd4c2"
	_add_resource_pill("背包空间", "%d / %d" % [bag_used, bag_max], bag_color)


func _add_resource_pill(label_text: String, value_text: String, value_hex: String) -> void:
	var pill := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#0e1a20")
	box.border_color = Color("#3e5056")
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	pill.add_theme_stylebox_override("panel", box)
	_resource_bar.add_child(pill)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	pill.add_child(h)

	var lbl := Label.new()
	lbl.text = label_text
	THEME.style_label(lbl, 14, Color("#98adb4"), false)
	h.add_child(lbl)

	var val := Label.new()
	val.text = value_text
	THEME.style_label(val, 15, Color(value_hex), false)
	h.add_child(val)


func _refresh_rule_banner() -> void:
	if station == "medicine":
		_rule_label.text = "[color=#e8cc8c]配药说明：[/color]随身制药[color=#65d58a]不耗银两[/color]；调好数量后点击右上角 [color=#f5cc66]「批量制药」[/color] 一次入包，后期高级药方需通过江湖秘方解锁。"
	elif _active_tab == 1:
		_rule_label.text = "[color=#e8cc8c]升级规则：[/color]仅可强化已有武器，[color=#f5cc66]+1～+3[/color] 每级 [color=#65d58a]攻击 +2[/color]；升至 [color=#f5cc66]+3[/color] 品质提升一阶（橙品不变），并随机获得 [color=#b58cff]1～2 条不重复词条[/color]。[color=#8ad4e8]点击武器[/color]查看当前属性与词条池。"
	else:
		_rule_label.text = "[color=#e8cc8c]打造说明：[/color]调整下方各装备数量后，点击右上角 [color=#f5cc66]「批量打造」[/color] 一次制成；[color=#8ad4e8]点击图标或装备名[/color]可查看基础属性及武器强化词条范围。"


# === 批量打造数量核算（防止超扣材料、工钱或背包空间） ===

func _allocated_totals(exclude_recipe_id: String = "") -> Dictionary:
	var mats: Dictionary = {}
	var gold := 0
	var equip_slots := 0
	for recipe: Dictionary in RECIPES.for_station(station, stock):
		var id := String(recipe.id)
		if id == exclude_recipe_id:
			continue
		var qty := int(quantities.get(id, 0))
		if qty <= 0:
			continue
		gold += int(recipe.gold) * qty
		for mat: String in recipe.ingredients:
			mats[mat] = int(mats.get(mat, 0)) + int(recipe.ingredients[mat]) * qty
		var out_item := Inventory.load_item_by_id(StringName(recipe.output))
		if out_item != null and not out_item.stackable:
			equip_slots += int(recipe.count) * qty
	return {"materials": mats, "gold": gold, "equip_slots": equip_slots}


func _max_craftable_for(recipe: Dictionary) -> int:
	var id := String(recipe.id)
	var level := GameState.player.level if GameState.player != null else 0
	if level < int(recipe.min_level):
		return 0
	var out_item := Inventory.load_item_by_id(StringName(recipe.output))
	if out_item == null:
		return 0
	var used := _allocated_totals(id)
	var used_mats: Dictionary = used.materials
	var max_q := SERVICE.MAX_QUANTITY
	for mat: String in recipe.ingredients:
		var per_unit := int(recipe.ingredients[mat])
		if per_unit <= 0:
			return 0
		var avail := maxi(0, Inventory.count_of(StringName(mat)) - int(used_mats.get(mat, 0)))
		@warning_ignore("integer_division")
		max_q = mini(max_q, avail / per_unit)
	var unit_gold := int(recipe.gold)
	if unit_gold > 0:
		var avail_gold := maxi(0, GameState.gold - int(used.gold))
		@warning_ignore("integer_division")
		max_q = mini(max_q, avail_gold / unit_gold)
	if not out_item.stackable:
		var free_slots := maxi(0, Inventory.MAX_SLOTS - Inventory.bag_slot_count() - int(used.equip_slots))
		max_q = mini(max_q, free_slots)
	return clampi(max_q, 0, SERVICE.MAX_QUANTITY)


func _clamp_batch_quantities() -> void:
	for recipe: Dictionary in RECIPES.for_station(station, stock):
		var id := String(recipe.id)
		var cur := int(quantities.get(id, 0))
		if cur <= 0:
			quantities[id] = 0
			continue
		var cap := _max_craftable_for(recipe)
		quantities[id] = clampi(cur, 0, cap)


func _populate_craft_rows() -> void:
	var recipes := RECIPES.for_station(station, stock)
	var current_group := ""
	for recipe: Dictionary in recipes:
		var id := String(recipe.id)
		if station == "medicine":
			var group := String(recipe.get("group", "basic"))
			if group != current_group:
				current_group = group
				match group:
					"basic":
						_add_section_heading("基础药方 · 恢复与解毒（免银两）")
					"combat":
						_add_section_heading("临战药方 · 店铺不出售（免银两）")
					"advanced":
						_add_section_heading("高阶秘方 · 特殊习得（免银两）")
		var item := Inventory.load_item_by_id(StringName(recipe.output))
		if item == null:
			continue
		var qty := int(quantities.get(id, 0))
		var max_q := _max_craftable_for(recipe)
		rows.add_child(_make_craft_row(recipe, item, qty, max_q))


func _make_craft_row(recipe: Dictionary, item: Item, qty: int, max_q: int) -> Control:
	var id := String(recipe.id)
	var card := _make_row_card(qty > 0)

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	card.add_child(line)

	# 1. 物品图标按钮（点击弹出属性 Tips）
	var icon_btn := _make_item_icon_button(item)
	icon_btn.pressed.connect(_show_item_tip.bind(item, icon_btn, false))
	line.add_child(icon_btn)

	# 2. 中间信息区：名称 + 类型 + 分色材料需求（缺料标红）+ 简述
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	line.add_child(info)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 10)
	info.add_child(head_row)

	var name_btn := Button.new()
	name_btn.flat = true
	name_btn.focus_mode = Control.FOCUS_NONE
	name_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	name_btn.text = item.display_name
	name_btn.tooltip_text = "点击查看详细属性"
	var q_color := Color(String(QUALITY_HEX.get(item.quality, "#d8dde2")))
	name_btn.add_theme_font_size_override("font_size", 20)
	name_btn.add_theme_color_override("font_color", q_color)
	name_btn.add_theme_color_override("font_hover_color", q_color.lightened(0.22))
	name_btn.add_theme_color_override("font_pressed_color", q_color)
	name_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	name_btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	name_btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	name_btn.pressed.connect(_show_item_tip.bind(item, icon_btn, false))
	head_row.add_child(name_btn)

	var badge := _make_tag_label(_item_type_tag(item), "#8aa8b0")
	head_row.add_child(badge)

	var tip_hint := _make_tag_label("详情", "#6ea296")
	head_row.add_child(tip_hint)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(spacer)

	# 分色消耗需求（按当前已选数量，若为 0 则按单份 1 件展示并标红缺少的材料/工钱）
	var cost_lbl := RichTextLabel.new()
	cost_lbl.bbcode_enabled = true
	cost_lbl.fit_content = true
	cost_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	cost_lbl.scroll_active = false
	cost_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost_lbl.add_theme_font_size_override("normal_font_size", 15)
	cost_lbl.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	cost_lbl.text = _format_recipe_cost_bbcode(recipe, maxi(1, qty))
	head_row.add_child(cost_lbl)

	# 下方简述 + 缺少条件醒目红字
	var desc_lbl := RichTextLabel.new()
	desc_lbl.bbcode_enabled = true
	desc_lbl.fit_content = true
	desc_lbl.scroll_active = false
	desc_lbl.add_theme_font_size_override("normal_font_size", 14)
	desc_lbl.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	var summary := _brief_item_stats(item)
	var shortage := _shortage_note(recipe, max_q)
	if shortage.is_empty():
		desc_lbl.text = "[color=%s]%s[/color]" % [MUTED_HEX, summary]
	else:
		desc_lbl.text = "[color=%s]%s[/color]  [color=%s]· %s[/color]" % [MUTED_HEX, summary, RED_HEX, shortage]
	info.add_child(desc_lbl)

	# 3. 右侧数量调节器（材料不足时 ＋ 按钮直接禁用，不再有单行制造按钮）
	var ctrl_box := VBoxContainer.new()
	ctrl_box.custom_minimum_size = Vector2(142, 0)
	ctrl_box.alignment = BoxContainer.ALIGNMENT_CENTER
	ctrl_box.add_theme_constant_override("separation", 3)
	line.add_child(ctrl_box)

	var stepper := HBoxContainer.new()
	stepper.alignment = BoxContainer.ALIGNMENT_CENTER
	stepper.add_theme_constant_override("separation", 8)
	ctrl_box.add_child(stepper)

	var minus := Button.new()
	minus.text = "−"
	_style_stepper_btn(minus)
	minus.disabled = qty <= 0
	minus.pressed.connect(_change_quantity.bind(id, -1, recipe))
	stepper.add_child(minus)

	var count_lbl := Label.new()
	count_lbl.text = str(qty)
	count_lbl.custom_minimum_size = Vector2(36, 34)
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	THEME.style_label(count_lbl, 20, Color(GOLD_HEX) if qty > 0 else Color("#6e7e84"), false)
	stepper.add_child(count_lbl)

	var plus := Button.new()
	plus.text = "＋"
	_style_stepper_btn(plus)
	plus.disabled = qty >= max_q
	plus.tooltip_text = "材料或工钱不足" if max_q <= 0 else ("已达可制作上限" if qty >= max_q else "增加制造数量")
	plus.pressed.connect(_change_quantity.bind(id, 1, recipe))
	stepper.add_child(plus)

	var cap_lbl := Label.new()
	cap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if max_q <= 0:
		cap_lbl.text = "不可打造"
		THEME.style_label(cap_lbl, 12, Color(RED_HEX), false)
	else:
		cap_lbl.text = "最多可做 %d" % max_q
		THEME.style_label(cap_lbl, 12, Color("#7fa69d"), false)
	ctrl_box.add_child(cap_lbl)

	return card


func _format_recipe_cost_bbcode(recipe: Dictionary, mult: int) -> String:
	var id := String(recipe.id)
	var used := _allocated_totals(id)
	var used_mats: Dictionary = used.materials
	var parts: Array[String] = []
	for mat: String in recipe.ingredients:
		var res := Inventory.load_item_by_id(StringName(mat))
		var mat_name := res.display_name if res != null else mat
		var req := int(recipe.ingredients[mat]) * mult
		var avail := maxi(0, Inventory.count_of(StringName(mat)) - int(used_mats.get(mat, 0)))
		if avail < req:
			parts.append("[color=%s]%s %d/%d[/color]" % [RED_HEX, mat_name, avail, req])
		else:
			parts.append("[color=%s]%s %d/%d[/color]" % [OK_MAT_HEX, mat_name, avail, req])
	var gold_req := int(recipe.gold) * mult
	if gold_req > 0:
		var avail_gold := maxi(0, GameState.gold - int(used.gold))
		if avail_gold < gold_req:
			parts.append("[color=%s]工钱 %d 金[/color]" % [RED_HEX, gold_req])
		else:
			parts.append("[color=%s]工钱 %d 金[/color]" % [GOLD_HEX, gold_req])
	var level := GameState.player.level if GameState.player != null else 0
	if level < int(recipe.min_level):
		parts.append("[color=%s]需 %d 级[/color]" % [RED_HEX, int(recipe.min_level)])
	return "  [color=#53656b]·[/color]  ".join(parts)


func _shortage_note(recipe: Dictionary, max_q: int) -> String:
	if max_q > 0:
		return ""
	var id := String(recipe.id)
	var level := GameState.player.level if GameState.player != null else 0
	if level < int(recipe.min_level):
		return "需要达到 %d 级" % int(recipe.min_level)
	var used := _allocated_totals(id)
	var used_mats: Dictionary = used.materials
	var lacks: Array[String] = []
	for mat: String in recipe.ingredients:
		var req := int(recipe.ingredients[mat])
		var avail := maxi(0, Inventory.count_of(StringName(mat)) - int(used_mats.get(mat, 0)))
		if avail < req:
			var res := Inventory.load_item_by_id(StringName(mat))
			lacks.append("缺少%s %d" % [res.display_name if res != null else mat, req - avail])
	var gold_req := int(recipe.gold)
	var avail_gold := maxi(0, GameState.gold - int(used.gold))
	if gold_req > 0 and avail_gold < gold_req:
		lacks.append("缺少工钱 %d 金" % (gold_req - avail_gold))
	if not lacks.is_empty():
		return "，".join(lacks)
	var out_item := Inventory.load_item_by_id(StringName(recipe.output))
	if out_item != null and not out_item.stackable and Inventory.bag_slot_count() + int(used.equip_slots) >= Inventory.MAX_SLOTS:
		return "背包空间不足"
	return "当前无法制作"


func _change_quantity(id: String, delta: int, recipe: Dictionary) -> void:
	var cap := _max_craftable_for(recipe)
	var next_q := clampi(int(quantities.get(id, 0)) + delta, 0, cap)
	quantities[id] = next_q
	refresh()


func _refresh_batch_bar() -> void:
	var total_items := 0
	var total_gold := 0
	var total_mats: Dictionary = {}
	for recipe: Dictionary in RECIPES.for_station(station, stock):
		var id := String(recipe.id)
		var q := int(quantities.get(id, 0))
		if q <= 0:
			continue
		total_items += int(recipe.count) * q
		total_gold += int(recipe.gold) * q
		for mat: String in recipe.ingredients:
			total_mats[mat] = int(total_mats.get(mat, 0)) + int(recipe.ingredients[mat]) * q
	_batch_btn.disabled = total_items <= 0
	if total_items <= 0:
		_batch_summary.text = "[color=#7f9298]请先在下方选择数量[/color]"
		return
	var chunks: Array[String] = ["[color=#f2e7cf]已选 [color=#f5cc66]%d[/color] 件[/color]" % total_items]
	for mat: String in total_mats:
		var res := Inventory.load_item_by_id(StringName(mat))
		chunks.append("[color=%s]%s %d[/color]" % [OK_MAT_HEX, res.display_name if res != null else mat, int(total_mats[mat])])
	if total_gold > 0:
		chunks.append("[color=%s]%d 金[/color]" % [GOLD_HEX, total_gold])
	_batch_summary.text = "  [color=#53656b]·[/color]  ".join(chunks)


func _ask_batch_craft() -> void:
	if not station_valid.is_valid() or not station_valid.call():
		close_panel()
		return
	_hide_tip()
	var batch: Array[Dictionary] = []
	var item_lines: Array[String] = []
	var total_gold := 0
	var total_mats: Dictionary = {}
	for recipe: Dictionary in RECIPES.for_station(station, stock):
		var id := String(recipe.id)
		var q := int(quantities.get(id, 0))
		if q <= 0:
			continue
		var item := Inventory.load_item_by_id(StringName(recipe.output))
		if item == null:
			continue
		batch.append({"id": id, "qty": q, "name": item.display_name})
		item_lines.append("%s ×%d" % [item.display_name, int(recipe.count) * q])
		total_gold += int(recipe.gold) * q
		for mat: String in recipe.ingredients:
			total_mats[mat] = int(total_mats.get(mat, 0)) + int(recipe.ingredients[mat]) * q
	if batch.is_empty():
		return
	_pending_batch = batch
	_pending_temper_id = ""
	_pending_rank = 0
	var cost_parts: Array[String] = []
	for mat: String in total_mats:
		var res := Inventory.load_item_by_id(StringName(mat))
		cost_parts.append("%s ×%d" % [res.display_name if res != null else mat, int(total_mats[mat])])
	if total_gold > 0:
		cost_parts.append("工钱 %d 金" % total_gold)
	var title_str := "确认批量制药" if station == "medicine" else "确认批量打造"
	var msg := "制作：[b]%s[/b]\n总计消耗：%s。\n成功后成品放入背包，不自动穿戴。" % ["、".join(item_lines), "，".join(cost_parts)]
	_confirm.show_confirm(title_str, msg, "确认制作", "再想想")


# === 升级页签（针对已有武器强化 +1～+3） ===

func _populate_upgrade_rows() -> void:
	var count := 0
	for entry: Dictionary in Inventory.slots:
		var weapon := entry.get("item") as Equipment
		if weapon == null or weapon.slot != Equipment.Slot.WEAPON:
			continue
		count += 1
		rows.add_child(_make_upgrade_row(entry, weapon))
	if count == 0:
		var empty := Label.new()
		empty.text = "当前没有可升级的武器（可切回「打造」页签制作新兵器）"
		empty.custom_minimum_size = Vector2(0, 120)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		THEME.style_label(empty, 18, THEME.MUTED)
		rows.add_child(empty)


func _make_upgrade_row(entry: Dictionary, weapon: Equipment) -> Control:
	var id := String(entry.instance_id)
	var preview := SERVICE.preview_temper(id, station)
	var card := _make_row_card(false)

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	card.add_child(line)

	# 1. 武器图标（点击弹出详情 Tips，含当前属性 + 下一级预览 + 随机词条池）
	var icon_btn := _make_item_icon_button(weapon)
	icon_btn.pressed.connect(_show_item_tip.bind(weapon, icon_btn, true))
	line.add_child(icon_btn)

	# 2. 中间武器信息区
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	line.add_child(info)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 10)
	info.add_child(head_row)

	var name_btn := Button.new()
	name_btn.flat = true
	name_btn.focus_mode = Control.FOCUS_NONE
	name_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	name_btn.text = weapon.display_name
	name_btn.tooltip_text = "点击查看武器属性与强化预览"
	var q_color := Color(String(QUALITY_HEX.get(weapon.quality, "#d8dde2")))
	name_btn.add_theme_font_size_override("font_size", 20)
	name_btn.add_theme_color_override("font_color", q_color)
	name_btn.add_theme_color_override("font_hover_color", q_color.lightened(0.22))
	name_btn.add_theme_color_override("font_pressed_color", q_color)
	name_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	name_btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	name_btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	name_btn.pressed.connect(_show_item_tip.bind(weapon, icon_btn, true))
	head_row.add_child(name_btn)

	var q_idx := clampi(int(weapon.quality), 0, QUALITY_NAMES.size() - 1)
	head_row.add_child(_make_tag_label(QUALITY_NAMES[q_idx], String(QUALITY_HEX.get(weapon.quality, "#d8dde2"))))

	var owner := Inventory.get_instance_equipped_character_id(id)
	var member := GameState.get_party_member(owner) if owner != &"" else null
	var loc_text := "背包" if member == null else "%s已装备" % member.display_name
	head_row.add_child(_make_tag_label(loc_text, "#72d2a6" if member != null else "#8ea2a8"))

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(spacer)

	# 分色升级消耗（缺少铁矿或工钱标红）
	var cost_lbl := RichTextLabel.new()
	cost_lbl.bbcode_enabled = true
	cost_lbl.fit_content = true
	cost_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	cost_lbl.scroll_active = false
	cost_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost_lbl.add_theme_font_size_override("normal_font_size", 15)
	cost_lbl.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	if preview.has("ore"):
		var ore_req := int(preview.ore)
		var gold_req := int(preview.gold)
		var ore_have := Inventory.count_of(&"iron_ore")
		var ore_col := RED_HEX if ore_have < ore_req else OK_MAT_HEX
		var gold_col := RED_HEX if GameState.gold < gold_req else GOLD_HEX
		cost_lbl.text = "[color=%s]铁矿石 %d/%d[/color]  [color=#53656b]·[/color]  [color=%s]工钱 %d 金[/color]" % [ore_col, ore_have, ore_req, gold_col, gold_req]
	else:
		cost_lbl.text = "[color=#b58cff]已达最高强化 +3[/color]"
	head_row.add_child(cost_lbl)

	# 下方成长预览
	var sub_lbl := RichTextLabel.new()
	sub_lbl.bbcode_enabled = true
	sub_lbl.fit_content = true
	sub_lbl.scroll_active = false
	sub_lbl.add_theme_font_size_override("normal_font_size", 14)
	sub_lbl.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	if preview.has("rank"):
		var next_rank := int(preview.rank)
		var next_atk := weapon.atk_bonus + 2
		var preview_txt := "[color=%s]当前攻击 %d → [color=#65d58a]%d (+2)[/color][/color]" % [MUTED_HEX, weapon.atk_bonus, next_atk]
		if next_rank == TEMPER.MAX_RANK:
			preview_txt += "  [color=#b58cff]· 升品 + 随机 1～2 条词条[/color]"
		if not bool(preview.ok):
			preview_txt += "  [color=%s]· %s[/color]" % [RED_HEX, String(preview.message)]
		sub_lbl.text = preview_txt
	else:
		var affix_txts: Array[String] = []
		for af: String in weapon.forge_affixes:
			if TEMPER.AFFIX_NAMES.has(af):
				affix_txts.append(String(TEMPER.AFFIX_NAMES[af]).split("：")[0])
		var af_str := " · 词条：" + "、".join(affix_txts) if not affix_txts.is_empty() else ""
		sub_lbl.text = "[color=%s]当前攻击 %d%s[/color]" % [MUTED_HEX, weapon.atk_bonus, af_str]
	info.add_child(sub_lbl)

	# 3. 右侧升级操作按钮
	var btn := Button.new()
	btn.text = "升至 +%d" % int(preview.rank) if preview.has("rank") else "已满级"
	btn.custom_minimum_size = Vector2(118, 38)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 16)
	ART.style_button(btn, ART.Shape.ACTION)
	btn.disabled = not bool(preview.ok)
	btn.tooltip_text = String(preview.message)
	btn.pressed.connect(_ask_temper.bind(id))
	line.add_child(btn)

	return card


func _ask_temper(id: String) -> void:
	if not station_valid.is_valid() or not station_valid.call():
		close_panel()
		return
	_hide_tip()
	var preview := SERVICE.preview_temper(id, station)
	var weapon := Inventory.find_slot_by_instance(id).get("item") as Equipment
	if not bool(preview.ok) or weapon == null:
		status.text = String(preview.message)
		return
	_pending_batch.clear()
	_pending_temper_id = id
	_pending_rank = int(preview.rank)
	var extra := ""
	if _pending_rank == TEMPER.MAX_RANK:
		extra = "\n" + ("橙品不再升品；" if weapon.quality == Item.Quality.LEGENDARY else "品质提升一级；") + "随机生成 1～2 条不同效果，不可重掷。"
	_confirm.show_confirm(
		"确认升级武器",
		"%s · 升至 +%d（攻击 +2）\n消耗铁矿石 %d，工钱 %d 金。%s" % [weapon.display_name, _pending_rank, int(preview.ore), int(preview.gold), extra],
		"确认升级",
		"再想想"
	)


func _commit() -> void:
	if not station_valid.is_valid() or not station_valid.call():
		close_panel()
		return
	if not _pending_temper_id.is_empty() and _pending_rank > 0:
		var tid := _pending_temper_id
		var rank := _pending_rank
		_clear_pending()
		var temper_result := SERVICE.temper(tid, station, rank)
		status.text = String(temper_result.message)
		refresh()
		return
	if _pending_batch.is_empty():
		return
	var batch := _pending_batch.duplicate(true)
	_clear_pending()
	var made: Array[String] = []
	var last_err := ""
	for entry: Dictionary in batch:
		var res := SERVICE.craft(String(entry.id), int(entry.qty), station, stock)
		if bool(res.ok):
			made.append("%s ×%d" % [String(entry.name), int(res.output_count)])
			quantities[String(entry.id)] = 0
		else:
			last_err = String(res.message)
			break
	refresh()
	if not made.is_empty():
		status.text = "已制成 %s，已放入背包。" % "、".join(made) + ("" if last_err.is_empty() else "（部分未完成：%s）" % last_err)
	elif not last_err.is_empty():
		status.text = last_err


func _clear_pending() -> void:
	_pending_batch.clear()
	_pending_temper_id = ""
	_pending_rank = 0


# === 点击装备/道具弹出详情 Tips（含基础属性、强化范围与随机词条池） ===

func _build_tip_overlay() -> void:
	_tip_backdrop = Control.new()
	_tip_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tip_backdrop.z_index = 55
	_tip_backdrop.visible = false
	_tip_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_tip_backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_hide_tip()
			get_viewport().set_input_as_handled()
	)
	add_child(_tip_backdrop)

	_tip_panel = PanelContainer.new()
	_tip_panel.custom_minimum_size = Vector2(430, 140)
	_tip_panel.z_index = 56
	_tip_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxTexture.new()
	style.texture = TIP_PANEL_TEXTURE
	style.texture_margin_left = 26
	style.texture_margin_right = 26
	style.texture_margin_top = 26
	style.texture_margin_bottom = 26
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	_tip_panel.add_theme_stylebox_override("panel", style)
	_tip_backdrop.add_child(_tip_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_tip_panel.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)

	var icon_frame := PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(56, 56)
	icon_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	icon_frame.add_theme_stylebox_override("panel", ART.surface(ART.Shape.CELL, 0, Vector4(4, 4, 4, 4)))
	top.add_child(icon_frame)

	_tip_icon = TextureRect.new()
	_tip_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tip_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tip_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_frame.add_child(_tip_icon)

	_tip_text = RichTextLabel.new()
	_tip_text.bbcode_enabled = true
	_tip_text.fit_content = true
	_tip_text.scroll_active = false
	_tip_text.custom_minimum_size = Vector2(330, 80)
	_tip_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tip_text.add_theme_font_size_override("normal_font_size", 15)
	_tip_text.add_theme_color_override("default_color", THEME.TEXT)
	_tip_text.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	top.add_child(_tip_text)
	EQUIPMENT_IDENTITY.style_lore(_tip_text)


func _show_item_tip(item: Item, anchor: Control, is_upgrade_view: bool) -> void:
	if item == null:
		return
	_tip_icon.texture = load(item.icon_path) as Texture2D if ResourceLoader.exists(item.icon_path, "Texture2D") else null
	var q_hex: String = String(QUALITY_HEX.get(item.quality, "#d8dde2"))
	var lines: Array[String] = [
		EQUIPMENT_IDENTITY.title_bbcode(item, 20, q_hex),
		"[color=#8ea4ab]%s · %s[/color]" % [QUALITY_NAMES[clampi(int(item.quality), 0, QUALITY_NAMES.size() - 1)], _item_type_tag(item)],
	]

	if item is Equipment:
		var eq := item as Equipment
		var stat_lines: Array[String] = []
		for row: Dictionary in EQUIPMENT_STATS.rows(eq):
			stat_lines.append("[color=%s]%s[/color]" % [EQUIPMENT_STATS.row_color(row, q_hex), row.text])
		if not stat_lines.is_empty():
			lines.append("\n".join(stat_lines))
		if eq.slot == Equipment.Slot.WEAPON:
			lines.append(_weapon_temper_tip_bbcode(eq, is_upgrade_view))
	elif item.category == Item.Category.CONSUMABLE:
		var effects: Array[String] = []
		if item.heal_hp > 0:
			effects.append("恢复气血 %d" % item.heal_hp)
		if item.heal_mp > 0:
			effects.append("恢复内力 %d" % item.heal_mp)
		if not effects.is_empty():
			lines.append("[color=#72d2a6]%s[/color]" % " · ".join(effects))
		if not item.description.strip_edges().is_empty():
			lines.append("[color=#cfd9dc]%s[/color]" % item.description.strip_edges())
	else:
		if not item.description.strip_edges().is_empty():
			lines.append("[color=#cfd9dc]%s[/color]" % item.description.strip_edges())

	var lore := EQUIPMENT_IDENTITY.lore_bbcode(item)
	if not lore.is_empty():
		lines.append(lore)
	lines.append("[color=#6f848c][font_size=12]%s[/font_size][/color]" % ("点击空白处关闭" if PlatformBridge.is_mobile_runtime() else "点击空白处或按 Esc 关闭"))

	_tip_text.text = "\n".join(lines)
	_tip_panel.reset_size()
	_tip_backdrop.visible = true
	_position_tip.call_deferred(anchor)


func _weapon_temper_tip_bbcode(eq: Equipment, is_upgrade_view: bool) -> String:
	var out: Array[String] = []
	var pool: Array[String] = []
	for key: String in ["bleed", "poison", "crit_damage"]:
		if key != String(eq.special_effect_type) and TEMPER.AFFIX_NAMES.has(key):
			pool.append("  · " + String(TEMPER.AFFIX_NAMES[key]))
	if is_upgrade_view:
		if eq.forge_rank < TEMPER.MAX_RANK:
			var next_rank := eq.forge_rank + 1
			var max_atk := eq.atk_bonus + (TEMPER.MAX_RANK - eq.forge_rank) * 2
			out.append("[color=#f5cc66]── 升级预览（当前 +%d → +%d）──[/color]" % [eq.forge_rank, next_rank])
			out.append("[color=#72d2a6]下级攻击：%d → %d（+2） · 满级 +3 攻击 %d[/color]" % [eq.atk_bonus, eq.atk_bonus + 2, max_atk])
			var next_q: String = QUALITY_NAMES[mini(int(eq.quality) + 1, QUALITY_NAMES.size() - 1)]
			var q_note := "橙品不再升品" if eq.quality == Item.Quality.LEGENDARY else "升至 %s" % next_q
			out.append("[color=#b58cff]+3 突破：%s，随机获得 1～2 条词条：[/color]" % q_note)
			out.append("[color=#c9b8e8]%s[/color]" % "\n".join(pool))
		else:
			out.append("[color=#b58cff]── 已达满级强化 +3 ──[/color]")
	else:
		var atk_min := eq.atk_bonus
		var atk_max := eq.atk_bonus + TEMPER.MAX_RANK * 2
		out.append("[color=#f5cc66]── 强化成长与随机词条 ──[/color]")
		out.append("[color=#72d2a6]攻击范围：%d～%d（铁匠升级 +1～+3，每级 +2）[/color]" % [atk_min, atk_max])
		var next_q: String = QUALITY_NAMES[mini(int(eq.quality) + 1, QUALITY_NAMES.size() - 1)]
		out.append("[color=#b58cff]+3 升品：%s，随机 1～2 条不重复词条：[/color]" % ("保持橙品" if eq.quality == Item.Quality.LEGENDARY else "升至 %s" % next_q))
		out.append("[color=#c9b8e8]%s[/color]" % "\n".join(pool))
	return "\n".join(out)


func _position_tip(anchor: Control) -> void:
	if not is_instance_valid(_tip_panel) or not _tip_backdrop.visible:
		return
	_tip_panel.reset_size()
	var vp := get_viewport_rect().size
	var sz := _tip_panel.size
	var pos := Vector2((vp.x - sz.x) * 0.5, (vp.y - sz.y) * 0.5)
	if is_instance_valid(anchor):
		var rect := anchor.get_global_rect()
		pos = Vector2(rect.end.x + 14.0, rect.position.y - 12.0)
		if pos.x + sz.x > vp.x - 24.0:
			pos.x = rect.position.x - sz.x - 14.0
	pos.x = clampf(pos.x, 24.0, maxf(24.0, vp.x - sz.x - 24.0))
	pos.y = clampf(pos.y, 24.0, maxf(24.0, vp.y - sz.y - 24.0))
	_tip_panel.position = pos.round()


func _hide_tip() -> void:
	if is_instance_valid(_tip_backdrop):
		_tip_backdrop.visible = false


# === 辅助视觉组件 ===

func _make_row_card(highlighted: bool) -> PanelContainer:
	var card := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#182c33") if highlighted else Color("#122027")
	box.border_color = Color("#b59b60") if highlighted else Color("#3a4e54")
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", box)
	return card


func _make_item_icon_button(item: Item) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(54, 54)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.tooltip_text = "点击查看「%s」详细属性" % item.display_name
	var q_col := Color(String(QUALITY_HEX.get(item.quality, "#8c9ea5")))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#0d181d")
	normal.border_color = q_col.darkened(0.28)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#172a32")
	hover.border_color = q_col
	hover.set_border_width_all(2)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(item.icon_path, "Texture2D"):
		icon.texture = load(item.icon_path) as Texture2D
	btn.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 5
	icon.offset_right = -5
	icon.offset_top = 5
	icon.offset_bottom = -5
	return btn


func _style_stepper_btn(btn: Button) -> void:
	ART.style_button(btn, ART.Shape.CELL)
	btn.custom_minimum_size = Vector2(36, 34)
	btn.add_theme_font_size_override("font_size", 18)
	btn.focus_mode = Control.FOCUS_NONE


func _make_tag_label(text: String, color_hex: String) -> PanelContainer:
	var tag := PanelContainer.new()
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box := StyleBoxFlat.new()
	var c := Color(color_hex)
	box.bg_color = Color(c.r, c.g, c.b, 0.14)
	box.border_color = Color(c.r, c.g, c.b, 0.45)
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 1
	box.content_margin_bottom = 1
	tag.add_theme_stylebox_override("panel", box)
	var lbl := Label.new()
	lbl.text = text
	THEME.style_label(lbl, 12, c, false)
	tag.add_child(lbl)
	return tag


func _add_section_heading(text: String) -> void:
	var heading := Label.new()
	heading.text = text
	THEME.style_label(heading, 17, THEME.JADE)
	rows.add_child(heading)


func _item_type_tag(item: Item) -> String:
	if item is Equipment:
		var eq := item as Equipment
		return SLOT_NAMES[clampi(int(eq.slot), 0, SLOT_NAMES.size() - 1)]
	if item.category == Item.Category.CONSUMABLE:
		return "丹药"
	return "物品"


func _brief_item_stats(item: Item) -> String:
	if item is Equipment:
		var eq := item as Equipment
		var parts: Array[String] = []
		if eq.atk_bonus != 0:
			parts.append("攻击 +%d" % eq.atk_bonus)
		var def_total := eq.def_bonus + eq.get_guard_bonus()
		if def_total != 0:
			parts.append("防御 +%d" % def_total)
		if eq.speed_bonus != 0:
			parts.append("速度 %+d" % eq.speed_bonus)
		if eq.get_strength_bonus() != 0:
			parts.append("筋骨 %+d" % eq.get_strength_bonus())
		if eq.get_agility_bonus() != 0:
			parts.append("机敏 %+d" % eq.get_agility_bonus())
		if eq.get_vitality_bonus() != 0:
			parts.append("生命 %+d" % eq.get_vitality_bonus())
		if eq.slot == Equipment.Slot.WEAPON:
			parts.append("可升级 +1～+3（+3 升品并随机 1～2 条词条）")
		return " · ".join(parts) if not parts.is_empty() else item.description.strip_edges()
	return item.description.strip_edges()


func close_panel() -> void:
	_clear_pending()
	_hide_tip()
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if is_instance_valid(_tip_backdrop) and _tip_backdrop.visible:
			_hide_tip()
		elif _confirm.is_open():
			_confirm.close_dialog()
			_clear_pending()
		else:
			close_panel()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode in [KEY_I, KEY_E, KEY_C, KEY_K, KEY_J, KEY_M, KEY_TAB]:
		get_viewport().set_input_as_handled()
