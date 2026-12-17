# Headless test of the cellar bed (bed_station.gd): sleeping 8 h from 23:00 crosses midnight (day + 1, 07:00), a long
# sleep lowers Heat by HEAT.dailyCooldown, a nap does not, the wake note has the real time, the baked cellar has a Bed.
#   godot --headless --path godot -s res://test/bed_test.gd
# Prints "BED OK" (exit 0) or "BED FAIL: <reason>" (exit 1).
extends SceneTree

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
	print("BED FAIL: ", why)
	quit(1)
	return true

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	var bed := _place.find_child("Bed", true, false)
	if bed == null:
		return _fail("no Bed node in the cellar")
	if bed.find_child("BedModel", true, false) == null:
		return _fail("no mattress model")
	_gs.state["minutes"] = 23.0 * 60.0
	_gs.state["day"] = 1
	_gs.state["heat"] = 40.0
	var text: String = bed.apply("morning")
	if int(_gs.state["day"]) != 2:
		return _fail("day should be 2, is %s" % _gs.state["day"])
	if absf(float(_gs.state["minutes"]) - 420.0) > 1.0:
		return _fail("minutes should be 420, is %s" % _gs.state["minutes"])
	if absf(float(_gs.state["heat"]) - 25.0) > 0.01:
		return _fail("heat should be 25, is %s" % _gs.state["heat"])
	if not text.begins_with("Obudziłeś się o 07:0"):
		return _fail("wake text: " + text)
	# 3 h nap: time moves, no heat change, same day
	_gs.state["minutes"] = 600.0
	text = bed.apply("short")
	if absf(float(_gs.state["minutes"]) - 780.0) > 1.0 or int(_gs.state["day"]) != 2:
		return _fail("nap time wrong: %s day %s" % [_gs.state["minutes"], _gs.state["day"]])
	if absf(float(_gs.state["heat"]) - 25.0) > 0.01:
		return _fail("nap changed heat")
	if not text.begins_with("Obudziłeś się o 13:0"):
		return _fail("nap text: " + text)
	# "evening" at 21:00 is the next day's 20:00 (23 h): a long sleep, heat down again
	_gs.state["minutes"] = 21.0 * 60.0
	bed.apply("evening")
	if int(_gs.state["day"]) != 3 or absf(float(_gs.state["heat"]) - 10.0) > 0.01:
		return _fail("evening: day %s heat %s" % [_gs.state["day"], _gs.state["heat"]])
	print("BED OK")
	quit(0)
	return true
