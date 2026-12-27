# Random loot in a joint raid (#1101): a host, a guest and a late joiner in ONE process (as net_loot_test.gd). Both
# guests came with their own seed and day and must see the host's floor, also the one who joins after midnight; a piece
# taken by a guest is gone for the others; an id from another day's roll is refused. Both start at the same entry of depot 6
# (#1157): each side's trip sees what its own _go received.
#   godot --headless --path godot -s res://test/net_loot_roll_test.gd
# Prints "NET LOOT ROLL OK" (exit 0) or "NET LOOT ROLL FAIL: <reason>" (exit 1). No scenes: floor pieces are fakes.
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const StateScript := preload("res://scripts/save_state.gd")
const LootRoll := preload("res://scripts/loot_roll.gd")
const Entries := preload("res://scripts/depot6/depot6_entries.gd")

var _fails: Array[String] = []

class FakeItem extends Node:
	var item_id := ""
	var place_id := "depot"
	var spot_id := ""
	var dropped := false
	var taken := 0
	var gone := 0
	func net_take() -> bool:
		taken += 1
		return true
	func net_gone() -> void:
		gone += 1

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _make(label: String) -> Node:
	var side := Node.new()
	side.name = label
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + label))
	var n: Node = NetScript.new()
	n.name = "Net"
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false
	return n

# A side with its own GameState (its own save: seed and day), as if on another computer.
func _own_state(net: Node, world_seed: int, day: int) -> Node:
	var gs := StateScript.new()
	root.add_child(gs)
	gs.save_path = "user://net_loot_roll_%d.json" % world_seed
	gs.state["worldSeed"] = world_seed
	gs.state["day"] = day
	net.state_sync.bind(gs)
	net.raid.trip_fn = func(_p): pass
	return gs

# What lies in the depot for somebody with this state.
func _floor_of(gs: Node) -> Array:
	var day := int(gs.state["lootDay"])
	return LootRoll.of(int(gs.state["worldSeed"]), day if day > 0 else int(gs.state["day"]))

func _piece(net: Node, id: String, item: String) -> FakeItem:
	var f := FakeItem.new()
	f.spot_id = id
	f.item_id = item
	root.add_child(f)
	net.loot.register(f)
	return f

func _run() -> void:
	await process_frame
	var hgs := root.get_node("GameState")   # the host: the autoload, which the host's checks read
	hgs.state["worldSeed"] = 111
	hgs.state["day"] = 3
	hgs.state["bag"] = []
	var h := _make("H")
	var g1 := _make("G1")
	h.state_sync.autosave = false
	h.raid.trip_fn = func(_p): pass
	var gs1 := _own_state(g1, 222, 9)
	var port: int = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 37
	_check(h.host("Janek", port) == OK, "host() failed")
	g1.join("127.0.0.1:%d" % port, "Ola")
	_check(await _until(func(): return h.players.size() == 2 and int(gs1.state["worldSeed"]) == 111), "no welcome: seed %s" % gs1.state["worldSeed"])

	# The entry each side travels with; the spoil afterwards shows the guest does not just read the host's static var.
	var entries := {}
	Entries.next = "stale"
	for side: Array in [["host", h], ["guest", g1]]:
		(side[1] as Node).raid.trip_fn = func(_p):
			entries[side[0]] = Entries.next
			Entries.next = "stale"
	_check(h.raid.propose("depot"), "no vote")
	_check(await _until(func(): return g1.raid.vote_open), "the guest heard no vote")
	g1.raid.answer(true)
	_check(await _until(func(): return g1.raid.raid_place == "depot" and h.raid.raid_place == "depot"), "the raid did not start")
	_check(not Entries.find(String(entries.get("host", ""))).is_empty() and entries.get("host") == entries.get("guest"), "depot entries: %s" % entries)
	_check(int(hgs.state["lootDay"]) == 3 and int(gs1.state["lootDay"]) == 3, "pinned days %s / %s" % [hgs.state["lootDay"], gs1.state["lootDay"]])
	var host_floor := _floor_of(hgs)
	_check(host_floor.size() > 100 and _floor_of(gs1) == host_floor, "the guest's floor is not the host's")
	_check(LootRoll.of(222, 9) != host_floor, "another seed and day roll the same, the test proves nothing")

	# midnight in the raid, then a late joiner
	hgs.state["day"] = 4
	var g2 := _make("G2")
	var gs2 := _own_state(g2, 333, 1)
	g2.join("127.0.0.1:%d" % port, "Kuba")
	_check(await _until(func(): return h.players.size() == 3 and int(gs2.state["worldSeed"]) == 111), "no welcome for the late joiner")
	_check(int(gs2.state["day"]) == 4 and int(gs2.state["lootDay"]) == 3, "late joiner: day %s, roll day %s" % [gs2.state["day"], gs2.state["lootDay"]])
	_check(_floor_of(gs2) == host_floor, "the late joiner's floor is not the host's")
	g2.raid.raid_place = "depot"

	# a guest takes a rolled piece (after midnight): gone for the host and the other guest; taken stays taken
	var light: Array = host_floor.filter(func(e: Dictionary) -> bool: return e["item"] == "bottle")
	var id: String = light[0]["id"]
	var ph := _piece(h, id, "bottle")
	var p1 := _piece(g1, id, "bottle")
	var p2 := _piece(g2, id, "bottle")
	_check(g1.loot.ask(p1), "ask() refused")
	_check(await _until(func(): return p1.taken == 1 and ph.gone >= 1 and p2.gone >= 1), "take: guest %d, host gone %d, late %d" % [p1.taken, ph.gone, p2.gone])
	_check(h.loot._taken.has(NetLoot.key_of("depot", id)), "the host does not remember the grant")
	var again := _piece(g2, id, "bottle")
	_check(g2.loot.ask(again), "ask() refused")
	_check(await _until(func(): return again.gone >= 1) and again.taken == 0, "a taken piece was given out twice")

	# a spot of the day-4 roll is not on this floor
	var fake := _piece(g1, String(LootRoll.of(111, 4)[0]["id"]), "bottle")
	_check(g1.loot.ask(fake), "ask() refused")
	_check(await _until(func(): return fake.gone >= 1) and fake.taken == 0, "a piece of another day's roll was given out")

	# leaving: the guest's own seed and day come back
	g1.leave()
	_check(await _until(func(): return int(gs1.state["worldSeed"]) == 222), "my own seed did not come back: %s" % gs1.state["worldSeed"])
	_check(int(gs1.state["day"]) == 9 and int(gs1.state["lootDay"]) == 0, "my own day %s, roll day %s" % [gs1.state["day"], gs1.state["lootDay"]])

	g2.leave()
	h.leave()
	for s: int in [222, 333]:
		DirAccess.remove_absolute("user://net_loot_roll_%d.json" % s)
	DirAccess.remove_absolute("user://save.json")
	if _fails.is_empty():
		print("NET LOOT ROLL OK")
		quit(0)
	else:
		for f in _fails:
			print("NET LOOT ROLL FAIL: ", f)
		quit(1)
