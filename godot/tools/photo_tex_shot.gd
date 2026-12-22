# Pictures of the photo-texture sample (#648) into a folder (needs a real window, NOT --headless):
#   godot --path godot --resolution 1920x1080 -s res://tools/photo_tex_shot.gd -- <absolute output folder>
extends SceneTree

# file name, camera position, yaw, pitch. Pairs: x -24, -12, 0, 12 (today 6 m, then photo 6 m); eye height 1.65 m.
const SHOTS := [
	["brick_cc0_4m", Vector3(-18, 1.65, 4), 0.0, 0.0],
	["brick_own_4m", Vector3(-6, 1.65, 4), 0.0, 0.0],
	["lamperia_4m", Vector3(6, 1.65, 4), 0.0, 0.0],
	["panel_4m", Vector3(18, 1.65, 4), 0.0, 0.0],
	["brick_cc0_close", Vector3(-15.6, 1.65, 1.5), 0.0, -8.0],
	["brick_own_close", Vector3(-3.6, 1.65, 1.5), 0.0, -8.0],
	["lamperia_close", Vector3(8.4, 1.65, 1.5), 0.0, -14.0],
	["panel_close", Vector3(20.4, 1.65, 1.5), 0.0, -4.0],
	["row_wide", Vector3(0, 1.65, 17.5), 0.0, 0.0],
]
const WAIT := 12  # frames per picture: shadows and the retro pass settle

var _dir := ""
var _cam: Camera3D
var _n := -30  # the window needs some frames to become full screen

func _initialize() -> void:
	_dir = OS.get_cmdline_user_args()[0]
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	for n in root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false  # the clock and other game HUD
	var scene := (load("res://scenes/photo_tex_sample.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	_cam = scene.get_node("Camera3D")
	_cam.make_current()

func _process(_d: float) -> bool:
	if _n < 0:
		if _n == -30:  # full screen: a title bar would eat 17 of the 1080 rows
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_n += 1
		return false
	var i := _n / WAIT
	if i >= SHOTS.size():
		quit(0)
		return true
	var s := SHOTS[i] as Array
	if _n % WAIT == 0:
		_cam.position = s[1]
		_cam.rotation_degrees = Vector3(s[3], s[2], 0)
	elif _n % WAIT == WAIT - 1:
		var img := root.get_texture().get_image()
		img.save_png("%s/%s.png" % [_dir, s[0]])
		print("SHOT %s %dx%d draw_calls=%d primitives=%d" % [s[0], img.get_width(), img.get_height(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	_n += 1
	return false
