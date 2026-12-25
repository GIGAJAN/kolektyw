# Headless test of the doors in depot 6 (scripts/swing_door.gd, scripts/depot6/depot6_doors.gd, scripts/net_doors.gd).
#   godot --headless --path godot -s res://test/doors_test.gd
# Checks: the map has doors, some shut and some open, always the same ones; a shut door stops the player and a ray, E (the real key action,
# aimed with the real crosshair) opens it away from him and he walks through; E shuts it, and it is solid again; it does not shut on
# somebody in the doorway; crouched = quieter; a guard whose path goes through a shut door opens it and gets through; no leaf hits a solid
# box in its swing; in a joint raid a guest's door opens on the host and the other guest, and one who arrives late sees it open.
# Prints "DOORS OK" (exit 0) or "DOORS FAIL: <reason>" (exit 1).
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameData := preload("res://scripts/game_data.gd")
const TIMEOUT_MS := 90000

var _fails: Array[String] = []
var _depot: Node3D
var _player: CharacterBody3D
var _doors: Depot6Doors

# The doors of one player's computer, as net_doors.gd sees them.
class FakeDoors extends Node:
	var place_id := "depot"
	var net_doors: Node
	var state := {}
	var heard := 0
	func apply(i: int, to: int, _quiet: bool, is_heard: bool, _instant := false) -> void:
		state[i] = to
		heard += int(is_heard)

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	DirAccess.remove_absolute("user://save.json")
	create_timer(TIMEOUT_MS / 1000.0).timeout.connect(func() -> void:
		print("DOORS FAIL: timed out")
		quit(1))
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

# The player on side `side` (+1 = local +Z) of door d, `dist` away, looking at the middle of the doorway.
func _stand(d: SwingDoor, side: float, dist: float) -> void:
	var at := d.to_global(Vector3(d.width / 2.0, 0.03, side * dist))
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	var to := d.middle() - at
	_player.rotation.y = atan2(-to.x, -to.z)
	(_player.get_node("Head") as Node3D).rotation.x = 0.0
	await _ticks(4)

func _press_e() -> void:
	Input.action_press("interact")
	await _ticks(3)
	Input.action_release("interact")
	await _ticks(3)

func _walk(seconds: float) -> void:
	Input.action_press("move_forward")
	await _ticks(int(seconds * 60.0))
	Input.action_release("move_forward")
	await _ticks(5)

