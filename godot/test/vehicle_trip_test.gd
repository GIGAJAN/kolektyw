# The trip takes as long as the vehicle you ride needs (#1210): minutes = km / speedKmh * 60 + loading for every vehicle and place;
# the vehicle in use counts, not the best one owned; and one real trip per vehicle from the map on the wall: the map, the loading
# screen and the clock say the same number. At the map the keys 1, 2, 3 change the vehicle (minutes and kg of each stand there). Prints how much earlier each vehicle gets you there.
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
	await _choosing()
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

func _press(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _choosing() -> void:
	await physics_frame
	await _places.go("cellar", "", false)
	_gs.state["minutes"] = LATE
	_gs.state["vehicle"] = "bicycle"
	_gs.state["ownedVehicles"] = ["bicycle"]
	var board := current_scene.get_node("MapBoard")
	board.call("open", true)
	await process_frame
	var said := func() -> String: return board.get("_view").caption._said[1]
	board.call("_show", "depot")
	_check(not String(said.call()).contains("[1]"), "one vehicle, and still something to choose: " + said.call())
	_press(KEY_2)
	_check(_gs.state["vehicle"] == "bicycle", "took a vehicle he does not own")
	_gs.state["ownedVehicles"] = ["bicycle", "uaz", "lada"]
	board.call("_show", "depot")
	var kg := int(GameData.load_data("player")["PLAYER"]["bagCapacityKg"])
	for want: String in ["Dojazd: 104 min.", "[1] Rower: 104 min, %d kg, 1 miejsce  < jedziesz tym" % kg, "[2] Łada 2105: 34 min, %d kg, 3 miejsca" % (kg + 20), "[3] Furgon UAZ: 39 min, %d kg, 3 miejsca" % (kg + 50)]:
		_check(String(said.call()).contains(want), "the map lacks '%s': %s" % [want, said.call()])
	_press(KEY_3)
	_check(_gs.state["vehicle"] == "uaz" and String(said.call()).contains("Dojazd: 39 min."), "3 did not take the UAZ: " + said.call())
	_gs.state["bag"] = ["traction_motor", "traction_motor"]  # 52 kg: too much for the Łada
	_press(KEY_2)
	_check(_gs.state["vehicle"] == "lada" and String(said.call()).contains("Dojazd: 34 min."), "2 did not take the Łada: " + said.call())
	_check((_gs.state["bag"] as Array).size() == 1 and String(said.call()).contains("Nie zmieści się"), "what stays at home is not said: " + said.call())
	# a friend takes another one while you look (net_state.gd "changed")
	_gs.state["vehicle"] = "bicycle"
	root.get_node("Net").state_sync.changed.emit()
	_check(String(said.call()).contains("Dojazd: 104 min."), "the map did not follow the friend: " + said.call())
	root.get_node("Net").state_sync.left_behind.emit("Jedziecie: Rower. Nie zmieści się: medal (zostaje w domu).")
	_check(String(said.call()).contains("Jedziecie: Rower. Nie zmieści się"), "the map does not say what the friend's choice left at home: " + said.call())
	_gs.state["bag"] = ["traction_motor", "traction_motor", "medal", "medal", "medal", "medal"]  # the last in goes out first: all six
	_check(Vehicles.fit_bag(_gs).ends_with(" i 3 więcej (zostaje w domu)."), "a long list of what stays is not cut short")
	_gs.state["bag"] = []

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
