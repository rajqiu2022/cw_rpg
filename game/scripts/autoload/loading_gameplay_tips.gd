extends "res://scripts/autoload/loading_manager.gd"

const COUNCIL_CARD := {
	"id": &"alliance_court",
	"image": "res://art/backgrounds/bg_ch8_alliance_ceremonial_platform_gameplay_v1.png",
	"category": "场景手记", "title": "茗雾 · 会盟祭台",
	"body": "登上石阶，五派的旗下各留着一张席。供词和原卷，要在这里由众人同时查验。",
}

## Keep the byte-checked map loader intact. Its transitions call this card picker.
const GAMEPLAY_CARDS: Array[Dictionary] = [
	{
		"id": &"choose_your_sect", "category": "自由入派", "title": "五派山门，由你来选",
		"body": "到了武林大会，哪一派的功夫合你心意，就向哪一派递名帖。若想走自己的路，也可做个散修。",
		"image": "res://art/loading/v1/loading_five_sects.jpg",
		"contexts": [&"startup", &"chapter", &"field"],
	},
	{
		"id": &"explore_clues", "category": "自由探索", "title": "多问一句，多走一程",
		"body": "进城不妨先逛逛摊棚，和当地人聊聊。一句闲话可能把你引向另一座村镇，循着线索走，有机会寻到秘籍或装备。",
		"image": "res://art/loading/v1/loading_misty_pass.jpg",
		"contexts": [&"startup", &"chapter", &"field", &"battle_exit"],
	},
	{
		"id": &"pair_moves_and_mind", "category": "武功与心法", "title": "一招一式，各有行气之法",
		"body": "在武学界面给常用招式配上心法。有些绝学练到九重会遇上关口，读读行功手记，再换一种心法试试。",
		"image": "res://art/loading/v1/loading_inner_cultivation.jpg",
		"contexts": [&"startup", &"field", &"battle_enter", &"battle_exit"],
	},
	{
		"id": &"legendary_weapon_appearance", "category": "神兵外显", "title": "刀未出鞘，锋芒已露",
		"body": "佩上烬河断岳刀，转身就能看见鞘边流动的辉光。等到交手时再看，同一柄刀拔出鞘，光便落在刀锋上。",
		"image": "res://art/loading/v1/loading_sword_practice.jpg",
		"contexts": [&"startup", &"field", &"battle_enter", &"battle_exit"],
	},
	{
		"id": &"sect_admission", "category": "拜师考校", "title": "先递帖，再试身手",
		"body": "声望到了十点，备齐门中所需的物资，便可递上名帖。过了师门的考校，师父才会传你本门功夫。",
		"image": "res://art/loading/v1/loading_sect_admission.jpg",
		"contexts": [&"chapter", &"field"],
	},
]

var _tip_queue: Array[Dictionary] = GAMEPLAY_CARDS.duplicate()
var _seen_tips: Dictionary = {}
var _lore_due := false


func _choose_card(kind: StringName) -> Dictionary:
	if kind == &"field" and _transition_active and SceneRouter.get_current_field_id() == &"ch8_s5_alliance_ceremonial_platform":
		return COUNCIL_CARD
	# Introduce unseen, relevant mechanics first. Then alternate with the lore deck.
	for card: Dictionary in _tip_queue:
		if kind not in card.contexts or card.id == _last_card_id:
			continue
		if _lore_due and _seen_tips.has(card.id):
			continue
		_tip_queue.erase(card)
		_tip_queue.append(card)
		_seen_tips[card.id] = true
		_last_card_id = card.id
		_lore_due = true
		return card
	_lore_due = false
	return super._choose_card(kind)
