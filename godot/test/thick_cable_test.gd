# Thick cable needs the angle grinder (#1211, thick_cable.gd): without it the real floor piece and wall cable refuse E
# (note, no bag, no noise, the host is not asked); with it they are taken and it is loud. Thin cable, motors and
# thrown-down cable need nothing.
#   godot --headless --path godot -s res://test/thick_cable_test.gd
# Prints "THICK CABLE OK" (exit 0) or "THICK CABLE FAIL: <reason>" (exit 1).
extends SceneTree

const Fixture := preload("res://test/fixtures/testBuilding/fixture.gd")
const PickupScript := preload("res://scripts/pickup_item.gd")
const CableScript := preload("res://scripts/cable_run.gd")
const Thick := preload("res://scripts/thick_cable.gd")
const Sfx := preload("res://scripts/sfx.gd")
const GameData := preload("res://scripts/game_data.gd")

const PLACE := "testBuilding"

# The host as a piece sees him: counts what is asked.
class FakeLoot extends NetLoot:
	var asked := 0
	func register(_node: Node) -> void:
		pass
	func ask(_node: Node) -> bool:
		asked += 1
		return true

var _fails: Array[String] = []
var _gs: Node
var _places: Node
var _player: Node
var _parent: Node3D
var _n := 0

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	Fixture.register()
	DirAccess.remove_absolute("user://save.json")
	_run()

func _wait(s: float) -> void:
	await create_timer(s).timeout

func _piece(item: String, wall := false, dropped := false, loot: Node = null) -> Node3D:
	_n += 1
	var p: Node3D = CableScript.new() if wall else PickupScript.new()
	p.item_id = item
	p.place_id = PLACE
	p.spot_id = "thick%d" % _n
	if dropped:
		p.dropped = true
	p.net_loot = loot
	_parent.add_child(p)
	return p

func _it(p: Node) -> Interactable:
	for c in p.get_children():
		if c is Interactable:
			return c
	return null

func _whines() -> int:
	return get_nodes_in_group("grinder_cut").filter(func(c): return not c.is_queued_for_deletion()).size()

func _item_name(item: String) -> String:
	return String(GameData.load_data("items")["ITEMS"][item]["name"])

# Silence, an empty bag, no note: then E on the piece.
func _use(p: Node) -> void:
	_gs.state["bag"] = []
	_places.last_note = ""
	Sfx.last_played = ""
	_player.stealth._bump = 0.0
	_player.stealth._bump_left = 0.0
	_it(p).used.emit()

func _refused(p: Variant, item: String, what: String) -> void:
	if not is_instance_valid(p):  # taken and freed: the rule is not there
		_fails.append("%s: taken off the floor" % what)
		return
	var spot: String = p.spot_id
	_check(_gs.state["bag"].is_empty(), "%s: went into the bag" % what)
	_check(not _gs.is_picked(PLACE, spot) and not p.is_queued_for_deletion(), "%s: gone from the floor" % what)
	_check(_player.stealth._bump == 0.0 and _whines() == 0, "%s: it was loud" % what)
	_check(_places.last_note == Thick.NOTE and Sfx.last_played == "bagFull", "%s: note '%s', sound '%s'" % [what, _places.last_note, Sfx.last_played])
	_check(_it(p).prompt_text == "%s:\npotrzebna szlifierka kątowa" % _item_name(item) and _it(p).hold_seconds == 0.0,
			"%s: prompt '%s', hold %s" % [what, _it(p).prompt_text, _it(p).hold_seconds])

