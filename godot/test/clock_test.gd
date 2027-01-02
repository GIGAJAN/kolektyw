# Headless test of the world clock (world_clock.gd, autoload WorldClock, travel.gd minutes).
#   godot --headless --path godot -s res://test/clock_test.gd
# Prints "CLOCK OK" (exit 0) or "CLOCK FAIL: <reason>" (exit 1).
extends SceneTree

const Clock := preload("res://scripts/world_clock.gd")
const Market := preload("res://scripts/market_logic.gd")
const Travel := preload("res://scripts/travel.gd")

func _fail(why: String) -> void:
	print("CLOCK FAIL: ", why)
	quit(1)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
	var gs := root.get_node("GameState")
	gs.reset_state()
	await process_frame  # autoloads enter the tree after _initialize
	var wc := root.get_node_or_null("WorldClock")
	if wc == null:
		return _fail("no WorldClock autoload")
	# 1) delta * 0.75 (call the logic directly: the node also ticks on its own)
	gs.state["minutes"] = 600.0
	Clock.advance(gs, 2.0 * Clock.minutes_per_second())
	if absf(float(gs.state["minutes"]) - 601.5) > 0.001:
		return _fail("2 s should be 1.5 min, got %s" % gs.state["minutes"])
	if Clock.time_text(1122.0) != "18:42":
		return _fail("time_text " + Clock.time_text(1122.0))
	# 2) travel adds minutes
	var depot: Dictionary = {}
	for p in GameData_places():
		if str(p["scene"]) == "depot6":
			depot = p
	if depot.is_empty():
		return _fail("no depot in travel_places")
	var trip := Travel.minutes_for(depot, gs)
	gs.state["minutes"] = 100.0
	wc.add_minutes(trip)
	if absf(float(gs.state["minutes"]) - (100.0 + trip)) > 0.01:
		return _fail("trip minutes not added")
	# 3) midnight -> new day, new prices
	gs.reset_state()
	Market.ensure_prices(gs)
	var hist_before := (gs.state["priceHistory"]["copper_burnt"] as Array).size()
	gs.state["minutes"] = 1430.0
	Clock.advance(gs, 15.0)
	if int(gs.state["day"]) != 2:
		return _fail("day should be 2, got %s" % gs.state["day"])
	if absf(float(gs.state["minutes"]) - 5.0) > 0.001:
		return _fail("minutes after midnight: %s" % gs.state["minutes"])
	if (gs.state["priceHistory"]["copper_burnt"] as Array).size() != hist_before + 1:
		return _fail("price history did not grow")
	Clock.advance(gs, 3000.0)  # two more midnights
	if int(gs.state["day"]) != 4 or float(gs.state["minutes"]) >= 1440.0:
		return _fail("multi-day advance wrong: day %s min %s" % [gs.state["day"], gs.state["minutes"]])
	# 4) dates
	if Clock.date_text(1) != "wt 14.10.1997":
		return _fail("day 1 = " + Clock.date_text(1))
	if Clock.date_text(19) != "sb 1.11.1997":
		return _fail("day 19 = " + Clock.date_text(19))
	print("CLOCK OK")
	quit(0)

func GameData_places() -> Array:
	return preload("res://scripts/game_data.gd").load_data("travel_places")["places"]
