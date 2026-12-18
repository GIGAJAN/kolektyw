# Shared loot in a joint raid (#568, M3): a host and two guests in ONE process (like raid_vote_test.gd). Checks: two
# requests for the same piece = only the first wins and the piece is gone for everybody; the loser hears "too slow";
# a taken spot stays taken; a drop shows up on the other sides (and not on the dropper's), with room-wide unique ids;
# the real pickup_item.gd goes through the host; a bag that cannot hold a piece never asks; offline nothing changes.
#   godot --headless --path godot -s res://test/net_loot_test.gd
# Prints "NET LOOT OK" (exit 0) or "NET LOOT FAIL: <reason>" (exit 1). No scenes: floor pieces are fakes or bare nodes.
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const PickupScript := preload("res://scripts/pickup_item.gd")
const PLACE := "depot"
const SMALL := "medal"          # 0.05 kg
const HEAVY := "traction_motor" # 26 kg, more than any bag holds

var _fails: Array[String] = []

# A floor piece as net_loot.gd sees it: three ids, a flag and the two answers.
class FakeItem extends Node:
	var item_id := ""
	var place_id := ""
	var spot_id := ""
	var dropped := false
	var taken := 0
	var gone := 0
	func net_take() -> void:
		taken += 1
	func net_gone() -> void:
		gone += 1

# A spawner that only records what it is told to put down.
class FakeSpawner extends Node:
	var got: Array = []
	func spawn_dropped(entry: Dictionary, mine := true) -> Node3D:
		got.append([entry, mine])
		return null

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	_run()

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

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _quiet(ms := 300) -> void:
	await _until(func(): return false, ms)

func _piece(net: Node, spot: String, item := SMALL) -> FakeItem:
	var f := FakeItem.new()
	f.item_id = item
	f.place_id = PLACE
	f.spot_id = spot
	root.add_child(f)
	net.loot.register(f)
	return f

