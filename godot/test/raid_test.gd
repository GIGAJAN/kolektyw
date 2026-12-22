# Headless test of the raid timer and the way out (scripts/raid_run.gd, raid_vehicle.gd, place_door.gd, places.gd):
# timer length per place, vehicle placement (not on the spawn, not inside walls), time up loses round(share) pieces and goes home with a note,
# a clean exit keeps the whole bag and stops the timer.
#   godot --headless --path godot -s res://test/raid_test.gd
# Prints "RAID OK" (exit 0) or "RAID FAIL: <reason>" / "BŁĄD: <reason>" (exit 1).
extends SceneTree

const Fixture := preload("res://test/fixtures/testBuilding/fixture.gd")

const RaidRun := preload("res://scripts/raid_run.gd")
const TIMEOUT_MS := 90000  # only a guard against hanging; tests run four at a time (#737)

var _gs: Node
var _places: Node
var _started_ms := 0
var _done := false

func _initialize() -> void:
	Fixture.register()
	_started_ms = Time.get_ticks_msec()
	DirAccess.remove_absolute("user://save.json")
	_places = root.get_node("Places")
	_places.autostart = false
	_gs = root.get_node("GameState")
	_run()

func _process(_delta: float) -> bool:
	if not _done and Time.get_ticks_msec() - _started_ms > TIMEOUT_MS:
		_fail("timed out")
	return false

