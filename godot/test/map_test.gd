# Headless test of the cellar wall map (#680): look at it, press E and the view walks up to it, the mouse and the arrows pick a place,
# a click or Enter goes: the boiler room (testBuilding) loads. Nothing is laid over the screen, Esc gives the player back.
#   godot --headless --path godot -s res://test/map_test.gd
# Prints "MAP OK" (exit 0) or "MAP FAIL: <reason>" (exit 1).
extends SceneTree

const Fixture := preload("res://test/fixtures/testBuilding/fixture.gd")

const TIMEOUT_MS := 60000  # only a guard against hanging; tests run four at a time (#737)
var _step := 0
var _wait := 0
var _started_ms := 0

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	Fixture.register()
	_started_ms = Time.get_ticks_msec()
	var cellar := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(cellar)
	current_scene = cellar

func _press(key: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key  # the ui_ actions (arrows, Enter) go by this one
	e.pressed = true
	Input.parse_input_event(e)

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _started_ms > TIMEOUT_MS:
		return _fail("timed out in step %d" % _step)
	if _wait > 0:
		_wait -= 1
		return false
	var cellar := root.get_node_or_null("Cellar")
	match _step:
		0:
			root.size = Vector2i(1280, 720)  # headless starts with 64 x 64
			var board := cellar.get_node("MapBoard")
			var player := cellar.get_node("Player") as Node3D
			if board.call("can_use"):
				return _fail("board usable from the spawn (too far)")
			player.global_position = Vector3(-1.2, 0.0, 3.2)  # 1.8 m in front of the board, looking at +z
			player.rotation.y = PI
			(player.get_node("Head") as Node3D).rotation.x = 0.0
			_wait = 3
			_step = 1
		1:
			var board := cellar.get_node("MapBoard")
			if not board.call("can_use"):
				return _fail("board not usable when facing it")
			_press(KEY_E)
			_wait = 3
			_step = 2
		2:
			var board := cellar.get_node("MapBoard")
			if not board.get("_open"):
				return _fail("E did not open the map")
			var screen: Node = board.get("_view").screen
			if screen.k < 1.0:
				return false  # still walking up to the wall
			if root.get_camera_3d() != screen.camera or cellar.get_node("Player").is_physics_processing():
				return _fail("the view did not leave the player")
			var why := _over_the_screen(board)
			if why == "":
				why = _marks_ok(board)
			if why != "":
				return _fail(why)
			if board.call("can_go", "panelBlock"):
				return _fail("can go to a not-ported place")
			if board.call("can_go", "cellar"):
				return _fail("can go to where you are")
			if not board.call("can_go", "building"):
				return _fail("cannot go to the boiler room")
			# The depot is night-only (#431), but by day you can still pick it: the map says you will wait (#816).
			if not board.call("can_go", "depot"):
				return _fail("cannot pick the depot by day")
			board.call("_show", "depot")
			var said: String = board.get("_view").caption.lines[1].text.replace("\n", " ")
			if not "Poczekasz do 21:00" in said:
				return _fail("no waiting line for the depot: %s" % said)
			preload("res://scripts/world_clock.gd").advance(root.get_node("GameState"), 180.0)
			# Exactly one depot on the map (#667): travel id "depot", scene depot6.
			var depots: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/travel_places.json"))["places"] as Array).filter(
					func(p): return String(p.get("scene") if p.get("scene") != null else "").begins_with("depot"))
			if depots.size() != 1 or String(depots[0]["id"]) != "depot" or String(depots[0]["scene"]) != "depot6":
				return _fail("want one depot (id depot, scene depot6), got %s" % str(depots))
			if not board.call("can_go", "depot"):
				return _fail("cannot go to the depot at night")
			# Click and Enter on places you cannot go to: nothing happens
			_mouse(screen.on_picture("panelBlock"), true)
			_step = 3
			_wait = 3
		3:
			var board := cellar.get_node("MapBoard")
			var view: Node = board.get("_view")
			if view.screen.focused != "panelBlock" or board.get("_busy"):
				return _fail("a click on the panel block: focused '%s', busy %s" % [view.screen.focused, board.get("_busy")])
			if not "Jeszcze niedostępne" in view.caption.lines[1].text.replace("\n", " ") or view.caption.lines[0].text != "Blok z wielkiej płyty":
				return _fail("no note for the panel block: %s %s" % [view.caption._vp.size, view.caption.lines[1].text.c_escape()])
			_press(KEY_ENTER)
			_step = 4
			_wait = 3
		4:
			var board := cellar.get_node("MapBoard")
			var screen: Node = board.get("_view").screen
			if board.get("_busy"):
				return _fail("Enter went to a not-ported place")
			# The arrows reach every place
			var seen := {}
			for start: Dictionary in screen.controls:
				for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
					seen[screen.neighbour(start["id"], dir)] = true
			if seen.size() != screen.controls.size():
				return _fail("the arrows reach only %s" % [seen.keys()])
			_press(KEY_RIGHT)
			_step = 5
			_wait = 3
		5:
			var board := cellar.get_node("MapBoard")
			if board.get("_selected") in ["", "panelBlock"]:
				return _fail("the right arrow did not move on")
			_press(KEY_ESCAPE)
			_wait = 3
			_step = 6
		6:
			var board := cellar.get_node("MapBoard")
			if board.get("_open"):
				return _fail("Esc did not close the map")
			if board.get("_view").is_open():
				return false  # walking back
			var player := cellar.get_node("Player")
			if not player.is_physics_processing() or not player.is_processing_input() or root.get_camera_3d() != player.get_node("Head/Camera3D"):
				return _fail("Esc did not give the player back")
			# A place that is a screen (the scrapyard): you are back from the map before it opens
			var all: Array = board.get("_places")
			board.set("_places", all + [{"id": "yard", "name": "Skup złomu", "scene": null, "screen": "scrapyard", "km": 0, "pin": [60, 78], "blurb": "Waga."}])
			board.call("open", true)
			board.call("_select", "yard")
			board.call("_on_go")
			var yard: Node = board.get("_scrapyard")
			if yard == null or not yard.get("is_open") or board.get("_view").is_open():
				return _fail("the scrapyard screen did not open from the map")
			yard.call("close")
			board.set("_places", all)
			board.call("open", true)
			_mouse(board.get("_view").screen.on_picture("building"), false)
			_step = 7
			_wait = 3
		7:
			var board := cellar.get_node("MapBoard")
			if board.get("_selected") != "building":
				return _fail("the mouse did not find the boiler room")
			_press(KEY_ENTER)
			_wait = 120
			_step = 8
		8:
			if root.get_node_or_null("TestBuilding") == null:
				return false  # the fade and trip card take ~1.7 s; the timeout catches a real failure
			print("MAP OK")
			quit(0)
	return false

