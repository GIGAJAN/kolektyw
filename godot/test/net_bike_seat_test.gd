# The bike in a room (#1186): what the friend who does NOT ride it sees. A host and a guest in ONE process on 127.0.0.1
# (as net_bike_test.gd), and one bike and one player for EACH of them in the same world: the rider's pair is driven by the
# keys, the watcher's bike is moved only by what reaches it over the line. Both ways round, then: two getting on at once,
# friends who join late, a rider who leaves the place, the room or the game.
#   godot --headless --path godot -s res://test/net_bike_seat_test.gd --fixed-fps 60
# Prints "NET BIKE SEAT OK" (exit 0) or "NET BIKE SEAT FAIL: <reason>" (exit 1).
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const PlayerScene := preload("res://scenes/player.tscn")
const RideBike := preload("res://scripts/ride_bike.gd")
const Bike := preload("res://scripts/folding_bike.gd")
const QUARTER := PI / 2.0
const START := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO)

var _fails: Array[String] = []
var _world: Node3D
var _sides := []     # {net, bike, player}
var _back := 0.7

func _initialize() -> void:
	Input.use_accumulated_input = false
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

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
	var gs: Node = GameStateScript.new()
	gs.save_path = "user://save_bikeseat_%s.json" % label
	n.state_sync.bind(gs)
	n.state_sync.autosave = false
	return n

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _ticks(n: int) -> void:
	for i in n:
		await process_frame

func _keys(held: Array) -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right"]:
		if held.has(a):
			Input.action_press(a)
		else:
			Input.action_release(a)

# A bike of my own in the world, hooked to this room.
func _stand(net: Node) -> Node3D:
	var bike := RideBike.stand(_world, START)
	bike.set("net_bike", net.bike)
	return bike

func _side(net: Node, at: Vector3) -> Dictionary:
	var player := PlayerScene.instantiate() as CharacterBody3D
	player.position = at
	_world.add_child(player)
	player.remove_from_group("player")
	player.process_mode = Node.PROCESS_MODE_DISABLED
	for s: Dictionary in _sides:   # two computers' players never bump into each other's bodies
		if is_instance_valid(s["player"]):
			player.add_collision_exception_with(s["player"])
			(s["player"] as CharacterBody3D).add_collision_exception_with(player)
	return {"net": net, "bike": _stand(net), "player": player}

# Only this side's player is "the player": his poses go out, the keys move him and nobody else.
func _drive(side: Variant) -> void:
	for s: Dictionary in _sides:
		var me: bool = side != null and s == side
		(s["net"] as Node).get_node("NetView").send_local = me
		var p := s["player"] as CharacterBody3D
		p.process_mode = Node.PROCESS_MODE_INHERIT if me else Node.PROCESS_MODE_DISABLED
		if me:
			p.add_to_group("player")
		else:
			p.remove_from_group("player")

# A friend can only get on a bike he stands by (the host looks, #1186): he is put beside it, and the host is told.
func _by_bike(side: Dictionary, beside := 0.9) -> void:
	var ahead: Vector3 = side["bike"].call("ahead")
	var mid: Vector3 = side["bike"].call("middle")
	var player := side["player"] as CharacterBody3D
	player.global_position = Vector3(mid.x, 0.02, mid.z) + ahead.cross(Vector3.UP) * beside
	player.velocity = Vector3.ZERO
	if not side["net"].is_host:
		side["net"].send_pose("", player.global_position, player.rotation.y, false)
	await _ticks(20)

func _avatar(net: Node, id: int) -> NetAvatar:
	return net.get_node("NetView").avatars.get(id) as NetAvatar

func _soft(figure: NetAvatar) -> void:
	if figure != null:
		(figure.get("_body") as CollisionObject3D).collision_layer = 0   # in one process it stands in the rider's own world: not solid here

func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func _look(side: Dictionary) -> Node3D:
	return side["bike"].get("look") as Node3D

func _solid_off(side: Dictionary) -> bool:
	return (side["bike"].call("_solid_shape") as CollisionShape3D).disabled

# Where the local ride puts the model for a body standing where the figure stands (ride_bike.gd mount()).
func _where(figure: NetAvatar) -> Vector3:
	return figure.position + Vector3.FORWARD.rotated(Vector3.UP, figure.rotation.y) * _back