func _fail(why: String) -> void:
	_done = true
	print("RAID FAIL: ", why)
	print("BŁĄD: ", why)
	quit(1)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _load(id: String, place := "") -> Node:  # place: the travel id when it differs from the scene
	# Places.go() swaps the scene behind our back, so free whatever is current now.
	var old := current_scene
	if old != null and is_instance_valid(old) and old.is_inside_tree():
		root.remove_child(old)
		old.queue_free()
	var s := (load("res://scenes/places/%s.tscn" % id) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	_places.current = place if place != "" else id
	return s

func _fill_bag(ids: Array) -> void:
	_gs.reset_state()
	for id in ids:
		_gs.bag_add(String(id))

# True when the car/bike box (inflated by the player's radius) contains this point on the ground plane.
func _inside(body: Node3D, size: Vector3, p: Vector3, margin: float) -> bool:
	var local := body.global_transform.affine_inverse() * p
	return absf(local.x) < size.x * 0.5 + margin and absf(local.z) < size.z * 0.5 + margin

func _run() -> void:
	# 1. Length of the raid per place.
	if absf(RaidRun.duration_for("depot") - 1800.0) > 1e-6:
		return _fail("depot raid should be 1800 s, got %s" % RaidRun.duration_for("depot"))
	if absf(RaidRun.duration_for("testBuilding") - 1800.0) > 1e-6:
		return _fail("test building raid should be 1800 s, got %s" % RaidRun.duration_for("testBuilding"))
	if RaidRun.clock_text(872.1) != "14:33" or RaidRun.clock_text(59.0) != "0:59":
		return _fail("clock text: %s / %s" % [RaidRun.clock_text(872.1), RaidRun.clock_text(59.0)])
	print("OK: raid length depot 30:00, test building 30:00")

	# 2. The vehicle stands next to the door, off the spawn, and in free space.
	for id in ["depot", "testBuilding"]:
		_gs.reset_state()
		var scene := _load("depot6" if id == "depot" else id, id)
		await _frames(3)
		var run := scene.get_node_or_null("RaidRun")
		if run == null:
			return _fail("%s has no RaidRun" % id)
		if absf(run.remaining - RaidRun.duration_for(id)) > 0.5:
			return _fail("%s timer starts at %s" % [id, run.remaining])
		var body := run.get_node("Vehicle") as StaticBody3D
		var sz: Vector3 = run.VehicleScript.size(run.vehicle_kind)
		var spawn := scene.get_node("Spawn") as Node3D
		if _inside(body, sz, spawn.global_position, 0.4):
			return _fail("%s: the vehicle covers the spawn" % id)
		var door := scene.get_node("BikeDoor" if id == "depot" else "PlaceDoor01") as Node3D
		if not _inside(body, sz, door.global_position, 0.3):
			return _fail("%s: the door point is not on the vehicle" % id)
		if not run.vehicle_collider:
			print("OK: %s vehicle placed (off the spawn, on the door; the export's own box is its collider)" % id)
			continue
		var q := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = sz - Vector3(0.1, 0.1, 0.1)
		q.shape = box
		q.transform = body.global_transform.translated_local(Vector3(0, sz.y * 0.5, 0))
		q.exclude = [body.get_rid()]
		q.collision_mask = 1
		var hits: Array = scene.get_viewport().world_3d.direct_space_state.intersect_shape(q, 8)
		if not hits.is_empty():
			return _fail("%s: the vehicle box overlaps %d walls/things (first: %s)" % [id, hits.size(), str(hits[0]["collider"])])
		print("OK: %s vehicle placed (off the spawn, on the door, free space)" % id)

	# 3. Drop share: 4 pieces, half lost -> 2 lost, 2 stay (and 3 pieces -> round(1.5) = 2 lost, as JS Math.round).
	_fill_bag(["medal", "medal", "extension_cord", "telephone_cable"])
	var lost := RaidRun.lose_share(_gs, 0.5)
	if lost.size() != 2 or (_gs.state["bag"] as Array).size() != 2:
		return _fail("4 pieces: lost %d, left %d" % [lost.size(), (_gs.state["bag"] as Array).size()])
	_fill_bag(["medal", "medal", "extension_cord"])
	if RaidRun.lose_share(_gs, 0.5).size() != 2:
		return _fail("3 pieces should lose 2 (round)")
	_fill_bag([])
	if RaidRun.lose_share(_gs, 0.5).size() != 0:
		return _fail("an empty bag lost something")
	print("OK: drop share 4 -> 2 lost")

	# 4. Time up in the real scene: pieces lost, home in the cellar, note, saved.
	var scene := _load("testBuilding")
	_fill_bag(["medal", "medal", "extension_cord", "telephone_cable"])
	await _frames(2)
	var run := scene.get_node("RaidRun")
	run.set_remaining(0.05)
	await _frames(2)  # the warning fires, then time runs out
	var guard := 0
	while current_scene.name != "Cellar" and guard < 300:
		await process_frame
		guard += 1
	if current_scene.name != "Cellar":
		return _fail("time up did not take us to the cellar (scene %s)" % current_scene.name)
	if (_gs.state["bag"] as Array).size() != 2:
		return _fail("time up: bag has %d pieces, expected 2" % (_gs.state["bag"] as Array).size())
	guard = 0
	while not String(_places.last_note).begins_with("Czas") and guard < 300:  # the note comes after the fade-in
		await process_frame
		guard += 1
	var lost_note: String = _places.last_note
	if not lost_note.begins_with("Czas minął. Zgubiłeś po drodze: "):
		return _fail("time up note: '%s'" % lost_note)
	if _places.current != "cellar" or _gs.state["place"] != "cellar":
		return _fail("place after time up: %s" % _places.current)
	print("OK: time up lost 2 of 4, went home. Note: ", lost_note)
	await _frames(5)

	# 5. Clean exit: the bag stays whole, the timer stops, the note says what came home.
	scene = _load("testBuilding")
	_fill_bag(["medal", "extension_cord", "telephone_cable"])
	await _frames(2)
	run = scene.get_node("RaidRun")
	var before: float = run.remaining
	scene.get_node("PlaceDoor01").call("use")  # same as pressing E on the vehicle
	guard = 0
	while run.running and guard < 300:  # the hand pushes first (0.6 s), then the timer stops
		await process_frame
		guard += 1
	if run.running:
		return _fail("timer still running after leaving")
	if not run.last_note.begins_with("Przywiozłeś: 3 rzeczy · "):
		return _fail("clean exit note: '%s'" % run.last_note)
	var after: float = run.remaining
	var home_note: String = run.last_note
	await _frames(20)
	if absf(run.remaining - after) > 1e-9:
		return _fail("timer kept counting after leaving")
	guard = 0
	while current_scene.name != "Cellar" and guard < 400:
		await process_frame
		guard += 1
	if current_scene.name != "Cellar":
		return _fail("clean exit did not reach the cellar (scene %s, Places.current %s, fading %s, root children %s)" % [current_scene.name, _places.current, _places.fading, root.get_children()])
	if (_gs.state["bag"] as Array).size() != 3:
		return _fail("clean exit changed the bag: %d pieces" % (_gs.state["bag"] as Array).size())
	print("OK: clean exit keeps 3 pieces, timer stopped (%.1f s left). Note: %s" % [after, home_note])
	_done = true
	print("RAID OK")
	quit(0)
