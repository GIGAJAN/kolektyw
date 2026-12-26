# A manhole in a room (#1128): a host and two guests in ONE process, each with the real manhole.gd. Two prise the same lid in the same
# instant = one lid on the floor, karma falls once, the other hears "too slow", all three see the hole; the same for host and guest;
# one who arrives later sees the hole too. All three share this process's GameState, which is exactly what makes a doubled lid or a
# doubled payment visible (the nets' cellar sync gets a copy of its own, so nothing else touches it).
#   godot --headless --path godot -s res://test/net_manhole_test.gd
# Prints "NET MANHOLE OK" (exit 0) or "NET MANHOLE FAIL: <reason>" (exit 1).
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const ManholeScript := preload("res://scripts/manhole.gd")
const Spawner := preload("res://scripts/pickup_spawner.gd")
const GameData := preload("res://scripts/game_data.gd")
const PLACE := "carpark"

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	_run()

func _make(label: String) -> Node:
	var side := Node3D.new()
	side.name = label
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + label))
	var n: Node = NetScript.new()
	n.name = "Net"
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false
	var own: Node = GameStateScript.new()
	own.save_path = "user://save_manhole_%s.json" % label
	n.state_sync.bind(own)
	n.state_sync.autosave = false
	var floor_items := Spawner.new()
	floor_items.name = "Pickups"
	floor_items.place_id = PLACE
	floor_items.net_loot = n.loot
	side.add_child(floor_items)
	n.loot.spawner_fn = func(_p: String) -> Node: return floor_items
	return n

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _quiet(ms := 300) -> void:
	await _until(func(): return false, ms)

func _lid(net: Node, id: String) -> Node3D:
	for s: Dictionary in GameData.load_data("manhole_spots")["places"][PLACE]:
		if s["id"] == id:
			var m: Node3D = ManholeScript.new()
			m.setup(PLACE, s)
			m.net_loot = net.loot
			net.get_parent().add_child(m)
			return m
	return null

func _pieces(net: Node, near: Node3D) -> int:
	return net.get_parent().get_node("Pickups").get_children().filter(func(n: Node) -> bool: return n.item_id == "manhole_lid" and n.position.distance_to(near.position) < 1.5).size()

func _holes(lids: Array) -> String:
	return ", ".join(lids.map(func(m: Node3D) -> String: return "hole" if m.open and m.hole != null and not m.lid.visible else "shut"))

# Two of the three finish prising in the same instant.
func _race(gs: Node, nets: Array, id: String, first: int, second: int) -> void:
	var lids: Array = nets.map(func(n: Node) -> Node3D: return _lid(n, id))
	await _quiet()
	var before := float(gs.state["karma"]["value"])
	var had: int = (gs.state["dropped"] as Dictionary).get(PLACE, []).size()
	for n: Node in nets:
		n.loot.last_message = ""
	lids[first]._on_used()
	lids[second]._on_used()
	await _quiet(600)
	var fell: float = before - float(gs.state["karma"]["value"])
	var more: int = (gs.state["dropped"] as Dictionary).get(PLACE, []).size() - had
	var seen: Array = nets.map(func(n: Node) -> int: return _pieces(n, lids[0]))
	var slow: Array = [first, second].filter(func(i: int) -> bool: return nets[i].loot.last_message != "")
	print("  %s, sides %d and %d at once: karma fell %.0f, %d lid on the floor (seen per side %s), too slow: side %s; holes: %s" % [id, first, second, fell, more, seen, slow, _holes(lids)])
	_check(fell == 10.0, "%s: karma fell %.0f" % [id, fell])
	# A guest's piece cannot reach the others here: the shared save already holds it, and the host refuses a drop he has
	# (net_loot.gd _valid_drop; guests' drops travel in net_loot_test.gd). The host's own goes to every floor.
	var winner: int = second if slow.has(first) else first
	var want: Array = [1, 1, 1] if winner == 0 else [0, 1, 2].map(func(i: int) -> int: return 1 if i == winner else 0)
	_check(more == 1 and seen == want, "%s: %d lids, seen %s (winner %d)" % [id, more, seen, winner])
	_check(slow.size() == 1, "%s: exactly one should be too slow, got %s" % [id, slow])
	_check(lids.all(func(m: Node3D) -> bool: return m.open and m.hole != null and not m.lid.visible and m._flag.raised), "%s: not everybody sees the hole (%s)" % [id, _holes(lids)])

func _run() -> void:
	await process_frame
	root.get_node("Places").autostart = false
	var gs := root.get_node("GameState")
	gs.reset_state()
	var nets := [_make("H"), _make("G1"), _make("G2")]
	var port: int = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 61
	_check(nets[0].host("Janek", port) == OK, "host() failed")
	nets[1].join("127.0.0.1:%d" % port, "Ola")
	nets[2].join("127.0.0.1:%d" % port, "Kuba")
	_check(await _until(func(): return nets.all(func(n: Node) -> bool: return n.players.size() == 3)), "room did not fill")
	for n: Node in nets:
		n.raid.raid_place = PLACE

	await _race(gs, nets, "gate", 1, 2)   # two guests
	await _race(gs, nets, "back", 1, 0)   # a guest and the host

	# Who arrives later (his own marks know nothing) is told by the host.
	(gs.state["picked"] as Dictionary).erase(PLACE)
	var late := _lid(nets[2], "gate")
	var other := _lid(nets[2], "east")
	var shown := await _until(func(): return late.open)
	await _quiet()
	print("  arriving later: the prised one %s, an untouched one %s" % [_holes([late]), _holes([other])])
	_check(shown and late.hole != null and not other.open, "a late comer: prised %s, untouched %s" % [_holes([late]), _holes([other])])
	_check(float(gs.state["karma"]["value"]) == -20.0, "karma %s after two lids" % gs.state["karma"]["value"])

	nets[1].leave()
	nets[2].leave()
	nets[0].leave()
	if _fails.is_empty():
		print("NET MANHOLE OK")
		quit(0)
	else:
		print("NET MANHOLE FAIL: " + "; ".join(_fails))
		quit(1)
