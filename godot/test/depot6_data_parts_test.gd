# Headless test of the per-hall depot 6 data files (#605): GameData merges "_parts" into the base file.
#   godot --headless --path godot -s res://test/depot6_data_parts_test.gd
# Checks: every "_parts" path exists, merged lists keep their old entry count, ids are unique, no stub left over,
# "_parts" is removed. Prints "DEPOT6DATAPARTS OK" (exit 0) or "DEPOT6DATAPARTS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

# file.list -> entries before the split. Raise it when a task adds an entry.
const COUNTS := {"levels.ELEVATED": 23, "levels.LADDERS": 10, "levels.STAIRS_UP": 12, "loot.depot6": 40, "buildings.ITEMS": 68, "interiors.halls": 5}

func _initialize() -> void:
	var fails: Array[String] = []
	for file in ["levels", "interiors", "loot", "buildings"]:
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/depot6/%s.json" % file))
		for p in (raw as Dictionary).get("_parts", []):
			if not FileAccess.file_exists("res://data/%s.json" % p):
				fails.append("missing part %s" % p)
		var d: Dictionary = GameData.load_data("depot6/" + file)
		if d.has("_parts"):
			fails.append("%s: _parts left in the result" % file)
		for key in d:
			var v: Variant = d[key]
			if not (v is Array):
				continue
			var ids := {}
			for e in v:
				if e is Dictionary and e.has("$part"):
					fails.append("%s.%s: stub %s not filled by a part" % [file, key, e["$part"]])
				if e is Dictionary and e.has("id"):
					if ids.has(e["id"]):
						fails.append("%s.%s: duplicate id %s" % [file, key, e["id"]])
					ids[e["id"]] = true
			var want: int = COUNTS.get("%s.%s" % [file, key], -1)
			if want >= 0 and (v as Array).size() != want:
				fails.append("%s.%s: %d entries, expected %d" % [file, key, (v as Array).size(), want])
	var halls: Dictionary = GameData.load_data("depot6/interiors")["halls"]
	if halls.size() != COUNTS["interiors.halls"]:
		fails.append("interiors.halls count %d" % halls.size())
	for h in halls:
		if (halls[h] as Dictionary).is_empty():
			fails.append("hall %s is empty" % h)
	if fails.is_empty():
		print("DEPOT6DATAPARTS OK")
		quit(0)
	else:
		print("DEPOT6DATAPARTS FAIL: " + "; ".join(fails))
		quit(1)
