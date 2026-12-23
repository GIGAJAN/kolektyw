# The allotments are home (#836): a new game and an old save (home was the cellar, or a save made in its yard) wake under
# the lean-to with everything they had; from each raid place you come back there with the bag; all you did from home is
# there; the militia come to the allotments and never to the cellar; in a room the vote is chalked in the guardhouse, a yes
# starts it and after the raid home is the allotments for both.
#   godot --headless --path godot -s res://test/home_plots_test.gd --fixed-fps 60     prints "HOME PLOTS OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const PlacesScript := preload("res://scripts/places.gd")
const Shelter := preload("res://scripts/plots/plots_shelter.gd")
const TravelScript := preload("res://scripts/travel.gd")
const NetRaid := preload("res://scripts/net_raid.gd")
const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")

const FIXTURE := "res://test/fixtures/save_home_cellar_v1.json"  # written by the game as it was before #836
# What the old save holds and the new game must still hold, byte for byte once read.
const KEPT := ["money", "day", "minutes", "heat", "worldSeed", "bag", "metals", "upgrades", "tools", "vehicle", "ownedVehicles", "elevator", "sheds"]

var _fails: Array[String] = []
var _gs: Node
var _places: Node

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)
		print("HOME PLOTS FAIL: " + why)

func _until(cond: Callable, ms := 90000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

func _wait_place(title: String) -> bool:
	return await _until(func() -> bool: return current_scene != null and not _places.fading \
			and current_scene.scene_file_path.get_file().get_basename() == title)

# Under the lean-to, beside the bed, on the floor, its roof over your head.
func _under_the_lean_to(when: String) -> void:
	await _frames(20)
	var player := current_scene.get_node("Player") as CharacterBody3D
	var cfg := GameData.load_data("plots/shelter")
	var local := Shelter.place(cfg).affine_inverse() * player.global_position
	var bed := Vector3(cfg["bed"]["at"][0], 0, cfg["bed"]["at"][2])
	_check(absf(local.x) < float(cfg["size"][0]) * 0.5 and absf(local.z) < float(cfg["size"][1]) * 0.5 and local.distance_to(bed) < 1.6,
			"%s: not under the lean-to by the bed (%s in its frame)" % [when, local])
	_check(player.is_on_floor() and absf(player.global_position.y) < 0.2, "%s: not standing (y %.2f)" % [when, player.global_position.y])
	var from := player.global_position + Vector3.UP * 1.0
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 3.0, 0xFFFFFFFF, [player.get_rid()]))
	_check(not hit.is_empty() and String((hit["collider"] as Node).name) == "Roof", "%s: no roof overhead" % when)

func _run() -> void:
	await process_frame
	_gs = root.get_node("GameState")
	_places = root.get_node("Places")
	_places.autostart = false
	root.get_node("WorldClock").set_process(false)
	_check(PlacesScript.home_id == "plots", "home is " + PlacesScript.home_id)
	_check(ProjectSettings.get_setting("application/run/main_scene") == PlacesScript.PLACES["plots"]["scene"], "the game does not start on the plots")
	_check(not PlacesScript.PLACES.has("yard") and not ResourceLoader.exists("res://scenes/places/courtyard.tscn"), "the courtyard is still there")
	for p: Dictionary in GameData.load_data("travel_places")["places"]:
		_check(not p["scene"] in ["cellar", "courtyard"], "the map still leads to the %s" % p["scene"])

	# 1. A new game, from the title's own call.
	root.get_node("Menu").call("_start_new")
	_check(await _wait_place("plots"), "a new game does not load the plots")
	_check(_gs.state["place"] == "plots", "a new game saves " + str(_gs.state["place"]))
	await _under_the_lean_to("new game")

	await _old_saves()
	await _home_has_it_all()
	await _raids()
	await _militia()
	await _room()

	DirAccess.remove_absolute("user://save.json")
	if _fails.is_empty():
		print("HOME PLOTS OK")
	quit(0 if _fails.is_empty() else 1)

func _write_save(data: Dictionary) -> void:
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()

