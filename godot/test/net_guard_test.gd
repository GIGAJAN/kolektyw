# Shared guards and dogs (#910): a host and a guest in ONE process, each with the real depot 6 guards (data/depot6/guards.json,
# depot6_guards.gd) on a flat floor. Checks: the guest builds no brain and gets the host's dogs; a patrolling guard and his dog
# stay within 0.5 m and 20 degrees of the host's for 10 s, corners included; a stagger, a dog let go and called back and a jump
# of 10 m arrive; with the bag open and a room open the game goes on (our player held, Tab still closes), alone it pauses.
#   godot --headless --path godot -s res://test/net_guard_test.gd --fixed-fps 60
# Prints "NET GUARD OK" (exit 0) or "NET GUARD FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const NetScript := preload("res://scripts/net.gd")
const BagWindow := preload("res://scripts/bag_window.gd")
const Controls := preload("res://scripts/controls.gd")
const FPS := 60
const MAX_APART := 0.5
const MAX_TURNED := 20.0

var _fails: Array[String] = []

# What depot6_guards.gd needs of the builder: a walkable mesh that says it is ready.
class FakeBuilder extends Node3D:
	var nav := Depot6Nav.new()
	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			nav.free()   # never in the tree

# Something in the place that listens for keys, as the arms or the map do.
class Listener extends Node:
	func _input(_e: InputEvent) -> void:
		pass

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	_run()

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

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

func _until(cond: Callable, seconds := 5.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end and not cond.call():
		await process_frame
	return cond.call()

# Game frames till cond holds (-1: not within `limit`).
func _wait(cond: Callable, limit: int) -> int:
	for i in limit + 1:
		if cond.call():
			return i
		await physics_frame
	return -1

func _floor() -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(400, 1, 400)
	cs.shape = bs
	b.add_child(cs)
	b.position = Vector3(0, -0.5, 0)
	root.add_child(b)
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-200, 0, -200), Vector3(200, 0, -200), Vector3(200, 0, 200), Vector3(-200, 0, 200)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	root.add_child(region)
	var map := root.get_world_3d().navigation_map
	var at := Vector3(13, 0, 32)
	for i in 600:
		if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, at).distance_to(at) < 1.0:
			return
		await physics_frame

func _guards(net: Node) -> Depot6Guards:
	var builder := FakeBuilder.new()
	builder.nav.ready_ok = true
	net.get_parent().add_child(builder)
	var g := Depot6Guards.new()
	g.net_guards = net.guards_sync
	g.start(builder)
	return g

# {apart (m), turned (deg)} of the guest's copy against the host's.
func _off(a: Node3D, b: Node3D) -> Vector2:
	return Vector2(a.global_position.distance_to(b.global_position), rad_to_deg(absf(angle_difference(a.rotation.y, b.rotation.y))))

func _run() -> void:
	await process_frame
	var net_data := GameData.load_data("net")
	var h := _make("H")
	var c := _make("G1")
	var port := int(net_data["NET"]["port"]) + 53
	_check(h.host("Janek", port) == OK, "host() failed")
	c.join("127.0.0.1:%d" % port, "Ola")
	_check(await _until(func(): return h.players.size() == 2 and c.players.size() == 2), "room did not fill")
	for n in [h, c]:
		n.raid.raid_place = "depot"
	await _floor()
	Depot6Guards.dog_chance_override = 1.0
	Depot6Guards.dog_seed = 910
	Depot6Guards.place_seed = 1117   # the host's draw of places (#1117); the guest draws none and copies him
	var hg := _guards(h)
	var cg := _guards(c)
	Depot6Guards.dog_chance_override = -1.0
	Depot6Guards.dog_seed = -1
	Depot6Guards.place_seed = -1
	_check(hg.places.size() == 4 and cg.places.is_empty(), "places drawn: host %s, guest %s" % [hg.places, cg.places])
	_check(hg.done and cg.done and hg.guards.size() == 4 and cg.guards.size() == 4, "guards not spawned: %d / %d" % [hg.guards.size(), cg.guards.size()])
	_check(hg.brains.size() == 4 and hg.duos.size() == 1 and cg.brains.is_empty() and cg.duos.is_empty(), "brains: host %d, guest %d" % [hg.brains.size(), cg.brains.size()])
	_check(hg.dogs.size() == 2, "host dogs: %d" % hg.dogs.size())
	_check(await _wait(func(): return cg.dogs.size() == hg.dogs.size(), 60) >= 0, "dog count: host %d, guest %d" % [hg.dogs.size(), cg.dogs.size()])
	for d in cg.dogs:
		_check(not d.is_physics_processing(), "a guest's dog thinks")
	for g in cg.guards:
		_check(not g.drive_enabled and g.get_node_or_null("Brain") == null, "a guest's guard is not a puppet")
	if _fails.is_empty():
		await _follow(h, hg, cg)
		await _events(hg, cg)
		await _pair(hg, cg)
		await _bag(hg, cg)
	for n in [c, h]:
		n.leave()
		n.get_parent().queue_free()
	await process_frame
	if _fails.is_empty():
		print("NET GUARD OK")
		quit(0)
	else:
		print("NET GUARD FAIL: %s" % "; ".join(_fails))
		quit(1)

