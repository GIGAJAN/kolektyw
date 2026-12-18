# Headless test of night-only places (#431): map gate, dawn deadline, daylight, dawn cut-off in a raid.
#   godot --headless --path godot -s res://test/night_test.gd
# Prints "NIGHT OK" (exit 0) or "NIGHT FAIL: <reason>" (exit 1).
extends SceneTree

const Gate := preload("res://scripts/night_gate.gd")

var _gs: Node
var _places: Node

func _fail(why: String) -> void:
	print("NIGHT FAIL: ", why)
	quit(1)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_places = root.get_node("Places")
	_places.autostart = false
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_run()

func _at(minutes: float) -> void:
	_gs.state["day"] = 1
	_gs.state["minutes"] = minutes

func _run() -> void:
	# 1) the gate: depot closed by day, open at 23:00, other places never blocked
	for id in ["depot"]:
		for m in [720.0, 1080.0]:
			_at(m)
			if Gate.trip_block(id, _gs, 30.0) == "":
				return _fail("%s should be closed at %s" % [id, m])
		_at(1380.0)
		var open_why := Gate.trip_block(id, _gs, 30.0)
		if open_why != "":
			return _fail("%s should be open at 23:00: %s" % [id, open_why])
	_at(1240.0)  # 20:40 + 30 min trip = arrive 21:10: allowed (judged at arrival)
	if Gate.trip_block("depot", _gs, 30.0) != "":
		return _fail("leaving 20:40 with a 30 min trip should be allowed")
	_at(720.0)
	# depot6 is open at any hour (no night rule), so its raid has no dawn deadline either
	if Gate.trip_block("building", _gs, 30.0) != "" or Gate.trip_block("testBuilding", _gs, 30.0) != "" \
			or Gate.trip_block("depot6", _gs, 30.0) != "":
		return _fail("non night-only place blocked")
	print("OK: gate closed 12:00/18:00, open 23:00, arrival-time check, other places free")
	# 2) the dawn deadline of a 23:00 start is next day's sunrise - 20
	var start := 1.0 * 1440.0 + 1380.0
	var dl := Gate.dawn_deadline("depot", start)
	var want := 2.0 * 1440.0 + Gate.sun_times(2).x - 20.0
	if absf(dl - want) > 0.001:
		return _fail("deadline %s, want %s" % [dl, want])
	if Gate.dawn_deadline("building", start) != -1.0:
		return _fail("no rule should give -1")
	print("OK: dawn deadline %s" % dl)
	# 3) daylight
	if Gate.daylight(1, 0.0) != 0.0 or Gate.daylight(1, 720.0) != 1.0:
		return _fail("daylight midnight %s noon %s" % [Gate.daylight(1, 0.0), Gate.daylight(1, 720.0)])
	print("OK: daylight 0 at midnight, 1 at noon")
	# 4) a raid at night force-ends at dawn and drops half the bag
	_gs.reset_state()
	_at(1380.0)
	for id in ["medal", "medal", "extension_cord", "telephone_cable"]:
		_gs.bag_add(id)
	var s := (load("res://scenes/places/depot.tscn") as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	_places.current = "depot"
	await process_frame
	await process_frame
	var run := s.get_node("RaidRun")
	if run.dawn_deadline < 0.0:
		return _fail("depot raid has no dawn deadline")
	_gs.state["day"] = int(run.dawn_deadline / 1440.0)
	_gs.state["minutes"] = fposmod(run.dawn_deadline, 1440.0) + 1.0
	var guard := 0
	while current_scene.name != "Cellar" and guard < 300:
		await process_frame
		guard += 1
	if current_scene.name != "Cellar":
		return _fail("dawn did not send us home (scene %s)" % current_scene.name)
	if (_gs.state["bag"] as Array).size() != 2:
		return _fail("bag has %d pieces after dawn, expected 2" % (_gs.state["bag"] as Array).size())
	guard = 0
	while not String(_places.last_note).begins_with("Świt") and guard < 300:
		await process_frame
		guard += 1
	if not String(_places.last_note).begins_with("Świt"):
		return _fail("no dawn note: %s" % _places.last_note)
	print("NIGHT OK")
	quit(0)