func _run() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.state["bag"] = []
	var h := _make("H")
	var g1 := _make("G1")
	var g2 := _make("G2")
	var port: int = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 11
	_check(h.host("Janek", port) == OK, "host() failed")
	g1.join("127.0.0.1:%d" % port, "Ola")
	g2.join("127.0.0.1:%d" % port, "Kuba")
	_check(await _until(func(): return h.players.size() == 3 and g1.players.size() == 3 and g2.players.size() == 3), "room did not fill")
	for n in [h, g1, g2]:
		n.raid.raid_place = PLACE   # a joint raid is on (the vote itself is raid_vote_test.gd)
	_check(NetLoot.shared(_piece(h, "probe")) == null, "offline Net autoload gave a NetLoot")   # the real autoload is offline

	# 1. Two guests ask for the same piece at the same moment: exactly one wins, it is gone for all three.
	var ph := _piece(h, "it1")
	var p1 := _piece(g1, "it1")
	var p2 := _piece(g2, "it1")
	_check(g1.loot.ask(p1) and g2.loot.ask(p2), "ask() refused with an empty bag")
	_check(await _until(func(): return p1.taken + p1.gone >= 1 and p2.taken + p2.gone >= 1 and ph.gone >= 1), "the race was not settled everywhere (%d/%d, %d/%d, %d)" % [p1.taken, p1.gone, p2.taken, p2.gone, ph.gone])
	_check(p1.taken + p2.taken == 1 and (p1.taken == 1 or p1.gone >= 1) and (p2.taken == 1 or p2.gone >= 1), "not exactly one winner: g1 %d/%d, g2 %d/%d" % [p1.taken, p1.gone, p2.taken, p2.gone])
	_check(ph.taken == 0, "the host got a piece he did not ask for")
	var loser: Node = g1 if p1.gone >= 1 else g2
	var winner: Node = g2 if p1.gone >= 1 else g1
	_check(loser.loot.last_message == h.text("lootTooSlow"), "the loser heard '%s'" % loser.loot.last_message)
	_check(winner.loot.last_message == "", "the winner heard a note")
	await process_frame

	# 2. The host is first (he asks locally): the guest who asks a moment later loses.
	ph = _piece(h, "it2")
	p1 = _piece(g1, "it2")
	_check(h.loot.ask(ph) and g1.loot.ask(p1), "ask() refused")
	_check(await _until(func(): return p1.gone >= 1 and ph.taken == 1), "host first: host %d took, guest %d gone" % [ph.taken, p1.gone])

	# 3. A taken spot stays taken: the same spot shows up again on a guest's floor and cannot be taken.
	p2 = _piece(g2, "it1")
	_check(g2.loot.ask(p2), "ask() refused")
	_check(await _until(func(): return p2.gone >= 1), "a spot taken earlier in this raid was given out twice")
	_check(p2.taken == 0, "taken twice")

	# 4. A new raid starts clean: with no raid the host forgets what was taken.
	h.raid.raid_place = ""
	await _quiet(100)
	h.raid.raid_place = PLACE
	p2 = _piece(g2, "it1")
	_check(g2.loot.ask(p2), "ask() refused")
	_check(await _until(func(): return p2.taken == 1), "the taken list was not cleared between raids")

	# 5. A bag that cannot hold the piece never asks (the usual thud), so nothing is taken from the others.
	_check(not g1.loot.ask(_piece(g1, "heavy", HEAVY)), "a 26 kg piece was asked for with a 20 kg bag")

	# 6. Drops: a guest throws a piece; the host and the other guest see it land, the dropper does not get a second one.
	var sh := FakeSpawner.new()
	var s1 := FakeSpawner.new()
	var s2 := FakeSpawner.new()
	h.loot.spawner_fn = func(_p): return sh
	g1.loot.spawner_fn = func(_p): return s1
	g2.loot.spawner_fn = func(_p): return s2
	var e1 := {"uid": "d1", "item": SMALL, "pos": [1.0, 0.0, 2.0]}
	g1.loot.claim_uid(e1)
	g1.loot.announce_drop(PLACE, e1)
	_check(await _until(func(): return sh.got.size() == 1 and s2.got.size() == 1), "a guest's drop did not reach the others (%d, %d)" % [sh.got.size(), s2.got.size()])
	_check(s1.got.is_empty(), "the dropper got his own drop twice")
	if not s2.got.is_empty():
		var seen: Dictionary = s2.got[0][0]
		_check(seen["uid"] == e1["uid"] and String(seen["item"]) == SMALL and seen["pos"] == [1.0, 0.0, 2.0], "the drop changed on the way: %s" % str(seen))
		_check(s2.got[0][1] == false, "a friend's drop was treated as mine (it would be announced again)")
	# The host throws one: both guests see it; its id differs from the guest's.
	var e2 := {"uid": "d1", "item": SMALL, "pos": [3.0, 0.0, 4.0]}
	h.loot.claim_uid(e2)
	h.loot.announce_drop(PLACE, e2)
	_check(await _until(func(): return s1.got.size() == 1 and s2.got.size() == 2), "the host's drop did not reach both guests (%d, %d)" % [s1.got.size(), s2.got.size()])
	_check(e1["uid"] != e2["uid"] and e1["uid"] != "d1", "drop ids are not unique in the room: %s %s" % [e1["uid"], e2["uid"]])
	# A made-up drop (unknown item) is ignored by the host.
	g2.loot.announce_drop(PLACE, {"uid": "x", "item": "nope", "pos": [0, 0, 0]})
	await _quiet(200)
	_check(sh.got.size() == 1 and s1.got.size() == 1, "a drop of an unknown item was relayed")
	# Somebody picks the dropped piece up: it is gone for the others (and the take is by its room-wide id).
	var d_h := _piece(h, e1["uid"])
	d_h.dropped = true
	var d_2 := _piece(g2, e1["uid"])
	d_2.dropped = true
	_check(g2.loot.ask(d_2), "ask() refused for a dropped piece")
	_check(await _until(func(): return d_2.taken == 1 and d_h.gone >= 1), "a dropped piece was not taken / removed for the host")

	# 7. The real pickup_item.gd through the host: two of them race for one spot; one bag gets it, both are freed.
	gs.state["bag"] = []
	var bag_before := (gs.state["bag"] as Array).size()
	var rh: Node = _real(h, "r1")
	var rg: Node = _real(g1, "r1")
	var wh: WeakRef = weakref(rh)
	var wg: WeakRef = weakref(rg)
	rg._on_used()
	rh._on_used()
	_check(await _until(func(): return wh.get_ref() == null and wg.get_ref() == null), "the real pieces were not both removed")
	_check((gs.state["bag"] as Array).size() == bag_before + 1, "the bag got %d pieces from one spot" % ((gs.state["bag"] as Array).size() - bag_before))

	# 8. Offline: the real piece goes straight into the bag, no host, no answer needed.
	gs.state["bag"] = []
	var solo := PickupScript.new()
	solo.item_id = SMALL
	solo.place_id = PLACE
	solo.spot_id = "solo"
	root.add_child(solo)
	solo._on_used()
	_check((gs.state["bag"] as Array).size() == 1 and solo.is_queued_for_deletion(), "an offline pickup did not go straight into the bag")

	# 9. Boost: a crouching friend's box is a 1.0 m step you can climb, a standing one is 1.5 m and the ledge climb skips him.
	var av := NetAvatar.new()
	av.setup(9, "Kuba", 1)
	root.add_child(av)
	av.in_my_place = true
	av.apply_pose("depot", Vector3.ZERO, 0.0, true)
	await _quiet(1200)
	var box: BoxShape3D = (av.get_child(av.get_child_count() - 1).get_child(0) as CollisionShape3D).shape
	_check(absf(box.size.y - 1.0) < 0.05 and not av.get_child(av.get_child_count() - 1).has_meta("no_climb"), "crouching friend box: top %.2f" % box.size.y)
	av.apply_pose("depot", Vector3.ZERO, 0.0, false)
	await _quiet(1200)
	_check(absf(box.size.y - 1.5) < 0.05 and av.get_child(av.get_child_count() - 1).has_meta("no_climb"), "standing friend box: top %.2f" % box.size.y)

	for n in [h, g1, g2]:
		if n.online:
			n.leave()
	if _fails.is_empty():
		print("NET LOOT OK")
		quit(0)
	else:
		print("NET LOOT FAIL: " + "; ".join(_fails))
		quit(1)

# The real floor piece wired to one side's NetLoot (the tests have several Nets in one process).
func _real(net: Node, spot: String) -> Node:
	var p := PickupScript.new()
	p.item_id = SMALL
	p.place_id = PLACE
	p.spot_id = spot
	p.net_loot = net.loot
	root.add_child(p)
	return p
