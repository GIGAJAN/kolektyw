# Tiny loader for godot/data/*.json (generated from src/data/*.js, see data/README.md).
# Usage: const GameData := preload("res://scripts/game_data.gd"); GameData.load_data("player")["PLAYER"]
# Reads each file once and caches it. "depot6/areas" works too (sub-folder).
extends RefCounted

static var _cache: Dictionary = {}

static func load_data(data_name: String) -> Dictionary:
	if _cache.has(data_name):
		return _cache[data_name] as Dictionary
	var path := "res://data/%s.json" % data_name
	if not FileAccess.file_exists(path):
		push_error("GameData: missing %s (is *.json in the export include filter?)" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("GameData: %s is not a JSON object" % path)
		return {}
	var data := parsed as Dictionary
	# A base file can list "_parts" (res://data/<name>.json files, one per hall) that are merged in,
	# so several people edit different files. Explicit list: exported builds can't list a folder.
	if data.has("_parts"):
		for part_name in data["_parts"]:
			_merge(data, load_data(str(part_name)), str(part_name))
		data.erase("_parts")
	_cache[data_name] = data
	return data

# Array: a {"$part": id} stub in the base is replaced by the part entry with that id (keeps the old order);
# other entries are appended. Dictionary: merged key by key. Two different scalars: error.
static func _merge(base: Dictionary, part: Dictionary, label: String) -> void:
	for key in part:
		var pv: Variant = part[key]
		if not base.has(key):
			base[key] = pv
		elif base[key] is Array and pv is Array:
			var arr: Array = base[key]
			for e in pv:
				var at := -1
				if e is Dictionary and e.has("id"):
					for i in arr.size():
						if arr[i] is Dictionary and arr[i].size() == 1 and arr[i].get("$part") == e["id"]:
							at = i
							break
				if at >= 0:
					arr[at] = e
				else:
					arr.append(e)
		elif base[key] is Dictionary and pv is Dictionary:
			_merge(base[key], pv, label)
		else:
			push_error("GameData: key '%s' is set twice (%s)" % [key, label])

