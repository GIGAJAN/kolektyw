# Headless test of the raid bag (save_state.gd bag_*, pickup_item.gd, pickup_spawner.gd, bag_hud.gd):
# picking raises the weight by weightKg, an item over 20 kg is refused, save+load keeps the bag and the picked list.
#   godot --headless --path godot -s res://test/bag_test.gd
# Prints "BAG OK" (exit 0) or "BAG FAIL: <reason>" (exit 1).
extends SceneTree

var _frames := 0
var _place: Node
var _gs: Node

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "testBuilding"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_place = (load("res://scenes/places/testBuilding.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	var pickups := _place.get_node_or_null("Pickups")
	if pickups == null or pickups.get_child_count() != 3:
		return _fail("expected 3 items on the floor, got %s" % (pickups.get_child_count() if pickups else "no Pickups node"))
	var cord := pickups.get_child(0)
	var it: Node = cord.get_child(cord.get_child_count() - 1)
	if not String(it.get("prompt_text")).begins_with("Podnieś: Przedłużacz"):
		return _fail("prompt wrong: '%s'" % it.get("prompt_text"))
	it.emit_signal("used")  # same as pressing E on it
	if absf(_gs.bag_weight() - 1.5) > 1e-6:
		return _fail("bag weight %.2f after the cord, expected 1.5" % _gs.bag_weight())
	if not cord.is_queued_for_deletion():
		return _fail("picked item still lies on the floor")
	if not _gs.is_picked("testBuilding", "it1"):
		return _fail("pick not recorded")
	# Overweight: 1.5 + 12 * 1.5 = 19.5 fits, one more cord (21.0) must be refused, bag unchanged.
	for i in 12:
		if not _gs.bag_add("extension_cord"):
			return _fail("cord %d should fit" % i)
	var before: float = _gs.bag_weight()
	if _gs.bag_add("extension_cord") or _gs.bag_add("telephone_cable"):
		return _fail("an item over 20 kg was accepted")
	if absf(_gs.bag_weight() - before) > 1e-9:
		return _fail("refused item changed the weight")
	if not _gs.bag_add("medal"):
		return _fail("medal (0.05 kg) should still fit at 19.5 kg")
	# Save, wipe, load.
	if not _gs.save_game():
		return _fail("save_game failed")
	var w: float = _gs.bag_weight()
	_gs.reset_state()
	if not (_gs.state["bag"] as Array).is_empty():
		return _fail("fresh state has a non-empty bag")
	if not _gs.load_game():
		return _fail("load_game failed")
	if absf(_gs.bag_weight() - w) > 1e-6 or (_gs.state["bag"] as Array).size() != 14:
		return _fail("bag not kept after load (%.2f kg, %d pieces)" % [_gs.bag_weight(), (_gs.state["bag"] as Array).size()])
	if not _gs.is_picked("testBuilding", "it1"):
		return _fail("picked list not kept after load")
	if _gs.bag_remove_at(0) != "extension_cord" or (_gs.state["bag"] as Array).size() != 13:
		return _fail("bag_remove_at wrong")
	DirAccess.remove_absolute("user://save.json")
	print("BAG OK (pick, refuse over 20 kg, save+load)")
	quit(0)
	return true

func _fail(reason: String) -> bool:
	print("BAG FAIL: %s" % reason)
	quit(1)
	return true
