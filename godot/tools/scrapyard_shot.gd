# Pictures of the scrapyard screen (#685), needs a real window, NOT --headless:
#   godot --path godot -s res://tools/scrapyard_shot.gd -- <out.png> [own=steel:12,lead:4.5] [money=300] [focus=<metal|all|elevator>] [sell=<metal|all>] [wait=<frames>] [days=<n>]
# It opens the screen through the cellar phone, as the player does. Prints the draw calls of the picture.
# Run it with a separate APPDATA folder: selling saves the game.
extends SceneTree

const Market := preload("res://scripts/market_logic.gd")

var _frames := 0
var _out := ""
var _opt := {}
var _yard: Node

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
	seed(int(_opt.get("seed", "685")))
	for i in int(_opt.get("days", "0")):
		Market.advance_day(gs)
	for pair: String in String(_opt.get("own", "")).split(",", false):
		gs.add_metal(pair.get_slice(":", 0), float(pair.get_slice(":", 1)))
	gs.state["money"] = int(_opt.get("money", "0"))
	var cellar := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(cellar)
	current_scene = cellar

func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 20:
		_yard = current_scene.get_node("Phone").call("call_number", "scrapyard")
		var view = _yard.get("view")
		if view != null:
			view.active = false  # the real mouse must not steer the torch in a picture
	var v = _yard.get("view") if _yard != null else null
	if _frames == 30 and _opt.has("sell"):
		if _opt["sell"] == "all":
			_yard.call("sell_everything")
		else:
			_yard.call("sell", _opt["sell"])
	if _frames == 31 and v != null:
		v.call("focus", _opt.get("focus", ""))
	if _frames == 30 + int(_opt.get("wait", "120")):
		if v != null:
			var rid: RID = v.vp.get_viewport_rid()
			for k in [["picture", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE], ["shadows", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]]:
				print("SCRAPYARD %s: %d draw calls, %d triangles" % [k[0], RenderingServer.viewport_get_render_info(rid, k[1], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(rid, k[1], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
		root.get_texture().get_image().save_png(_out)
		print("SHOT saved ", _out)
		quit(0)
	return false
