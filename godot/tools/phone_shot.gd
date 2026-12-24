# Screenshots of the cellar phone (#950; needs a real window, NOT --headless; the save is not touched).
#   godot --path godot -s res://tools/phone_shot.gd -- <out.png> card <row 0..4> | ring <row> [seconds] | feldsher [yes]
#   ... <out.png> walk x z yaw pitch     the phone as you see it walking about
#   ... <out.png> bare x z yaw pitch     the same without the set (what it costs: compare the PERF lines)
extends SceneTree

var _frames := 0
var _a: PackedStringArray
var _place: Node

func _initialize() -> void:
	_a = OS.get_cmdline_user_args()
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var gs := root.get_node("GameState")
	gs.reset_state()
	gs.state["money"] = 500
	gs.state["health"] = {"legs": 20, "arms": 10}
	_place = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place

func _process(_d: float) -> bool:
	_frames += 1
	var phone: Node = _place.get_node("Phone")
	var view: Node = phone.view
	if _frames == 5:
		var player := _place.get_node("Player") as Node3D
		player.set_process_input(false)
		var walk := _a[1] in ["walk", "bare"]
		player.position = Vector3(float(_a[2]), 0.0, float(_a[3])) if walk else Vector3(2.4, 0.0, -0.25)
		player.rotation.y = deg_to_rad(float(_a[4]) if walk else -90.0)
		(player.get_node("Head") as Node3D).rotation.x = deg_to_rad(float(_a[5]) if walk else -10.0)
		if _a[1] == "bare":
			phone.get_node("PhoneModel").visible = false
		if walk:
			return false
		phone.open(true)
		view.set_process_input(false)   # the real mouse must not move the torch
		if _a[1] == "card":
			view._move(int(_a[2]))
		elif _a[1] == "feldsher":
			view._move(3)
			phone.call_number("feldsher")
			if _a.size() > 2:
				view._move(5)
	if _frames == 90 and _a[1] == "ring":  # stopped at one moment of the call
		view.dial(int(_a[2]))
		view._hand = 1.0
		view._phone.lift(1.0)
		view._since = float(_a[3]) if _a.size() > 3 else 0.62
		view._cfg["ring"]["answerSeconds"] = 1.0e9
		Engine.time_scale = 0.0
	if _frames == 120:
		print("PERF draw_calls=%d primitives=%d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		root.get_texture().get_image().save_png(_a[0])
		print("SHOT saved ", _a[0])
		quit()
	return false
