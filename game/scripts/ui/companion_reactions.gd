extends RefCounted

const CAST := {
	"沈青禾": "shen_qinghe", "唐行舟": "tang_xingzhou", "段长风": "duan_changfeng",
	"游历刀客": "duan_changfeng", "悦无姮": "yuewuheng", "赵思颖": "zhao_siying",
	"戚云笙": "qi_yunsheng", "罗望": "warrant_escort_luo", "短镖罗望": "warrant_escort_luo",
	"何平": "warrant_ferryman_hei", "石渡何平": "warrant_ferryman_hei",
}

# Select individual beats. Keep ordinary instructions and evidence-taking in the formal portrait.
const BEATS := {
	"linxi_companion_shen_qinghe:joined": "joy", "linxi_companion_shen_qinghe_offer:joined": "joy",
	"linxi_companion_shen_qinghe:pushback": "anger", "linxi_companion_shen_qinghe:qinghe_red_thread1": "laughter",
	"linxi_companion_shen_qinghe_offer:qinghe_red_thread1": "laughter",
	"linxi_companion_tang_xingzhou:challenge": "laughter", "linxi_companion_tang_xingzhou_after_spar:start": "joy",
	"linxi_companion_tang_xingzhou_after_spar:joined": "laughter", "openworld_duan_changfeng_join:start": "joy",
	"ch1_forest_yuewuxing:n4": "portrait", "ch1_forest_yuewuxing_talk:n6": "sorrow",
	"ch2_rescue_victory:start": "portrait", "ch2_lingyue_arrival:yue_watch1": "soft_smile",
	"ch8_relationship_yuewuheng:together": "soft_smile",
	"ch4_canal_result:zhao_hands": "sorrow", "ch4_canal_result:zhao_hands1": "joy",
	"ch4_heal_veteran_turnin:end": "joy", "ch5_disclosure_choice:hold": "anger",
	"ch7_qi_yunsheng_meeting:qi_signature1": "laughter", "ch7_qi_yunsheng_meeting:admit": "sorrow",
	"ch8_relationship_qi_yunsheng:together": "joy", "ch8_relationship_zhao_siying:together": "joy",
	"ch8_relationship_shen_qinghe:together": "laughter",
	"warrant_testimony_jinling_wronged_escort:start": "anger",
}

static func for_line(speaker: String, dialog_id: StringName, line: DialogNode) -> Texture2D:
	var actor: String = CAST.get(speaker, "")
	if actor.is_empty():
		return null
	var mood: String = BEATS.get("%s:%s" % [dialog_id, line.node_id], "")
	if mood.is_empty() and actor == "shen_qinghe" and line.voice_emotion in ["concerned", "solemn"]:
		mood = "attentive"
	if mood.is_empty():
		match line.voice_emotion:
			"happy": mood = "joy"
			"angry": mood = "anger"
			"sad": mood = "sorrow"
			_: return null
	return load("res://art/characters/companion_dialogue/%s/%s.png" % [actor, mood]) as Texture2D
