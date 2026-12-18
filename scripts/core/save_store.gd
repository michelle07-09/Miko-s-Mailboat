extends RefCounted

const BoatRules = preload("res://scripts/core/boat_rules.gd")
const VERSION: int = 3

var folder: String
var generation: int = 0
var active_slot: int = -1


func _init(path: String = "user://mailboat") -> void:
	folder = path


func load_latest() -> Dictionary:
	generation = 0
	active_slot = -1
	var latest: Dictionary = {}
	for slot in range(2):
		var candidate := _read(_slot_path(slot))
		if candidate.is_empty():
			continue
		var candidate_generation := int(candidate.get("generation", 0))
		if active_slot < 0 or candidate_generation > generation:
			generation = candidate_generation
			active_slot = slot
			latest = candidate
	return migrate(latest)


func save(state: Dictionary) -> bool:
	var location := ProjectSettings.globalize_path(folder)
	if DirAccess.make_dir_recursive_absolute(location) != OK:
		return false
	var slot := 0 if active_slot == 1 else 1
	var destination := ProjectSettings.globalize_path(_slot_path(slot))
	var staging := destination + ".tmp"
	var snapshot := state.duplicate(true)
	snapshot["generation"] = generation + 1
	snapshot["version"] = VERSION
	var payload := JSON.stringify(snapshot)
	var file := FileAccess.open(staging, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"payload": payload, "digest": payload.sha256_text()}))
	file.flush()
	var status := file.get_error()
	file.close()
	if status != OK or _read(staging).is_empty():
		return false
	# The other slot remains readable throughout replacement.
	if FileAccess.file_exists(destination) and DirAccess.remove_absolute(destination) != OK:
		return false
	if DirAccess.rename_absolute(staging, destination) != OK:
		return false
	generation += 1
	active_slot = slot
	return true


func _slot_path(slot: int) -> String:
	return folder.path_join("voyage-%s.json" % slot)


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	var outer: Variant = parser.data
	if not (outer is Dictionary) or not (outer.get("payload") is String):
		return {}
	var payload: String = outer["payload"]
	if payload.sha256_text() != outer.get("digest"):
		return {}
	if parser.parse(payload) != OK:
		return {}
	var data: Variant = parser.data
	if not (data is Dictionary):
		return {}
	if int(data.get("version", 0)) < 1 or int(data["version"]) > VERSION:
		return {}
	if not data.has_all(["last_active", "coins", "inventory"]) or not data["inventory"] is Dictionary:
		return {}
	return data


static func migrate(snapshot: Dictionary) -> Dictionary:
	if snapshot.is_empty():
		return {}
	if int(snapshot.get("version", 0)) == 1:
		snapshot["fish_time"] = float(snapshot.get("auto_seconds", 0))
		snapshot.erase("auto_seconds")
	if int(snapshot.get("version", 0)) < 3:
		snapshot["boat"] = BoatRules.empty_boat()
		snapshot["villagers"] = {}
		snapshot["quests"] = {}
	snapshot["version"] = VERSION
	return snapshot