# The same spot and way on both screens, solid again and free.
func _same_parked(a: Dictionary, b: Dictionary, what: String) -> void:
	var off := _look(a).global_position.distance_to(_look(b).global_position)
	var turned := rad_to_deg(absf(angle_difference(_look(a).global_rotation.y, _look(b).global_rotation.y)))
	var front_a := _look(a).get_node_or_null("Look/Front") as Node3D
	var front_b := _look(b).get_node_or_null("Look/Front") as Node3D
	# (A bike nobody has ridden on this computer is still one mesh, built with its front turned: bike_front.gd.)
	var fronts := front_a != null and (front_b == null or front_a.transform.is_equal_approx(front_b.transform))
	var leaned := (_look(b).get_node("Look") as Node3D).rotation.x
	_check(off < 0.01 and turned < 0.5 and fronts and is_equal_approx(leaned, Bike.LEAN) and not _solid_off(b) and b["bike"].get("seat").enabled
			and b["bike"].get("remote").get("rider") == 0 and (b["bike"].get("solid") as Node3D).global_position.distance_to(
			(a["bike"].get("solid") as Node3D).global_position) < 0.01,
			"%s: parked %.3f m and %.2f deg apart, front turned alike %s, stand lean %.3f, solid off %s" % [what, off, turned, fronts, leaned, _solid_off(b)])
	print("OK d: %s: the standing bike is %.4f m and %.3f deg apart on the two screens, front turned, on its stand" % [what, off, turned])

