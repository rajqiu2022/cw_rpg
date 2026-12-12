extends RefCounted
## Display corrections for known identities whose authored map rows serve gameplay.

const DOCK_CARRIER := "res://art/characters/portraits/luoyang_docks_roles_20261019ad/portrait_docks_strong_carrier_v1.png"
const DOCK_MERCHANT := "res://art/characters/portraits/street_expansion_v1/portrait_street_merchant_v1.png"
const YOUNG_WAITER := "res://art/characters/portraits/street_expansion_v1/portrait_inn_waiter_v1.png"
const ESCORT := "res://art/characters/portraits/street_expansion_v1/portrait_escort_guard_v1.png"
const VILLAGER := "res://art/modules/luoyang_field_20261206/petitioner.png"
const MARKET_BUSTS := "res://art/modules/luoyang_field_20261206/market_busts.png"
const POET_ATLAS := "res://art/characters/dialog_busts_hd/river.png"
const PAPER_SCHOLAR := "res://art/characters/npc_identity_20261206/warrant_officer_portrait.png"
const FOREST_MASKED := "res://art/characters/npc_identity_20261206/forest_masked_portrait.tres"
const EXAMINER := "res://art/characters/npc_identity_20261206/examiner_portrait.tres"
const LUOYANG_CAST := "res://art/characters/portraits/luoyang_city_finish_20261025i/"

const FIELD_POSES := {
	"ch6_wick_runner": "res://art/characters/npc_identity_20261206/medicine_courier_field.tres",
	"ch7_mingwu_retired_instructor": "res://art/characters/npc_identity_20261206/retired_instructor_field.tres",
	"ch8_ash_tea_medic": "res://art/characters/npc_identity_20261206/outer_medic_field.tres",
	"zhuwei_apothecary_ch2": "res://art/characters/npc_identity_20261206/zhuwei_apothecary_field.tres",
	"linxi_herbalist": "res://art/characters/npc_identity_20261206/linxi_herbalist_field.tres",
	"linxi_south_herbalist": "res://art/characters/npc_identity_20261206/linxi_herbalist_field.tres",
	"openworld_you_tianhong": "res://art/characters/npc_identity_20261206/you_tianhong_field.tres",
	"ch8_yuewuheng_recruit": "res://art/characters/npc_identity_20261206/yuewuheng_field.tres",
	"ch1_caravan_master_fan": "res://art/characters/npc_identity_20261206/fan_field.tres",
	"yuewuheng_ambush_trigger": "res://art/sprites/battle/north_forest_20261122/minion/ready1.tres",
	"spar_gufeng_trainee": "res://art/sprites/battle/field_sparring_20261121/gufeng_trainee/ready1.tres",
	"feng_yanqiu_ch4": "res://art/characters/batch4_hd_20261206/npc_feng_yanqiu_idle_down_25d_4f.png",
	"ch7_pulse_medic": "res://art/characters/npc_identity_20261206/outer_medic_field.tres",
	"ch7_lieyun_record_keeper": "res://art/characters/npc_identity_20261206/ferry_archivist_field.tres",
	"ch7_mingwu_outer_clerk": "res://art/characters/npc_identity_20261206/mingwu_clerk_field.tres",
	"ch7_mingwu_inner_witness": "res://art/characters/npc_identity_20261206/mingwu_clerk_field.tres",
	"ch8_muster_clerk": "res://art/characters/npc_identity_20261206/alliance_registrar_field.tres",
	"ch8_alliance_registrar": "res://art/characters/npc_identity_20261206/alliance_registrar_field.tres",
	"ch8_truth_disclosure_registrar": "res://art/characters/npc_identity_20261206/alliance_registrar_field.tres",
	"ch8_final_evacuation_registrar": "res://art/characters/npc_identity_20261206/alliance_registrar_field.tres",
	"zhuwei_guqin_musician_ch2": "res://art/characters/npc_identity_20261206/chu_ling_field.tres",
	"zhuwei_tournament_host_ch2": "res://art/characters/npc_identity_20261206/shen_wantang_field.tres",
	"old_hunter_forest_edge": "res://art/characters/npc_identity_20261206/forest_hunter_field.tres",
	"zhuwei_boatman_ch2": "res://art/characters/npc_identity_20261206/zhao_dajiang_field.tres",
	"zhuwei_innkeeper_ch2": "res://art/characters/npc_zhuwei_innkeeper_v1_idle_down_25d_4f.png",
	"vendor": "res://art/characters/street_expansion_v1/npc_street_merchant_idle_down_4f_v3_runtime.png",
}