# 1. 10 s of patrol, with a right-angle corner for both guards half-way: the worst gap at any frame.
func _follow(h: Node, hg: Depot6Guards, cg: Depot6Guards) -> void:
	await _frames(FPS)
	var sync: Node = h.guards_sync
	var own: Array = GameData.load_data("depot6/guards")["guards"][2]["route"]   # where the guest's C would stand by himself
	var start := Vector2(float(own[18]["x"]), float(own[18]["z"]))
	var far := Vector2(cg.guards[2].global_position.x, cg.guards[2].global_position.z).distance_to(start)
	print("places %s: the guest's C is %.2f m from the host's, %.1f m from his own start" % [hg.places, cg.guards[2].global_position.distance_to(hg.guards[2].global_position), far])
	_check(far > 3.0 and cg.guards[2].global_position.distance_to(hg.guards[2].global_position) < MAX_APART, "the guest is not where the host's guards are")
	var bytes0: int = sync.sent_bytes
	var sent0: int = sync.sent_count
	var peer := h.multiplayer.multiplayer_peer as ENetMultiplayerPeer
	peer.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)
	var worst := {"guard": Vector2.ZERO, "dog": Vector2.ZERO}
	var moved := [0.0, 0.0]
	var was := [hg.guards[0].global_position, hg.guards[1].global_position]
	for f in 10 * FPS:
		if f == 5 * FPS:
			for g in hg.guards:
				var f0: Vector3 = g.forward()
				g.go_to(g.global_position + Vector3(-f0.z, 0.0, f0.x) * 12.0)
		await physics_frame
		for i in 4:
			var a := _off(hg.guards[i], cg.guards[i])
			worst["guard"] = Vector2(maxf(worst["guard"].x, a.x), maxf(worst["guard"].y, a.y))
		for i in 2:   # the two with dogs
			var b := _off(hg.dogs[i], cg.dogs[i])
			worst["dog"] = Vector2(maxf(worst["dog"].x, b.x), maxf(worst["dog"].y, b.y))
			moved[i] += hg.guards[i].global_position.distance_to(was[i])
			was[i] = hg.guards[i].global_position
	var wire := peer.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)
	print("patrol 10 s: host guards walked %.1f / %.1f m" % [moved[0], moved[1]])
	print("max gap guard %.2f m, %.1f deg; dog %.2f m, %.1f deg" % [worst["guard"].x, worst["guard"].y, worst["dog"].x, worst["dog"].y])
	print("sent: %d messages, %d B each on average, %d B/s per guest (%d B/s on the wire with everything)" % [
			(sync.sent_count - sent0), (sync.sent_bytes - bytes0) / maxi(1, sync.sent_count - sent0), (sync.sent_bytes - bytes0) / 10, int(wire / 10.0)])
	_check(moved[0] > 5.0 and moved[1] > 5.0, "the host's guards did not walk")
	for k in worst:
		_check(worst[k].x < MAX_APART, "%s %.2f m apart" % [k, worst[k].x])
		_check(worst[k].y < MAX_TURNED, "%s %.1f degrees apart" % [k, worst[k].y])
	for i in 2:
		_check(cg.guards[i].model.get_state() == hg.guards[i].model.get_state(), "guard %d pose %s / %s" % [i, hg.guards[i].model.get_state(), cg.guards[i].model.get_state()])
		_check(cg.guards[i].model.is_torch_on() == hg.guards[i].model.is_torch_on(), "torch differs")

# 2. What must arrive: the stagger, the dog let go and called back, the guard's torch and gaze, a jump.
func _events(hg: Depot6Guards, cg: Depot6Guards) -> void:
	var brain := hg.brains[0]
	brain.age = 100.0
	_check(brain.stagger(hg.guards[0].global_position - hg.guards[0].forward() * 5.0), "the host's guard did not stagger")
	var n := await _wait(func(): return cg.guards[0].model.get_state() == "stagger" and cg.guards[0].get_meta("brain_state") == "stagger", FPS)
	print("stagger on the guest after %.2f s" % (n / float(FPS)))
	_check(n >= 0 and n <= int(0.3 * FPS), "stagger not on the guest within 0.3 s")

	var quarry := Node3D.new()
	root.add_child(quarry)
	quarry.global_position = hg.dogs[1].global_position + Vector3(0.0, 0.0, 25.0)
	_check(hg.dogs[1].let_go(quarry), "the host's dog was not let go")
	n = await _wait(func(): return cg.dogs[1].state == "loose" and cg.dogs[1].is_off_lead(), FPS)
	_check(n >= 0 and n <= int(0.3 * FPS), "the loose dog did not reach the guest within 0.3 s")
	var apart := 0.0
	for f in 2 * FPS:
		await physics_frame
		apart = maxf(apart, _off(hg.dogs[1], cg.dogs[1]).x)
	print("loose dog on the guest after %.2f s; running, max gap %.2f m; pose %s / %s" % [n / float(FPS), apart, hg.dogs[1].model.mode, cg.dogs[1].model.mode])
	_check(apart < 1.0, "the running dog is %.2f m behind" % apart)
	_check(not (cg.dogs[1].get_node("Lead") as Node3D).visible, "the guest still draws the lead of a loose dog")
	hg.dogs[1].call_back()
	n = await _wait(func(): return cg.dogs[1].state == "return", FPS)
	_check(n >= 0 and n <= int(0.3 * FPS), "called back: not on the guest within 0.3 s")
	quarry.queue_free()

	hg.guards[1].model.set_torch(false)
	var look := hg.guards[1].global_position + Vector3(3.0, 1.0, 3.0)
	hg.guards[1].model.look_at_point(look)
	await _frames(12)
	_check(not cg.guards[1].model.is_torch_on(), "torch off did not arrive")
	_check(cg.guards[1].model.look_target() != null, "where he looks did not arrive")

	hg.guards[1].global_position += Vector3(10.0, 0.0, 0.0)
	n = await _wait(func(): return _off(hg.guards[1], cg.guards[1]).x < MAX_APART, FPS)
	_check(n >= 0 and n <= int(0.2 * FPS), "a 10 m jump did not arrive at once")