# One rider, one watcher: get on, a slalom, stop, get off.
func _ride(rider: Dictionary, watcher: Dictionary, what: String) -> void:
	var id: int = rider["net"].my_id()
	var mine: Node3D = rider["bike"]
	var theirs: Node3D = watcher["bike"]
	var player := rider["player"] as CharacterBody3D
	_drive(rider)
	await _by_bike(rider)
	_check(mine.call("mount", player), "%s: could not get on (%s)" % [what, mine.get("last_note")])
	var ok := await _until(func(): return theirs.get("remote").get("rider") == id and _avatar(watcher["net"], id) != null and _avatar(watcher["net"], id).riding)
	_check(ok, "%s: the watcher's bike was not taken over" % what)
	if not ok:
		return
	var figure := _avatar(watcher["net"], id)
	_soft(figure)
	await _ticks(90)
	var remote: Node3D = theirs.get("remote")
	var front := _look(watcher).get_node("Look/Front")
	var spins: Dictionary = front.get("spins")
	var rear0: float = spins["rear"].angle
	var cranks0: float = spins["cranks"].angle
	var front0: float = spins["front"].angle
	# a: not solid, cannot be got on
	_check(_solid_off(watcher) and not theirs.get("seat").enabled and not theirs.call("mount", watcher["player"]),
			"%s: the watcher's bike is solid %s or can be got on" % [what, not _solid_off(watcher)])
	var m: BumFigure = figure.figure
	var worst := 0.0
	var path := 0.0
	var went := 0.0
	var peak := [0.0, 0.0]   # the most lean left, right
	var agree := [0, 0]      # frames that lean clearly: with the turn he is seen to make, all
	var walked := 0.0
	var lamp := 0.0
	var was := figure.position
	var yaws: Array = []
	var apart := 0.0         # the watcher's drawn bike from the rider's real one, while it moves
	var askew := 0.0         # ... and the two headings, degrees
	var moving := 0
	for t in 300 + 150 + 90:   # 5 s of W with the bar left and right by turns, then S, then rest
		if t < 300:
			_keys(["move_forward", "move_left" if (t / 75) % 2 == 0 else "move_right"])
		elif t < 450:
			_keys(["move_back"])
		else:
			_keys([])
		await process_frame
		worst = maxf(worst, _flat(_look(watcher).global_position).distance_to(_flat(_where(figure))))
		if t >= 60 and absf(float(mine.get("speed"))) > 0.3:
			moving += 1
			apart = maxf(apart, _flat(_look(watcher).global_position).distance_to(_flat(_look(rider).global_position)))
			askew = maxf(askew, rad_to_deg(absf(_flat(_look(watcher).global_basis.x).angle_to(_flat(_look(rider).global_basis.x)))))
		var step := figure.position - was
		was = figure.position
		path += _flat(step).length()
		went += step.dot(Vector3.FORWARD.rotated(Vector3.UP, figure.rotation.y))
		var lean := float(remote.get("lean"))
		peak[0] = maxf(peak[0], lean)
		peak[1] = minf(peak[1], lean)
		yaws.append(figure.rotation.y)
		if absf(lean) > deg_to_rad(3.0) and yaws.size() > 8:
			agree[1] += 1
			if signf(angle_difference(yaws[-9], yaws[-1])) == signf(lean):
				agree[0] += 1
		walked = maxf(walked, float(m.get("_speed")))
		lamp = maxf(lamp, float(_look(watcher).get_node("Look/Lamp").call("energy")))
	_check(moving > 150 and apart <= 0.5 and askew <= 15.0, "%s: while moving (%d frames) the watcher's bike is up to %.3f m and %.1f deg off the rider's own" % [what, moving, apart, askew])
	print("OK a: %s: every moving frame after the first second (%d) the watcher's bike is at most %.3f m and %.1f deg off the rider's own bike" % [what, moving, apart, askew])
	_check(worst < 0.05, "%s: the watcher's bike is up to %.3f m from where it belongs under the figure" % [what, worst])
	print("OK a: %s: every frame of the ride the watcher's bike is at most %.4f m from the local formula at his figure; not solid, cannot be got on" % [what, worst])
	var turned: float = spins["rear"].angle - rear0
	var due := path / Bike.WHEEL
	var cranked: float = spins["cranks"].angle - cranks0
	_check(path > 10.0 and absf(turned - due) <= due * 0.05 and absf((float(spins["front"].angle) - front0) - turned) < 0.01 and cranked > 1.0,
			"%s: wheels turned %.2f rad for %.2f m (%.2f rad), cranks %.2f rad" % [what, turned, path, due, cranked])
	print("OK b: %s: figure covered %.2f m (%.2f along its heading), wheels turned %.2f rad = %.2f due (%.1f %% off), cranks %.2f rad" % [
			what, path, went, turned, due, absf(turned - due) / due * 100.0, cranked])
	var share := float(agree[0]) / maxf(1.0, agree[1])
	_check(peak[0] > deg_to_rad(3.0) and peak[1] < deg_to_rad(-3.0) and share >= 0.9,
			"%s: lean %.1f / %.1f deg, with the turn in %d of %d frames" % [what, rad_to_deg(peak[0]), rad_to_deg(peak[1]), agree[0], agree[1]])
	print("OK b: %s: lean peaks +%.1f / %.1f deg, its sign is the turn's in %d of %d frames that lean over 3 deg" % [what, rad_to_deg(peak[0]), rad_to_deg(peak[1]), agree[0], agree[1]])
	# (That his feet follow the pedals: net_bike_pose_test.gd.)
	_check(m.is_riding() and walked == 0.0, "%s: the figure walks in the saddle: riding %s, speed %.2f" % [what, m.is_riding(), walked])
	print("OK c: %s: figure seated, walk speed fed to it %.2f" % [what, walked])
	_check(lamp > 0.5 and float(_look(watcher).get_node("Look/Lamp").call("energy")) == 0.0, "%s: the watcher's lamp peaked at %.2f, at rest %.2f" % [what, lamp, _look(watcher).get_node("Look/Lamp").call("energy")])
	print("OK: %s: the watcher's lamp burns while he rides (up to %.2f) and is dark at rest" % [what, lamp])
	_check(mine.call("dismount"), "%s: could not get off (%s)" % [what, mine.get("last_note")])
	ok = await _until(func(): return theirs.get("remote").get("rider") == 0)
	_check(ok, "%s: the watcher never heard of the getting off" % what)
	await _ticks(30)
	_same_parked(rider, watcher, what)
	_check(not m.is_riding() and not figure.riding and m.transform == Transform3D.IDENTITY, "%s: the figure still sits" % what)
	var top := 0.0
	_keys(["move_forward"])
	for t in 60:
		await process_frame
		top = maxf(top, float(m.get("_speed")))
	_keys([])
	_check(top > 1.0, "%s: the figure does not walk again (speed %.2f)" % [what, top])
	print("OK c: %s: off the bike the figure stands and walks again (walk speed up to %.2f m/s)" % [what, top])
	await _ticks(60)

func _run() -> void:
	root.get_node("Places").autostart = false
	root.get_node("GameState").reset_state()
	_back = float(JSON.parse_string(FileAccess.get_file_as_string("res://data/bike.json"))["BIKE"]["seatBackM"])
	var host := _make("HostSide")
	var guest := _make("GuestSide")
	var port := int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"])
	_check(host.host("Rowerzysta") == OK, "host() failed (is port %d taken?)" % port)
	guest.join("127.0.0.1:%d" % port, "Kolega")
	var ok := await _until(func(): return guest.online and host.players.size() == 2)
	_check(ok, "the guest did not join")
	if not ok:
		return _end([host, guest])
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 1, 600)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(0, -0.5, 0)
	_world.add_child(ground)
	var h := _side(host, Vector3(-1.6, 0.02, 0.6))
	_sides = [h]
	var g := _side(guest, Vector3(-1.6, 0.02, -0.8))
	_sides = [h, g]
	await _ticks(20)

	await _ride(h, g, "host rides, guest watches")
	await _ride(g, h, "guest rides, host watches")

	await _both_at_once(h, g)
	await _late(h, g, port)
	await _gone(h, g, port)
	_end([host, guest])

