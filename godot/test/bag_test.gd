# Headless test of the raid bag (save_state.gd bag_*, pickup_item.gd, pickup_spawner.gd, bag_hud.gd):
# picking raises the weight by weightKg, an item over 20 kg is refused, save+load keeps the bag and the picked list.
#   godot --headless --path godot -s res://test/bag_test.gd
# Prints "BAG OK" (exit 0) or "BAG FAIL: <reason>" (exit 1).
extends SceneTree

var _frames := 0
var _place: Node
var _gs: Node
var _failed := false
var _icon_wait := -1  # frames left before the icon check (the drawing happens on the next frames)
var _icon_count := 0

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
	if _icon_wait >= 0:
		_icon_wait -= 1
		return _icon_result() if _icon_wait < 0 else false
	if _frames < 3:
		return false
	var pickups := _place.get_node_or_null("Pickups")
	if pickups == null or pickups.get_child_count() != 12:
		return _fail("expected 12 items on the floor, got %s" % (pickups.get_child_count() if pickups else "no Pickups node"))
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
	_window_checks()
	if _failed:
		return true
	DirAccess.remove_absolute("user://save.json")
	_icon_setup()
	return false

# Stage 3: every item draws its icon (IconView) and the backpack draws at fill 0, 0.5 and 1.
func _icon_setup() -> void:
	var Icons := preload("res://scripts/bag_icons.gd")
	Icons.draw_count = 0
	Icons.shapes_drawn = []
	Icons.record = true
	var host := Control.new()
	host.size = Vector2(2000, 2000)
	root.add_child(host)
	var ids: Array = GameData_items().keys()
	_icon_count = ids.size()
	for i in ids.size():
		var v := Icons.IconView.new(String(ids[i]))
		v.position = Vector2((i % 10) * 60, (i / 10) * 60)
		v.size = Vector2(56, 56)
		host.add_child(v)
	# The backpack at three loads, with three icons peeking out.
	for k in 3:
		var pv := PackProbe.new()
		pv.fill = [0.0, 0.5, 1.0][k]
		pv.position = Vector2(k * 230, 300)
		host.add_child(pv)
	_icon_wait = 3

func GameData_items() -> Dictionary:
	return preload("res://scripts/game_data.gd").load_data("items")["ITEMS"]

func _icon_result() -> bool:
	var Icons := preload("res://scripts/bag_icons.gd")
	# Items + 3 backpacks x 3 top icons.
	var want := _icon_count + 9
	if Icons.draw_count < want:
		return _fail("icons drawn %d, expected at least %d (a draw path did not run)" % [Icons.draw_count, want])
	for sh in Icons.shapes_drawn:
		if not Icons.SHAPES.has(sh):
			return _fail("unknown shape %s drawn" % sh)
	if Icons.shape_of("no_such_item") != "box":
		return _fail("unknown item should fall back to the plain box")
	var seen := {}
	for sh in Icons.shapes_drawn:
		seen[sh] = true
	for sh in ["coil", "bundle", "medal", "watch", "coins", "spoons", "tv", "radio", "board", "fridge", "relay"]:
		if not seen.has(sh):
			return _fail("shape %s never drawn" % sh)
	Icons.record = false
	DirAccess.remove_absolute("user://save.json")
	print("BAG OK (pick, refuse over 20 kg, save+load, packing, drop + pick up again, %d icons + backpack at 3 loads)" % _icon_count)
	quit(0)
	return true

# A backpack at a chosen fill, drawn straight from bag_icons.gd.
class PackProbe extends Control:
	var fill := 0.0
	func _draw() -> void:
		preload("res://scripts/bag_icons.gd").draw_backpack(self, Vector2(220, 270), fill, ["extension_cord", "old_radio", "medal"])

# Stage 2: the bag window (packing, drop, drop survives save+load, picking it up again).
func _window_checks() -> bool:
	var Win := preload("res://scripts/bag_window.gd")
	_gs.reset_state()
	for id in ["medal", "extension_cord", "telephone_cable", "scrap_rod", "old_radio", "circuit_board", "extension_cord"]:
		if not _gs.bag_add(id):
			return _fail("%s should fit" % id)
	var res: Dictionary = Win.pack(_gs.state["bag"])
	var seen := {}
	for p in res["placed"]:
		if p["x"] < 0 or p["x"] + p["w"] > 8:
			return _fail("piece outside the grid width")
		for j in range(p["y"], p["y"] + p["h"]):
			for i in range(p["x"], p["x"] + p["w"]):
				if seen.has(Vector2i(i, j)):
					return _fail("pieces overlap at %d,%d" % [i, j])
				seen[Vector2i(i, j)] = true
	if res["placed"].size() != 7 or res["rows"] < 5:
		return _fail("packing lost pieces or rows < 5")
	if Win.size_of("medal") != Vector2i(1, 1) or Win.size_of("scrap_beam") != Vector2i(3, 1):
		return _fail("size_of wrong")
	if Win.contents_text("extension_cord") != "miedź 0.4 kg, plastik 1.1 kg":
		return _fail("contents text: '%s'" % Win.contents_text("extension_cord"))
	# Open the window under a fake player, pick the medal (index 0), drop it.
	var player := Node3D.new()
	player.position = Vector3(1, 0, 1)
	_place.add_child(player)
	var win: Node = Win.new()
	player.add_child(win)
	win.open()
	if not win.is_open or not paused:
		return _fail("window did not open / pause")
	win.select(0)
	var w0: float = _gs.bag_weight()
	if not win.drop_selected():
		return _fail("drop failed")
	if absf(w0 - _gs.bag_weight() - 0.05) > 1e-6 or (_gs.state["bag"] as Array).size() != 6:
		return _fail("drop did not remove the medal weight")
	var list: Array = _gs.dropped_in("testBuilding")
	if list.size() != 1 or list[0]["item"] != "medal":
		return _fail("dropped list wrong")
	var pos: Array = list[0]["pos"]
	if absf(pos[2] - 0.0) > 0.01 or absf(pos[0] - 1.0) > 0.01:  # player faces -Z: 1 m ahead of (1,0,1)
		return _fail("dropped at %s, expected (1, 0, 0)" % [pos])
	var pickups := _place.get_node("Pickups")
	if pickups.get_child_count() != 13:
		return _fail("dropped piece not in the world (%d children)" % pickups.get_child_count())
	win.close()
	if paused or win.is_open:
		return _fail("window did not close / unpause")
	# Survives save + load.
	if not _gs.save_game():
		return _fail("save_game failed")
	_gs.reset_state()
	if not _gs.load_game() or _gs.dropped_in("testBuilding").size() != 1:
		return _fail("dropped piece not kept after load")
	# Pick it up again: weight back, entry gone.
	var node: Node = pickups.get_child(12)
	node.get_child(node.get_child_count() - 1).emit_signal("used")
	if absf(_gs.bag_weight() - w0) > 1e-6 or not _gs.dropped_in("testBuilding").is_empty():
		return _fail("picking the dropped medal up again: %.2f kg, dropped %d" % [_gs.bag_weight(), _gs.dropped_in("testBuilding").size()])
	# An old save without "dropped" still loads.
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	f.store_string('{"version":1,"day":3}')
	f.close()
	if not _gs.load_game() or not (_gs.state["dropped"] as Dictionary).is_empty():
		return _fail("old save without dropped did not load")
	return true

func _fail(reason: String) -> bool:
	_failed = true
	print("BAG FAIL: %s" % reason)
	quit(1)
	return true
