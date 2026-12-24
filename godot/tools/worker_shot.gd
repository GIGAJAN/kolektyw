# Screenshots of the railway worker viewer (#1102); needs a window, so run it through tools/quiet.py:
#   python godot/tools/quiet.py --fixed-fps 60 -s res://tools/worker_shot.gd -- <lineup.png> [poses.png] [face.png] [views=a,b,c] [seeds=1,2,3,4,5]
# views= names the camera of each picture (see worker_viewer.gd view()); the default is lineup,poses,face.
# seeds= picks the five men of the line. --fixed-fps 60 gives the same poses on every run.
extends SceneTree

var _viewer: Node
var _outs: Array = []
var _views: Array = ["lineup", "poses", "face"]
var _frames := 0
var _step := 0
var _wait := 60

func _initialize() -> void:
	seed(1)   # the sway of each man starts at random: fix it, so two runs show the same poses
	var men := []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("views="):
			_views = arg.substr(6).split(",")
		elif arg.begins_with("seeds="):
			men = Array(arg.substr(6).split(",")).map(func(s: String) -> int: return int(s))
		else:
			_outs.append(arg)
	root.get_node("Places").set("autostart", false)   # only the viewer: no title screen behind it
	root.get_node("Menu").queue_free()
	_viewer = (load("res://scenes/npc/worker_viewer.tscn") as PackedScene).instantiate()
	if men.size() == 5:
		_viewer.set("seeds", men)
	root.add_child(_viewer)

func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 1:
		_viewer.call("view", _views[0])
	if _frames < _wait:
		return false
	var img := root.get_texture().get_image()
	img.save_png(_outs[_step])
	print("SHOT saved %s (%dx%d)" % [_outs[_step], img.get_width(), img.get_height()])
	_step += 1
	if _step >= _outs.size():
		quit(0)
		return false
	_viewer.call("view", _views[_step])
	_wait = _frames + 8   # a few frames to settle before the next picture
	return false
