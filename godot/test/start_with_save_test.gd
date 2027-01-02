# The game started the way a player starts it, with a saved game: no script error in its log (#1214).
# A second Godot runs the real main scene, because the errors come from the launch itself (places.gd _start loads
# the saved place over the first one). It gets its own save folder, so nobody's save is touched.
extends SceneTree

const FRAMES := 200
const SAVE := {"version": 2, "place": "plots", "money": 77}

func _init() -> void:
	var home := OS.get_user_data_dir().path_join("start_with_save")
	# Where Godot looks for user:// (Linux, Windows); the second Godot inherits these.
	OS.set_environment("XDG_DATA_HOME", home)
	OS.set_environment("APPDATA", home)
	var dir_name := str(ProjectSettings.get_setting("application/config/name"))
	var save := ""
	for root_name: String in ["godot", "Godot"]:  # the folder's name on Linux / on Windows
		save = home.path_join(root_name).path_join("app_userdata").path_join(dir_name).path_join("save.json")
		DirAccess.make_dir_recursive_absolute(save.get_base_dir())
		var f := FileAccess.open(save, FileAccess.WRITE)
		f.store_string(JSON.stringify(SAVE))
		f.close()
		if OS.get_name() != "Windows":
			break
	var out := []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--quit-after", str(FRAMES)], out, true)
	var text := "".join(out)
	var errors := text.count("SCRIPT ERROR") + text.count("Parse Error")
	# Loading a place writes the save again with every key: proof that the save was really read.
	var after: Variant = JSON.parse_string(FileAccess.get_file_as_string(save))
	var read: bool = after is Dictionary and after.has("worldSeed") and int(after.get("money", 0)) == int(SAVE["money"])
	print("start with a save: exit code %d, save read: %s, script errors: %d" % [code, read, errors])
	if code == 0 and read and errors == 0:
		print("START WITH SAVE OK")
	else:
		print(text.replace("SCRIPT ERROR", "script error").left(4000))
		print("START WITH SAVE FAIL")
	quit(0 if code == 0 and read and errors == 0 else 1)
