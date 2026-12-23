# Headless test of the cellar bed (bed_station.gd): sleeping 8 h from 23:00 crosses midnight (day + 1, 07:00), a long
# sleep lowers Heat by HEAT.dailyCooldown, a nap does not, the wake note has the real time, the baked cellar has a Bed.
# Health (#764): a nap mends nothing, a long sleep gives SLEEP.longHeals (more hurt zone first), a full night all of it,
# the note says it in one line (nothing when nothing was hurt), and the save keeps it.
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

# After a night the watch in the pause must say the save's date (#952).
func _date_on_pause_watch() -> String:
	var watch: Node = load("res://scripts/pause_watch.gd").new()
	watch.setup([{"id": "resume", "text": "Wznów"}])
	root.add_child(watch)
	var shown: String = watch.words.date.text
	watch.free()
	var saved: String = load("res://scripts/world_clock.gd").date_text(int(_gs.state["day"]))
	print("date under the watch after a night: %s (save: day %d)" % [shown, int(_gs.state["day"])])
	return "" if shown == saved and shown == "śr 15.10.1997" else "the watch says '%s', the save %s" % [shown, saved]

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
	var wrong := _date_on_pause_watch()
	if wrong != "":
		return _fail(wrong)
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
	var why := _health(bed)
	if why != "":
		return _fail(why)
	print("BED OK")
	quit(0)
	return true

# Legs / arms HP set, then one sleep from `hour`: returns the wake note.
func _sleep(bed: Node, hour: float, key: String, legs: float, arms: float) -> String:
	_gs.state["minutes"] = hour * 60.0
	_gs.state["health"] = {"legs": legs, "arms": arms}
	var text: String = bed.apply(key)
	print("%s at %02d:00: legs %d -> %d, arms %d -> %d | %s" % [key, hour, legs, _hp("legs"), arms, _hp("arms"), text.replace("\n", " / ")])
	return text

func _hp(zone: String) -> float:
	return float(_place.get_node("Player/Health").hp(zone))

func _health(bed: Node) -> String:
	var text := _sleep(bed, 10, "short", 20, 10)
	if _hp("legs") != 20.0 or _hp("arms") != 10.0 or text.contains("\n"):
		return "a nap must not heal"
	text = _sleep(bed, 2, "morning", 20, 10)  # 5 h: not a long sleep
	if _hp("legs") != 20.0 or _hp("arms") != 10.0 or text.contains("\n"):
		return "5 h must not heal"
	text = _sleep(bed, 1, "morning", 20, 10)  # 6 h: long, 50 HP, arms (more hurt) first
	if _hp("arms") != 40.0 or _hp("legs") != 40.0 or not text.ends_with("\nNoga i ręce bolą mniej."):
		return "6 h sleep"
	_gs.state["health"] = {}
	_gs.load_game()
	if _hp("arms") != 40.0 or _hp("legs") != 40.0:
		return "health not kept by the save: legs %s arms %s" % [_hp("legs"), _hp("arms")]
	text = _sleep(bed, 23, "morning", 20, 10)  # full night
	if _hp("legs") != 60.0 or _hp("arms") != 40.0 or not text.ends_with("\nNoga i ręce znów jak nowe."):
		return "full night"
	if not _sleep(bed, 23, "morning", 30, 40).ends_with("\nNoga znów jak nowa."):
		return "one-zone note"
	if _sleep(bed, 23, "morning", 60, 40).contains("\n"):
		return "full HP must add no line"
	return ""