# e: two press E in the same tick.
func _both_at_once(h: Dictionary, g: Dictionary) -> void:
	for first: Array in [[h, g], [g, h]]:
		_drive(null)
		for s: Dictionary in [h, g]:
			(s["player"] as Node).process_mode = Node.PROCESS_MODE_INHERIT   # in the physics world: the loser steps off beside the bike
		await _ticks(30)
		var a: Dictionary = first[0]
		var b: Dictionary = first[1]
		await _by_bike(a, -0.9)
		await _by_bike(b, 0.9)
		var got_a: bool = a["bike"].call("mount", a["player"])
		var got_b: bool = b["bike"].call("mount", b["player"])
		await _ticks(60)
		var on: Array = [h, g].filter(func(s: Dictionary) -> bool: return s["bike"].get("rider") != null)
		var winner: int = on[0]["net"].my_id() if on.size() == 1 else 0
		var loser: Dictionary = g if winner == 1 else h
		_check(got_a and got_b and on.size() == 1 and loser["bike"].get("remote").get("rider") == winner and h["net"].bike.rider == winner
				and g["net"].bike.rider == winner and loser["player"].get("bike") == null,
				"both at once: mounted %s %s, %d ride, host says %d, guest says %d, winner %d, loser sees %d, loser on %s" % [got_a, got_b, on.size(),
				h["net"].bike.rider, g["net"].bike.rider, winner, loser["bike"].get("remote").get("rider"), loser["player"].get("bike")])
		print("OK e: two get on in the same tick (%s first): both got on at home, one is left riding (player %d), the other is put off and sees him" % [
				"host" if a == h else "guest", winner])
		if on.size() == 1:
			_drive(on[0])
			for s: Dictionary in [h, g]:   # in one process the friend's figure stands inside the rider: not solid here
				_soft(_avatar(s["net"], g["net"].my_id() if s == h else 1))
			await _ticks(5)
			_check(on[0]["bike"].call("dismount"), "both at once: the winner could not get off (%s)" % on[0]["bike"].get("last_note"))
			await _ticks(60)

# f: friends who come later, and a bike built later (walking onto the allotments).
func _late(h: Dictionary, g: Dictionary, port: int) -> void:
	_drive(h)
	await _ticks(10)
	_check(h["bike"].call("mount", h["player"]), "late: the host could not get on")
	_keys(["move_forward"])
	await _ticks(120)
	_keys(["move_back"])
	await _ticks(120)
	_keys([])
	var late := _make("LateSide")
	late.join("127.0.0.1:%d" % port, "Spozniony")
	var ok := await _until(func(): return late.online and late.bike.rider == 1)
	_check(ok, "late: a friend who joins during a ride is not told who rides")
	var l := {"net": late, "bike": _stand(late)}
	ok = await _until(func(): return l["bike"].get("remote").get("rider") == 1 and _avatar(late, 1) != null and _avatar(late, 1).riding)
	_check(ok, "late: his bike does not get the rider")
	if ok:
		_soft(_avatar(late, 1))
		await _ticks(90)
		var off := _flat(_look(l).global_position).distance_to(_flat(h["bike"].call("middle")))
		_check(off < 0.05 and _solid_off(l), "late: the late friend's bike is %.2f m from the rider's" % off)
		print("OK f: a friend who joins during a ride sees him on the bike, %.3f m from where it is at home" % off)
	_drive(null)
	l["bike"].free()
	late.leave()
	await _until(func(): return h["net"].players.size() == 2)
	_drive(h)
	await _ticks(10)
	h["bike"].call("dismount")
	await _ticks(30)
	_check(_look(h).global_position.distance_to(START.origin) > 3.0, "late: the bike was not ridden away")
	late.join("127.0.0.1:%d" % port, "Spozniony")
	ok = await _until(func(): return late.online and late.bike.known)
	_check(ok, "late: a friend who joins after the ride is not told where the bike is")
	l["bike"] = _stand(late)   # built at its usual spot, as a place does
	await _ticks(30)
	_same_parked(h, l, "a friend who joins after the ride")
	l["bike"].free()
	print("OK f: a friend who joins after the ride finds the bike where it was left, %.2f m from its usual spot" % _look(h).global_position.distance_to(START.origin))
	late.leave()
	late.get_parent().queue_free()
	await _until(func(): return h["net"].players.size() == 2)