# The second pair (#1105): the old one's smoke and his "join" reach the guest, each with its own line.
func _pair(hg: Depot6Guards, cg: Depot6Guards) -> void:
	var duo := hg.duos[0]
	for br in hg.brains:
		br.age = 100.0
	duo.old.set_state("patrol")
	duo.young.set_state("patrol")
	var copy := cg.guards[3]
	duo.start_smoke()
	var pose := "smoke" if GuardPose.STATE_WEIGHTS.has("smoke") else "idle"
	var n := await _wait(func(): return copy.model.get_state() == pose and _bubble_is(copy, "smoke"), FPS)
	_check(n >= 0 and n <= int(0.3 * FPS), "the smoke (%s, its line) not on the guest: pose %s" % [pose, copy.model.get_state()])
	duo.young.send_to_check(duo.young.guard.global_position + Vector3(0.0, 0.0, 30.0))
	n = await _wait(func(): return duo.old.state == "join", 4 * FPS)
	_check(n >= 0, "the host's old one did not join (%s / %s)" % [duo.old.state, duo.young.state])
	n = await _wait(func(): return copy.get_meta("brain_state") == "join" and _bubble_is(copy, "join"), FPS)
	_check(n >= 0 and n <= int(0.3 * FPS), "join (state %s and its line) not on the guest" % copy.get_meta("brain_state"))
	print("the pair on the guest: smoke pose '%s', join, lines '%s'" % [pose, (copy.get_node("Says") as Label3D).text])

# Whether the guest's copy shows one of Musor's lines of this kind, Russian over Polish.
func _bubble_is(g: GuardPatrol, key: String) -> bool:
	var say := g.get_node_or_null("Says") as Label3D
	if say == null or not say.visible:
		return false
	var sub := say.get_node_or_null("Pl") as Label3D
	return sub != null and (GameData.load_data("guards")["DUO_LINES"]["musor"][key] as Array).any(
			func(l: Dictionary) -> bool: return l["ru"] == say.text and l["pl"] == sub.text)

# 3. The bag: a room open = the game goes on and our player is held; alone it pauses.
func _bag(hg: Depot6Guards, cg: Depot6Guards) -> void:
	var autoload := root.get_node("Net")
	autoload.get_node("NetView").send_local = false   # it is only made to look online
	var place := Node3D.new()
	root.add_child(place)
	var player := Node3D.new()
	place.add_child(player)
	var ears := Listener.new()
	place.add_child(ears)
	var bag: Node = BagWindow.new()
	player.add_child(bag)
	await process_frame
	var g := hg.guards[1]
	g.go_to(g.global_position + Vector3(0.0, 0.0, -20.0))

	autoload.online = true   # as in a joint raid (the check is the Esc menu's)
	bag.open()
	_check(bag.is_open and not paused, "with a room open the bag paused the game")
	_check(not ears.is_processing_input() and InputMap.action_get_events("move_forward").is_empty(), "the player is not held while the bag is open")
	var h0 := g.global_position
	var c0 := cg.guards[1].global_position
	await _frames(2 * FPS)
	var hm := h0.distance_to(g.global_position)
	var cm := c0.distance_to(cg.guards[1].global_position)
	print("bag open in a room, 2 s: guard walked %.2f m on the host, %.2f m on the guest" % [hm, cm])
	_check(hm > 1.0 and cm > 1.0, "the guard stood still with the bag open")
	var tab := InputEventKey.new()
	tab.physical_keycode = Controls.key_of("inventory") as Key
	tab.pressed = true
	bag._input(tab)
	_check(not bag.is_open, "Tab did not close the bag with the keys muted")
	_check(ears.is_processing_input() and not InputMap.action_get_events("move_forward").is_empty(), "the player was not given back")

	autoload.online = false
	bag.open()
	_check(paused, "alone the bag did not pause")
	h0 = g.global_position
	await _frames(FPS)
	_check(h0.distance_to(g.global_position) < 0.01, "alone: the guard walked with the bag open")
	bag.close()
	_check(not paused, "still paused after closing")
