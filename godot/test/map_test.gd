# Headless test of the cellar wall map: look at the board, press E, pick a pin, "Jedz" loads the boiler room (testBuilding).
#   godot --headless --path godot -s res://test/map_test.gd
# Prints "MAP OK" (exit 0) or "MAP FAIL: <reason>" (exit 1).
extends SceneTree

const TIMEOUT_MS := 15000
var _step := 0
var _wait := 0
var _started_ms := 0

func _initialize() -> void:
	_started_ms = Time.get_ticks_msec()
	var cellar := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(cellar)
	current_scene = cellar

func _press(key: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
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
			board.call("_select", "kolkhoz")
			if not (board.get("_go") as Button).disabled:
				return _fail("Jedz enabled for a not-ported place")
			board.call("_select", "building")
			if (board.get("_go") as Button).disabled:
				return _fail("Jedz disabled for the boiler room")
			# The depot is night-only (#431): move the clock to 21:00 so the trip lands at night.
			preload("res://scripts/world_clock.gd").advance(root.get_node("GameState"), 180.0)
			# Exactly one depot on the map (#667): travel id "depot", scene depot6.
			var depots: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/travel_places.json"))["places"] as Array).filter(
					func(p): return String(p.get("scene") if p.get("scene") != null else "").begins_with("depot"))
			if depots.size() != 1 or String(depots[0]["id"]) != "depot" or String(depots[0]["scene"]) != "depot6":
				return _fail("want one depot (id depot, scene depot6), got %s" % str(depots))
			board.call("_select", "depot")
			if (board.get("_go") as Button).disabled:
				return _fail("Jedz disabled for the depot")
			_press(KEY_ESCAPE)
			_wait = 3
			_step = 3
		3:
			var board := cellar.get_node("MapBoard")
			if board.get("_open"):
				return _fail("Esc did not close the map")
			board.call("open")
			board.call("_select", "building")
			(board.get("_go") as Button).pressed.emit()
			_wait = 120
			_step = 4
		4:
			if root.get_node_or_null("TestBuilding") == null:
				return false  # the fade and trip card take ~1.7 s; the timeout catches a real failure
			print("MAP OK")
			quit(0)
	return false

func _fail(reason: String) -> bool:
	print("MAP FAIL: %s" % reason)
	quit(1)
	return true
