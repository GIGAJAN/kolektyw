# Headless test of the raid bag (save_state.gd bag_*, pickup_item.gd, pickup_spawner.gd, bag_hud.gd):
# picking raises the weight by weightKg, an item over 20 kg is refused, save+load keeps the bag and the picked list.
#   godot --headless --path godot -s res://test/bag_test.gd
# Prints "BAG OK" (exit 0) or "BAG FAIL: <reason>" (exit 1).
extends SceneTree

const Fixture := preload("res://test/fixtures/testBuilding/fixture.gd")

var _frames := 0
var _place: Node
var _gs: Node
var _failed := false

func _initialize() -> void:
	Fixture.register()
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
	_models_checks()
	if _failed:
		return true
	DirAccess.remove_absolute("user://save.json")
	print("BAG OK (pick, refuse over 20 kg, save+load, packing, drop + pick up again, %d things in the open sack)" % GameData_items().size())
	quit(0)
	return true

func GameData_items() -> Dictionary:
	return preload("res://scripts/game_data.gd").load_data("items")["ITEMS"]

# Every item has its own model; nothing in the pile sinks into another thing; the baked pictures are what the painter paints.
func _models_checks() -> void:
	var Items := preload("res://scripts/bag_sack_items.gd")
	var Pile := preload("res://scripts/bag_sack_pile.gd")
	var Art := preload("res://scripts/bag_sack_art.gd")
	var cfg: Dictionary = preload("res://scripts/game_data.gd").load_data("bag_view")["BAG_VIEW"]
	var most := 0
	for id: String in GameData_items():
		if not Items.has_model(id):
			_fail("%s has no model in bag_sack_items.gd" % id)
			return
		most = maxi(most, Items.mesh_of(id).get_faces().size() / 3)
	var full := ["scrap_rim", "extension_cord", "telephone_cable", "circuit_board", "medal", "coax_cable", "wristwatch", "old_radio", "silver_spoons", "old_coins", "circuit_board", "relay_silver"]
	var cords := []
	cords.resize(13)
	cords.fill("extension_cord")
	for bag: Array in [full, cords, ["old_tv", "motor_winding", "stone"], ["scrap_radiator", "scrap_rim", "circuit_board"], ["traction_motor", "traction_motor", "scrap_beam"]]:
		var t0 := Time.get_ticks_usec()
		var laid: Dictionary = Pile.lay(bag, 1.0, cfg)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var again: Dictionary = Pile.lay(bag, 1.0, cfg)
		var least := 1.0
		for i in bag.size():
			least = minf(least, laid["things"][i]["seen"])
			if laid["things"][i]["xform"] != again["things"][i]["xform"] or laid["things"][i]["index"] != i:
				_fail("the same bag gives another pile")
				return
		var sunk := _deepest(laid["things"])
		print("  pile of %2d: %.0f ms, least visible %d%%, deepest overlap %.0f mm" % [bag.size(), ms, roundi(least * 100), sunk * 1000.0])
		if sunk > 0.02:
			_fail("things sink %.0f mm into each other" % (sunk * 1000.0))
			return
	print("  biggest model %d triangles" % most)
	for n: String in Art.NAMES:
		var baked := Image.load_from_file(ProjectSettings.globalize_path(Art.DIR + n + ".png"))
		var fresh: Image = Art.paint(n)
		if baked == null or baked.get_size() != fresh.get_size():
			_fail("%s.png is missing or another size: run tools/bake_bag_sack.gd" % n)
			return
		baked.convert(Image.FORMAT_RGBA8)
		if baked.compute_image_metrics(fresh, false)["mean"] > 1.0:
			_fail("%s.png is not what the painter paints: run tools/bake_bag_sack.gd" % n)
			return

