class_name StoryCinematicCatalog
extends RefCounted

## 《云影侠传》中后期主线高潮（M1~M6）与重点支线/女主高光（S1~S6）剧情动画目录。
## 所有时间轴均按实测中文配音时长精准编排，支持中英双语字幕与主题氛围粒子。

const PRE_DIALOG_HOOKS := {
	&"ch4_tunnel_intro": &"m1_luoyang_tunnel",
	&"ch5_false_banner_boss_victory": &"m2_snow_banner",
	&"ch6_master_confrontation": &"m3_master_secret",
	&"ch8_platform_intro": &"m5_alliance_altar",
	&"ch8_su_final_victory": &"m6_su_unmask",
	&"ch6_qiyun_letter": &"s4_qiyun_lantern",
}

const POST_DIALOG_HOOKS := {
	&"ch7_inner_office_order": &"m4_lieyun_seal",
	&"ch2_rescue_victory": &"s1_moon_guqin",
	&"ch4_hanjia_blade_recover": &"s2_luoyang_lantern",
	&"ch5_mine_hunter_victory": &"s3_mine_sword",
	&"ch7_pulse_done": &"s5_red_robe_memory",
	&"east_tide_chest": &"s6_tidesound_chest",
}


static func get_pre_dialog_cinematic(dialog_id: StringName) -> StringName:
	return PRE_DIALOG_HOOKS.get(dialog_id, &"")


static func get_post_dialog_cinematic(dialog_id: StringName) -> StringName:
	return POST_DIALOG_HOOKS.get(dialog_id, &"")


static func all_ids() -> Array[StringName]:
	return [
		&"m1_luoyang_tunnel", &"m2_snow_banner", &"m3_master_secret",
		&"m4_lieyun_seal", &"m5_alliance_altar", &"m6_su_unmask",
		&"s1_moon_guqin", &"s2_luoyang_lantern", &"s3_mine_sword",
		&"s4_qiyun_lantern", &"s5_red_robe_memory", &"s6_tidesound_chest",
	]