func _old_saves() -> void:
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	_check(int(old["version"]) == 1 and old["place"] == "cellar", "the fixture is not an old save")
	for where: String in ["cellar", "yard"]:
		var data := old.duplicate(true)
		data["place"] = where
		_write_save(data)
		_gs.reset_state()
		_places.call("_start")  # as at launch: read the save, build its place
		_places.autostart = true
		await _frames(2)
		_places.autostart = false
		_check(await _wait_place("plots"), "a save from the %s does not load the plots" % where)
		var when := "old save (%s)" % where
		await _under_the_lean_to(when)
		for key: String in KEPT:
			var got: Variant = _gs.state[key]
			var want: Variant = data[key]
			if key == "minutes":  # the clock runs again once the place is up
				_check(float(got) >= float(want) and float(got) - float(want) < 3.0, "%s: the clock says %s, was %s" % [when, got, want])
				continue
			_check(JSON.stringify(JSON.parse_string(JSON.stringify(got))) == JSON.stringify(want), "%s: %s is %s, was %s" % [when, key, got, want])
		# the stash, and on top of it what lay on the floor of the old home and its yard
		for one: Array in [["sausage", 2], ["medal", 3], ["extension_cord", 4]]:
			_check(_gs.count_item(one[0]) == one[1], "%s: %d x %s in the stash, not %d" % [when, _gs.count_item(one[0]), one[0], one[1]])
		_check((_gs.state["dropped"] as Dictionary).keys() == ["depot"], "%s: things lie in %s" % [when, (_gs.state["dropped"] as Dictionary).keys()])
		_check(_gs.state["place"] == "plots", "%s: place %s" % [when, _gs.state["place"]])
		_check(int(current_scene.get_node("ElevatorSite").get("stage")) == 3, "%s: the tower is not at stage 3" % when)
		_check(current_scene.has_node("Build/Electronics/BenchPlace/ElectronicsBench"), "%s: the shed you paid for does not stand" % when)
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
		_check(int(saved["version"]) == 2 and saved["place"] == "plots", "%s: not written back as version 2 on the plots" % when)
	# A second load moves nothing again.
	_gs.reset_state()
	_check(_gs.load_game() and _gs.count_item("medal") == 3, "the floor went to the stash twice")

func _home_has_it_all() -> void:
	_gs.state["elevator"]["stage"] = 6
	await _places.go_home()
	await _frames(20)
	for path: String in ["Bed", "Stash", "Radio", "Phone", "MapBoard", "ChalkBoard", "Stove", "StripBench", "BikeDoor", "PoliceRaid",
			"ElevatorSite/ElevatorPanel", "ElevatorSite/Lever", "Build/Electronics/BenchPlace/ElectronicsBench"]:
		_check(current_scene.has_node(path), "nothing at home called " + path)
	_gs.state["sheds"] = {}
	await _places.go_home()
	await _frames(5)
	_check(current_scene.has_node("Build/Electronics/Offer") and current_scene.find_children("ElectronicsBench", "", true, false).is_empty(),
			"without the shed there is its price and no bench")

func _raids() -> void:
	for id: String in ["depot", "kolkhoz", "carpark"]:
		var info := NetRaid.place_info(id)
		var scene_name := String(info["scene"])
		await _places.go_home()
		_gs.state["minutes"] = 23.0 * 60.0
		_gs.state["vehicle"] = "moped"
		_gs.state["bag"] = []
		TravelScript.go(current_scene, info, 0.01, 0.01)
		if not await _wait_place(scene_name):
			_check(false, "never got to " + id)
			continue
		await _frames(10)
		var run := current_scene.get_node_or_null("RaidRun")
		_check(run != null, "no raid at " + id)
		_gs.state["bag"] = ["extension_cord", "medal"]
		if run != null:
			run.call("leave_clean")
		await _places.go_home()
		_check(await _wait_place("plots"), "from %s you do not come home" % id)
		_check(_gs.state["bag"] == ["extension_cord", "medal"], "from %s the bag is %s" % [id, _gs.state["bag"]])
		_check(_gs.state["place"] == "plots", "from %s the save says %s" % [id, _gs.state["place"]])
		await _under_the_lean_to("home from " + id)