func _run() -> void:
	await process_frame
	_gs = root.get_node("GameState")
	_places = root.get_node("Places")
	_places.autostart = false
	_places.current = PLACE
	_gs.reset_state()
	var place: Node = (load("res://scenes/places/testBuilding.tscn") as PackedScene).instantiate()
	root.add_child(place)
	current_scene = place
	await _wait(0.3)
	_player = get_first_node_in_group("player")
	if _player == null or _player.get("stealth") == null:
		print("THICK CABLE FAIL: no player with stealth")
		quit(1)
		return
	_parent = Node3D.new()
	place.add_child(_parent)

	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var thick := items.keys().filter(func(id): return Thick.is_thick(id))
	print("thick: ", thick.map(func(id): return "%s %s kg" % [id, items[id]["weightKg"]]))
	thick.sort()
	_check(thick == ["catenary_wire", "lead_sheathed_cable", "power_cable_copper"], "thick list %s" % str(thick))

	# No tools: floor and wall refuse, and the host is not asked.
	var fake := FakeLoot.new()
	var blocked := [["power_cable_copper", false], ["lead_sheathed_cable", false], ["catenary_wire", false], ["lead_sheathed_cable", true], ["power_cable_copper", true]]
	var kept := []
	for b in blocked:
		var what := "%s %s, no grinder" % [b[0], "wall" if b[1] else "floor"]
		var p := _piece(b[0], b[1])
		kept.append(p)
		_use(p)
		await process_frame
		_refused(p, b[0], what)
		var asked := _piece(b[0], b[1], false, fake)
		_use(asked)
		_check(fake.asked == 0, "%s: the host was asked" % what)
		asked.free()

	if not _fails.is_empty():  # the pieces below are gone then: stop here, never hang
		_end()
		return

	# Thin cable, winding, motors, thrown-down cable: nothing needed, nothing loud.
	for id in ["power_cable_aluminium", "motor_winding", "traction_motor", "electric_motor"]:
		_check(not Thick.blocks(_parent, id, false), "%s needs the grinder" % id)
		var p := _piece(id)
		_check(_it(p).prompt_text == "Podnieś: " + _item_name(id), "%s: prompt '%s'" % [id, _it(p).prompt_text])
		_use(p)
		_check(_places.last_note != Thick.NOTE and _player.stealth._bump == 0.0 and _whines() == 0, "%s: note or noise" % id)
		_check(float(items[id]["weightKg"]) > _gs.bag_capacity() or _gs.state["bag"] == [id], "%s: not taken" % id)
	var thrown := _piece("power_cable_copper", false, true)
	_check(_it(thrown).prompt_text.begins_with("Podnieś"), "thrown cable prompt '%s'" % _it(thrown).prompt_text)
	_use(thrown)
	_check(_gs.state["bag"] == ["power_cable_copper"] and _player.stealth._bump == 0.0 and _whines() == 0 and _places.last_note == "",
			"a thrown cable was not taken silently without the grinder")

	# The grinder arrives while the pieces are on the floor (a friend bought it, #1211).
	(_gs.state["tools"] as Array).append("angle_grinder")
	await process_frame
	await process_frame
	_check(_it(kept[0]).prompt_text == "Podnieś: " + _item_name("power_cable_copper"), "prompt did not change: '%s'" % _it(kept[0]).prompt_text)
	_check(_it(kept[3]).prompt_text.begins_with("Zerwij: ") and is_equal_approx(_it(kept[3]).hold_seconds, kept[3].tear_seconds) and kept[3].tear_seconds > 1.0,
			"wall hold %s, expected %s" % [_it(kept[3]).hold_seconds, kept[3].tear_seconds])
	var cfg: Dictionary = GameData.load_data("tools")["TOOL_RULES"]["thickCableNoise"]
	for i in blocked.size():
		var p: Node3D = kept[i]
		var id: String = blocked[i][0]
		var spot: String = p.spot_id
		_use(p)
		_check(_gs.state["bag"] == [id] and _gs.is_picked(PLACE, spot), "%s with grinder: not taken" % id)
		_check(_parent.get_children().all(func(c): return c.get("spot_id") != null), "%s: something that is no loot lies among the loot" % id)
		_check(is_equal_approx(_player.stealth._bump, float(cfg["level"])) and _whines() == 1, "%s with grinder: noise %.2f, whines %d" % [id, _player.stealth._bump, _whines()])
		await _wait(0.4)
		_check(_player.stealth.noise >= float(cfg["level"]) - 0.001, "%s: the player's noise is %.2f" % [id, _player.stealth.noise])
		await _wait(float(cfg["holdS"]) + 0.5)
		_check(_whines() == 0 and _player.stealth.noise < 0.5, "%s: still whining (%d) or loud (%.2f)" % [id, _whines(), _player.stealth.noise])

	# A full bag with the grinder: refused, quiet. A friend taking it: quiet.
	var full := _piece("lead_sheathed_cable")
	_gs.state["bag"] = ["scrap_rod", "scrap_rod", "scrap_rod"]
	_player.stealth._bump = 0.0
	_places.last_note = ""
	_it(full).used.emit()
	_check(not full.is_queued_for_deletion() and _player.stealth._bump == 0.0 and _whines() == 0 and _places.last_note != Thick.NOTE, "full bag: taken or loud")
	var asked := _piece("lead_sheathed_cable", true, false, fake)
	_use(asked)
	_check(fake.asked == 1, "with the grinder the host was asked %d times" % fake.asked)
	asked.net_gone()
	_check(_player.stealth._bump == 0.0 and _whines() == 0, "a friend's cut was loud on my side")
	fake.free()
	_end()

func _end() -> void:
	if _fails.is_empty():
		print("THICK CABLE OK")
		quit(0)
	else:
		for f in _fails:
			print("THICK CABLE FAIL: %s" % f)
		quit(1)
