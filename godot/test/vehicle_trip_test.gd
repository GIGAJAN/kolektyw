# The trip takes as long as the vehicle you ride needs (#1210): minutes = km / speedKmh * 60 + loading for every vehicle and place;
# the vehicle in use counts, not the best one owned; and one real trip per vehicle from the map on the wall: the map, the loading
# screen and the clock say the same number. Prints how much earlier each vehicle gets you there.
#   godot --headless --path godot -s res://test/vehicle_trip_test.gd        prints "VEHICLE TRIP OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Travel := preload("res://scripts/travel.gd")
const Vehicles := preload("res://scripts/vehicle_logic.gd")
const NightGate := preload("res://scripts/night_gate.gd")
const NetRaid := preload("res://scripts/net_raid.gd")
const LATE := 23 * 60.0    # the gates are open by then: no waiting for the night in the numbers

var _bad := 0
var _gs: Node
var _places: Node

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: " + what)

func _until(cond: Callable, what: String) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > 90000:
			_check(false, "timeout: " + what)
			return false
		await process_frame
	return true

func _run() -> void:
	await process_frame
	_places = root.get_node("Places")
	_places.autostart = false
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_numbers()
	for id: String in ["bicycle", "lada", "uaz"]:
		await _trip(id)
	print("VEHICLE TRIP OK" if _bad == 0 else "VEHICLE TRIP FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

func _numbers() -> void:
	# [bicycle, lada, uaz], worked out by hand from 14 / 55 / 45 km/h and 10 minutes of loading
	var want := {"depot": [104, 34, 39], "kolkhoz": [44, 19, 21], "carpark": [66, 24, 27]}
	_gs.state["ownedVehicles"] = ["bicycle", "lada", "uaz"]
	for place: String in want:
		var info := NetRaid.place_info(place)
		for i in 3:
			_gs.state["vehicle"] = Vehicles.order()[i]
			var got := Travel.minutes_for(info, _gs)
			_check(got == want[place][i], "%s by %s: %d min, want %d" % [place, _gs.state["vehicle"], got, want[place][i]])
			var arrive := NightGate.abs_now(_gs) - float(_gs.state["minutes"]) + LATE + got
			print("%s by %s: %d min, out at 23:00 = %d game min there before dawn" % [place, _gs.state["vehicle"], got, NightGate.dawn_deadline(place, arrive) - arrive])
	_check(Travel.minutes_for(NetRaid.place_info("depot"), null) == 104, "no GameState is not the bicycle")

# From the map on the wall, as a player does it.
func _trip(id: String) -> void:
	await physics_frame  # not from inside process_frame: the HUD layers of the old place still listen to that one (hud_pixel.gd)
	await _places.go("cellar", "", false)
	_gs.state["vehicle"] = id
	_gs.state["minutes"] = LATE
	var board := current_scene.get_node("MapBoard")
	board.call("open", true)
	board.call("_show", "kolkhoz")
	var said := "%d min" % Travel.minutes_for(NetRaid.place_info("kolkhoz"), _gs)
	var on_map: String = board.get("_view").caption._said[1]
	_check(on_map.contains("Dojazd: %s." % said), "%s: the map says '%s', want %s" % [id, on_map, said])
	var screen: Node = _places.loading
	var before := NightGate.abs_now(_gs)
	board.call("_on_go")
	if not await _until(func() -> bool: return screen.up, id + ": loading screen"):
		return
	var passed := NightGate.abs_now(_gs) - before
	var title := String(screen._title.get_meta("text"))
	_check(title.ends_with("Droga: " + said), "%s: the loading screen says '%s', want %s" % [id, title, said])
	_check(absf(passed - said.to_float()) < 2.0, "%s: the clock moved %.1f min, want %s" % [id, passed, said])  # the fade itself is a few tenths
	print("%s: map and loading screen %s, clock %.1f min" % [id, said, passed])
	await _until(func() -> bool: return not _places.fading, id + ": arrival")
