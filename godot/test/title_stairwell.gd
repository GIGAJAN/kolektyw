# Headless test of the title stairwell (#655): six things you can point at, all on the picture and apart from each other,
# reachable with the arrows; what is off without a save or as a guest; and the baked pictures match their painter.
#   godot --headless --path godot -s res://test/title_stairwell.gd
# Prints "TITLE STAIRWELL OK" (exit 0) or "TITLE STAIRWELL FAIL: <reason>" (exit 1).
extends SceneTree

const Art := preload("res://scripts/title_stairwell_art.gd")
const CabinetArt := preload("res://scripts/title_cabinet_art.gd")
const MoreArt := preload("res://scripts/title_cabinet_more_art.gd")
const BoardArt := preload("res://scripts/title_board_art.gd")
const MailArt := preload("res://scripts/title_mail_art.gd")
const GateArt := preload("res://scripts/title_gate_art.gd")
const IDS := ["continue", "newGame", "friends", "settings", "credits", "quit"]
const SAVE := "user://save.json"
const ASIDE := "user://save.json.title_test"

var _failed := false

func _initialize() -> void:
	root.get_node("Places").autostart = false
	_run()

func _fail(reason: String) -> void:
	if not _failed:
		print("TITLE STAIRWELL FAIL: %s" % reason)
	_failed = true

func _run() -> void:
	await process_frame
	# The player's own save is only put aside, never deleted
	var had := FileAccess.file_exists(SAVE)
	if had:
		DirAccess.rename_absolute(SAVE, ASIDE)
	var cfg: Dictionary = root.get_node("Menu").get("_cfg")
	if cfg["titleView"] != "gate":
		_fail("the title is not the allotment gate (#1049) but '%s'" % cfg["titleView"])
	for view: String in ["stairwell", "gate"]:  # the older one stays in the files and must work
		print("  title view: %s" % view)
		cfg["titleView"] = view
		await _checks()
	await _place_comes(cfg)
	if had:
		DirAccess.rename_absolute(ASIDE, SAVE)
	_pictures()
	if not _failed:
		print("TITLE STAIRWELL OK")
	quit(1 if _failed else 0)

# The gate: the things of the menu are there at once, the place behind them is read meanwhile and then comes out of the dark.
func _place_comes(cfg: Dictionary) -> void:
	cfg["titleView"] = "gate"
	var menu := root.get_node("Menu")
	menu.call("open_title")
	var gate: Node = menu.get("_stair").get("_set")
	if gate.key == null or gate.board == null or gate.mail == null or gate.cabinet == null:
		_fail("the things of the menu wait for the place behind them")
	var end := Time.get_ticks_msec() + 90000
	while not gate.is_whole() and Time.get_ticks_msec() < end:
		await process_frame
	if not gate.is_whole() or not gate.has_node("World/Look/SiteGate11") or not (gate.get_node("World") as Node3D).visible:
		_fail("the place behind the gate never came")
	menu.call("_close")

func _checks() -> void:
	var menu := root.get_node("Menu")
	var gs := root.get_node("GameState")
	menu.call("open_title")
	await process_frame
	var s: Control = menu.get("_stair")
	if s == null:
		return _fail("open_title shows no stairwell")
	# --headless has a tiny window: check the picture of a 1280 x 720 one
	s.vp.size = Vector2i(768, 432)
	s.camera.fov = float(menu.get("_cfg")["stairwell"]["camera"]["fov"])
	var ids: Array = s.ids()
	if ids.size() != 6 or not IDS.all(func(i: String) -> bool: return ids.has(i)):
		return _fail("hotspots are %s" % str(ids))
	var frame := Rect2(Vector2.ZERO, Vector2(s.vp.size)).grow(-8.0)
	var closest := INF
	for a: String in ids:
		var p: Vector2 = s.on_picture(a)
		print("  %-9s %s" % [a, str(p.round())])
		if s.camera.is_position_behind(s.centre(a)) or not frame.has_point(p):
			_fail("%s is off the picture at %s" % [a, str(p)])
		if s.pick_at(p) != a:
			_fail("pointing at %s picks '%s'" % [a, s.pick_at(p)])
		for b: String in ids:
			if a != b:
				closest = minf(closest, p.distance_to(s.on_picture(b)))
	print("  picture %s, pick radius %.0f px, closest pair %.0f px" % [str(s.vp.size), s.pick_radius(), closest])
	if closest <= s.pick_radius():
		_fail("two things are closer (%.0f px) than the pick radius" % closest)
	# Arrows: from the first focused thing every other one can be reached
	var seen := [s.neighbour("", Vector2.ZERO)]
	var i := 0
	while i < seen.size():
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var n: String = s.neighbour(seen[i], d)
			if not seen.has(n):
				seen.append(n)
		i += 1
	if seen.size() != 6:
		_fail("arrows only reach %s" % str(seen))
	# No save: the cellar is locked and says why; picking it does nothing
	var got := []
	s.picked.connect(func(id: String) -> void: got.append(id))
	s.focus("continue")
	s.activate()
	if not s.is_off("continue") or s.is_off("newGame") or not got.is_empty():
		_fail("continue is not off without a save")
	if String(s.get("_why").text) != String(menu.get("_cfg")["texts"]["noSave"]):
		_fail("no reason shown under the locked cellar")
	# A guest: the host's cellar can be continued but not wiped
	gs.net_guest = true
	menu.call("_home")
	if s.is_off("continue") or not s.is_off("newGame"):
		_fail("a guest should have continue and no new game")
	gs.net_guest = false
	menu.call("_home")
	# The mailboxes are a part of the stairwell: it keeps listening
	s.focus("friends")
	s.activate()
	if got != ["friends"] or not s.active or not s.at_mail() or not menu.get("_in_sub"):
		_fail("friends did not open over the stairwell")
	menu.call("_home")
	s.screen.leave(true)
	if not s.active or s.at_mail():
		_fail("the stairwell is not back after the mailboxes")
	# Real input: the mouse over the mailboxes, an arrow, a click
	var ev := InputEventMouseMotion.new()
	ev.position = s.on_picture("friends") / Vector2(s.vp.size) * s.size
	root.push_input(ev)
	if s.focused != "friends":
		_fail("mouse over the mailboxes focuses '%s'" % s.focused)
	var key := InputEventKey.new()
	key.keycode = KEY_LEFT
	key.physical_keycode = KEY_LEFT
	key.pressed = true
	root.push_input(key)
	if s.focused != "credits":
		_fail("left arrow from the mailboxes gives '%s'" % s.focused)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = s.on_picture("settings") / Vector2(s.vp.size) * s.size
	root.push_input(click)
	if got != ["friends", "settings"]:
		_fail("a click on the cabinet picks %s" % str(got))
	menu.call("_close")

func _pictures() -> void:
	for art: GDScript in [Art, CabinetArt, MoreArt, BoardArt, MailArt, GateArt]:
		for n: String in art.NAMES:
			var baked := Image.load_from_file(ProjectSettings.globalize_path(art.DIR + n + ".png"))
			var fresh: Image = art.paint(n)
			if baked == null or baked.get_size() != fresh.get_size():
				_fail("%s.png is missing or another size: run tools/bake_title_stairwell.gd" % n)
				continue
			baked.convert(Image.FORMAT_RGBA8)
			if baked.compute_image_metrics(fresh, false)["mean"] > 1.0:
				_fail("%s.png is not what the painter paints: run tools/bake_title_stairwell.gd" % n)
