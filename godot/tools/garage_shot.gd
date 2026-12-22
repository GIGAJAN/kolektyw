# Pictures of the garage yard (#687), needs a real window, NOT --headless:
#   godot --path godot -s res://tools/garage_shot.gd -- <out.png> [money=300] [own=lada,uaz] [ride=lada] [buy=<id>] [select=<id>] [focus=<id>] [wait=<seconds>]
# It opens the screen the way the map and the phone do (GaragePanel.open_in): first the torch (focus), then buy / select, which go through the panel's own calls.
# `wait` counts from the last step (default 3.5), a small number catches it halfway. Prints the draw calls.
# Run it with a separate APPDATA folder: buying saves the game.
extends SceneTree

const Garage := preload("res://scripts/garage_panel.gd")

var _frames := 0
var _out := ""
var _opt := {}
var _panel: Node
var _steps: Array = []
var _next := 0  # ms

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_out = a[0]
	for s in a.slice(1):
		_opt[s.get_slice("=", 0)] = s.get_slice("=", 1)
	root.get_node("Menu").queue_free()  # the title would lie over the picture
	var places := root.get_node("Places")
	places.autostart = false
	places.current = "cellar"
	var gs := root.get_node("GameState")
	gs.reset_state()
	gs.state["money"] = int(_opt.get("money", "0"))
	for id: String in String(_opt.get("own", "")).split(",", false):
		(gs.state["ownedVehicles"] as Array).append(id)
	if _opt.has("ride"):
		gs.state["vehicle"] = _opt["ride"]
	for k: String in ["buy", "select"]:
		if _opt.has(k):
			_steps.append([k, _opt[k]])
	var cellar := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(cellar)
	current_scene = cellar

func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 20:
		_panel = Garage.open_in(current_scene)
	var v = _panel.get("view") if _panel != null else null
	if v != null:
		v.active = false  # the real mouse must not steer the torch in a picture
	if _panel != null and _next == 0:
		_next = Time.get_ticks_msec() + 700
	if _frames < 30 or Time.get_ticks_msec() < _next:
		return false
	if _opt.has("focus") and v != null:
		v.call("focus", _opt["focus"])
		_opt.erase("focus")
		_next = Time.get_ticks_msec() + 900
		return false
	if not _steps.is_empty():
		var s: Array = _steps.pop_front()
		_panel.call(s[0], s[1])
		_next = Time.get_ticks_msec() + int(1000.0 * float(_opt.get("wait", "3.5")))
		return false
	if v != null:
		var rid: RID = v.vp.get_viewport_rid()
		for k in [["picture", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE], ["shadows", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]]:
			print("GARAGE %s: %d draw calls, %d triangles" % [k[0], RenderingServer.viewport_get_render_info(rid, k[1], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(rid, k[1], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
	root.get_texture().get_image().save_png(_out)
	print("SHOT saved ", _out)
	quit(0)
	return false
