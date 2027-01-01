# Who dropped (#1070): a host and a guest in ONE process, the guest with his own save file, mirrored guards and a stand-in
# player. The host vanishes (closes the room, crashes, or his line just goes silent): a calm guest keeps his bag, one a
# guard had (cuffed, gripped, chased, seen a moment ago) loses the haul. The guest's own leaving pays the share of the bag that
# closing the game costs (#1266).
#   godot --headless --path godot -s res://test/net_host_drop_test.gd --fixed-fps 60
# Prints "NET HOST DROP OK" (exit 0) or "NET HOST DROP FAIL: <reason>" (exit 1). A silent line is the nearest thing here to a
# pulled cable (ENet gives up on it); two real machines cannot be checked.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const Cart := preload("res://scripts/scrap_cart.gd")
const RaidRun := preload("res://scripts/raid_run.gd")

const FILE := "user://save_hostdrop_guest.json"
const HOST_FILE := "user://save_hostdrop_host.json"
const KEPT := "Gospodarz zniknął w trakcie wypadu: zabierasz to, co masz w plecaku."
const SEEN := "Gospodarz zniknął, a strażnik miał cię na oku: łup z tej wyprawy przepadł."
const NEAR := Vector3(0, 0, -6)
const FAR := Vector3(0, 0, -300)

class Holder extends Node:
	var place_id := "depot"
	var guards: Array[GuardPatrol] = []

class FakeBrain extends Node:
	var state := "patrol"

class Shackles extends RefCounted:
	var cuffed := false
	var grabbed := false

class Senses extends RefCounted:
	var visibility := 0.2
	var noise := 0.0
	var light := 0.2
	var move := "still"
	var stance := "stand"

class Eye extends Node:
	var tick := {}
	func set_tick(t: Dictionary) -> void:
		tick = t

class FakePlayer extends Node3D:
	var cuffs := Shackles.new()
	var stealth := Senses.new()
	var ladder_active := false

var _fails: Array[String] = []
var _homes := 0
var _n := 0
var _port := 0
var host: Node
var hgs: Node
var g: Node
var gs: Node
var me: FakePlayer
var brain: FakeBrain

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	_run()

func _make(label: String, save: String) -> Node:
	var side := Node.new()
	side.name = label
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + label))
	var n: Node = NetScript.new()
	n.name = "Net"
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false
	var state: Node = GameStateScript.new()
	state.save_path = save
	n.state_sync.bind(state)
	n.state_sync.autosave = false
	n.state_sync.clock_every = 1000.0
	n.state_sync.flush_every = 0.1
	n.raid.trip_fn = func(_p: Dictionary): pass
	n.raid.home_fn = func(): _homes += 1
	n.set_meta("gs", state)
	return n

