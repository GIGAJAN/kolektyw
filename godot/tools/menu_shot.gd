# Screenshots of the menus (needs a real window, NOT --headless):
#   godot --path godot -s res://tools/menu_shot.gd -- <title|title_settings|title_comfort|title_keys|pause|settings|comfort|keys|credits|confirm|friends> <out.png> [focus=<id>] [state=saved|new|guest]
#   settings, comfort, keys (from the pause) and title_...: focus=<volume|...|headBob|...|move_forward|...|reset|back>, values to show: volume=0.3 retro=0 fov=90 ...,
#     walk=<0..1> (from the stairs to the cabinet), turn=<0..1> (from the cabinet to its other part), frames=<n>
#   pause: focus=<resume|settings|keys|toMenu>, place=<scene id>, pos=x,y,z,yaw,pitch, clock=<minutes after midnight>, torch=0,
#     friends=<n> (a room is open: the world goes on), up=<0..1> (how far the arm is raised), mouse=x,y (0..1),
#     close=1 (only the watch, near)
#   credits (the notice board) and confirm (the key asks), both walked up to from the title: focus=<people|poster|note|strip|office|back>
#     or <hangBack|confirmYes>, walk=<0..1>, open=<seconds since the key went to the padlock>
#   friends (the mailboxes, with a made-up network, tools/fake_net.gd): room=<idle|typing|joining|failed|full|hostGone|badAddress|host|hostWait|hostRadmin|hostFail|copied|guest>,
#     friends=<0..2>, focus=<name|host|addr|join|copy|leave|start|back>, type=<text>, walk=<0..1>
#   keys: wait=<action> (its line waits for a key), press=<key name> (that key is pressed then), stamp=1 (back to the defaults)
# title: focus=<newGame|continue|friends|settings|credits|quit> puts the torch on that thing; state fakes what the title shows
# (without touching the save file). Prints the draw calls of the title picture.
extends SceneTree

const FakeNet := preload("res://tools/fake_net.gd")
const NetLobby := preload("res://scripts/net_lobby.gd")

