# Pictures of the kiosk (#760), needs a real window, NOT --headless:
#   python godot/tools/quiet.py -s res://tools/shop_shot.gd -- <out.png> [money=100] [sold=splint:1,bottle:2] [focus=<id|tag:id>]
# It opens the screen through the cellar phone, as the player does. sold= are pieces already bought today.
extends SceneTree

var _frames := 0
var _out := ""
var _opt := {}
var _panel: Node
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
	var sold := {}
	for s: String in String(_opt.get("sold", "")).split(",", false):
		sold[s.get_slice(":", 0)] = int(s.get_slice(":", 1))
	gs.state["shop"] = {"sold": {"d1": sold}}
	gs.state["money"] = int(_opt.get("money", "100"))
	var cellar := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(cellar)
	current_scene = cellar

func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 20:
		_panel = current_scene.get_node("Phone").call("call_number", "shop")
	var v = _panel.get("view") if _panel != null else null
	if v != null and _next == 0:
		v.active = false  # the real mouse must not steer the torch in a picture
		if _opt.has("focus"):
			v.call("focus", _opt["focus"])
		_next = Time.get_ticks_msec() + 1500
	if _next == 0 or Time.get_ticks_msec() < _next:
		return false
	var rid: RID = v.vp.get_viewport_rid()
	print("KIOSK picture: %d draw calls, %d triangles" % [RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
	root.get_texture().get_image().save_png(_out)
	print("SHOT saved ", _out)
	quit(0)
	return false
