# Headless test of the cellar wardrobe and barrel stove (cellar_processing.gd, stash_panel.gd, stove_station.gd):
# unload the bag into the stash, burn the cables (copper_burnt, medal stays, heat from plastic), nothing to burn changes nothing,
# save+load keeps it, the stash panel pauses and unpauses the game.
#   godot --headless --path godot -s res://test/stove_test.gd
# Prints "STOVE OK" (exit 0) or "STOVE FAIL: <reason>" (exit 1).
extends SceneTree

const Proc := preload("res://scripts/cellar_processing.gd")
var _frames := 0
var _place: Node
var _gs: Node
var _burn_started := false
var _items: Dictionary

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "cellar"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_items = (load("res://scripts/game_data.gd") as GDScript).load_data("items")["ITEMS"]
	_place = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place

func _fail(why: String) -> bool:
	print("STOVE FAIL: ", why)
	quit(1)
	return true

func _process(delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	var stash := _place.get_node_or_null("Stash")
	var stove := _place.get_node_or_null("Stove")
	if stash == null or stove == null:
		return _fail("Stash or Stove node missing in cellar.tscn")
	if not _burn_started:
		return _first_part(stash, stove)
	if stove.burning:
		return false
	return _second_part(stash, stove)

func _first_part(stash: Node, stove: Node) -> bool:
	# Nothing to burn: message only, nothing changes.
	var heat0: float = _gs.state["heat"]
	stove._on_used()
	if stove.burning or _gs.state["metals"].size() != 0 or _gs.state["heat"] != heat0:
		return _fail("burning with no cables changed something")
	# Bag with 2 cords + 1 phone cable + medal; the cables in the bag do not burn until unloaded.
	for id in ["extension_cord", "extension_cord", "telephone_cable", "medal"]:
		if not _gs.bag_add(id):
			return _fail("could not put %s in the bag" % id)
	stove._on_used()
	if stove.burning:
		return _fail("cables in the bag burned without unloading")
	var bag_kg: float = _gs.bag_weight()
	var lines_before: Array = stash.overview_lines()
	if not "  (pusto)" in lines_before or not "  (brak)" in lines_before:
		return _fail("empty stash should say (pusto) and (brak): %s" % [lines_before])
	# Panel opens with the tree paused, closes unpaused.
	stash.open()
	if not paused or not stash.is_open:
		return _fail("stash panel did not pause the game")
	stash.unload()  # same as the "Rozpakuj torbę" button
	stash.close()
	if paused or stash.is_open:
		return _fail("stash panel did not unpause on close")
	if not (_gs.state["bag"] as Array).is_empty():
		return _fail("bag not empty after unloading")
	if _gs.count_item("extension_cord") != 2 or _gs.count_item("telephone_cable") != 1 or _gs.count_item("medal") != 1:
		return _fail("inventory wrong after unloading: %s" % [_gs.state["inventory"]])
	var kg: float = Proc.stash_weight(_gs)
	if absf(kg - bag_kg) > 1e-6:
		return _fail("stash weight %.2f != bag weight %.2f" % [kg, bag_kg])
	_burn_started = true
	stove._on_used()
	if not stove.burning:
		return _fail("burn did not start")
	return false

func _second_part(stash: Node, stove: Node) -> bool:
	if Proc.has_cables(_gs):
		return _fail("cables left after burning")
	if _gs.count_item("medal") != 1:
		return _fail("the medal was burnt")
	var cord: Dictionary = _items["extension_cord"]["contains"]
	var tele: Dictionary = _items["telephone_cable"]["contains"]
	var want_copper: float = 2.0 * float(cord.get("copper", 0.0)) + float(tele.get("copper", 0.0))
	var got: float = float(_gs.state["metals"].get("copper_burnt", 0.0))
	if absf(got - want_copper) > 1e-6:
		return _fail("copper_burnt %.3f, expected %.3f" % [got, want_copper])
	var plastic: float = 2.0 * float(cord.get("plastic", 0.0)) + float(tele.get("plastic", 0.0))
	var want_heat := roundf(plastic * 6.0 * 1.0)
	if absf(float(_gs.state["heat"]) - want_heat) > 0.5001:
		return _fail("heat %.2f, expected about %.0f" % [_gs.state["heat"], want_heat])
	if int(stove.last_result["pieces"]) != 3:
		return _fail("burn reported %s pieces" % stove.last_result["pieces"])
	# Burning again with nothing left changes nothing.
	var snap: String = JSON.stringify(_gs.state)
	stove._on_used()
	if stove.burning or JSON.stringify(_gs.state) != snap:
		return _fail("second burn changed something")
	if Proc.pieces_word(1) != "kabel" or Proc.pieces_word(3) != "kable" or Proc.pieces_word(5) != "kabli" or Proc.pieces_word(12) != "kabli":
		return _fail("pieces_word wrong")
	var lines: Array = stash.overview_lines()
	if not ("  %s kg Miedź opalona" % Proc.kg_text(want_copper)) in lines:
		return _fail("stash text lacks the burnt copper: %s" % [lines])
	# Save, wipe, load.
	if not _gs.save_game():
		return _fail("save_game failed")
	_gs.reset_state()
	if not _gs.load_game():
		return _fail("load_game failed")
	if absf(float(_gs.state["metals"].get("copper_burnt", 0.0)) - want_copper) > 1e-6 or _gs.count_item("medal") != 1:
		return _fail("save+load lost the stash")
	DirAccess.remove_absolute("user://save.json")
	print("STOVE OK  copper_burnt=%.2f kg, heat=%d" % [want_copper, int(_gs.state["heat"])])
	quit(0)
	return true
