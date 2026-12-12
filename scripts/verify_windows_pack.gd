extends SceneTree

func _initialize() -> void:
	var manifest := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.READ)
	if manifest == null:
		printerr("Could not open the release verification manifest")
		quit(1)
		return
	var paths := 0
	var streams := 0
	var failures := 0
	while manifest.get_position() < manifest.get_length():
		var row := manifest.get_line().split("\t")
		if row.size() != 2:
			printerr("Invalid release manifest row ", paths + 1)
			quit(1)
			return
		var path := "res://" + row[0]
		if file_md5(path) != row[1]:
			printerr("Pack content mismatch: ", path)
			failures += 1
		paths += 1
		if path.ends_with(".import") and (path.begins_with("res://art/audio/bgm/") or path.begins_with("res://art/audio/voices/")):
			var stream := ResourceLoader.load(path.trim_suffix(".import"), "AudioStream", ResourceLoader.CACHE_MODE_IGNORE) as AudioStream
			if stream == null or stream.get_length() <= 0:
				printerr("Unplayable stream: ", path)
				failures += 1
			streams += 1
	print("Verified release paths=", paths, " music_and_voices=", streams, " failures=", failures)
	quit(int(failures > 0 or paths == 0 or streams == 0))

func file_md5(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_MD5)
	var remaining := file.get_length()
	while remaining > 0:
		var size := mini(remaining, 1048576)
		var chunk := file.get_buffer(size)
		if chunk.size() != size:
			return ""
		hash.update(chunk)
		remaining -= size
	return hash.finish().hex_encode()
