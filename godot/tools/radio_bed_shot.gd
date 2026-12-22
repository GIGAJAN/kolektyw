# Screenshots of the cellar radio and of the clock by the bed in use (needs a real window, NOT --headless; the save is not touched).
#   godot --path godot -s res://tools/radio_bed_shot.gd -- <out.png> radio on=<mark> | radio off | radio walk [x y z yaw pitch]
#   ... <out.png> bed morning|evening|short [clock=<minutes>]
# With a position (five numbers) nothing is opened: the thing as you see it walking about.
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
	gs.state["news"] = {"active": [{"id": "chile_strike", "left": 3, "days": 3, "real": true}, {"id": "militia_crackdown", "left": 2, "days": 3, "real": true}], "today": {"kind": "event", "id": "chile_strike"}}
	for s in _a:
		if s.begins_with("clock="):
			gs.state["minutes"] = float(s.substr(6))
	_place = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place

func _process(_d: float) -> bool:
	_frames += 1
	var nums := Array(_a.slice(2)).filter(func(s: String) -> bool: return s.is_valid_float()).map(func(s: String) -> float: return float(s))
	var station: Node = _place.get_node("Radio" if _a[1] == "radio" else "Bed")
	if _frames == 5:
		var player := _place.get_node("Player") as Node3D
		player.set_process_input(false)
		if nums.size() == 5:
			player.position = Vector3(nums[0], nums[1], nums[2])
			player.rotation.y = deg_to_rad(nums[3])
			(player.get_node("Head") as Node3D).rotation.x = deg_to_rad(nums[4])
		else:
			station.open(true)
			station.get("_view").set_process_input(false)   # the real mouse must not move the torch
			var screen: Node = station.get("_view").screen
			if _a[1] == "bed":
				screen.focus(_a[2])
			elif _a[2] == "off":
				screen.focus("power")
				screen.activate("power")
			else:
				screen.set_value("scale", int(_a[2].substr(3)))
	if _frames == 90 and _a[1] == "radio" and station.is_open:
		station.set("_typed", 900.0)
	if _frames == 120:
		print("PERF draw_calls=%d primitives=%d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		root.get_texture().get_image().save_png(_a[0])
		print("SHOT saved ", _a[0])
		quit()
	return false
