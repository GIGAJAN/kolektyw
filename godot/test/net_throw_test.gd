# Thrown things in a joint raid (#759: throwing.gd, net_loot.gd "thrown things"): a host and a guest in ONE process, each with his
# own world (physics of its own) and player. Checks: a throw of either side flies on the other too and lands at the same spot; a
# guest's stone, bottle and sausage act on the host's guard and dog; a can leaves one pickup, gone for both when either takes it;
# only the thrower's bag loses the thing; alone it works as before; the kiosk's last piece bought by both goes to one of them.
# The guard and dog groups are shared by the two sides only here (one process), so for what a guest's throw does to them the
# guest's own copy is removed at once: whatever happens then came from the host's copy.
#   godot --headless --path godot -s res://test/net_throw_test.gd --fixed-fps 60
# Prints "NET THROW OK" (exit 0) or "NET THROW FAIL: <reasons>" (exit 1). Sound and lag cannot be checked here.
extends SceneTree

const Fixture := preload("res://test/fixtures/testBuilding/fixture.gd")
const GameData := preload("res://scripts/game_data.gd")
const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const PickupSpawnerScript := preload("res://scripts/pickup_spawner.gd")
const PickupScript := preload("res://scripts/pickup_item.gd")
const Shop := preload("res://scripts/shop_logic.gd")
const PLACE := "testBuilding"

var _fails: Array[String] = []
var _gs: Node

# One computer of the two: its network, its world and its player.
class Pc:
	var net: Node
	var gs: Node   # its own cellar (shared state only; bags go through the one /root/GameState)
	var world: Node3D
	var player: CharacterBody3D
	var cam: Camera3D
	var throwing: Throwing
	var spawner: Node3D

	func flying() -> Array:
		return world.get_children().filter(func(n): return n is ThrownStone and not n.is_queued_for_deletion())

	func pickups() -> Array:
		return spawner.get_children().filter(func(n): return n.get_script() == PickupScript and n.dropped and not n.is_queued_for_deletion())

func _initialize() -> void:
	Fixture.register()
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await physics_frame
		await process_frame
	return cond.call()

func _side(label: String) -> Pc:
	var s := Pc.new()
	var holder := Node.new()
	holder.name = label
	root.add_child(holder)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + label))
	s.net = NetScript.new()
	s.net.name = "Net"
	s.net.skip_upnp = true
	holder.add_child(s.net)
	s.net.get_node("NetView").send_local = false
	s.gs = GameStateScript.new()
	s.net.state_sync.bind(s.gs)
	s.net.state_sync.autosave = false
	s.net.state_sync.flush_every = 0.2
	var view := SubViewport.new()
	view.own_world_3d = true
	holder.add_child(view)
	s.world = Node3D.new()
	view.add_child(s.world)
	var floor_ := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(160, 1, 160)
	cs.shape = bs
	floor_.add_child(cs)
	floor_.position = Vector3(0, -0.5, 0)
	s.world.add_child(floor_)
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-75, 0, -75), Vector3(75, 0, -75), Vector3(75, 0, 75), Vector3(-75, 0, 75)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	s.world.add_child(region)
	s.player = CharacterBody3D.new()
	s.player.position = Vector3(0, 0, 40) if label == "H" else Vector3(6, 0, 40)
	s.cam = Camera3D.new()
	s.cam.position = Vector3(0, 1.6, 0)
	s.player.add_child(s.cam)
	s.world.add_child(s.player)
	s.throwing = Throwing.new()
	s.player.add_child(s.throwing)
	s.throwing.setup(s.player, s.cam)
	s.spawner = PickupSpawnerScript.new()
	s.spawner.name = "Pickups"
	s.spawner.place_id = PLACE
	s.spawner.net_loot = s.net.loot
	s.world.add_child(s.spawner)
	s.net.loot.player_fn = func(place): return s.player if place == PLACE else null
	s.net.loot.spawner_fn = func(_p): return s.spawner
	return s

# A throw from the bag, as the key does it: `held` of the full wind-up.
func _throw(s: Pc, what: String, held: float) -> ThrownStone:
	(_gs.state["bag"] as Array).append(what)
	s.throwing.begin(what)
	s.throwing.charge = held * float(Throwing.spec(what)["chargeSeconds"])
	return s.throwing.release() as ThrownStone

# The other side's copy of a throw, once it is there (null = it never came).
func _copy(s: Pc) -> ThrownStone:
	if not await _until(func(): return not s.flying().is_empty()):
		return null
	return s.flying()[0]

