# Headless test of Heat and the militia raid (heat_logic.gd, police_raid.gd, heat_meter.gd, world_clock.gd hook, radio warning).
#   godot --headless --path godot -s res://test/heat_test.gd
# Prints "HEAT OK" (exit 0) or "HEAT FAIL: <reason>" (exit 1).
extends SceneTree

const Heat := preload("res://scripts/heat_logic.gd")
const Clock := preload("res://scripts/world_clock.gd")
const News := preload("res://scripts/news_logic.gd")
const Processing := preload("res://scripts/cellar_processing.gd")

var _frames := 0
var _place: Node
var _gs: Node

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "cellar"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_place = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place

func _fail(why: String) -> bool:
	print("HEAT FAIL: ", why)
	quit(1)
	return true

func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.01

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	var s: Dictionary = _gs.state
	# smoke raises heat
	s["heat"] = 0.0
	if Processing.add_smoke(_gs, 2.0) <= 0 or float(s["heat"]) <= 0.0:
		return _fail("smoke did not raise heat")
	# radio: quiet below 50, warning at 50, scanner variant at 35 with radio level 3
	s["heat"] = 49.0
	if not News.extra_items(_gs).is_empty():
		return _fail("bulletin at heat 49")
	s["heat"] = 50.0
	var warn: Array = News.extra_items(_gs)
	if warn.size() != 1 or not String(warn[0]["headline"]).contains("Milicja kręci"):
		return _fail("no warning at heat 50")
	if not (News.todays_bulletin(_gs) as Array).has(warn[0]):
		return _fail("warning missing from the bulletin")
	s["heat"] = 40.0
	s["upgrades"]["radio"] = 3
	var scan: Array = News.extra_items(_gs)
	if scan.size() != 1 or not String(scan[0]["headline"]).contains("Skaner"):
		return _fail("no scanner item at heat 40 with radio 3")
	s["upgrades"]["radio"] = 1
	# midnight cools by 15 and does not arm below raidHeat
	s["heat"] = 60.0
	s["minutes"] = 1430.0
	Clock.advance(_gs, 20.0)
	if not _near(float(s["heat"]), 45.0) or bool(s["policeDue"]):
		return _fail("midnight: heat %s due %s" % [s["heat"], s["policeDue"]])
	# still hot after cooling arms the flag
	s["heat"] = 95.0
	s["minutes"] = 1430.0
	Clock.advance(_gs, 20.0)
	if not _near(float(s["heat"]), 80.0) or not Heat.raid_due(_gs):
		return _fail("hot midnight did not arm: heat %s" % s["heat"])
	# share: 25% at 75, 60% at 100, cabinets x0.6
	s["heat"] = 75.0
	if not _near(Heat.confiscation_share(_gs), 0.25):
		return _fail("share at 75 is %s" % Heat.confiscation_share(_gs))
	s["heat"] = 100.0
	if not _near(Heat.confiscation_share(_gs), 0.6):
		return _fail("share at 100 is %s" % Heat.confiscation_share(_gs))
	s["upgrades"]["storage"] = 3
	if not _near(Heat.confiscation_share(_gs), 0.36):
		return _fail("share with cabinets is %s" % Heat.confiscation_share(_gs))
	s["upgrades"]["storage"] = 1
	# the scene: knocks, burst, officers, then the panel with what was taken
	s["heat"] = 75.0
	s["inventory"] = [{"item": "extension_cord", "count": 8}]
	s["metals"] = {"copper_burnt": 4.0, "gold": 0.5}
	s["policeDue"] = true
	var raid := _place.find_child("PoliceRaid", true, false)
	if raid == null or _place.find_child("HeatMeter", true, false) == null:
		return _fail("no PoliceRaid / HeatMeter node in the baked cellar")
	raid.begin()
	if not paused or not raid.running:
		return _fail("scene did not freeze the game")
	for i in 400:
		raid.tick(0.05)
	if raid.phase != 2:
		return _fail("scene did not reach the panel (phase %s)" % raid.phase)
	if int(raid.report["items"][0]["count"]) != 2:
		return _fail("expected 2 of 8 cords taken: %s" % raid.report)
	if not _near(float(s["metals"]["copper_burnt"]), 3.0) or not _near(float(s["metals"]["gold"]), 0.4):
		return _fail("metals after raid: %s" % s["metals"])
	if not _near(float(s["heat"]), 20.0) or bool(s["policeDue"]):
		return _fail("after raid heat %s due %s" % [s["heat"], s["policeDue"]])
	raid.close()
	if paused or raid.running:
		return _fail("scene did not release the game")
	# cabinets keep gold (and the report says so)
	s["upgrades"]["storage"] = 3
	s["heat"] = 75.0
	s["metals"] = {"gold": 1.0}
	var r: Dictionary = Heat.carry_out_raid(_gs)
	if not _near(float(s["metals"]["gold"]), 1.0) or not bool(r["safeMetals"]):
		return _fail("cabinets did not keep gold")
	# an old save without policeDue still loads
	s.erase("policeDue")
	if Heat.raid_due(_gs):
		return _fail("missing key should mean no raid")
	print("HEAT OK")
	quit(0)
	return true
