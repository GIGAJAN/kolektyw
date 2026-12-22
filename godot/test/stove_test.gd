# Headless test of the cellar wardrobe and barrel stove (cellar_processing.gd, stash_panel.gd, stove_station.gd):
# unload the bag into the stash, burn the cables (copper_burnt, medal stays, heat from plastic), nothing to burn changes nothing,
# save+load keeps it, the stash panel pauses and unpauses the game. While it burns the stove itself shows the work (#682):
# its value climbs from 0 to 1, the light from its door grows and dies again, and no progress bar is on the screen.
#   godot --headless --path godot -s res://test/stove_test.gd
# Prints "STOVE OK" (exit 0) or "STOVE FAIL: <reason>" (exit 1).
extends SceneTree

const Proc := preload("res://scripts/cellar_processing.gd")
var _frames := 0
var _place: Node
var _gs: Node
var _burn_started := false
var _items: Dictionary
var _shown := 0.0       # the last value the stove showed
var _idle_light := 0.0
var _half_light := 0.0
var _after := 0.0       # seconds since the burn ended

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "cellar"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_gs.state["inventory"] = []  # a new game has sausages in it (#324, sausage_test)
	_items = (load("res://scripts/game_data.gd") as GDScript).load_data("items")["ITEMS"]
	_place = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place

func _fail(why: String) -> bool:
	print("STOVE FAIL: ", why)
	quit(1)
	return true

func _process(delta: float) -> bool:  # (the tree runs in real time, a burn takes 3 s)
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
		return _watch_burn(stove)
	_after += delta
	if _after < 2.0:  # the flames need a moment to die down
		return false
	return _second_part(stash, stove)

func _watch_burn(stove: Node) -> bool:
	var fire: Node = stove.fire
	if fire.shown < _shown or fire.shown > 1.0:
		return _fail("the stove went from %.3f to %.3f" % [_shown, fire.shown])
	_shown = fire.shown
	var due: float = 1.0 - stove.burn_left / stove.burn_total
	if absf(_shown - due) > 0.001:
		return _fail("the stove shows %.3f, the work is at %.3f" % [_shown, due])
	if _shown > 0.45 and _shown < 0.55:
		_half_light = maxf(_half_light, fire.light.light_energy)
	if stove._hud._bar_slot != null or stove._hud._bar_box.visible:
		return _fail("a progress bar is on the screen while burning")
	return false

func _check_display(stove: Node) -> String:
	var fire: Node = stove.fire
	if fire.shown != 1.0 or _shown < 0.9:
		return "the stove stopped at %.3f (last seen while burning %.3f)" % [fire.shown, _shown]
	if _half_light < _idle_light * 5.0:
		return "fire light at half %.2f, idle %.2f" % [_half_light, _idle_light]
	if fire.light.light_energy > _idle_light * 1.6:
		return "fire light still %.2f after the work, idle %.2f" % [fire.light.light_energy, _idle_light]
	if fire.copper_heat < 0.5:
		return "the bare copper does not glow after the work (%.2f)" % fire.copper_heat
	return ""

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
	_idle_light = stove.fire.light.light_energy
	stove._on_used()
	if not stove.burning:
		return _fail("burn did not start")
	return false

func _second_part(stash: Node, stove: Node) -> bool:
	var wrong := _check_display(stove)
	if wrong != "":
		return _fail(wrong)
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
	_gs.state["inventory"] = []  # a new game has sausages in it (#324, sausage_test)
	if not _gs.load_game():
		return _fail("load_game failed")
	if absf(float(_gs.state["metals"].get("copper_burnt", 0.0)) - want_copper) > 1e-6 or _gs.count_item("medal") != 1:
		return _fail("save+load lost the stash")
	DirAccess.remove_absolute("user://save.json")
	print("STOVE OK  copper_burnt=%.2f kg, heat=%d, fire light idle %.2f / half %.2f / after %.2f" % [want_copper, int(_gs.state["heat"]), _idle_light, _half_light, stove.fire.light.light_energy])
	quit(0)
	return true
