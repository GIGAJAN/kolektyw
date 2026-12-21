# Screenshots of the railway guard viewer (#534); needs a real window, NOT --headless.
#   godot --path godot -s res://tools/guard_shot.gd -- <poses.png> [closeup.png] [variants.png] [perf] [views=a,b,c]
# Saves the overview (front row: one pose each, back row: the four variants walking), then optionally the
# close-up of kaban's face and torch and the variants view. "perf" instead loads ONE walking kaban and
# prints its draw calls and triangles (one PERF line, like tools/shot.gd). views= names the camera of each
# picture (see GuardViewer.view: poses, closeup, variants, side:<state>, cuff, dog); the default is the three above.
# Add --fixed-fps 60 before -s to get the same poses on every run (for before / after pictures).
extends SceneTree

var _viewer: Node
var _outs: Array = []
var _views: Array = ["poses", "closeup", "variants"]
var _perf := false
var _frames := 0
var _step := 0
var _wait := 60

func _initialize() -> void:
	seed(1)   # the sway of each guard is random: fix it, so two runs show the same poses
	var a := Array(OS.get_cmdline_user_args())
	if "perf" in a:
		_perf = true
		a.erase("perf")
	for arg in a.duplicate():
		if String(arg).begins_with("views="):
			_views = String(arg).substr(6).split(",")
			a.erase(arg)
	_outs = a
	root.get_node("Places").set("autostart", false)   # only the viewer: no title screen behind it
	root.get_node("Menu").queue_free()
	_viewer = (load("res://scenes/npc/guard_viewer.tscn") as PackedScene).instantiate()
	if _perf:
		_viewer.set("layout", "single")
	root.add_child(_viewer)

func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 1 and not _perf:
		_viewer.call("view", _views[0])
	if _frames < _wait:
		return false
	if _perf:
		print("PERF draw_calls=%d primitives=%d objects=%d" % [
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
		quit(0)
		return false
	var img := root.get_texture().get_image()
	img.save_png(_outs[_step])
	print("SHOT saved %s (%dx%d)" % [_outs[_step], img.get_width(), img.get_height()])
	_step += 1
	if _step >= _outs.size():
		quit(0)
		return false
	_viewer.call("view", _views[_step])   # a few frames to settle before the next picture
	_wait = _frames + 8
	return false