func _militia() -> void:
	# Not in the cellar, although it is still a scene with its own raid.
	await _places.go("cellar", "", false)
	_gs.state["place"] = PlacesScript.home_id
	_gs.state["heat"] = 90
	_gs.state["policeDue"] = true
	await _frames(10)
	_check(not current_scene.get_node("PoliceRaid").get("running"), "the militia come to the cellar")
	_gs.state["policeDue"] = false
	await _places.go_home()
	_gs.state["heat"] = 90
	_gs.state["policeDue"] = true
	await _frames(10)
	var raid := current_scene.get_node("PoliceRaid")
	_check(raid.get("running"), "a due raid does not start at home")
	for i in 400:
		raid.call("tick", 0.05)
	_check(not raid.get("running") and not _gs.state["policeDue"], "the raid does not end")
	_check(raid.get("protocol").visible, "no protocol left behind")
	paused = false

func _room() -> void:
	_gs.reset_state()
	var h: Node = root.get_node("Net")
	h.skip_upnp = true
	h.get_node("NetView").send_local = false
	h.state_sync.autosave = false
	h.state_sync.clock_every = 1000.0
	var guest_state: Node = GameStateScript.new()
	var side := Node.new()
	side.name = "G"
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/G"))
	var g: Node = NetScript.new()
	g.name = "Net"
	g.skip_upnp = true
	side.add_child(g)
	g.get_node("NetView").send_local = false
	g.state_sync.bind(guest_state)
	h.state_sync.bind(_gs)  # the new Net grabbed the real GameState: hand it back
	g.state_sync.bind(guest_state)
	var port := int(GameData.load_data("net")["NET"]["port"]) + 41
	_check(h.host("Janek", port) == OK, "host() failed")
	g.join("127.0.0.1:%d" % port, "Ola")
	_check(await _until(func() -> bool: return h.players.size() == 2 and guest_state.net_guest, 8000), "the room did not fill")
	_check(guest_state.state["place"] == "plots", "the guest joins into the " + str(guest_state.state["place"]))
	var trips := {"host": [], "guest": []}
	var homes := {"host": 0, "guest": 0}
	for one: Array in [["host", h], ["guest", g]]:
		var who: String = one[0]
		one[1].raid.trip_fn = func(p: Dictionary) -> void: trips[who].append(p["id"])
		one[1].raid.home_fn = func() -> void: homes[who] += 1
	await _places.go_home()
	await _frames(10)
	var mine := current_scene
	# the guest's own copy of home, hearing the guest's Net
	var view := SubViewport.new()
	view.own_world_3d = true
	root.add_child(view)
	var theirs: Node = (load("res://scenes/places/plots.tscn") as PackedScene).instantiate()
	view.add_child(theirs)
	await _frames(10)
	var board := mine.get_node("ChalkBoard")
	var other := theirs.get_node("ChalkBoard")
	h.raid.vote_changed.disconnect(other.get("_look"))
	other.call("watch", g.raid)
	_gs.state["minutes"] = 23.0 * 60.0
	var map := mine.get_node("MapBoard")
	map.set("_selected", "depot")
	map.call("_on_go")  # the host picks the depot on the guardhouse map
	_check(await _until(func() -> bool: return board.written != "" and other.written != "", 8000), "the vote is not chalked at home: '%s' / '%s'" % [board.written, other.written])
	_check(board.written.contains(NetRaid.place_name("depot")) and other.written.contains(NetRaid.place_name("depot")), "wrong words: " + board.written)
	_check(trips["host"].is_empty(), "they went before the guest answered")
	g.raid.answer(true)
	_check(await _until(func() -> bool: return trips["host"] == ["depot"] and trips["guest"] == ["depot"], 8000), "after a yes: %s" % trips)
	g.raid.finish("clean", 60.0)
	_check(await _until(func() -> bool: return h.raid.raid_states.values().has("clean"), 8000), "the host never heard the guest is out")
	_check(not h.raid.finish("clean", 50.0), "the last one out is made to wait")
	_check(await _until(func() -> bool: return homes["guest"] == 1, 8000), "the waiting guest is not sent home")
	h.raid.call("_default_home")  # what "home" does for each of them
	_check(await _wait_place("plots"), "after the raid the room is not on the plots")
	h.leave()
	g.leave()