# How deep any thing sits in the ones put in before it, measured on the real turned models in 1 cm cells: the smaller of
# "how far my underside is below their top" and "how far my top is above their underside".
func _deepest(things: Array) -> float:
	var order := things.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["xform"].origin.y < b["xform"].origin.y)
	var maps := []
	for t: Dictionary in order:
		var v: PackedVector3Array = t["xform"] * preload("res://scripts/bag_sack_items.gd").mesh_of(t["id"]).get_faces()
		var m := {}
		for i in range(0, v.size(), 3):
			var n := maxi(1, ceili(maxf(v[i].distance_to(v[i + 1]), maxf(v[i].distance_to(v[i + 2]), v[i + 1].distance_to(v[i + 2]))) / 0.007))
			for a in n + 1:
				for b in n + 1 - a:
					var p := v[i] + (v[i + 1] - v[i]) * a / n + (v[i + 2] - v[i]) * b / n
					var k := Vector2i(floori(p.x * 100.0), floori(p.z * 100.0))
					var c: Vector2 = m.get(k, Vector2(INF, -INF))
					m[k] = Vector2(minf(c.x, p.y), maxf(c.y, p.y))
		maps.append(m)
	var deep := 0.0
	for i in maps.size():
		for j in i:
			for k: Vector2i in maps[i]:
				if maps[j].has(k):
					var a: Vector2 = maps[i][k]
					var b: Vector2 = maps[j][k]
					deep = maxf(deep, minf(b.y - a.x, a.y - b.x))
	return deep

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
	if not _sack_checks(win):
		return false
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
	var view: Control = win.get("_view")
	var left: Array = view.sack.things.map(func(t: Dictionary) -> String: return t["id"])
	if left != _gs.state["bag"] or left.has("medal"):
		return _fail("after the drop the sack holds %s" % str(left))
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

# The open sack: one thing per bag item, the arrows visit all of them in bag order, pointing picks what lies on top, a click
# throws it out, and a heavier bag is a fuller sack.
func _sack_checks(win: Node) -> bool:
	var view: Control = win.get("_view")
	view.vp.size = Vector2i(768, 432)  # --headless has a tiny window
	var bag: Array = _gs.state["bag"]
	if view.sack.things.size() != bag.size():
		return _fail("%d things in the sack, %d in the bag" % [view.sack.things.size(), bag.size()])
	for i in bag.size():
		var t: Dictionary = view.sack.things[i]
		if t["id"] != bag[i] or not (t["node"] is MeshInstance3D) or not (t["node"] as Node).is_inside_tree():
			return _fail("thing %d in the sack is not the %s" % [i, bag[i]])
	for i in bag.size() + 1:
		var key := InputEventKey.new()
		key.keycode = KEY_RIGHT
		key.physical_keycode = KEY_RIGHT
		key.pressed = true
		root.push_input(key)
		if win.selected != i % bag.size():
			return _fail("arrow %d chose %d" % [i, win.selected])
	view._process(1.0)  # the head is down now
	var frame := Rect2(Vector2.ZERO, Vector2(view.vp.size))
	for i in bag.size():
		if not frame.has_point(view.on_picture(i)):
			return _fail("%s is off the picture" % bag[i])
	for c: Array in view.sack.cells:
		if view.pick_at(view.camera.unproject_position(c[0])) < 0:
			return _fail("pointing at a thing picks nothing")
	# A real click on the radio: it goes, the rest stays; then it is put back for the checks below
	var radio := bag.find("old_radio")
	var spot := Vector2.ZERO
	for c: Array in view.sack.cells:
		var p: Vector2 = view.camera.unproject_position(c[0])
		if c[1] == radio and view.pick_at(p) == radio:
			spot = p
	var before := bag.duplicate()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = spot / Vector2(view.vp.size) * view.size
	root.push_input(click)
	if (_gs.state["bag"] as Array).has("old_radio") or view.sack.things.size() != before.size() - 1 or win.selected != -1:
		return _fail("a click on the radio did not throw it out")
	for n in _place.get_node("Pickups").get_children().slice(-1):
		n.get_parent().remove_child(n)
		n.free()
	_gs.state["dropped"] = {}
	# Fullness grows with the weight, and so does the sack
	var was := -1.0
	var wide := 0.0
	for load_out: Array in [[], ["medal"], ["extension_cord"], ["extension_cord", "old_radio"], ["scrap_beam", "extension_cord"]]:
		_gs.state["bag"] = load_out
		win._fill()
		var now: float = win.fullness()
		var girth: float = view.sack.girth()
		if now <= was or girth <= wide or view.sack.things.size() != load_out.size():
			return _fail("fullness %.3f after %.3f, girth %.3f after %.3f" % [now, was, girth, wide])
		was = now
		wide = girth
	_gs.state["bag"] = before
	win._fill()
	return true

func _fail(reason: String) -> bool:
	_failed = true
	print("BAG FAIL: %s" % reason)
	quit(1)
	return true