func _until(cond: Callable, ms := 6000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

# Game seconds.
func _play(secs: float) -> void:
	for i in int(secs * 60):
		await physics_frame

func _file(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

func _guard(side: Node) -> Array:
	var hold := Holder.new()
	side.get_parent().add_child(hold)
	var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.0, "start": 0,
		"route": [{"x": 0, "z": 0, "pause_s": 1000.0, "look_yaw": 0}]}
	var guard := GuardPatrol.create(def, GameData.load_data("depot6/guards")["tuning"], true)
	guard.drive_enabled = false
	guard.collision_layer = 0
	guard.collision_mask = 0
	hold.guards.append(guard)
	hold.add_child(guard)
	return [hold, guard]

# A room, and both out on the raid; the guest has a medal he brought and a cord he found there.
func _raid() -> void:
	_n += 1
	_homes = 0
	_port += 1
	DirAccess.remove_absolute(HOST_FILE)
	host = _make("H%d" % _n, HOST_FILE)
	hgs = host.get_meta("gs")
	hgs.state["inventory"] = [{"item": "stone", "count": 1}]
	_check(host.host("Janek", _port) == OK, "host() failed")
	var mine: Node = GameStateScript.new()
	mine.save_path = FILE
	mine.state["money"] = 11
	mine.state["bag"] = ["medal"]
	mine.save_game()
	mine.free()
	g = _make("G%d" % _n, FILE)
	gs = g.get_meta("gs")
	gs.load_game()
	g.join("127.0.0.1:%d" % _port, "Ola")
	_check(await _until(func(): return gs.net_guest and host.players.size() == 2), "the guest did not get in")
	me = FakePlayer.new()
	g.get_parent().add_child(me)
	var eye := Eye.new()
	eye.name = "StealthEye"
	me.add_child(eye)
	me.position = Vector3.ZERO
	g.guards_sync.player_fn = func(): return me
	host.raid.propose("depot")
	await _until(func(): return g.raid.vote_open)
	g.raid.answer(true)
	_check(await _until(func(): return g.raid.raid_place == "depot" and host.raid.raid_place == "depot"), "the raid did not start")
	var h := _guard(host)
	brain = FakeBrain.new()
	brain.name = "Brain"
	(h[1] as Node).add_child(brain)
	(h[1] as Node3D).position = FAR
	var c := _guard(g)
	(c[1] as Node3D).position = FAR
	host.guards_sync.arrived(h[0])
	g.guards_sync.arrived(c[0])
	host.set_meta("guard", h[1])
	gs.bag_add("extension_cord")
	await _play(0.6)

func _host_guard(at: Vector3, state: String) -> void:
	(host.get_meta("guard") as Node3D).position = at
	brain.state = state
	await _play(0.4)

# The three ways a host goes.
func _close() -> void:
	host.leave()

func _crash() -> void:
	host.state_sync.bind(null)
	host._peer.close()

func _silent() -> void:
	(g._peer as ENetMultiplayerPeer).get_peer(1).set_timeout(32, 400, 800)
	host.state_sync.bind(null)
	host.online = false
	host.is_host = false
	host.multiplayer.multiplayer_peer = null

func _ended() -> void:
	_check(await _until(func(): return not gs.net_guest, 40000), "the guest never noticed")
	await _play(0.1)

# The result, the file on disk and the line on screen.
func _expect(what: String, bag: Array, line: String) -> void:
	var f := _file(FILE)
	print("  %s: bag %s, file %s, '%s'" % [what, str(gs.state["bag"]), str(f.get("bag")), g.state_sync.last_message])
	_check(gs.state["bag"] == bag, "%s: bag %s, want %s" % [what, str(gs.state["bag"]), str(bag)])
	_check(f.get("bag") == bag and f.get("place") == "plots", "%s: file bag %s at %s" % [what, str(f.get("bag")), f.get("place")])
	_check(int(f.get("money", -1)) == 11 and int(gs.state["money"]) == 11, "%s: the host's money got in" % what)
	_check(gs.state["place"] == "plots" and _homes == 1, "%s: place %s, taken home %d times" % [what, gs.state["place"], _homes])
	_check(g.state_sync.last_message == line, "%s: line '%s'" % [what, g.state_sync.last_message])
	var shelf: Array = hgs.state["inventory"]
	_check(shelf.size() == 1 and shelf[0]["item"] == "stone", "%s: the host's shelf took the guest's things: %s" % [what, str(shelf)])

func _drop() -> void:
	g.get_parent().free()
	host.get_parent().free()
	await _play(0.1)

const HAUL: Array = ["medal", "extension_cord"]
const HOME: Array = ["medal"]

func _run() -> void:
	await process_frame
	await process_frame
	root.get_node("Places").autostart = false
	_port = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 60 + OS.get_process_id() % 300
	var keep: Dictionary = GameData.load_data("net")["GUEST_KEEP"]
	_check(float(keep["seenMemoryS"]) == 20.0, "the window is %s s, not 20" % keep["seenMemoryS"])
	keep["seenMemoryS"] = 2.0   # the shared cache: shorter so the test need not wait 20 s

	for way: Array in [["closed", _close], ["crashed", _crash], ["silent", _silent]]:
		await _raid()
		await (way[1] as Callable).call()
		await _ended()
		_expect("calm, host %s" % way[0], HAUL, KEPT)
		await _drop()

	await _raid()
	me.cuffs.cuffed = true
	_close()
	await _ended()
	_expect("cuffed", HOME, SEEN)
	await _drop()

	await _raid()
	g.guards_sync._grips = {0: [me, 0.5]}   # a dog has hold of him
	_close()
	await _ended()
	_expect("a dog's grip", HOME, SEEN)
	await _drop()

	await _raid()
	await _host_guard(NEAR, "chase")
	_close()
	await _ended()
	_expect("chased", HOME, SEEN)
	await _drop()

	await _raid()
	await _host_guard(FAR, "chase")   # a friend's chase, the other end of the yard
	_close()
	await _ended()
	_expect("a chase far away", HAUL, KEPT)
	await _drop()

	await _raid()
	me.stealth.visibility = 0.9
	(me.get_node("StealthEye") as Eye).tick = {"vis": 50.0, "noise": 101.0}
	await _play(0.2)
	(me.get_node("StealthEye") as Eye).tick = {}
	_close()
	await _ended()
	_expect("seen just now", HOME, SEEN)
	await _drop()

	await _raid()
	await _host_guard(NEAR, "chase")
	await _host_guard(FAR, "patrol")
	await _play(1.0)   # about 1.4 s calm, window 2 s
	_close()
	await _ended()
	_expect("calm 1.4 s after a chase", HOME, SEEN)
	await _drop()

	await _raid()
	await _host_guard(NEAR, "chase")
	await _host_guard(FAR, "patrol")
	await _play(2.5)
	_close()
	await _ended()
	_expect("calm 2.9 s after a chase", HAUL, KEPT)
	await _drop()

	# The pulled cable: chased, the line goes silent, he stands off and waits well past the window before it is given up.
	await _raid()
	await _host_guard(NEAR, "chase")
	await _silent()
	(g._peer as ENetMultiplayerPeer).get_peer(1).set_timeout(32, 30000, 60000)
	me.position = Vector3(100, 0, 0)
	await _play(4.0)
	_check(gs.net_guest, "the line was given up too early for the check")
	(g._peer as ENetMultiplayerPeer).get_peer(1).set_timeout(32, 400, 800)
	await _ended()
	_expect("chased, cable pulled, waited it out", HOME, SEEN)
	await _drop()

	# His own leaving: menu, and closing the window.
	await _raid()
	_mark("depot")
	g.leave()
	await _play(0.2)
	var left := HAUL.size() - roundi(HAUL.size() * float(GameData.load_data("raid")["RAID"]["failDropShare"]))
	var f := _file(FILE)
	print("  left by the menu: bag %s, file %s, '%s'" % [str(gs.state["bag"]), str(f.get("bag")), g.state_sync.last_message])
	_check(gs.state["bag"].size() == left and f.get("bag") == gs.state["bag"] and f.get("raidOn") == "" and _homes == 1
			and g.state_sync.last_message.begins_with("Wyszedłeś w środku wyprawy."),
			"left by the menu: bag %s, file %s, homes %d, '%s'" % [str(gs.state["bag"]), str(f), _homes, g.state_sync.last_message])
	await _drop()

	await _raid()
	_mark("depot")
	g.state_sync.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_check(_file(FILE).get("bag") == HAUL and _file(FILE).get("raidOn") == "depot", "closed the window: file %s" % str(_file(FILE)))
	await _drop()

	await _cart()
	await _at_home()

	if _fails.is_empty():
		print("NET HOST DROP OK")
		quit(0)
	else:
		print("NET HOST DROP FAIL: " + "; ".join(_fails))
		quit(1)

# What RaidRun does at the start of a raid (this test has no raid scene).
func _mark(place: String) -> void:
	RaidRun.as_player = true
	RaidRun.mark_raid(gs, place)
	RaidRun.as_player = false

# What he put on the cart is the room's: it is not in his bag, and only the host's save has it.
func _cart() -> void:
	await _raid()
	var carts: Array = []
	for side: Array in [[host, hgs], [g, gs]]:
		var world := SubViewport.new()
		world.own_world_3d = true
		(side[0] as Node).get_parent().add_child(world)
		var cart := Cart.placed("plots") as CharacterBody3D
		cart.set("net_loot", side[0].loot)
		cart.set("gs_node", side[1])
		world.add_child(cart)
		carts.append(cart)
	await _play(0.5)
	gs.bag_remove_at(0)   # off his back...
	_check(carts[1].add_item("medal"), "the guest could not load the cart")
	_check(await _until(func(): return carts[0].load_ids == ["medal"]), "the host does not see the load")
	host.leave()
	await _ended()
	_expect("a piece on the cart", ["extension_cord"], KEPT)
	hgs.save_game()
	var entry: Dictionary = (_file(HOST_FILE).get("cart", {}) as Dictionary).get("plots", {})
	print("  cart case: the host's save keeps on its cart %s" % str(entry.get("load")))
	_check(entry.get("load") == ["medal"], "the host's save: cart %s" % str(entry))
	await _drop()

func _at_home() -> void:
	await _raid()
	host.raid.finish("clean", 10.0)
	g.raid.finish("clean", 10.0)
	_check(await _until(func(): return g.raid.raid_place == "" and host.raid.raid_place == ""), "the raid did not end")
	await _play(0.3)
	_homes = 0
	host.leave()
	await _ended()
	_check(gs.state["bag"] == HAUL and _file(FILE).get("bag") == HAUL and _homes == 0 and g.state_sync.last_message == "",
			"at home: bag %s, homes %d, '%s'" % [str(gs.state["bag"]), _homes, g.state_sync.last_message])
	print("  dropped at home: bag %s, no line" % str(gs.state["bag"]))
	await _drop()