# g: the rider leaves the place, the game (his line drops), and the host shuts the room.
func _gone(h: Dictionary, g: Dictionary, port: int) -> void:
	var guest: Node = g["net"]
	var host: Node = h["net"]
	# Leaving the place: the rider's whole bike goes away with it.
	_drive(g)
	await _by_bike(g)
	_check(g["bike"].call("mount", g["player"]), "gone: the guest could not get on")
	_keys(["move_forward"])
	await _ticks(90)
	_keys(["move_back"])
	await _ticks(90)
	_keys([])
	var last: Vector3 = g["bike"].call("middle")
	_drive(null)
	(g["bike"].get("look") as Node).queue_free()
	(g["bike"].get("solid") as Node).queue_free()
	g["bike"].free()
	g["player"].free()
	var ok := await _until(func(): return host.bike.rider == 0 and h["bike"].get("remote").get("rider") == 0)
	await _ticks(10)
	var off := _flat(_look(h).global_position).distance_to(_flat(last))
	_check(ok and off < 0.05 and not _solid_off(h) and h["bike"].get("seat").enabled, "gone: the rider left the place and the bike is %.2f m off, free %s" % [off, ok])
	print("OK g: the rider leaves the place while riding: the bike stands free %.3f m from where he was" % off)
	# His line drops.
	var g2 := _side(guest, Vector3(-30.0, 0.02, 0.0))
	_sides = [h, g2]
	await _ticks(30)
	_drive(g2)
	await _by_bike(g2)
	_check(g2["bike"].call("mount", g2["player"]), "gone: the guest could not get on again")
	_keys(["move_forward"])
	await _ticks(120)
	_keys(["move_back"])
	await _ticks(90)
	_keys([])
	_check(h["bike"].get("remote").get("rider") == guest.my_id(), "gone: the host does not see the guest ride")
	last = g2["bike"].call("middle")
	guest.leave()
	ok = await _until(func(): return host.bike.rider == 0 and h["bike"].get("remote").get("rider") == 0)
	await _ticks(10)
	off = _flat(_look(h).global_position).distance_to(_flat(last))
	_check(ok and off < 0.1 and not _solid_off(h) and h["bike"].get("seat").enabled and g2["bike"].get("rider") != null,
			"gone: the rider's line dropped and the bike is %.2f m off, free %s" % [off, ok])
	print("OK g: the rider's line drops: the bike stands free for the host %.3f m from where he was, he rides on alone" % off)
	_drive(g2)
	(h["bike"].call("_solid_shape") as CollisionShape3D).disabled = true   # the host's copy is in another computer's world
	await _ticks(2)
	_check(g2["bike"].call("dismount"), "gone: the guest, alone again, cannot get off (%s)" % g2["bike"].get("last_note"))
	(h["bike"].call("_solid_shape") as CollisionShape3D).disabled = false
	_drive(h)
	_check(h["bike"].call("mount", h["player"]), "gone: the host cannot get on the bike left behind")
	await _ticks(10)
	h["bike"].call("dismount")
	_drive(null)
	await _ticks(10)
	# The host shuts the room while he rides and a friend watches.
	guest.join("127.0.0.1:%d" % port, "Kolega")
	ok = await _until(func(): return guest.online and host.players.size() == 2)
	_drive(h)
	await _ticks(10)
	_check(ok and h["bike"].call("mount", h["player"]), "gone: could not ride again after the guest came back")
	ok = await _until(func(): return g2["bike"].get("remote").get("rider") == 1 and _avatar(guest, 1) != null and _avatar(guest, 1).riding)
	_check(ok, "gone: the guest who came back does not see the host ride")
	await _ticks(60)
	_drive(null)
	host.leave()
	ok = await _until(func(): return not guest.online)
	await _ticks(10)
	_check(ok and g2["bike"].get("remote").get("rider") == 0 and not _solid_off(g2) and g2["bike"].get("seat").enabled, "gone: the room closed and the watcher's bike is still taken")
	print("OK g: the host shuts the room while riding: the watcher's bike stands free")

func _end(nets: Array) -> void:
	_keys([])
	for n: Node in nets:
		if n.online:
			n.leave()
	if _fails.is_empty():
		print("NET BIKE SEAT OK")
		quit(0)
	else:
		for f in _fails:
			print("NET BIKE SEAT FAIL: " + f)
		quit(1)
