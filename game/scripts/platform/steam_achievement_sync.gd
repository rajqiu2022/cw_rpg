extends RefCounted

# Store one empty marker per pending API name. A failed upload survives a slot
# change or restart. A different Steam account gets a different directory.
var app_id := 0
var account := 0
var folder := ""
var pending: Dictionary = {}
var unsubmitted: Dictionary = {}
var confirmed: Dictionary = {}
var in_flight: Array[String] = []
var next_attempt := 0


func reconcile(steam: Object, game: int, user: int, catalog: Array, earned: Array[String]) -> void:
	if game != app_id or user != account:
		app_id = game
		account = user
		folder = "user://steam_achievements/%d/%d" % [game, user]
		confirmed.clear()
		in_flight.clear()
		pending.clear()
		unsubmitted.clear()
		next_attempt = 0
		for entry: Dictionary in catalog:
			if FileAccess.file_exists(folder.path_join(entry.id)):
				pending[entry.id] = true
	for id in earned:
		if confirmed.has(id) or pending.has(id):
			continue
		if DirAccess.make_dir_recursive_absolute(folder) != OK:
			push_warning("Cannot save pending Steam achievement: " + id)
			continue
		var marker := FileAccess.open(folder.path_join(id), FileAccess.WRITE)
		if marker == null:
			push_warning("Cannot write pending Steam achievement: " + id)
			continue
		marker.close()
		pending[id] = true
		unsubmitted[id] = true
	if pending.is_empty() or not in_flight.is_empty() or Time.get_ticks_msec() < next_attempt:
		return
	# StoreStats callbacks have no request ID. Keep only one accepted request
	# outstanding. After a restart, retry persisted markers even if Steam's
	# local cache already reflects our previous SetAchievement call.
	for id: String in pending.keys():
		var status: Dictionary = steam.call("getAchievement", id)
		if not status.get("ret", false):
			continue
		if unsubmitted.has(id) and status.get("achieved", false):
			_confirm(id)
			continue
		unsubmitted.erase(id)
		if steam.call("setAchievement", id):
			in_flight.append(id)
	if not in_flight.is_empty() and not steam.call("storeStats"):
		in_flight.clear()
	next_attempt = Time.get_ticks_msec() + 30000


func stats_stored(game: int, result: int) -> void:
	if game != app_id or in_flight.is_empty():
		return
	if result == 1:
		for id in in_flight:
			_confirm(id)
		next_attempt = 0
	in_flight.clear()


func _confirm(id: String) -> void:
	confirmed[id] = true
	pending.erase(id)
	unsubmitted.erase(id)
	DirAccess.remove_absolute(folder.path_join(id))
