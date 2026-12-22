# Headless test of night-only places (#431): map gate, dawn deadline, daylight, dawn cut-off in a raid.
#   godot --headless --path godot -s res://test/night_test.gd
# Prints "NIGHT OK" (exit 0) or "NIGHT FAIL: <reason>" (exit 1).
extends SceneTree

const Gate := preload("res://scripts/night_gate.gd")
const WorldClock := preload("res://scripts/world_clock.gd")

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

# Waiting for dusk (#816): how long, what the map says, and what the clock does.
func _wait_cases() -> String:
	var trip := 40.0
	var from := float(Gate.rule_for("depot")["from"])
	# [leave at, minutes of day on arrival, days later, line]
	for c: Array in [[720.0, from, 0, "Poczekasz do 21:00."], [300.0, from, 0, "Poczekasz do 21:00."], [230.0, from, 0, "Poczekasz do 21:00."], [1320.0, 1360.0, 0, ""]]:
		_gs.reset_state()
		_at(c[0])
		var heat := 37
		_gs.state["heat"] = heat
		var before: Dictionary = _gs.state.duplicate(true)
		if Gate.trip_block("depot", _gs, trip) != "":
			return "depot refused at %s although waiting is allowed" % c[0]
		var line := Gate.wait_text("depot", _gs, trip)
		if line != c[3]:
			return "at %s the line is '%s', want '%s'" % [c[0], line, c[3]]
		var wait := Gate.wait_minutes("depot", Gate.abs_now(_gs), trip)
		WorldClock.advance(_gs, wait + trip)
		var got := float(_gs.state["minutes"])
		if absf(got - float(c[1])) > 0.01 or int(_gs.state["day"]) != 1 + int(c[2]) or WorldClock.time_text(got) != WorldClock.time_text(c[1]):
			return "from %s: arrived day %s %s" % [c[0], _gs.state["day"], got]
		if _gs.state["heat"] != heat or _gs.state.get("hp") != before.get("hp"):
			return "waiting changed Heat or HP"
		var dawn := Gate.dawn_deadline("depot", Gate.abs_now(_gs))
		var want := 1440.0 * (int(_gs.state["day"]) + 1) + Gate.sun_times(int(_gs.state["day"]) + 1).x - 20.0
		if absf(dawn - want) > 0.001:
			return "deadline after %s is %s, want the coming dawn %s" % [c[0], dawn, want]
		print("OK: leave %s, wait %.0f min, arrive day %d %s, dawn in %.0f min, '%s'" % [WorldClock.time_text(c[0]), wait, _gs.state["day"], WorldClock.time_text(got), dawn - Gate.abs_now(_gs), line])
	# A trip long enough to push the wait over midnight: one new day, new prices once.
	_gs.reset_state()
	_at(1380.0)
	var long_line := Gate.wait_text("depot", _gs, 360.0)
	if long_line != "Poczekasz do jutra, 21:00.":
		return "over midnight the line is '%s'" % long_line
	WorldClock.advance(_gs, Gate.wait_minutes("depot", Gate.abs_now(_gs), 360.0) + 360.0)
	if int(_gs.state["day"]) != 2 or absf(float(_gs.state["minutes"]) - from) > 0.01:
		return "over midnight: day %s %s" % [_gs.state["day"], _gs.state["minutes"]]
	print("OK: over midnight, day 2 %s (one new day)" % WorldClock.time_text(_gs.state["minutes"]))
	return ""

func _run() -> void:
	var rule := Gate.rule_for("depot")
	if not bool(rule.get("waitAllowed", false)):
		return _fail("raid.json: the depot should allow waiting")
	var why := _wait_cases()
	if why != "":
		return _fail(why)
	rule["waitAllowed"] = false  # the cached rule: from here on the old refusal, as for a place without the switch
	_at(720.0)
	if Gate.wait_minutes("depot", Gate.abs_now(_gs), 40.0) != 0.0 or Gate.wait_text("depot", _gs, 40.0) != "":
		return _fail("no waiting without waitAllowed")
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
	if Gate.trip_block("building", _gs, 30.0) != "" or Gate.trip_block("testBuilding", _gs, 30.0) != "":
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
	var s := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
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
