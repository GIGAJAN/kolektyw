# Headless test for #703: a raid reached the way the cellar map does it (travel.gd), then a piece thrown out of the bag:
# it must be saved as lying in that raid place, not in the cellar, and lie there once.
#   godot --headless --path godot -s res://test/bag_travel_test.gd
# Prints "BAG_TRAVEL OK" (exit 0) or "BAG_TRAVEL FAIL: <reason>" (exit 1).
extends SceneTree

const Fixture := preload("res://test/fixtures/testBuilding/fixture.gd")

const TravelScript := preload("res://scripts/travel.gd")
const PickupItem := preload("res://scripts/pickup_item.gd")
const GameData := preload("res://scripts/game_data.gd")

func _initialize() -> void:
	Fixture.register()
	_run.call_deferred()

func _run() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node("Places")
	places.autostart = false
	var gs := root.get_node("GameState")
	gs.reset_state()
	var cellar := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(cellar)
	current_scene = cellar
	await _frames(3)

	# travel pin id -> the place id the floor items use (depot6's scene name differs from its id)
	for trip in [["building", "testBuilding"], ["depot", "depot"]]:
		var pin: String = trip[0]
		var want: String = trip[1]
		if not await _trip(pin):
			return _fail("trip to %s did not arrive" % pin)
		if not gs.bag_add("medal"):
			return _fail("medal did not fit")
		var win := current_scene.get_node("Player/BagWindow")
		win.selected = (gs.state["bag"] as Array).size() - 1
		if not win.drop_selected():
			return _fail("drop failed in %s" % want)
		var drops: Dictionary = gs.state["dropped"]
		if drops.get("cellar", []).size() != 0 or drops.get(want, []).size() != 1:
			return _fail("drop on the %s trip saved as %s (Places.current = %s)" % [pin, drops.keys(), places.current])
		var uid := String(drops[want][0]["uid"])
		if _copies(uid) != 1:
			return _fail("%d copies of the dropped medal on the floor in %s" % [_copies(uid), want])
		# Home and back again: still saved once and lying there once (depot6 has two floor-item lists).
		await places.go("cellar", "", false)
		await _frames(5)
		if not await _trip(pin):
			return _fail("second trip to %s did not arrive" % pin)
		if (gs.state["dropped"] as Dictionary).get(want, []).size() != 1 or _copies(uid) != 1:
			return _fail("after returning to %s: saved %d, on the floor %d" % [want, gs.state["dropped"][want].size(), _copies(uid)])
		print("OK: %s trip: medal saved in '%s', one copy on the floor, still one after returning" % [pin, want])
		gs.reset_state()

	DirAccess.remove_absolute("user://save.json")
	print("BAG_TRAVEL OK")
	quit(0)

# Travel the way the cellar map does; true once the pin's scene is up.
func _trip(pin: String) -> bool:
	var info := {}
	for p in GameData.load_data("travel_places")["places"]:
		if String(p["id"]) == pin:
			info = p
	var from := current_scene
	TravelScript.go(from, info, 0.01, 0.01)
	for i in 3000:
		await process_frame
		if current_scene != null and current_scene != from:
			break
	await _frames(5)
	return current_scene != null and current_scene.scene_file_path.get_file().get_basename() == String(info["scene"])

func _copies(uid: String) -> int:
	var n := 0
	for c in current_scene.find_children("*", "Node3D", true, false):
		if c.get_script() == PickupItem and c.spot_id == uid:
			n += 1
	return n

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _fail(reason: String) -> void:
	print("BAG_TRAVEL FAIL: " + reason)
	quit(1)