func _ray_blocked(d: SwingDoor) -> bool:
	var up := Vector3(d.width / 2.0, 1.5, 0.0)
	var q := PhysicsRayQueryParameters3D.create(d.to_global(up + Vector3(0, 0, 0.6)), d.to_global(up - Vector3(0, 0, 0.6)), 1, [_player.get_rid()])
	return not _depot.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _run() -> void:
	await process_frame
	root.get_node("Places").set("autostart", false)
	var guards_were: Dictionary = GameData.load_data("depot6/guards")
	guards_were["brain"] = false  # guards that only walk: nobody comes to cuff the player of this test
	_depot = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_depot)
	current_scene = _depot
	_player = _depot.get_node("Player")
	_doors = _depot.get("swing_doors")
	await _ticks(5)
	var from := {}
	var shut := 0
	for g in _doors.skipped:
		print("DOORS skipped: ", g)
	for d in _doors.doors:
		shut += int(not d.is_open())
		from[d.kind] = int(from.get(d.kind, 0)) + 1
	print("DOORS %d doors %s, %d shut, %d gaps without room for a leaf" % [_doors.doors.size(), from, shut, _doors.skipped.size()])
	_check(_doors.doors.size() >= 40, "only %d doors" % _doors.doors.size())
	_check(shut > _doors.doors.size() * 0.35 and shut < _doors.doors.size() * 0.85, "%d of %d doors shut" % [shut, _doors.doors.size()])
	_check(_doors.skipped.size() <= 4, "%d gaps without a door" % _doors.skipped.size())
	var on_map: Array = (GameData.load_data("travel_places")["places"] as Array).filter(func(p): return p["scene"] == "depot6")
	_check(on_map.size() == 1 and on_map[0]["id"] == _doors.place_id, "the map calls the depot something else than the doors (%s): friends would not share them" % _doors.place_id)
	await _every_door()
	await _by_key()
	await _guard()
	_depot.queue_free()
	await _ticks(3)
	await _network()
	print("DOORS OK" if _fails.is_empty() else "DOORS FAIL: " + "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)

# Every door, both ways: shut it blocks a ray through the doorway, open it does not; the free edge ends on the side it should.
func _every_door() -> void:
	for d in _doors.doors:
		var was := d.want
		d.set_want(0, true, true)
	await _ticks(2)
	for d in _doors.doors:
		_check(_ray_blocked(d), "%s at %s: shut, but a ray goes through" % [d.name, d.position])
	for side in [1, -1]:
		for d in _doors.doors:
			d.set_want(side if d.free_sides[side] else -side, true, true)
		await _ticks(2)
		for d in _doors.doors:
			_check(not _ray_blocked(d), "%s at %s: open, but something is in the doorway" % [d.name, d.position])
			var edge: Vector3 = d.to_local((d.get_node("Pivot") as Node3D).to_global(Vector3(d.width - 0.1, 0, 0)))
			_check(edge.z * d.want < -0.5, "%s swung to the wrong side: %s for %d" % [d.name, edge, d.want])
			_check(d.side_away_from(d.to_global(Vector3(0.5, 0, 1.0))) == 1 or not d.free_sides[1], "%s opens towards the player" % d.name)

func _by_key() -> void:
	var d: SwingDoor = null
	for c in _doors.doors:  # an office door with room on both sides
		if c.kind == "wood" and c.position.y < 0.1 and c.free_sides[1] and c.free_sides[-1] and c.position.x < -60.0 and c.position.z > 140.0:
			d = c
			break
	if d == null:
		_check(false, "no office door to try")
		return
	for side in [1.0, -1.0]:
		d.set_want(0, true, true)
		await _stand(d, side, 1.1)
		_check(_player.get("aimed") == d.interactable, "not aiming at the shut door (aimed: %s)" % _player.get("aimed"))
		await _walk(1.0)
		_check(d.to_local(_player.global_position).z * side > 0.2, "walked through a shut door")
		await _stand(d, side, 1.1)
		_check(d.interactable.prompt_text == "Otwórz drzwi", "prompt of a shut door: " + d.interactable.prompt_text)
		await _press_e()
		_check(d.want == int(side), "E did not open it away from the player (want %d, side %d)" % [d.want, side])
		await _until(d.is_still)
		_check(d.is_still(), "the leaf never stopped")
		_check(float(_player.get("stealth_noise")) >= 0.0, "no noise value")
		await _walk(1.2)
		_check(d.to_local(_player.global_position).z * side < -0.3, "could not walk through the open door (%s)" % d.to_local(_player.global_position))
	# Nobody is shut in: standing in the doorway, use() refuses; a guest's order waits ajar until he is out.
	await _stand(d, 1.0, 0.0)
	_doors.use(d, _player)
	_check(d.is_open(), "shut the door on himself")
	d.set_want(0)
	await _ticks(90)
	_check(not d.is_still() and not _ray_blocked(d), "the leaf closed on somebody in the doorway")
	await _stand(d, 1.0, 1.5)
	await _until(d.is_still)
	await _ticks(2)
	_check(d.is_still() and _ray_blocked(d), "the door did not shut after he left")
	# Shutting with the key, looking at the open leaf.
	d.set_want(1, true, true)
	await _ticks(2)
	var leaf := (d.get_node("Pivot") as Node3D).to_global(Vector3(d.width * 0.6, 0, 0))
	_player.global_position = d.to_global(Vector3(d.width * 0.9, 0.03, 0.9))
	var to := leaf - _player.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	await _ticks(4)
	_check(_player.get("aimed") == d.interactable and d.interactable.prompt_text == "Zamknij drzwi", "cannot aim at the open leaf (aimed %s)" % _player.get("aimed"))
	await _press_e()
	await _until(d.is_still)
	await _ticks(2)
	_check(not d.is_open() and _ray_blocked(d), "E did not shut the open door")
	_check(_doors._level(1, true) < _doors._level(1, false) * 0.5, "crouching is not quieter")

func _flat(p: Vector3, q: Vector3) -> float:
	return Vector2(p.x - q.x, p.z - q.z).length()

func _length(path: PackedVector3Array) -> float:
	var sum := 0.0
	for i in range(1, path.size()):
		sum += _flat(path[i - 1], path[i])
	return sum

func _guard() -> void:
	var nav: Depot6Nav = _depot.get("nav")
	if not nav.ready_ok:
		await nav.nav_ready
	var guards: Depot6Guards = _depot.get("guards")
	if not guards.done:
		await guards.spawned
	if guards.guards.is_empty():
		_check(false, "no guards")
		return
	var g := guards.guards[0]
	for o in guards.guards:
		o.drive_enabled = o == g
	_player.global_position = Vector3(31.5, 0.03, 33.0)
	var tried := 0
	for d in _doors.doors:  # ground-floor doors he can walk through in a straight line
		if tried >= 3 or d.position.y > 0.1:
			continue
		var a := d.to_global(Vector3(d.width / 2.0, 0.05, 1.6))
		var b := d.to_global(Vector3(d.width / 2.0, 0.05, -1.6))
		var path := nav.path(a, b)
		if path.is_empty() or _flat(path[0], a) > 0.4 or _flat(path[path.size() - 1], b) > 0.4 or _length(path) > 3.6:
			continue
		tried += 1
		print("DOORS guard tries %s (%s) at %s" % [d.name, d.kind, d.position])
		d.set_want(0, true, true)
		g.global_position = a
		g.velocity = Vector3.ZERO
		await _ticks(2)
		g.go_to(b)
		var ok := await _until(func() -> bool: return d.to_local(g.global_position).z < -0.6, 8000)
		_check(ok and d.is_open(), "the guard did not get through %s at %s (open: %s, he is at %s)" % [d.name, d.position, d.is_open(), d.to_local(g.global_position)])
	_check(tried == 3, "only %d doors to try with a guard" % tried)

func _side(label: String) -> Node:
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

func _fake(net: Node) -> FakeDoors:
	var f := FakeDoors.new()
	f.net_doors = net.doors
	root.add_child(f)
	net.doors.arrived(f)
	return f

func _network() -> void:
	var h := _side("H")
	var g1 := _side("G1")
	var g2 := _side("G2")
	var port := int(GameData.load_data("net")["NET"]["port"]) + 17
	_check(h.host("Janek", port) == OK, "host() failed")
	g1.join("127.0.0.1:%d" % port, "Ola")
	g2.join("127.0.0.1:%d" % port, "Kuba")
	_check(await _until(func(): return h.players.size() == 3 and g1.players.size() == 3 and g2.players.size() == 3), "room did not fill")
	for n in [h, g1, g2]:
		n.raid.raid_place = "depot"
	var fh := _fake(h)
	var f1 := _fake(g1)
	g1.doors.ask(f1, 7, -1, false)
	_check(await _until(func(): return fh.state.get(7) == -1 and f1.state.get(7) == -1), "a guest's door did not open for the host and himself")
	_check(fh.heard == 1 and f1.heard == 0, "only the host's guards should hear it (%d, %d)" % [fh.heard, f1.heard])
	var f2 := _fake(g2)  # arrives late
	_check(await _until(func(): return f2.state.get(7) == -1), "the late guest does not see the open door")
	g2.doors.host_set(f2, 9, 1, false)
	h.doors.host_set(fh, 7, 0, false)
	_check(await _until(func(): return f1.state.get(7) == 0 and f2.state.get(7) == 0), "the host's door did not reach the guests")
	_check(not fh.state.has(9), "a guest's copy of a guard moved a door")
	g1.doors._ask.rpc_id(1, 9999, 5, false)
	await _until(func(): return false, 200)
	_check(not fh.state.has(9999), "the host took a nonsense door number")
	h.raid.raid_place = ""
	await _until(func(): return h.doors._moved.is_empty(), 1000)
	_check(h.doors._moved.is_empty(), "the doors of the last raid were kept")
	for n in [g1, g2, h]:
		n.leave()
