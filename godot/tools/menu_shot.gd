# Screenshots of the menus (needs a real window, NOT --headless):
#   godot --path godot -s res://tools/menu_shot.gd -- <title|pause|settings|credits|confirm|friends> <out.png>
extends SceneTree

var _frames := 0
var _kind := ""
var _out := ""

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_kind = a[0]
	_out = a[1]

func _process(_d: float) -> bool:
	_frames += 1
	var menu := root.get_node("Menu")
	if _frames == 30 and _kind != "title" and _kind != "friends":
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
	if _frames == 60:
		root.get_texture().get_image().save_png(_out)
		print("SHOT saved ", _out)
		quit(0)
	return false
