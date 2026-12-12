# Takes a screenshot of a place (needs a real window, NOT --headless), for comparing with the JS game.
#   godot --path godot -s res://tools/shot.gd -- <scene id> <out.png> [frames] [x y z yaw_deg pitch_deg]
# Without a position it keeps the spawn of the scene. Handy while tuning looks (fog, sky, retro pass).
extends SceneTree

var _frames := 0
var _wait := 30
var _out := ""

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var scene := (load("res://scenes/places/%s.tscn" % a[0]) as PackedScene).instantiate()
	_out = a[1]
	if a.size() > 2:
		_wait = int(a[2])
	root.add_child(scene)
	var player := scene.get_node("Player") as Node3D
	if a.size() > 7:
		player.global_position = Vector3(float(a[3]), float(a[4]), float(a[5]))
		player.rotation.y = deg_to_rad(float(a[6]))
		(player.get_node("Head") as Node3D).rotation.x = deg_to_rad(float(a[7]))

func _process(_d: float) -> bool:
	_frames += 1
	if _frames == _wait:
		var img := root.get_texture().get_image()
		img.save_png(_out)
		print("SHOT saved %s (%dx%d)" % [_out, img.get_width(), img.get_height()])
		quit(0)
	return false
