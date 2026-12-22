# Screenshot of the pause in a place (#675): the raised wristwatch and the page with the options. Needs a window:
#   python godot/tools/quiet.py -s res://tools/pause_shot.gd -- <scene id> <out.png> [x y z yaw_deg pitch_deg] [clock=<minutes>]
#     [focus=<resume|settings|keys|toMenu>] [net=1: as if playing with friends] [up=<0..1>: the arm on its way] [torch=off]
#     [closed=1: no pause, for the "before" of the PERF line]
# Prints draw calls and triangles.
extends SceneTree

var _frames := 0
var _at: Array = []
var _opt := {}
var _place: Node

func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			_opt[s.get_slice("=", 0)] = s.get_slice("=", 1)
		else:
			_at.append(s)
	root.get_node("Places").autostart = false
	if _opt.has("clock"):
		root.get_node("GameState").state["minutes"] = float(_opt["clock"])
	_place = (load("res://scenes/places/%s.tscn" % _at[0]) as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	var player := _place.get_node("Player") as Node3D
	player.set_process_input(false)
	if _opt.get("torch", "") == "off":
		(player.get_node("Head/Camera3D/Flashlight") as Node3D).visible = false
	if _at.size() > 6:
		player.position = Vector3(float(_at[2]), float(_at[3]), float(_at[4]))
		player.rotation.y = deg_to_rad(float(_at[5]))
		(player.get_node("Head") as Node3D).rotation.x = deg_to_rad(float(_at[6]))

func _process(_d: float) -> bool:
	_frames += 1
	var menu := root.get_node("Menu")
	if _frames == 3 and menu.get("_mode") == "title":   # a real window starts with the title
		menu.call("_close")
	if _frames == 40 and not _opt.has("closed"):
		if _opt.has("net"):
			root.get_node("Net").skip_upnp = true
			root.get_node("Net").host("Tester", 24699)
		menu.call("open_pause")
		var watch: Node3D = menu.get("_watch")
		watch.raise(true)
		if _opt.has("up"):
			watch.set("_k", float(_opt["up"]))
			watch.set("_want", float(_opt["up"]))
		var note: Control = menu.get("_box").get_child(0)
		note.set_process_input(false)
		note.set("focused", _opt.get("focus", "resume"))
	if _frames == 90:
		print("PERF draw_calls=%d primitives=%d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		root.get_texture().get_image().save_png(_at[1])
		print("SHOT ", _at[1])
		root.get_node("Net").leave()
		quit()
	return false
