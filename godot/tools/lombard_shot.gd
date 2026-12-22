# Pictures of the pawnshop counter (#686), needs a real window, NOT --headless:
#   godot --path godot -s res://tools/lombard_shot.gd -- <out.png> [own=medal:2,wristwatch:1] [money=300] [day=<n>] [haggle=medal:won,wristwatch:lost] [sell=<id>] [focus=<id|tag:id|rules>] [wait=<seconds>]
# It opens the screen through the cellar phone, as the player does; steps go one after another, each played to its end.
# haggle=<id>:won / :lost forces the pawnbroker's roll. `wait` counts from the last step (default 3), a small number catches it halfway.
# Prints the draw calls. Run it with a separate APPDATA folder: selling saves the game.
extends SceneTree

const Lombard := preload("res://scripts/lombard_logic.gd")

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
	seed(686)
	gs.state["day"] = int(_opt.get("day", "3"))
	for pair: String in String(_opt.get("own", "")).split(",", false):
		gs.add_item(pair.get_slice(":", 0), int(pair.get_slice(":", 1)))
	gs.state["money"] = int(_opt.get("money", "0"))
	for s: String in String(_opt.get("haggle", "")).split(",", false):
		_steps.append(["haggle", s.get_slice(":", 0), s.get_slice(":", 1) == "won"])
	if _opt.has("sell"):
		_steps.append(["sell", _opt["sell"]])
	var cellar := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(cellar)
	current_scene = cellar

func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 20:
		_panel = current_scene.get_node("Phone").call("call_number", "pawnshop")
	var v = _panel.get("view") if _panel != null else null
	if v != null:
		v.active = false  # the real mouse must not steer the torch in a picture
		if _next == 0:
			_next = Time.get_ticks_msec() + 700
	if _frames < 30 or Time.get_ticks_msec() < _next:
		return false
	if not _steps.is_empty():
		var s: Array = _steps.pop_front()
		if s[0] == "sell":
			_panel.call("sell", s[1])
		else:  # haggle until the roll comes out as asked; the result itself is the game's own
			var c: Dictionary = Lombard.cfg()
			var chance = c["haggleWin"]
			c["haggleWin"] = 1.0 if s[2] else 0.0
			_panel.call("haggle", s[1])
			c["haggleWin"] = chance
		_next = Time.get_ticks_msec() + int(1000.0 * (3.0 if not _steps.is_empty() else float(_opt.get("wait", "3"))))
		return false
	if _opt.has("focus") and v != null:
		v.call("focus", _opt["focus"])
		_opt.erase("focus")
		_next = Time.get_ticks_msec() + 900
		return false
	if v != null:
		var rid: RID = v.vp.get_viewport_rid()
		for k in [["picture", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE], ["shadows", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]]:
			print("LOMBARD %s: %d draw calls, %d triangles" % [k[0], RenderingServer.viewport_get_render_info(rid, k[1], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(rid, k[1], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
	root.get_texture().get_image().save_png(_out)
	print("SHOT saved ", _out)
	quit(0)
	return false