const DIRECT_BUSTS := {
	"wulin_examiner_trigger": EXAMINER,
	"spar_wulin_examiner": EXAMINER,
	"spar_luoyang_examiner": EXAMINER,
	"district_life_yamen_west_patrol": LUOYANG_CAST + "guard_veteran_ochre_portrait_v1.png",
	"district_life_yamen_guard": LUOYANG_CAST + "young_spear_sentry_portrait_v1.png",
	"district_life_market_patrol": LUOYANG_CAST + "guard_young_bluegrey_portrait_v1.png",
	"temple_cave_keeper_20261018t": LUOYANG_CAST + "cave_keeper_elder_portrait_v1.png",
	"temple_bell_keeper_20261018t": "res://art/characters/npc_identity_20261206/bell_keeper_portrait.tres",
	"ch6_wick_runner": "res://art/characters/npc_identity_20261206/medicine_courier_portrait.tres",
	"ch7_mingwu_retired_instructor": "res://art/characters/npc_identity_20261206/retired_instructor_portrait.tres",
	"zhuwei_apothecary_ch2": "res://art/characters/npc_identity_20261206/zhuwei_apothecary_portrait.tres",
	"linxi_herbalist": "res://art/characters/npc_identity_20261206/linxi_herbalist_portrait.tres",
	"linxi_south_herbalist": "res://art/characters/npc_identity_20261206/linxi_herbalist_portrait.tres",
	"openworld_you_tianhong": "res://art/characters/dialog_busts_hd/you_tianhong.png",
	"yuewuheng_ambush_trigger": FOREST_MASKED,
	"spar_gufeng_trainee": "res://art/characters/npc_identity_20261206/gufeng_trainee_portrait.tres",
	"linxi_south_militia_coach": "res://art/characters/npc_identity_20261206/militia_coach_portrait.tres",
	"zhuwei_ginseng_farmer_ch2": VILLAGER,
	"ch8_rearguard_medic": DOCK_MERCHANT,
	"tidegate_captain": DOCK_MERCHANT,
	"linxi_apothecary_apprentice": YOUNG_WAITER,
	"linxi_south_apprentice": YOUNG_WAITER,
	"bianzhou_postmaster": ESCORT,
	"xiangzhou_guard": ESCORT,
	"zhuwei_constable_ch2": ESCORT,
	"ch7_mingwu_outer_clerk": "res://art/characters/npc_identity_20261206/mingwu_clerk_portrait.tres",
	"ch7_mingwu_inner_witness": "res://art/characters/npc_identity_20261206/mingwu_clerk_portrait.tres",
	"assembly_host": "res://art/characters/npc_identity_20261206/assembly_registrar_portrait.tres",
	"zhuwei_huilan_porter": DOCK_CARRIER,
	"tea_ridge_carrier": DOCK_CARRIER,
	"vendor": DOCK_MERCHANT,
}

const WARRANT_OFFICERS := ["洛阳府推官", "洛阳府验缴官", "汴州府巡检", "金陵府推官", "襄州江防判官"]

const MARKET_FRAMES := {
	"zhuwei_innkeeper_ch2": Rect2(1037, 204, 499, 675),
	"innkeeper_inside": Rect2(1037, 204, 499, 675),
	"cangpu_provisioner": Rect2(1037, 204, 499, 675),
	"zhuwei_hawker_ch2": Rect2(27, 222, 474, 657),
	"saltbay_resident": Rect2(545, 251, 453, 628),
}

# These are established portrait and field-art pairs. Use the actual idle asset
# so a reused role name never overrides a different costume or identity.
const MATCHING_IDLE_BUSTS := {
	"npc_street_merchant_idle_down_4f_v3_runtime.png": DOCK_MERCHANT,
	"npc_street_merchant_left_walk_8f_v3_runtime.png": DOCK_MERCHANT,
	"npc_street_merchant_right_walk_8f_v3_runtime.png": DOCK_MERCHANT,
	"npc_linxi_farmer_idle_down_25d_4f_v1_runtime.png": VILLAGER,
	"npc_zhuwei_inn_waiter_idle_down_25d_4f_v2_runtime.png": YOUNG_WAITER,
	"npc_docks_strong_carrier_idle_down_1f_v1_runtime.png": DOCK_CARRIER,
	"npc_docks_strong_carrier_walk_right_4f_v1_runtime.png": DOCK_CARRIER,
	"npc_escort_guard_idle_down_4f_v2_runtime.png": ESCORT,
}


static func poetry_host_bust() -> Texture2D:
	var bust := AtlasTexture.new()
	bust.atlas = load(POET_ATLAS) as Texture2D
	bust.region = Rect2(633, 635, 615, 611)
	bust.filter_clip = true
	return bust


static func apply_field_pose(reference: WeakRef) -> void:
	var npc := reference.get_ref() as NPCNode
	if not is_instance_valid(npc) or npc.is_queued_for_deletion() or npc.sprite == null or npc.sprite.texture == null:
		return
	var path: String = FIELD_POSES[npc.npc_id]
	var pose := load(path) as Texture2D
	if pose == null:
		return
	var old_height := npc._visible_bounds(npc.sprite.texture).size.y * npc.sprite.scale.y
	var new_height := npc._visible_bounds(pose).size.y
	if old_height <= 0.0 or new_height <= 0:
		return
	npc._calibrate_adult_body = false
	npc.sprite_scale = old_height / float(new_height)
	npc.conversation_base_facing = "front"
	npc.conversation_sprite_paths = {"down": path, "up": path, "left": path, "right": path}
	npc.apply_runtime_idle_texture(pose)
	npc.refresh_depth_sort()


static func for_actor(npc: NPCNode) -> Texture2D:
	if npc.npc_id.begins_with("warrant_office_"):
		return load(PAPER_SCHOLAR) as Texture2D
	if DIRECT_BUSTS.has(npc.npc_id):
		return load(DIRECT_BUSTS[npc.npc_id]) as Texture2D
	if MARKET_FRAMES.has(npc.npc_id):
		var bust := AtlasTexture.new()
		bust.atlas = load(MARKET_BUSTS) as Texture2D
		bust.region = MARKET_FRAMES[npc.npc_id]
		bust.filter_clip = true
		return bust
	if npc._idle_texture == null:
		return null
	var path := npc._idle_texture.resource_path
	if npc._idle_texture is AtlasTexture and npc._idle_texture.atlas != null:
		path = npc._idle_texture.atlas.resource_path
	if path.get_file() == "paper_scholar_idle_native_20261106b02.png":
		return load(PAPER_SCHOLAR) as Texture2D
	var matched: String = MATCHING_IDLE_BUSTS.get(path.get_file(), "")
	return load(matched) as Texture2D if not matched.is_empty() else null
