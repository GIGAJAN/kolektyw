# Headless test of the wall cables of the test building (cable_run.gd, pickup_spawner.gd, data/pickups.json):
# 6 cables + 6 floor items spawn, every cable snapped to a wall and has a tear time, tearing one puts its weight in the bag,
# marks it picked, and it stays gone after the place is loaded again.
#   godot --headless --path godot -s res://test/cable_test.gd
# Prints "CABLE OK" (exit 0) or "CABLE FAIL: <reason>" (exit 1).
extends SceneTree

const Fixture := preload("res://test/fixtures/testBuilding/fixture.gd")

var _frames := 0
var _place: Node
var _gs: Node
var _stage := 0

func _initialize() -> void:
	Fixture.register()
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "testBuilding"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_load_place()

func _load_place() -> void:
	_place = (load("res://scenes/places/testBuilding.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	_frames = 0

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	if _stage == 0:
		var pickups := _place.get_node("Pickups")
		var cables := []
		for n in pickups.get_children():
			if n.get("tear_seconds") != null:
				cables.append(n)
		if pickups.get_child_count() != 12 or cables.size() != 6:
			return _fail("expected 12 pickups with 6 cables, got %d / %d" % [pickups.get_child_count(), cables.size()])
		for c in cables:
			print("cable %s %s at (%.2f, %.2f) facing (%d, %d) tear %.2f s snapped=%s" % [c.spot_id, c.item_id, c.position.x, c.position.z, c.normal.x, c.normal.z, c.tear_seconds, c.snapped])
			if not c.snapped:
				return _fail("cable %s did not snap to a wall" % c.spot_id)
			if c.tear_seconds < 1.6:
				return _fail("cable %s tear time %.2f" % [c.spot_id, c.tear_seconds])
		var cord: Node = cables[0]  # extension_cord: wall 1.6 + 0.1 * 1.5 kg
		if absf(cord.tear_seconds - 1.75) > 1e-6:
			return _fail("tear time of the cord %.3f, expected 1.75" % cord.tear_seconds)
		var it: Node = cord.get_child(cord.get_child_count() - 1)
		if not String(it.get("prompt_text")).begins_with("Zerwij: Przedłużacz") or absf(it.get("hold_seconds") - 1.75) > 1e-6:
			return _fail("prompt/hold wrong: '%s' %s" % [it.get("prompt_text"), it.get("hold_seconds")])
		var w0: float = _gs.bag_weight()
		it.emit_signal("used")
		if absf(_gs.bag_weight() - w0 - 1.5) > 1e-6:
			return _fail("bag weight %.2f -> %.2f, expected +1.5" % [w0, _gs.bag_weight()])
		if not _gs.is_picked("testBuilding", "c1"):
			return _fail("c1 not marked picked")
		# Leave and come back.
		_place.free()
		_stage = 1
		return false
	if _stage == 1:
		_load_place()
		_stage = 2
		return false
	var left := _place.get_node("Pickups")
	if left.get_child_count() != 11:
		return _fail("after reloading %d pickups, expected 11 (the torn cable must stay gone)" % left.get_child_count())
	# A cable too heavy for what is left of the bag is refused and stays.
	for c in left.get_children():
		if c.get("item_id") == "lead_sheathed_cable":
			_gs.state["bag"] = ["scrap_rod", "scrap_rod", "scrap_rod"]
			c.get_child(c.get_child_count() - 1).emit_signal("used")
			if _gs.is_picked("testBuilding", "c6") or not is_instance_valid(c):
				return _fail("a 15 kg cable went into a bag with 12 kg")
	print("CABLE OK (6 cables snapped to walls, tear -> bag weight + picked, stays gone after reload, heavy one refused)")
	quit(0)
	return true

func _fail(reason: String) -> bool:
	print("CABLE FAIL: %s" % reason)
	quit(1)
	return true
