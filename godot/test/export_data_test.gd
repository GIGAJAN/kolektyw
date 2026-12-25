# Headless test: the exported game must carry every raw data file.
#   godot --headless --path godot -s res://test/export_data_test.gd
# Godot leaves files it does not know as resources (.json, .bin) out of the package unless export_presets.cfg names them.
# The project folder has them, so every other test stays green while the downloaded game misses things: the shapes of
# depot 6 (lathes, foundry walls, annex) were missing from it because "*.bin" was not listed.
# Prints "EXPORT DATA OK" (exit 0) or "EXPORT DATA FAIL: <reason>" (exit 1).
extends SceneTree

const RAW := ["json", "bin", "txt", "csv", "dat"]  # read with FileAccess; .md is for people

func _initialize() -> void:
	var fails: Array[String] = []
	var presets := ConfigFile.new()
	if presets.load("res://export_presets.cfg") != OK:
		fails.append("cannot read export_presets.cfg")
	var files: Array[String] = []
	_collect("res://data", files)
	if files.is_empty():
		fails.append("no raw data files found")
	for section in presets.get_sections():
		if not presets.has_section_key(section, "include_filter"):
			continue
		var filters := String(presets.get_value(section, "include_filter")).split(",", false)
		var missed := {}  # extension -> one example
		for f in files:
			var kept := false
			for pattern in filters:
				kept = kept or f.matchn(pattern.strip_edges())
			if not kept:
				missed[f.get_extension()] = f
		for ext in missed:
			fails.append("%s: *.%s is not in include_filter, e.g. %s" % [presets.get_value(section, "name"), ext, missed[ext]])
	if fails.is_empty():
		print("EXPORT DATA OK: %d raw data files" % files.size())
	else:
		print("EXPORT DATA FAIL: " + "; ".join(fails))
	quit(0 if fails.is_empty() else 1)

func _collect(dir: String, into: Array[String]) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() in RAW:
			into.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_collect(dir.path_join(d), into)
