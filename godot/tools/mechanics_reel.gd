# Plays one shot of the test video (#1074): drives the real game with scripted input and writes the Polish caption at the
# bottom. Recorded with Godot's movie writer by tools/mechanics_reel.py (which also gives every shot a fresh, empty user
# folder and joins the shots with ffmpeg). Shots and captions: tools/mechanics_reel.json; the scripts: reel_*.gd.
#   godot --path godot -s res://tools/mechanics_reel.gd --write-movie x.avi --fixed-fps 30 -- <shot id> <profile>
# It refuses to run unless REEL_HOME points at the user folder in use, so it can never touch a real save.
extends SceneTree

const Course := preload("res://tools/reel_course.gd")
const Shots := preload("res://tools/reel_shots.gd")

func _initialize() -> void:
	var home := OS.get_environment("REEL_HOME")
	if home == "" or not OS.get_user_data_dir().replace("\\", "/").begins_with(home.replace("\\", "/")):
		printerr("REEL: run through tools/mechanics_reel.py (no isolated user folder: %s)" % OS.get_user_data_dir())
		quit(2)
		return
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	Engine.set_meta("move_profile", a[1])
	Input.use_accumulated_input = false
	await process_frame
	var reel: RefCounted = (Course if a[0] == "course" else Shots).new(self, a[1])
	if a[0] != "title":
		root.get_node("Menu").queue_free()
	root.get_node("Places").set("autostart", false)
	root.get_node("Places").loading.waits = false  # nobody is there to press Space
	root.get_node("GameState").reset_state()
	if not await reel.run(a[0]):
		printerr("REEL FAIL " + a[0])
		quit(1)
		return
	reel.cut_end()
	await process_frame
	print("REEL OK " + a[0])
	quit(0)
