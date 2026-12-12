# Headless test of the bag window and dropping (bag_window.gd, player.gd drop_bag_item, GameState "dropped", pickup_spawner.gd):
# the window shows one icon per piece, "Wyrzuć" takes the piece out of the bag and puts it ~1 m ahead as a pickup,
# E takes it back, and the dropped list survives save + load (an old save without the key loads fine too).
#   godot --headless --path godot -s res://test/drop_test.gd
# Prints "DROP OK" (exit 0) or "DROP FAIL: <reason>" (exit 1).
extends SceneTree

var _frames := 0
var _place: Node
var _gs: Node
var _player: Node3D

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

func _spawned(pickups: Node) -> Array:
	var out: Array = []
	for c in pickups.get_children():
		if not c.is_queued_for_deletion():
			out.append(c)
	return out

func _use(pickup: Node) -> void:
	var it: Node = pickup.get_child(pickup.get_child_count() - 1)
	it.emit_signal("used")  # same as pressing E on it

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 5:
		return false
	_player = get_first_node_in_group("player") as Node3D
	if _player == null or _player.get("bag_window") == null:
		return _fail("no player with a bag window in testBuilding")
	var win: Node = _player.get("bag_window")
	var pickups := _place.get_node("Pickups")
	for c in _spawned(pickups):
		_use(c)
	var bag: Array = _gs.state["bag"]
	if bag.size() != 3:
		return _fail("expected 3 pieces in the bag, got %d" % bag.size())
	var weight_all: float = _gs.bag_weight()

	# The window: Tab opens it, 3 icons, weight text from the data, details for the selected piece.
	win.open()
	if not win.is_open:
		return _fail("window did not open")
	if win.get("_grid").get_child_count() != 3:
		return _fail("expected 3 icons in the grid, got %d" % win.get("_grid").get_child_count())
	var expect := "%s / %s kg" % [str(snappedf(weight_all, 0.1)), str(snappedf(_gs.bag_capacity(), 0.1))]
	if win.get("_weight").text != expect:
		return _fail("weight text '%s', expected '%s'" % [win.get("_weight").text, expect])
	var pk: Dictionary = win.pack(["old_fridge", "old_fridge", "old_tv", "medal"])  # big ones: grid must grow without overlaps
	var seen := {}
	for p in pk["placed"]:
		for j in int(p["h"]):
			for i in int(p["w"]):
				var cell := Vector2i(int(p["x"]) + i, int(p["y"]) + j)
				if seen.has(cell):
					return _fail("pack() put two pieces on cell %s" % cell)
				seen[cell] = true
	if (pk["placed"] as Array).size() != 4:
		return _fail("pack() lost a piece")
	win.call("_select", 1)
	if not String(win.get("_details").text).begins_with("Kabel telefoniczny") or not win.get("_drop").visible:
		return _fail("details wrong: '%s'" % win.get("_details").text)
	if not String(win.get("_drop").text).begins_with("Wyrzuć: Kabel"):
		return _fail("drop button text '%s'" % win.get("_drop").text)

	# Drop it: bag lighter, piece in "dropped", a pickup ~1 m ahead on the floor.
	win.get("_drop").pressed.emit()
	if bag.size() != 2 or absf(_gs.bag_weight() - (weight_all - 3.0)) > 1e-6:
		return _fail("bag after drop: %d pieces, %.2f kg" % [bag.size(), _gs.bag_weight()])
	var list: Array = _gs.dropped_in("testBuilding")
	if list.size() != 1 or list[0]["item"] != "telephone_cable":
		return _fail("dropped list wrong: %s" % [list])
	if win.get("_grid").get_child_count() != 2:
		return _fail("window not refreshed after the drop")
	var lying: Node3D = null
	for c in _spawned(pickups):
		if c.get("dropped"):
			lying = c
	if lying == null:
		return _fail("no dropped pickup on the floor")
	var flat := Vector2(lying.global_position.x - _player.global_position.x, lying.global_position.z - _player.global_position.z)
	if absf(flat.length() - 1.0) > 0.1:
		return _fail("dropped piece is %.2f m away, expected ~1" % flat.length())
	if absf(lying.global_position.y - _player.global_position.y) > 0.6:
		return _fail("dropped piece not on the floor (y %.2f vs feet %.2f)" % [lying.global_position.y, _player.global_position.y])

	# E takes it back: bag as before, "dropped" empty.
	_use(lying)
	if bag.size() != 3 or absf(_gs.bag_weight() - weight_all) > 1e-6 or not _gs.dropped_in("testBuilding").is_empty():
		return _fail("pick up again: %d pieces, %d dropped" % [bag.size(), _gs.dropped_in("testBuilding").size()])

	# Save + load keeps a dropped piece; the spawner puts it back when the place is built again.
	win.call("_select", 0)
	win.get("_drop").pressed.emit()
	if not _gs.save_game():
		return _fail("save_game failed")
	_gs.reset_state()
	if not _gs.load_game():
		return _fail("load_game failed")
	var again: Array = _gs.dropped_in("testBuilding")
	if again.size() != 1 or again[0]["item"] != "extension_cord" or (_gs.state["bag"] as Array).size() != 2:
		return _fail("dropped list not kept after load: %s" % [again])
	var sp := (load("res://scripts/pickup_spawner.gd") as GDScript).new()
	sp.set("place_id", "testBuilding")
	root.add_child(sp)
	var n := 0
	for c in sp.get_children():
		if c.get("dropped"):
			n += 1
	if n != 1:
		return _fail("spawner put back %d dropped pieces, expected 1" % n)

	# An old save without the key loads (empty "dropped").
	_gs.state.erase("dropped")
	_gs.save_game()
	_gs.reset_state()
	if not _gs.load_game() or not _gs.state.has("dropped") or not (_gs.state["dropped"] as Dictionary).is_empty():
		return _fail("old save without 'dropped' did not load clean")
	win.close()
	if win.is_open:
		return _fail("window did not close")
	DirAccess.remove_absolute("user://save.json")
	print("DROP OK (window, drop, pick up again, save+load)")
	quit(0)
	return true

func _fail(reason: String) -> bool:
	print("DROP FAIL: %s" % reason)
	quit(1)
	return true
