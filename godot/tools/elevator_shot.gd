# Pictures of the elevator build board (#688), needs a real window, NOT --headless:
#   godot --path godot -s res://tools/elevator_shot.gd -- <out.png> [stage=0] [own=steel:70,lead:4] [money=300] [put=steel:20]
#       [focus=<thing>] [pick=<thing>] [wait=<frames>]
# `put` = already delivered to the stage. Opens the board through the build site in the courtyard, as the player does.
# Run it with a separate APPDATA folder: giving saves the game.
extends SceneTree

var _frames := 0
var _out := ""
var _opt := {}
var _panel: Node

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_out = a[0]
	for s in a.slice(1):
		_opt[s.get_slice("=", 0)] = s.get_slice("=", 1)
	root.get_node("Menu").queue_free()  # the title would lie over the picture
	var places := root.get_node("Places")
	places.autostart = false
	places.current = "courtyard"
	var gs := root.get_node("GameState")
	gs.reset_state()
	for pair: String in String(_opt.get("own", "")).split(",", false):
		gs.add_metal(pair.get_slice(":", 0), float(pair.get_slice(":", 1)))
	gs.state["money"] = int(_opt.get("money", "0"))
	gs.state["elevator"]["stage"] = int(_opt.get("stage", "0"))
	for pair: String in String(_opt.get("put", "")).split(",", false):
		gs.state["elevator"]["donated"][pair.get_slice(":", 0)] = float(pair.get_slice(":", 1))
	var yard := (load("res://scenes/places/courtyard.tscn") as PackedScene).instantiate()
	root.add_child(yard)
	current_scene = yard

func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 20:
		_panel = current_scene.get_node("ElevatorSite/ElevatorPanel")
		_panel.call("open")
	var v = _panel.get("view") if _panel != null else null
	if _frames == 21 and v != null:
		v.active = false  # the real mouse must not steer the torch in a picture
		v.call("focus", _opt.get("focus", ""))
	if _frames == 60 and _opt.has("pick"):
		v.emit_signal("picked", _opt["pick"])
	if _frames == 61 + int(_opt.get("wait", "90")):
		if v != null:
			var rid: RID = v.vp.get_viewport_rid()
			for k in [["picture", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE], ["shadows", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]]:
				print("ELEVATOR %s: %d draw calls, %d triangles" % [k[0], RenderingServer.viewport_get_render_info(rid, k[1], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(rid, k[1], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
		root.get_texture().get_image().save_png(_out)
		print("SHOT saved ", _out)
		quit(0)
	return false
