# The performance tool (#843): its data is valid, every listed place and viewpoint loads headless,
# and running it leaves the save untouched. No performance limits are asserted here.
#   godot --headless --path godot -s res://test/perf_places_test.gd
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

var _bad: Array[String] = []

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	var cfg := GameData.load_data("perf_views")
	var views := _check_data(cfg)
	_run_tool(views)
	for b in _bad:
		printerr("FAIL: " + b)
	print("PERF PLACES OK" if _bad.is_empty() else "PERF PLACES FAIL")
	quit(0 if _bad.is_empty() else 1)

# Returns "place|view" pairs that the tool must print.
func _check_data(cfg: Dictionary) -> Array:
	var out := []
	for key in ["warmup_frames", "frames", "seed", "limits", "places"]:
		if not cfg.has(key):
			_bad.append("perf_views.json has no " + key)
			return out
	for place: Dictionary in cfg["places"]:
		if not ResourceLoader.exists(str(place.get("scene", ""))):
			_bad.append("no scene " + str(place.get("scene")))
		var list: Array = place.get("views", [])
		if list.size() < 2:
			_bad.append("%s: needs at least 2 viewpoints" % place.get("name"))
		for v: Dictionary in list:
			if not v.has_all(["name", "x", "y", "z", "yaw"]):
				_bad.append("%s: incomplete viewpoint %s" % [place.get("name"), v])
				continue
			var id := "%s|%s" % [place["name"], v["name"]]
			if id in out:
				_bad.append("twice: " + id)
			out.append(id)
	return out

func _run_tool(views: Array) -> void:
	var save := "user://save.json"
	var made := not FileAccess.file_exists(save)  # never overwrite a save that is already there
	if made:
		var f := FileAccess.open(save, FileAccess.WRITE)
		f.store_string('{"version": 1, "money": 1234, "place": "cellar"}')
		f.close()
	var before := FileAccess.get_sha256(save)
	var csv := OS.get_user_data_dir().path_join("perf_places_test.csv")
	var out: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "60", "--path",
		ProjectSettings.globalize_path("res://"), "-s", "res://tools/perf_places.gd", "--", "--quick", "--csv=" + csv], out, true)
	var text := "\n".join(out)
	print(text)
	if code != 0:
		_bad.append("the tool exited with %d" % code)
	if text.contains("SCRIPT ERROR") or text.contains("Parse Error"):
		_bad.append("script errors in the tool's output")
	var rows := {}
	for line in (FileAccess.get_file_as_string(csv) if FileAccess.file_exists(csv) else "").split("\n", false):
		rows[line.replace('"', "")] = true
	for id: String in views:
		var start := id.replace("|", ",") + ","
		if not rows.keys().any(func(l: String) -> bool: return l.begins_with(start)):
			_bad.append("not measured: " + id)
	if FileAccess.get_sha256(save) != before:
		_bad.append("the save changed")
	DirAccess.remove_absolute(csv)
	if made:
		DirAccess.remove_absolute(save)