func _mouse(p: Vector2, click: bool) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	Input.parse_input_event(m)
	if click:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = true
		b.position = p
		b.global_position = p
		Input.parse_input_event(b)

# No sheet, no buttons over the picture: only the see-through caption, which lets the mouse through.
func _over_the_screen(board: Node) -> String:
	for n in board.find_children("*", "", true, false):
		if n is BaseButton or n is Container or n is Panel or n is ColorRect:
			return "an overlay node is back: %s" % n.get_path()
		if n is Control and (n as Control).get_theme_font("font") is SystemFont:
			return "a system font is back: %s" % n.get_path()
	return ""

# One mark for every place of the data; the names keep apart and stay on the sheet.
func _marks_ok(board: Node) -> String:
	var places: Array = board.get("_places")
	var map: Node = board.get("_map")
	var ids := (map.marks as Array).map(func(m: Dictionary) -> String: return m["id"])
	if ids != places.map(func(p: Dictionary) -> String: return String(p["id"])):
		return "marks %s" % [ids]
	var sheet := Rect2(Vector2.ZERO, map.Art.SIZE * map.Art.PPM)
	for a: String in ids:
		if not sheet.encloses(map.names[a]):
			return "the name of %s leaves the sheet" % a
		for b: String in ids:
			if a != b and (map.names[a] as Rect2).intersects(map.names[b]):
				return "the names of %s and %s overlap" % [a, b]
	# The allotments drawn on the sheet lie under the pin of the place that is home, (#1049)
	var home: Array = places.filter(func(p: Dictionary) -> bool: return String(p["id"]) == "plots")
	if home.size() != 1 or map.Art.HOME != Vector2(home[0]["pin"][0], home[0]["pin"][1]):
		return "home is drawn at %s, away from its pin" % map.Art.HOME
	# Every letter of every name can be written by hand
	for m: Dictionary in map.marks:
		for ch: String in String(m["name"]).to_upper():
			if ch != " " and map.Marks.Pen.glyph(ch).is_empty():
				return "no handwritten letter for '%s'" % ch
	return ""

func _fail(reason: String) -> bool:
	print("MAP FAIL: %s" % reason)
	quit(1)
	return true