static func get_cinematic(cinematic_id: StringName) -> Dictionary:
	match cinematic_id:
		&"m1_luoyang_tunnel":
			return _build_two_shot(
				"第四章 · 主线过场", "Chapter IV · Main Interlude",
				"洛阳暗潮", "Undercurrents of Luoyang",
				"candle", "res://art/audio/bgm/wuxia_20261011/story_tension.ogg",
				"res://art/cutscenes/story_cinematics/m1_01.jpg",
				"res://art/audio/voices/cinematics/m1_01_zh.mp3", 5.70,
				"洛阳古寺佛座之后，暗门悄然洞开，火光引向深不可测的地下运货道。",
				"Behind the ancient Luoyang temple statue, a hidden stone door opens onto a torchlit underground cargo tunnel.",
				"res://art/cutscenes/story_cinematics/m1_02.jpg",
				"res://art/audio/voices/cinematics/m1_02_zh.mp3", 5.90,
				"伪造的烈云赤令与染血账册静伏暗道之中，黑影已从四面合围而来。",
				"Forged crimson Lieyun orders and bloodstained ledgers lie inside—as masked assassins close in from every shadow."
			)
		&"m2_snow_banner":
			return _build_two_shot(
				"第五章 · 主线过场", "Chapter V · Main Interlude",
				"雪斩伪旗", "Shattering the False Banner",
				"snow", "res://art/audio/bgm/wuxia_20261011/story_danger.ogg",
				"res://art/cutscenes/story_cinematics/m2_01.jpg",
				"res://art/audio/voices/cinematics/m2_01_zh.mp3", 4.98,
				"风雪压关，伪旗统领铁甲拦路，刀剑交鸣间寒光破雪。",
				"Through the howling snowstorm, blades clash in flying sparks against the armored False Banner Commander.",
				"res://art/cutscenes/story_cinematics/m2_02.jpg",
				"res://art/audio/voices/cinematics/m2_02_zh.mp3", 5.43,
				"一剑斩落伪造赤旗，云开雪霁，被阻断的赈粮官道终得重通。",
				"With one clean stroke the forged crimson banner falls, reopening the snowbound relief highway under clearing skies."
			)
		&"m3_master_secret":
			return _build_two_shot(
				"第六章 · 主线过场", "Chapter VI · Main Interlude",
				"师徒旧案", "The Master's Old Dossier",
				"candle", "res://art/audio/bgm/wuxia_20261011/story_tension.ogg",
				"res://art/cutscenes/story_cinematics/m3_01.jpg",
				"res://art/audio/voices/cinematics/m3_01_zh.mp3", 4.74,
				"林西旧居暗格微启，尘封十余年的卷宗摆在师徒二人之间。",
				"The hidden alcove in Linxi opens, laying a decade-old sealed archive between master and disciple.",
				"res://art/cutscenes/story_cinematics/m3_02.jpg",
				"res://art/audio/voices/cinematics/m3_02_zh.mp3", 6.62,
				"刑樊天：「等你看清真相再回来。这纸旧案，师父替你压了太久，如今该由你亲手揭开。」",
				"Xing Fantian: \"Return when you have seen the truth. I held this old case back too long—now you must unveil it.\""
			)
		&"m4_lieyun_seal":
			return _build_two_shot(
				"第七章 · 主线过场", "Chapter VII · Main Interlude",
				"孤舟合印", "Ferry and Private Seal",
				"moonlight", "res://art/audio/bgm/wuxia_20261011/story_tension.ogg",
				"res://art/cutscenes/story_cinematics/m4_01.jpg",
				"res://art/audio/voices/cinematics/m4_01_zh.mp3", 7.60,
				"戚云笙：「烈云封渡的红绳与暗册对上了。死去的人仍在通行，背后必有人执印放行。」",
				"Qi Yunsheng: \"The sealed ferry cords match the secret roll. If a dead man still travels, someone inside signed his pass.\"",
				"res://art/cutscenes/story_cinematics/m4_02.jpg",
				"res://art/audio/voices/cinematics/m4_02_zh.mp3", 5.53,
				"审验室残月如水，私印底令终落手中，两条暗线至此合为一证。",
				"Beneath pale moonlight in the audit chamber, the private seal directive is reclaimed—binding both trails into one proof."
			)
		&"m5_alliance_altar":
			return _build_two_shot(
				"第八章 · 主线过场", "Chapter VIII · Main Interlude",
				"祭台昭雪", "Truth Before the Five Sects",
				"mist", "res://art/audio/bgm/wuxia_20261011/story_danger.ogg",
				"res://art/cutscenes/story_cinematics/m5_01.jpg",
				"res://art/audio/voices/cinematics/m5_01_zh.mp3", 6.28,
				"五派旗帜猎猎作响，冷孤云高举真卷立于会盟台前，将旧案真相公之于众。",
				"Beneath the banners of the Five Sects, Leng Guyun holds the authentic records aloft and lays bare the conspiracy.",
				"res://art/cutscenes/story_cinematics/m5_02.jpg",
				"res://art/audio/voices/cinematics/m5_02_zh.mp3", 4.46,
				"寒雾骤起，暗影薛影踏雾掠来，移形幻影间杀机毕露。",
				"Chilling mist erupts across the altar as phantom assassin Xueying lunges forth in lethal afterimages."
			)
		&"m6_su_unmask":
			return _build_two_shot(
				"第八章 · 终战过场", "Chapter VIII · Final Climax",
				"破雾见真", "Shattering the Poison Mist",
				"emerald_mist", "res://art/audio/bgm/wuxia_20261011/story_danger.ogg",
				"res://art/cutscenes/story_cinematics/m6_01.jpg",
				"res://art/audio/voices/cinematics/m6_01_zh.mp3", 5.26,
				"茗雾后殿毒茶化雨，千年伪装者苏雾笙终露锋芒，杀意笼罩四壁。",
				"Poisoned tea rain fills the Mingwu Rear Sanctum as the thousand-year impostor Su Wusheng unleashes his true wrath.",
				"res://art/cutscenes/story_cinematics/m6_02.jpg",
				"res://art/audio/voices/cinematics/m6_02_zh.mp3", 5.86,
				"银霜剑气破开漫天毒雾，伪印碎裂，晨光终照进尘封已久的旧殿。",
				"A silver crescent of sword qi cleaves the emerald venom mist, shattering the false seals as dawn pours into the hall."
			)
		&"s1_moon_guqin":
			return _build_two_shot(
				"第二章 · 支线画卷", "Chapter II · Side Chronicle",
				"竹尾月琴", "Moonlit Guqin at Zhuwei",
				"moonlight", "res://art/audio/bgm/wuxia_20261011/exploration_journey.ogg",
				"res://art/cutscenes/story_cinematics/s1_01.jpg",
				"res://art/audio/voices/cinematics/s1_01_zh.mp3", 5.79,
				"竹尾河滩月色如霜，幽咽琴声自渡口飘来，牵出河中女尸的隐秘旧怨。",
				"Under frost-bright moonlight by Zhuwei riverbank, haunting guqin notes stir an unspoken river mystery.",
				"res://art/cutscenes/story_cinematics/s1_02.jpg",
				"res://art/audio/voices/cinematics/s1_02_zh.mp3", 6.21,
				"悦无姮：「多谢相助。这枚暗桩令牌背后牵连甚广，我与你一同查下去。」",
				"Yue Wuheng: \"Thank you. This covert token runs far deeper than it seems—I will investigate it beside you.\""
			)
		&"s2_luoyang_lantern":
			return _build_two_shot(
				"第四章 · 支线画卷", "Chapter IV · Side Chronicle",
				"洛水灯证", "Lantern Proof by Luoshui",
				"candle", "res://art/audio/bgm/wuxia_20261011/exploration_journey.ogg",
				"res://art/cutscenes/story_cinematics/s2_01.jpg",
				"res://art/audio/voices/cinematics/s2_01_zh.mp3", 7.55,
				"赵思颖：「洛阳华灯之下最易藏奸。含嘉旧刃与漕运单据对得严丝合缝，这案子跑不了。」",
				"Zhao Siying: \"Beneath Luoyang's brightest lanterns hide the deepest schemes. The old blade matches the canal manifests.\"",
				"res://art/cutscenes/story_cinematics/s2_02.jpg",
				"res://art/audio/voices/cinematics/s2_02_zh.mp3", 6.01,
				"案卷合拢，洛水夜风拂过长街，二人并肩而行，已成生死可托之交。",
				"With the dossier closed, warm breeze drifts over the lantern-lit canal as two allies walk on in quiet trust."
			)
		&"s3_mine_sword":
			return _build_two_shot(
				"第五章 · 支线画卷", "Chapter V · Side Chronicle",
				"孤灯剑悟", "Lamplight & Waterfall Sword",
				"candle", "res://art/audio/bgm/wuxia_20261011/exploration_journey.ogg",
				"res://art/cutscenes/story_cinematics/s3_01.jpg",
				"res://art/audio/voices/cinematics/s3_01_zh.mp3", 5.98,
				"沈青禾：「傻瓜，矿道里这么黑还硬撑。把伤包好了，往后的路我陪你一起走。」",
				"Shen Qinghe: \"Fool, trying to shoulder the dark mine alone. Let me bind that wound—I'll walk the road ahead with you.\"",
				"res://art/cutscenes/story_cinematics/s3_02.jpg",
				"res://art/audio/voices/cinematics/s3_02_zh.mp3", 6.11,
				"华山飞瀑前静观老丈垂钓，剑意随水势豁然贯通，绝学终臻十重化境。",
				"Watching the old angler before Huashan's waterfall, sword intent flows like rushing water into tenth-tier mastery."
			)
		&"s4_qiyun_lantern":
			return _build_two_shot(
				"第六章 · 支线画卷", "Chapter VI · Side Chronicle",
				"残灯密信", "Fading Lamp & Secret Letter",
				"candle", "res://art/audio/bgm/wuxia_20261011/story_tension.ogg",
				"res://art/cutscenes/story_cinematics/s4_01.jpg",
				"res://art/audio/voices/cinematics/s4_01_zh.mp3", 7.49,
				"戚云笙：「古道残灯已替你留了信标。顺着灯布上的乌痕往里查，便能避开茗雾毒哨。」",
				"Qi Yunsheng: \"I left a beacon along the old post road. Trace the soot-stained lamp cloth to bypass Mingwu's poison guards.\"",
				"res://art/cutscenes/story_cinematics/s4_02.jpg",
				"res://art/audio/voices/cinematics/s4_02_zh.mp3", 4.93,
				"微弱灯火穿过驿站长夜，一封密信串起了暗中相助的孤影。",
				"A lone lantern pierces the post-station night, its letter revealing a quiet ally working from the shadows."
			)
		&"s5_red_robe_memory":
			return _build_two_shot(
				"第七章 · 支线画卷", "Chapter VII · Side Chronicle",
				"红衣旧忆", "Memory of the Crimson Robe",
				"mist", "res://art/audio/bgm/wuxia_20261011/story_tension.ogg",
				"res://art/cutscenes/story_cinematics/s5_01.jpg",
				"res://art/audio/voices/cinematics/s5_01_zh.mp3", 5.89,
				"一袭染尘旧红衣，一册反装的陈年脉案，揭开了茗雾内署掩埋多年的血债。",
				"A dust-stained crimson garment and an inverted medical ledger unearth a blood debt buried deep in Mingwu's inner office.",
				"res://art/cutscenes/story_cinematics/s5_02.jpg",
				"res://art/audio/voices/cinematics/s5_02_zh.mp3", 5.47,
				"旧人虽逝，证词犹存，终有一日要叫藏在雾后的人血债血偿。",
				"Though the witnesses are gone, their testimony endures—until the hand behind the mist answers for every life."
			)
		&"s6_tidesound_chest":
			return _build_two_shot(
				"东大陆 · 支线画卷", "Eastern Coast · Side Chronicle",
				"潮门沉箱", "The Tidesound Blade & Hidden Dragon",
				"sea_fog", "res://art/audio/bgm/wuxia_20261011/exploration_journey.ogg",
				"res://art/cutscenes/story_cinematics/s6_01.jpg",
				"res://art/audio/voices/cinematics/s6_01_zh.mp3", 6.11,
				"沧浦海雾弥漫，潮门西栈沉箱起水，失踪多时的紫刃潮声刀重见天日。",
				"Through Cangpu's sea fog, the sunken crate rises at Tidegate West Pier—restoring the lost Tidesound Blade to daylight.",
				"res://art/cutscenes/story_cinematics/s6_02.jpg",
				"res://art/audio/voices/cinematics/s6_02_zh.mp3", 6.51,
				"三页藏龙残卷合璧为一，墨气奔涌间，一门失传已久的江湖绝学重现人间。",
				"Three fragments of the Hidden Dragon Scroll unite in surging ink qi, reviving a long-lost martial art."
			)
	return {}


