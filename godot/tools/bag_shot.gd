# Screenshots of the open bag (needs a real window, NOT --headless). The save file is not touched.
#   godot --path godot -s res://tools/bag_shot.gd -- <out.png> <item,item,... or empty> [select=<index>] [place=<scene id>] [frames=60]
# Prints the draw calls and triangles of the sack picture, how much of each thing is visible, and how long the pile took.
extends SceneTree

var _frames := 0
var _opt := {"select": "-1", "place": "testBuilding", "frames": "60"}
var _args: PackedStringArray
var _win: Node

func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	for s in _args.slice(2):
		_opt[s.get_slice("=", 0)] = s.get_slice("=", 1)
	var places := root.get_node("Places")
	places.autostart = false
	places.current = _opt["place"]
	root.get_node("Menu").queue_free()  # no title screen over the picture
	root.get_node("GameState").reset_state()
	var p := (load("res://scenes/places/%s.tscn" % _opt["place"]) as PackedScene).instantiate()
	root.add_child(p)
	current_scene = p

func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 10:
		var bag := []
		if _args[1] != "empty":
			for id in _args[1].split(","):
				bag.append(id)
		root.get_node("GameState").state["bag"] = bag
		_win = current_scene.get_node("Player/BagWindow")
		var t0 := Time.get_ticks_msec()
		_win.open()
		print("BAG opened in %d ms, %.2f kg, %d things" % [Time.get_ticks_msec() - t0, root.get_node("GameState").bag_weight(), bag.size()])
		if _win.get("_view") != null:
			_win.get("_view").mouse_on = false
		if int(_opt["select"]) >= 0:
			_win.select(int(_opt["select"]))
	if _frames == 10 + int(_opt["frames"]):
		var view: Control = _win.get("_view")
		if view != null:
			var rid: RID = view.vp.get_viewport_rid()
			for k in [["picture", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE], ["shadows", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]]:
				print("BAG %s: %d draw calls, %d triangles" % [k[0], RenderingServer.viewport_get_render_info(rid, k[1], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(rid, k[1], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
			for t: Dictionary in view.sack.things:
				print("  %-24s %3d%% visible, %d triangles" % [t["id"], roundi(t["seen"] * 100), t["node"].mesh.get_faces().size() / 3])
		root.get_texture().get_image().save_png(_args[0])
		print("SHOT saved ", _args[0])
		quit()
	return false
