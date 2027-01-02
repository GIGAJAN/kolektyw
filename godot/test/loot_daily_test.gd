# Headless test of the daily loot return (#909): what was taken from a raid place is back on the next game day.
#   godot --headless --path godot -s res://test/loot_daily_test.gd
# Takes one loose piece, tears one cable and empties one electrical box in depot 6; same day (also after save and load)
# they stay gone, the next day and from a save without the day mark they are back; stash and kiosk stock are untouched.
# The next day is a new roll (#1101, loot_roll.gd): midnight during a raid changes nothing under your feet, and what you
# take after it does not thin out the next day's floor.
# Prints "LOOT DAILY OK" (exit 0) or "LOOT DAILY FAIL: <reason>" (exit 1).
extends SceneTree

const CableScript := preload("res://scripts/cable_run.gd")
const PickupScript := preload("res://scripts/pickup_item.gd")
const BoxScript := preload("res://scripts/fuse_box.gd")
const Shop := preload("res://scripts/shop_logic.gd")
const Clock := preload("res://scripts/world_clock.gd")
const LootRoll := preload("res://scripts/loot_roll.gd")

var _fails: Array[String] = []
var _gs: Node
var _place: Node3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _visit() -> void:
	if _place != null:
		_place.queue_free()
		await process_frame
	_place = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	await physics_frame

func _spot_ids() -> Array:
	return _place.get_node("Loot").get_children().map(func(n: Node) -> String: return n.spot_id)

func _boxes() -> Array:
	return _place.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.get_script() == BoxScript)

func _parts() -> Array:
	var out := []
	for b in _boxes():
		out.append_array(b.parts.keys())
	out.sort()
	return out

func _gone(ids: Array, parts: Array, when: String) -> void:
	for id in ids:
		_check(not id in _spot_ids(), "%s: %s is back" % [when, id])
	for id in parts:
		_check(not id in _parts(), "%s: box part %s is back" % [when, id])

func _run() -> void:
	_gs = root.get_node("GameState")
	root.get_node("Places").autostart = false
	_gs.reset_state()
	(_gs.state["tools"] as Array).append("angle_grinder")  # the rolled pieces taken below may be thick cable (#1211)
	await _visit()
	var spots := _spot_ids()
	var all_parts := _parts()
	var cable: Node = null
	var loose: Node = null
	for n in _place.get_node("Loot").get_children():
		if n is CableScript and cable == null:
			cable = n
		elif n is PickupScript and loose == null:
			loose = n
	var taken := [cable.spot_id, loose.spot_id]
	cable._on_used()
	loose._on_used()
	var box: Node = _boxes()[0]
	var box_ids: Array = box.parts.keys()
	for id in box_ids:
		_gs.state["bag"] = []
		_check(box.took(box.parts[id]), "the box part %s was refused" % id)
	_check(_gs.is_picked("depot", taken[0]) and _gs.is_picked("depot", taken[1]), "not marked picked")
	_gs.state["money"] = 500
	_check(Shop.buy(_gs, "bandage") == "", "could not buy")
	var stash: Array = _gs.state["inventory"].duplicate(true)
	var sold: Dictionary = _gs.state["shop"].duplicate(true)

	await _visit()
	_gone(taken, box_ids, "same day")
	_check(_spot_ids().size() == spots.size() - 2 and _parts().size() == all_parts.size() - box_ids.size(), "same day: wrong counts")

	_gs.save_game()
	_gs.reset_state()
	_gs.load_game()
	await _visit()
	_gone(taken, box_ids, "after save and load")

	# late evening to after midnight, the way every clock in the game gets there: the standing floor stays as it is
	var standing := _spot_ids()
	var standing_parts := _parts()
	Clock.advance(_gs, 1440.0 - float(_gs.state["minutes"]) + 1.0)
	_check(int(_gs.state["day"]) == 2, "day is %s" % _gs.state["day"])
	await process_frame
	_check(_spot_ids() == standing and _parts() == standing_parts, "midnight changed the floor under the player")
	_gone(taken, box_ids, "after midnight")
	var late: Node = _place.get_node("Loot").get_children().filter(func(n: Node) -> bool: return n is PickupScript and not n.spot_id in taken)[0]
	_gs.state["bag"] = []
	var late_id: String = late.spot_id
	late._on_used()
	_check(late_id.ends_with("@1") and _gs.is_picked("depot", late_id) and _gs.is_picked("depot", taken[0]), "a take after midnight: %s not kept, or the earlier ones forgotten" % late_id)

	stash = _gs.state["inventory"].duplicate(true)
	sold = _gs.state["shop"].duplicate(true)
	await _visit()
	var today := LootRoll.floor_list(2).map(func(e: Dictionary) -> String: return e["id"])
	_check(_spot_ids() == today, "next day: %d spots of the roll's %d" % [_spot_ids().size(), today.size()])
	_check(_parts().size() == all_parts.size() and _parts().all(func(id: String) -> bool: return id.ends_with("@2")), "next day: box parts %s" % str(_parts()))
	var base := func(ids: Array) -> Array: return ids.map(func(id: String) -> String: return id.get_slice("@", 0))
	_check(base.call(_spot_ids()) != base.call(spots), "next day: the same spots as yesterday")
	_check(_gs.state["inventory"] == stash and _gs.state["shop"] == sold, "the stash or the kiosk changed: %s %s" % [_gs.state["inventory"], _gs.state["shop"]])

	# a save from before the day mark, with the plain ids of before #1101: loads, everything is back
	_gs.state["picked"] = {"depot": ["w1", "f1", "b1_k1"]}
	_gs.save_game()
	_gs.reset_state()
	_check(_gs.load_game(), "the old save did not load")
	await _visit()
	_check(_spot_ids() == today and _parts().size() == all_parts.size(), "old save: not everything is back")

	_place.queue_free()
	await process_frame
	DirAccess.remove_absolute("user://save.json")
	if _fails.is_empty():
		print("LOOT DAILY OK (%d spots, %d box parts; %s and %d parts gone the same day, back the next)" % [spots.size(), all_parts.size(), taken, box_ids.size()])
		quit(0)
	else:
		print("LOOT DAILY FAIL: " + "; ".join(_fails))
		quit(1)