static func _build_two_shot(
	ch_zh: String, ch_en: String,
	title_zh: String, title_en: String,
	atmosphere: String, bgm: String,
	img1: String, v1: String, dur1: float, sub1_zh: String, sub1_en: String,
	img2: String, v2: String, dur2: float, sub2_zh: String, sub2_en: String
) -> Dictionary:
	var s1_end := dur1 + 1.05
	var s2_start := s1_end - 0.55
	var s2_end := s2_start + dur2 + 1.35
	return {
		"chapter_zh": ch_zh,
		"chapter_en": ch_en,
		"title_zh": title_zh,
		"title_en": title_en,
		"atmosphere": atmosphere,
		"bgm": bgm,
		"total_duration": s2_end,
		"shots": [
			{
				"image": img1,
				"voice": v1,
				"start": 0.0,
				"end": s1_end,
				"fade_in": 0.55,
				"fade_out": 0.55,
				"zoom_from": 1.13,
				"zoom_to": 1.03,
				"pan_from": Vector2(-0.32, -0.08),
				"pan_to": Vector2(0.28, 0.10),
				"voice_start": 0.40,
				"text_start": 0.30,
				"text_end": s1_end - 0.30,
				"subtitle_zh": sub1_zh,
				"subtitle_en": sub1_en,
			},
			{
				"image": img2,
				"voice": v2,
				"start": s2_start,
				"end": s2_end,
				"fade_in": 0.55,
				"fade_out": 0.0,
				"zoom_from": 1.03,
				"zoom_to": 1.12,
				"pan_from": Vector2(-0.18, 0.14),
				"pan_to": Vector2(0.22, -0.10),
				"voice_start": s2_start + 0.45,
				"text_start": s2_start + 0.35,
				"text_end": s2_end - 0.45,
				"subtitle_zh": sub2_zh,
				"subtitle_en": sub2_en,
			},
		],
	}
