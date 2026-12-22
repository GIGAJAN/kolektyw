# Screenshots of the menus (needs a real window, NOT --headless):
#   godot --path godot -s res://tools/menu_shot.gd -- <title|title_settings|pause|settings|credits|confirm|friends> <out.png> [focus=<id>] [state=saved|new|guest]
# title: focus=<newGame|continue|friends|settings|credits|quit> puts the torch on that thing; state fakes what the title shows
# (without touching the save file). Prints the draw calls of the title picture.
extends SceneTree

var _frames := 0
var _kind := ""
var _out := ""
var _opt := {}

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_kind = a[0]
	_out = a[1]
	for s in a.slice(2):
		_opt[s.get_slice("=", 0)] = s.get_slice("=", 1)

func _process(_d: float) -> bool:
	_frames += 1
	var menu := root.get_node("Menu")
	if _frames == 30 and not _kind.begins_with("title") and _kind != "friends":
		menu.call("open_pause")
		if _kind == "settings":
			menu.call("_settings_screen")
		elif _kind == "confirm":
			menu.call("_confirm_new")
		elif _kind == "credits":
			menu.call("_credits_screen")
	if _frames == 30 and _kind == "friends":
		menu.call("open_title")
	if _frames == 32 and _kind == "friends":
		menu.call("_friends_screen")
	if _frames == 32 and _kind == "title_settings":
		menu.call("_settings_screen")
	var stair: Control = menu.get("_stair")
	if _frames == 10 and stair != null:
		stair.active = false  # the real mouse must not steer the torch in a picture
		var texts: Dictionary = menu.get("_cfg")["texts"]
		if _opt.get("state", "") == "guest":
			root.get_node("GameState").net_guest = true
		if _opt.has("state"):
			stair.call("set_off", {"saved": {}, "new": {"continue": texts["noSave"]}, "guest": {"newGame": texts["guestNoNew"]}}[_opt["state"]])
		stair.call("focus", _opt.get("focus", ""))
	if _frames == 60:
		if stair != null:
			var rid: RID = stair.vp.get_viewport_rid()
			for k in [["picture", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE], ["shadows", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]]:
				print("TITLE %s: %d draw calls, %d triangles" % [k[0], RenderingServer.viewport_get_render_info(rid, k[1], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(rid, k[1], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
		root.get_texture().get_image().save_png(_out)
		print("SHOT saved ", _out)
		quit(0)
	return false
