# The way to the allotment site and back (#829): picked on the cellar map by day and by night, you arrive at its spawn under the
# lean-to (#836) with the bike by the gate, the clock moves by the trip time, nothing of a raid starts; E at the bike sits you on it, on the same plots with the same bag
# (#1178: it was a door home until the plots became home), and what you dropped there is still lying on the next visit.
#   godot --headless --path godot -s res://test/plots_trip_test.gd        prints "PLOTS_TRIP OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const TravelScript := preload("res://scripts/travel.gd")
const NightGate := preload("res://scripts/night_gate.gd")
const RaidRunScript := preload("res://scripts/raid_run.gd")
const NetRaid := preload("res://scripts/net_raid.gd")

var _bad := 0
var _gs: Node
var _places: Node

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("PLOTS_TRIP FAIL: " + what)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_scene(title: String) -> bool:
	for i in 3000:
		await process_frame
		if current_scene != null and current_scene.scene_file_path.get_file().get_basename() == title and not _places.fading:
			await _frames(5)
			return true
	return false

func _press(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _abs_minutes() -> float:
	return NightGate.abs_now(_gs)

func _run() -> void:
	_gs = root.get_node("GameState")
	_places = root.get_node("Places")
	_places.set("autostart", false)
	_gs.reset_state()
	var cellar := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(cellar)
	current_scene = cellar
	await _frames(5)
	var info := NetRaid.place_info("plots")
	_check(not info.is_empty() and not NetRaid.is_raid_place("plots"), "no plots on the map, or marked as a raid")
	_check(not NightGate.has_rule("plots"), "the plots have opening hours")
	_check(TravelScript.minutes_for(info, _gs) == 15, "the trip takes %d min" % TravelScript.minutes_for(info, _gs))
	_gs.state["bag"] = ["extension_cord", "extension_cord"]
	var picked := JSON.stringify(_gs.state["picked"])
	for hour: int in [13, 23]:
		var when := "%d:00" % hour
		if hour == 23:  # home is the plots themselves: back to the cellar's map for the second trip
			await _places.go("cellar", "", false)
			await _frames(5)
		_gs.state["minutes"] = hour * 60.0
		var board := current_scene.get_node("MapBoard")
		_check(board.call("can_go", "plots"), "cannot pick the plots at " + when)
		var before := _abs_minutes()
		board.set("_selected", "plots")
		board.call("_on_go")
		if not await _wait_scene("plots"):
			_check(false, "never arrived at " + when)
			break
		_check(absf(_abs_minutes() - before - 15.0) < 2.0, "at %s the clock moved %.1f min" % [when, _abs_minutes() - before])
		var site := current_scene
		var player := site.get_node("Player") as CharacterBody3D
		var spawn := site.get_node("Spawn") as Marker3D
		var off := Vector2(player.position.x - spawn.position.x, player.position.z - spawn.position.z).length()
		_check(off < 0.1, "not at the spawn at %s: %.2f m off" % [when, off])
		_check(_places.current == "plots", "Places.current is " + str(_places.current))
		var ride := site.get_node("BikeRide") as Node3D
		var gate := Vector3(2.0, 0.05, 20.2)
		var near := ride.global_position.distance_to(gate)
		_check(near > 1.0 and near < 4.0 and site.has_node("Vehicle") and site.has_node("VehicleLook"), "no bike by the gate (%.1f m)" % near)
		_check(not site.has_node("RaidRun") and site.find_children("*", "", true, false).all(
				func(n: Node) -> bool: return n.get_script() != RaidRunScript), "a raid was started")
		_check(get_nodes_in_group("guard").is_empty() and get_nodes_in_group("cuff_stash").is_empty(), "guards were built")
		_check(_gs.state["bag"] == ["extension_cord", "extension_cord"] and JSON.stringify(_gs.state["picked"]) == picked, "the bag or 'picked' changed on arrival")
		if hour == 13:
			_gs.state["bag"].append("tin_can")
			_gs.bag_drop(2, "plots", Vector3(1.0, 0.0, 18.0))
		else:
			_check((site.get_node("Pickups") as Node).get_child_count() == 1, "what was dropped here is gone")
		# walk to the gate (put there), look at the bike and press E
		player.global_position = gate
		var head := player.get_node("Head") as Node3D
		var to := (ride.global_position + Vector3.UP * 0.6) - (player.global_position + Vector3.UP * 1.6)
		player.rotation.y = atan2(-to.x, -to.z)
		head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
		for i in 30:
			await physics_frame
		_check(player.get("aimed") == ride.get("seat"), "the bike cannot be used from the gate")
		var e := InputEventKey.new()
		e.physical_keycode = KEY_E
		e.keycode = KEY_E
		e.pressed = true
		Input.parse_input_event(e)
		for i in 60:
			await physics_frame
			if player.get("bike") == ride:
				break
		var up := e.duplicate() as InputEventKey
		up.pressed = false
		Input.parse_input_event(up)
		await _frames(5)
		_check(player.get("bike") == ride and current_scene == site and _places.current == "plots" and not _places.fading,
				"E at the bike did not sit me on it, or it left the plots, at " + when)
		_check(_gs.state["bag"] == ["extension_cord", "extension_cord"], "the bag changed getting on the bike: %s" % [_gs.state["bag"]])
		_check(JSON.stringify(_gs.state["picked"]) == picked, "'picked' changed")
		# As it stands by the gate the bike points up the path, not at the watchman's hut: W alone takes it away.
		var from := player.global_position
		_press(KEY_W, true)
		for i in 240:
			await physics_frame
		_press(KEY_W, false)
		var went := Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length()
		var walls := int((ride.get("ground") as RefCounted).get("wall_ticks"))
		_check(went >= 8.0 and walls == 0, "from the gate W for 4 s: %.2f m (at least 8), %d ticks against something, at %s" % [went, walls, when])
	print("PLOTS_TRIP %s" % ("OK" if _bad == 0 else "FAIL"))
	quit(0 if _bad == 0 else 1)
