extends SceneTree
## Enumerate the same byte identities the live gate, docks, market and yamen verify.
func _initialize() -> void:
	call_deferred("collect")

func collect() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args.size() > 2:
		quit(1)
		return
	var out := FileAccess.open(args[0], FileAccess.WRITE)
	if out == null:
		printerr("Cannot write the Windows city resource list: ", args[0])
		quit(1)
		return
	var city := load("res://scripts/city/luoyang_layered_v3_contract.gd")
	for id: String in city.LEGACY_SHAS:
		var scene := load("res://data/scenes/%s.tres" % id)
		if scene == null:
			printerr("Cannot load city scene ", id)
			quit(2)
			return
		var assets: Dictionary = city._transition_sources(scene, false)
		print("Windows city dependencies ", id, ": ", assets.size())
		if assets.is_empty():
			quit(2)
			return
		for path: String in assets:
			if not path.begins_with("res://") or not FileAccess.file_exists(path):
				printerr("Missing required city input ", path)
				quit(3)
				return
			out.store_line(path.trim_prefix("res://"))
	if args.size() == 2 and args[1] == "demo":
		var entry := load("res://build/luoyang_regions_20261027d_source01/region_entry.gd")
		var router := root.get_node("SceneRouter")
		var manifest_sha: String = router.REGION27D_AUTHOR_SHA
		var manifest: Dictionary = entry._manifest(manifest_sha)
		var regions: Array[String] = [
			"luoyang_civic_market_region_27d", "luoyang_estate_region_27d",
			"estate27d_living_hall", "estate27d_west_study", "estate27d_east_bedroom",
			"luoyang_temple_region_27d", "temple27d_main_hall", "temple27d_monks_room", "temple27d_sutra_room",
		]
		for region in regions:
			var content: Dictionary = entry._load_region(manifest, region, manifest_sha)
			if not content.get("ok", false):
				printerr("Cannot enumerate demo Luoyang region ", region, ": ", content.get("error"))
				quit(4)
				return
			for source: String in content.sources:
				out.store_line(source.trim_prefix("res://"))
	out.close()
	quit()
