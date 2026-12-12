extends RefCounted

## Identity is independent of quality: forging a common weapon never invents a relic.
const ARTIFACT_ICON := "res://art/ui/equipment_identity/artifact_badge.png"
const HEIRLOOM_ICON := "res://art/ui/equipment_identity/heirloom_badge.png"
const ARTIFACTS := [
	&"seven_star_sword", &"jinhe_duanyue_blade", &"yuanming_sword",
	&"buddha_subduing_staff", &"heaven_piercing_staff", &"golden_hoop_staff",
	&"immortal_gauntlets", &"zhouju_bronze_sword", &"suwusheng_teapot",
	&"celestial_boots", &"celestial_crown", &"crimson_jade_pendant",
	&"immortal_robe", &"xuanwu_divine_armor", &"yuanming_ancient_jade",
]
const HEIRLOOMS := [&"east_tidesound_blade", &"ch1_mine_ward_blade", &"heavy_iron_sword"]
const LORE := {
	&"jinhe_duanyue_blade": "暗火循着刀脊的河纹缓缓流动，仿佛炉中最后一线余烬，从未冷却。",
	&"seven_star_sword": "欧冶子留下的七点星光，至今仍映在龙泉剑身之上。",
	&"yuanming_sword": "渊冥子千年前所铸。古剑仍在等待，能唤醒它的那一脉血。",
	&"buddha_subduing_staff": "少林镇寺重器。握杵之人先须记得，降魔亦是护生。",
	&"heaven_piercing_staff": "棍中气路贯通，凝神听去，竟有潮声遥遥回应。",
	&"golden_hoop_staff": "旧河工铸棍镇桩，行义帮持棍守堤。三道金箍束住的，不只是铁身的暗裂。",
	&"immortal_gauntlets": "相传为仙尊旧物。掌心合拢时，那一缕金光才从指隙透出。",
	&"zhouju_bronze_sword": "古墓主人依古越剑式重铸，并非王器真品。错金鸟篆里的“州句”二字，仍未被岁月磨去。",
	&"suwusheng_teapot": "苏雾笙随身数十年的紫砂壶。壶中盛的，未必总是茶。",
	&"celestial_boots": "相传天罡星力藏于靴中，踏落尘埃，却不曾磨灭那点星光。",
	&"celestial_crown": "传说天尊遗下此冠。历经辗转，光华依旧深藏其中。",
	&"crimson_jade_pendant": "千年赤玉，温色不改。贴近灯火时，玉心像仍藏着一片晚霞。",
	&"immortal_robe": "天蚕丝细若无物，织成衣后，仍不肯沾染尘埃。",
	&"xuanwu_divine_armor": "甲中嵌有玄武壳片。沉默的纹路，比铸甲的炉火还要古老。",
	&"yuanming_ancient_jade": "渊冥子千年前的佩玉。锁过《太微经略》的封匣，至今仍有余温。",
	&"east_tidesound_blade": "刀从潮门旧泊位的沉箱中归来，护手上撬断箱扣的凹痕，却再也磨不掉。",
	&"ch1_mine_ward_blade": "废矿护路人留下的短刀。刃口有缺，那份护住来路的心意仍在。",
	&"heavy_iron_sword": "古峰山涧中重见天日。乌黑的玄铁剑身，沉得像还压着山中岁月。",
	&"linxi_iron_sword": "杜青衫打了三天。林西的铁，竹尾的水，一同淬进了这柄剑。",
	&"master_linxi_jade": "刑樊天随身多年的白玉扣，下山前连同短笺一起留在了木箱里。",
	&"linxi_springleaf_sword": "杜青衫所铸，与林西铁剑同炉。疗伤前，青禾总会轻抵剑柄上的青绳结。",
	&"zhuwei_bamboo_sleeve_crossbow": "缴自密林伏击者。悦无姮拆去了毒匣，却留下了竹臂中的三矢机括。",
	&"tiger_roar_blade": "刀背虎纹伏于掌下，挥刀时才随风长啸。",
	&"iron_sword": "旧木箱里的制式铁剑。锈斑可以磨去，初次握剑的心绪却难忘。",
	&"wooden_staff": "一根硬木，几处掌痕。江湖路也可以从这里开始。",
}


static func kind(item: Item) -> String:
	if not item is Equipment:
		return ""
	if item.item_id in ARTIFACTS:
		return "神器"
	if item.item_id in HEIRLOOMS:
		return "珍稀名器"
	return ""


static func icon_path(item: Item) -> String:
	match kind(item):
		"神器": return ARTIFACT_ICON
		"珍稀名器": return HEIRLOOM_ICON
	return ""


static func badge(item: Item, pixels: int = 26) -> TextureRect:
	var node := TextureRect.new()
	node.name = "EquipmentIdentityBadge"
	node.custom_minimum_size = Vector2(pixels, pixels)
	node.size = node.custom_minimum_size
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := icon_path(item)
	if not path.is_empty():
		node.texture = load(path) as Texture2D
	node.visible = node.texture != null
	node.set_meta("equipment_identity", kind(item))
	return node


static func _tr_eq(text: String) -> String:
	var ml := Engine.get_main_loop() as SceneTree
	var loc := ml.root.get_node_or_null("LocalizationManager") if ml != null and ml.root != null else null
	if loc != null and loc.has_method("t_compound"):
		return String(loc.call("t_compound", text))
	return text


static func title_bbcode(item: Item, pixels: int, color: String) -> String:
	var path := icon_path(item)
	var mark := "[img=%dx%d]%s[/img] " % [pixels + 4, pixels + 4, path] if not path.is_empty() else ""
	return "%s[font_size=%d][color=%s]%s[/color][/font_size]" % [mark, pixels, color, _tr_eq(item.display_name)]


static func lore(item: Item) -> String:
	if not item is Equipment:
		return ""
	if LORE.has(item.item_id):
		return _tr_eq(LORE[item.item_id])
	# Existing source descriptions remain the authority for ordinary equipment.
	# Stop before numerical/effect prose instead of duplicating the stat block.
	var text := item.description.strip_edges()
	var end := text.length()
	for token in ["提升", "增加", "增长", "增强", "强化", "主重", "全属性", "佩戴者", "佩戴时", "装备时", "筋骨为主", "防御属性"]:
		var offset := text.find(token)
		if offset >= 0:
			end = mini(end, offset)
	var trimmed := text.left(end).strip_edges().trim_suffix(",").trim_suffix("，")
	if end < text.length() and trimmed.contains("。"):
		trimmed = trimmed.left(trimmed.rfind("。") + 1)
	var tr_trimmed := _tr_eq(trimmed)
	if tr_trimmed != trimmed:
		return tr_trimmed
	var tr_full := _tr_eq(text)
	if tr_full != text:
		return tr_full
	return trimmed


static func kind_display(item: Item) -> String:
	var k := kind(item)
	return _tr_eq(k) if not k.is_empty() else ""


static func lore_bbcode(item: Item, pixels: int = 15) -> String:
	var text := lore(item)
	if text.is_empty():
		return ""
	return "[font_size=%d][color=#c9c4b6]%s[/color][/font_size]" % [pixels, text]


static func style_lore(label: RichTextLabel) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
