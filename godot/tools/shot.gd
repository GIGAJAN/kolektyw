# Takes a screenshot of a place (needs a real window, NOT --headless), for comparing with the JS game.
#   godot --path godot -s res://tools/shot.gd -- <scene id> <out.png> [frames] [x y z yaw_deg pitch_deg] [stage=N]
# stage=N (courtyard): the elevator build site at stage 0..6 (it can stand anywhere in the argument list).
# open=map (cellar): the wall map panel open, with the pin of place <id> (e.g. open=map:courtyard) selected.
# Without a position it keeps the spawn of the scene. Handy while tuning looks (fog, sky, retro pass).
extends SceneTree

var _frames := 0
var _wait := 30
var _out := ""
var _map := false  # open the wall map once the scene is ready (first frame)
var _map_pin := ""
var _scene: Node

func _initialize() -> void:
	var a := Array(OS.get_cmdline_user_args())
	var stage := -1
	var open_map := ""
	for arg in a.duplicate():
		if String(arg).begins_with("stage="):
			stage = int(String(arg).substr(6))
			a.erase(arg)
		elif String(arg).begins_with("open=map"):
			open_map = String(arg).substr(9)
			a.erase(arg)
	var scene := (load("res://scenes/places/%s.tscn" % a[0]) as PackedScene).instantiate()
	_out = a[1]
	if a.size() > 2:
		_wait = int(a[2])
	root.add_child(scene)
	if stage >= 0 and scene.has_node("ElevatorSite"):
		scene.get_node("ElevatorSite").call("set_stage", stage)
	_map = "open=map" in OS.get_cmdline_user_args() or open_map != ""
	_map_pin = open_map
	_scene = scene
	var player := scene.get_node("Player") as Node3D
	if a.size() > 7:
		player.position = Vector3(float(a[3]), float(a[4]), float(a[5]))
		player.rotation.y = deg_to_rad(float(a[6]))
		(player.get_node("Head") as Node3D).rotation.x = deg_to_rad(float(a[7]))

func _process(_d: float) -> bool:
	_frames += 1
	if _map and _frames == 2:
		var board := _scene.get_node("MapBoard")
		board.call("open")
		if _map_pin != "":
			board.call("_select", _map_pin)
	if _frames == _wait:
		var img := root.get_texture().get_image()
		img.save_png(_out)
		print("SHOT saved %s (%dx%d)" % [_out, img.get_width(), img.get_height()])
		quit(0)
	return false
