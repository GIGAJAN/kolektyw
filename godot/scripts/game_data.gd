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
	_cache[data_name] = parsed
	return parsed as Dictionary