# Both fly to the end; how far apart they came down.
func _both(what: String, a: ThrownStone, b: ThrownStone) -> float:
	await _until(func(): return a.has_landed and b.has_landed)
	if not (a.has_landed and b.has_landed):
		_check(false, "%s did not land on both sides" % what)
		return INF
	var off := a.land_pos.distance_to(b.land_pos)
	print("%s: thrower %s, friend %s, %.3f m apart" % [what, a.land_pos, b.land_pos, off])
	_check(off < 0.3, "%s came down %.2f m apart" % [what, off])
	return off

func _sweep(sides: Array) -> void:
	for s: Pc in sides:
		for t in s.flying():
			t.free()

func _guard(s: Pc, pos: Vector3) -> GuardBrain:
	var g := GuardPatrol.create({"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0,
		"route": [{"x": pos.x, "z": pos.z, "pause_s": 1000.0, "look_yaw": 0}]}, GameData.load_data("depot6/guards")["tuning"], true)
	s.world.add_child(g)
	g.drive_enabled = false
	var brain := GuardBrain.attach(g)
	brain.set_physics_process(false)
	brain.cfg["arrivalGrace"] = 0.0
	return brain

func _run() -> void:
	await process_frame
	_gs = root.get_node("GameState")
	_gs.state["bag"] = []
	var h := _side("H")
	var g := _side("G1")
	await _frames(5)
	var map := h.world.get_world_3d().navigation_map
	await _until(func(): return NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, Vector3(4, 0, 22)).distance_to(Vector3(4, 0, 22)) < 1.0, 20000)
	root.get_node("Places").current = PLACE   # after the autoload has settled on the start scene

	# ---- alone: no room, nothing to send, it flies and lands as before
	var lone := _throw(h, "stone", 0.5)
	_check(lone != null and await _until(func(): return lone.has_landed), "a throw alone did not land")
	_check(g.flying().is_empty() and _gs.state["bag"].is_empty(), "a throw alone reached the other side or stayed in the bag")
	_sweep([h, g])
	for s: Pc in [h, g]:
		s.throwing.net_loot = s.net.loot   # from here on the room (without it: the real Net autoload, offline)

	var port := int(GameData.load_data("net")["NET"]["port"]) + 23
	_check(h.net.host("Janek", port) == OK, "host() failed")
	g.net.join("127.0.0.1:%d" % port, "Ola")
	_check(await _until(func(): return g.net.players.size() == 2 and g.gs.net_guest), "the room did not fill")
	for s: Pc in [h, g]:
		s.net.raid.raid_place = PLACE   # a joint raid is on (the vote: raid_vote_test.gd)

	# ---- the same flight on both sides, either way, and only the thrower's bag changes
	for pair: Array in [[g, h, "guest's stone"], [h, g, "host's stone"]]:
		_gs.state["bag"] = ["stone"]
		var mine := _throw(pair[0], "stone", 0.8)
		var theirs := await _copy(pair[1])
		_check(theirs != null, "%s never showed up on the other side" % pair[2])
		if theirs != null:
			await _both(pair[2], mine, theirs)
		_check(_gs.state["bag"] == ["stone"], "%s: one stone should be left in the bag, got %s" % [pair[2], str(_gs.state["bag"])])
		_check(pair[0].flying().size() == 1 and pair[1].flying().size() == 1, "%s: one flying thing on each side expected" % pair[2])
		_sweep([h, g])

	# ---- a guest's stone turns the host's guard
	_gs.state["bag"] = []
	var man := _guard(h, Vector3(6, 0, 24))
	await _frames(3)
	_throw(g, "stone", 0.8).free()
	var heard := await _copy(h)
	_check(heard != null and await _until(func(): return heard.has_landed), "the host's copy of the guest's stone did not land")
	_check(man.state == "check" and heard != null and man._check_pos.distance_to(heard.land_pos) < 0.1, "the host's guard should go to look where the guest's stone fell (%s)" % man.state)
	_sweep([h, g])

	# ---- a guest's bottle on his head
	man.set_state("patrol")
	var aim := Throwing.launch(g.cam, [], 0.5, 0.0, "bottle")   # the same maths, to know where the head must be
	var p: Vector3 = aim.get_meta("start")
	var v := aim.velocity
	aim.free()
	for i in 18:
		v.y -= float(Throwing.spec("bottle")["gravity"]) / 60.0
		p += v / 60.0
	man.guard.global_position = p - Vector3.UP * man.guard.model.eye_height()
	await _frames(2)
	_throw(g, "bottle", 0.5).free()
	_check(await _until(func(): return man.state == "stagger"), "the guest's bottle on his head should stagger the host's guard (%s)" % man.state)
	_check(man._thrown_from.distance_to(g.player.global_position) < 0.1, "he should remember where the guest threw from, not %s" % man._thrown_from)
	man.guard.free()
	_sweep([h, g])

	# ---- a guest's sausage takes the host's dog
	var keeper := _guard(h, Vector3(-4, 0, 22))
	keeper.guard.remove_from_group("guard")
	var dog := DogBrain.attach(keeper.guard)
	dog.set_physics_process(false)
	await _frames(3)
	_throw(g, "sausage", 0.7).free()
	var meal := await _copy(h)
	_check(meal != null and await _until(func(): return meal.has_landed), "the host's copy of the guest's sausage did not land")
	_check(dog.state == "sausage" and meal != null and dog.lure_pos.distance_to(meal.land_pos) < 0.1, "the host's dog should go for the guest's sausage (%s)" % dog.state)
	_sweep([h, g])
	keeper.guard.free()

	# ---- the can: one pickup for both, whoever threw, gone for both when either takes it
	for pair: Array in [[g, h, h, "guest threw, host takes"], [h, g, g, "host threw, guest takes"], [g, h, g, "guest threw and takes"]]:
		_gs.state["bag"] = []
		var thrower: Pc = pair[0]
		var other: Pc = pair[1]
		var taker: Pc = pair[2]
		var can := _throw(thrower, "tin_can", 0.6)
		if thrower == g:
			# One process, one save: the guest's own "dropped" list must not look like the host's (which refuses a drop it knows).
			(can as ThrownCan).rested.connect(func(pickup):
				var list: Array = _gs.state["dropped"][PLACE]
				for e in list.duplicate():
					if e["uid"] == pickup.spot_id:
						list.erase(e))
		var twin := await _copy(other)
		_check(twin != null, "%s: the can never showed up on the other side" % pair[3])
		if twin != null:
			await _both("can (%s)" % pair[3], can, twin)
		_check(await _until(func(): return h.flying().is_empty() and g.flying().is_empty(), 8000), "%s: the cans did not come to rest" % pair[3])
		await _frames(20)
		_check(h.pickups().size() == 1 and g.pickups().size() == 1, "%s: one can to pick up on each side expected (%d, %d)" % [pair[3], h.pickups().size(), g.pickups().size()])
		_check(_gs.state["bag"].is_empty(), "%s: the bag should be empty after the throw: %s" % [pair[3], str(_gs.state["bag"])])
		if taker.pickups().size() == 1:
			taker.pickups()[0]._on_used()
			_check(await _until(func(): return h.pickups().is_empty() and g.pickups().is_empty()), "%s: the can stayed on a floor (%d, %d)" % [pair[3], h.pickups().size(), g.pickups().size()])
			_check(_gs.state["bag"] == ["tin_can"], "%s: one can in the taker's bag expected: %s" % [pair[3], str(_gs.state["bag"])])

	# ---- the kiosk's last splint, bought by both before either hears of the other: the host's buy stands
	for s: Pc in [h, g]:
		s.net.raid.raid_place = ""
	h.gs.state["money"] = 500
	await _until(func(): return int(g.gs.state["money"]) == 500)
	_check(Shop.stock(h.gs, "splint") == 1 and Shop.stock(g.gs, "splint") == 1, "the test expects one splint a day")
	var had: int = g.gs.count_item("splint")
	_check(Shop.buy(h.gs, "splint") == "" and Shop.buy(g.gs, "splint") == "", "both should get as far as buying")
	h.net.state_sync.flush()   # what save_game() does on a real computer
	g.net.state_sync.flush()
	await _until(func(): return g.gs.count_item("splint") == had + 1 and int(g.gs.state["money"]) == int(h.gs.state["money"]))
	await _frames(30)
	var price := Shop.price("splint")
	_check(h.gs.count_item("splint") == had + 1 and g.gs.count_item("splint") == had + 1, "the stash should hold one new splint (host %d, guest %d)" % [h.gs.count_item("splint"), g.gs.count_item("splint")])
	_check(int(h.gs.state["money"]) == 500 - price and int(g.gs.state["money"]) == 500 - price, "one splint should be paid for (host %d, guest %d)" % [int(h.gs.state["money"]), int(g.gs.state["money"])])
	_check(int((h.gs.state["shop"]["sold"].values()[0] as Dictionary)["splint"]) == 1, "more was sold than the shelf held")

	g.net.leave()
	h.net.leave()
	await _frames(10)
	print("NET THROW OK" if _fails.is_empty() else "NET THROW FAIL: %s" % "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)