const PLACED := 100   # frames until a place is surely on the screen (pause only)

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
	var there: Variant = menu.get("_stair")
	if _frames == 12 and there != null and there.get("_set").has_method("is_whole") and not there.get("_set").is_whole():
		_frames = 11  # the place behind the gate is still coming (#1049); frames=11 shows what you see until then
	if _frames == 1 and _opt.has("view"):  # view=stairwell: the older title (#1049)
		menu.get("_cfg")["titleView"] = _opt["view"]
	if _frames == 6 and _opt.has("clock"):
		root.get_node("GameState").state["minutes"] = float(_opt["clock"])
	if _frames == 6 and _opt.has("place"):
		menu.call("_close")
		change_scene_to_file("res://scenes/places/%s.tscn" % _opt["place"])
	if _frames == PLACED and _kind == "pause":
		_stand()
	if _frames == PLACED + 20 and _kind == "pause":
		_pause(menu)
	if _frames == 30 and _kind != "pause" and not _kind.begins_with("title") and not _kind in ["friends", "credits", "confirm"]:
		menu.call("open_pause")
		if _kind == "settings":
			menu.call("_settings_screen")
		elif _kind == "comfort":
			menu.call("_comfort_screen")
		elif _kind == "keys":
			menu.call("_keys_screen")
	if _frames == 30 and _kind == "friends":
		menu.call("open_title")
	if _frames == 32 and _kind == "friends":
		var net := FakeNet.new()
		menu.set("_lobby", NetLobby.new(menu, net))
		menu.call("_friends_screen")
		var s: Control = menu.get("_stair")
		s.active = false
		net.pretend(_opt.get("room", "idle"), int(_opt.get("friends", 2)))
		s.screen._finish(1.0)
		s.screen._walk_to(_opt.get("focus", s.screen.controls[0]["id"]))
		for l: String in _opt.get("type", ""):
			var e := InputEventKey.new()
			e.unicode = l.unicode_at(0)
			e.pressed = true
			s.screen.key(e)
		if _opt.get("room", "") == "failed":
			net.last_address = _opt.get("type", "")
			net.pretend("failed")
		if _opt.has("walk"):
			s.screen.k = float(_opt["walk"])
			s.screen.place()
	if _frames == 32 and _kind in ["credits", "confirm"]:
		menu.call("_credits_screen" if _kind == "credits" else "_confirm_new")
	if _frames == 34 and _kind in ["credits", "confirm"]:
		var s: Control = menu.get("_stair")
		s.active = false
		s.screen._finish(1.0)
		s.screen._walk_to(_opt.get("focus", "people" if _kind == "credits" else "hangBack"))
		if _opt.has("walk"):
			s.screen.k = float(_opt["walk"])
			s.screen._dir = 0
			s.screen.place()
		if _opt.has("open"):  # as it is that long after "yes"
			s.get("_set").key.show_at(1.0, 9.0)
			s.screen.activate("confirmYes")
			s.get("_set").key.opening = float(_opt["open"])
	if _opt.has("open") and _frames > 34:
		menu.get("_stair").get("_set").key.opening = float(_opt["open"])
	if _frames == 32 and _kind == "title_settings":
		menu.call("_settings_screen")
	if _frames == 32 and _kind in ["title_comfort", "title_keys"]:
		menu.call("_settings_screen")
		menu.get("_stair").screen._finish(1.0)
		menu.call("_comfort_screen" if _kind == "title_comfort" else "_keys_screen")
	if _frames == 34 and _kind.trim_prefix("title_") in ["settings", "comfort", "keys"]:
		var s: Control = menu.get("_stair")
		s.active = false  # the real mouse must not steer the torch in a picture
		s.screen._finish(1.0)
		s.screen.focus(_opt.get("focus", _opt.get("wait", "")))
		for id: String in _opt:  # e.g. volume=0.3 retro=0: shown, never written to the settings file
			var c: Dictionary = s.screen.control(id)
			if c.has("get"):
				var v: float = float(_opt[id])
				menu.get("_settings")[id] = v if c["kind"] == "dial" else v > 0.5
				menu.call("_apply_settings")
				s.call("_on_value", id)
		if _kind.ends_with("keys"):
			menu.get("_keys")._on_change = func() -> void: pass  # nor the keys
			if _opt.has("wait"):
				s.screen.activate(_opt["wait"])
			if _opt.has("press"):
				var e := InputEventKey.new()
				e.physical_keycode = OS.find_keycode_from_string(_opt["press"])
				e.pressed = true
				s.screen.key(e)
			if _opt.has("stamp"):
				s.screen.activate("reset")
		if _opt.has("turn"):
			s.screen.turn = float(_opt["turn"])
			s.screen.place()
		if _opt.has("walk"):  # halfway there: 0 = the stairwell, 1 = in front of the cabinet
			s.screen.k = float(_opt["walk"])
			s.screen.place()
	var stair: Control = menu.get("_stair")
	if _frames == 10 and stair != null:
		stair.active = false  # the real mouse must not steer the torch in a picture
		var texts: Dictionary = menu.get("_cfg")["texts"]
		if _opt.get("state", "") == "guest":
			root.get_node("GameState").net_guest = true
		if _opt.has("state"):
			stair.call("set_off", {"saved": {}, "new": {"continue": texts["noSave"]}, "guest": {"newGame": texts["guestNoNew"]}}[_opt["state"]])
		stair.call("focus", _opt.get("focus", "") if _kind == "title" else "")
	if _frames == int(_opt.get("frames", PLACED + 60 if _kind == "pause" else 60)):
		if stair != null:
			var rid: RID = stair.vp.get_viewport_rid()
			for k in [["picture", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE], ["shadows", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]]:
				print("TITLE %s: %d draw calls, %d triangles" % [k[0], RenderingServer.viewport_get_render_info(rid, k[1], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(rid, k[1], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
		root.get_texture().get_image().save_png(_out)
		print("SHOT saved ", _out)
		quit(0)
	return false

func _stand() -> void:
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return
	p.set_process_input(false)
	if _opt.has("pos"):
		var v: PackedFloat64Array = _opt["pos"].split_floats(",")
		p.position = Vector3(v[0], v[1], v[2])
		p.rotation.y = deg_to_rad(v[3])
		(p.get_node("Head") as Node3D).rotation.x = deg_to_rad(v[4])
	if _opt.has("torch"):
		(p.get_node("Head/Camera3D/Flashlight") as Node3D).visible = _opt["torch"] != "0"

func _pause(menu: Node) -> void:
	var net := root.get_node("Net")
	for i in int(_opt.get("friends", 0)):
		net.online = true
		net.players[i + 2] = {"name": FakeNet.FRIENDS[i % 2], "colour_idx": i}
	if menu.get("_mode") != "":
		menu.call("_close")
	if _opt.has("clock"):   # again: it went on while the place was loading
		root.get_node("GameState").state["minutes"] = float(_opt["clock"])
	menu.call("open_pause")
	var w: Node = menu.get("_watch")
	w.view.raise(true, true)
	w.set_process_input(false)  # the real mouse must not choose in a picture
	w.focus(_opt.get("focus", "resume"))
	if _opt.has("mouse"):
		var e := InputEventMouseMotion.new()
		var at: PackedFloat64Array = _opt["mouse"].split_floats(",")
		e.position = Vector2(at[0], at[1]) * Vector2(root.size)
		w._input(e)
	if _opt.has("up"):
		w.view.set_process(false)
		w.view.k = float(_opt["up"])
		w.view._place()
	if _opt.has("close"):
		w.view.cfg["at"] = [0.0, 0.0, 0.2]
		w.view.cfg["fov"] = 15.0
		w.view.fit()
		w.view._place()
		w.words.layer = -1
	print("PAUSE clock ", w.view.watch.reads(), " paused ", paused)
