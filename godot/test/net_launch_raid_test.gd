# The finale while friends are on a raid (#1037): three peers in ONE process. The host and a guest are in a joint raid (real
# depot 6 guards on a flat floor, a RaidRun, the host's player near a guard); a third, who joined later, stands indoors on the
# allotments and pulls the lever. Checks: all three see the film; the raiders' raid stands still (player, bag, health, raid time,
# guards, nothing sent to the guest); the night does not pass until the last raider is home, then once, the same for all. Then
# the host raids alone with a friend at home: the raid goes on by itself after the film, though he skipped and had to wait.
#   godot --headless --path godot -s res://test/net_launch_raid_test.gd --fixed-fps 60     prints "NET LAUNCH RAID OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const RaidRunScript := preload("res://scripts/raid_run.gd")

var _fails: Array[String] = []
var _nets: Array[Node] = []   # the host (the autoload), the raiding guest, the one at home
var _states: Array[Node] = []

# What depot6_guards.gd needs of the builder: a walkable mesh that says it is ready.
class FakeBuilder extends Node3D:
	var nav := Depot6Nav.new()
	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			nav.free()   # never in the tree

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.size = Vector2i(1280, 720)
	root.get_node("Places").autostart = false
	root.get_node("Places").current = "depot"
	_run()

func _until(cond: Callable, ms := 8000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end and not cond.call():
		await process_frame
	return cond.call()

func _guest(label: String) -> void:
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
	n.state_sync.bind(gs)
	_nets.append(n)
	_states.append(gs)

func _floor() -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(400, 1, 400)
	cs.shape = bs
	b.add_child(cs)
	b.position = Vector3(0, -0.5, 0)
	current_scene.add_child(b)
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-200, 0, -200), Vector3(200, 0, -200), Vector3(200, 0, 200), Vector3(-200, 0, 200)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	current_scene.add_child(region)
	var map := root.get_world_3d().navigation_map
	var at := Vector3(13, 0, 32)
	for i in 600:
		if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, at).distance_to(at) < 1.0:
			return
		await physics_frame

func _guards(net: Node) -> Depot6Guards:
	var builder := FakeBuilder.new()
	builder.nav.ready_ok = true
	current_scene.add_child(builder)
	var g := Depot6Guards.new()
	g.net_guards = net.guards_sync
	g.start(builder)
	return g

func _plots() -> Node:
	var view := SubViewport.new()
	view.own_world_3d = true
	root.add_child(view)
	var place: Node = (load("res://scenes/places/plots.tscn") as PackedScene).instantiate()
	view.add_child(place)
	for i in 20:
		await physics_frame
	return place

func _away() -> Array:
	return root.get_children().filter(func(n: Node) -> bool: return n.has_method("_on_phase") and not n.is_queued_for_deletion())

func _esc(film: Node) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_ESCAPE
	e.pressed = true
	film.take_key(e)

func _sites(guards: Array) -> Array:
	return guards.map(func(g: Node3D) -> Transform3D: return g.global_transform)

# Puts the room on a joint raid of the given peers, as the vote does.
func _raid_of(ids: Array) -> void:
	var states := {}
	for id: int in ids:
		states[id] = "inside"
	_nets[0].raid._raid = {"place": "depot", "states": states.duplicate()}
	for n in _nets:
		n.raid.raid_place = "depot" if ids.has(n.my_id()) else ""
		n.raid.raid_states = states.duplicate() if ids.has(n.my_id()) else {}

func _run() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.reset_state()
	gs.state["elevator"]["stage"] = 6
	gs.state["minutes"] = 1320.0
	gs.state["place"] = "depot"
	var h := root.get_node("Net")
	h.skip_upnp = true
	h.get_node("NetView").send_local = false
	h.state_sync.autosave = false
	_nets.append(h)
	_states.append(gs)
	_guest("G1")
	_guest("G2")
	h.state_sync.bind(gs)   # the new Nets grabbed the real GameState: hand it back
	_nets[1].state_sync.bind(_states[1])
	_nets[2].state_sync.bind(_states[2])
	gs.on_commit = h.state_sync.flush
	var port := int(GameData.load_data("net")["NET"]["port"]) + 1371
	_check(h.host("Janek", port) == OK, "host() failed")
	_nets[1].join("127.0.0.1:%d" % port, "Ola")
	_nets[2].join("127.0.0.1:%d" % port, "Kuba")
	_check(await _until(func(): return h.players.size() == 3 and _states[1].net_guest and _states[2].net_guest), "room did not fill")
	var raiders: Array = [1, _nets[1].my_id()]

	# The raid: the host's world with its guards, his player, the clock of the raid.
	var scene := Node3D.new()  # "Raid": the place the two raiders are in
	scene.name = "Raid"
	root.add_child(scene)
	current_scene = scene
	await _floor()
	_raid_of(raiders)
	var guards := _guards(h)
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	scene.add_child(player)
	var run: Node = RaidRunScript.new()
	run.place_id = "depot"
	run.vehicle_position = Vector3(60, 0, 60)
	scene.add_child(run)
	gs.bag_add(String((GameData.load_data("items")["ITEMS"] as Dictionary).keys()[0]))
	for i in 30:
		await physics_frame
	player.global_position = (guards.guards[0] as Node3D).global_position + Vector3(14, 0.1, 0)
	_check(guards.done and guards.brains.size() == guards.guards.size() and not guards.brains.is_empty(), "no live guards")
	var home := await _plots()  # G2's allotments
	var site := home.get_node("ElevatorSite")
	h.state_sync.launch_started.disconnect(site.on_launch_started)
	_nets[2].state_sync.launch_started.connect(site.on_launch_started)
	site.room = _nets[2].state_sync
	site.get_parent().get_node("Player").global_position = site.get_parent().get_node("Guardhouse").global_position + Vector3(0, 0.1, 0)
	current_scene = scene

	var day := int(gs.state["day"])
	var was := {"bag": (gs.state["bag"] as Array).duplicate(), "health": str(gs.state["health"]), "at": player.global_position,
		"time": float(run.remaining), "guards": _sites(guards.guards), "sent": h.guards_sync.sent_count}
	_check(not (was["bag"] as Array).is_empty(), "the bag is empty: nothing to lose")
	site.get_node("Lever")._on_used()
	_check(await _until(func(): return _away().size() == 2 and _away().all(func(n: Node) -> bool: return n.film != null) and home.has_node("Ending"), 30000), "films: %d elsewhere" % _away().size())
	_check(paused, "the raid runs under the film")
	# from here on: whatever moved before the news arrived does not count
	was["time"] = float(run.remaining)
	was["at"] = player.global_position
	was["guards"] = _sites(guards.guards)
	was["sent"] = h.guards_sync.sent_count
	var states: Array = guards.brains.map(func(b: Node) -> String: return b.state)
	var films: Array = _away().map(func(n: Node) -> Node: return n.film) + [home.get_node("Ending")]
	for i in 400:
		await process_frame
	_esc(films[1])   # the raiding guest skips
	for i in 1200:
		await process_frame
	_check(is_instance_valid(films[1]) and films[1].phase == "fadeout" and films[1]._waited > 10.0, "a raider did not wait for the whole room")
	_check(h.state_sync.film_on and h.guards_sync.sent_count == was["sent"], "guards were sent under the film")
	_check(await _until(func(): return films.all(func(f: Variant) -> bool: return not is_instance_valid(f)), 120000), "the films do not end")
	_check(_nets.all(func(n: Node) -> bool: return not n.state_sync.film_on), "somebody is still waited for")
	_check((gs.state["bag"] as Array) == was["bag"] and str(gs.state["health"]) == was["health"], "bag or health changed")
	_check(player.global_position.distance_to(was["at"]) < 0.01, "the raider moved %.2f m" % player.global_position.distance_to(was["at"]))
	_check(absf(float(run.remaining) - float(was["time"])) < 0.1, "raid time %.1f -> %.1f" % [was["time"], run.remaining])
	for i in guards.guards.size():
		_check((guards.guards[i] as Node3D).global_position.distance_to((was["guards"][i] as Transform3D).origin) < 0.05, "guard %d moved" % i)
		_check(guards.brains[i].state == states[i] and guards.brains[i].state != "caught", "guard %d: %s -> %s" % [i, states[i], guards.brains[i].state])
	# one tree for three peers: the second copy remembered the first one's pause. Each real player has a tree of his own.
	paused = false
	_check(int(gs.state["day"]) == day and float(gs.state["minutes"]) < 1400.0, "the night passed with a raid on: day %d, %.0f" % [gs.state["day"], gs.state["minutes"]])
	for i in 60:
		await physics_frame
	_check(h.guards_sync.sent_count > int(was["sent"]) and float(run.remaining) < float(was["time"]) - 0.5, "the raid does not go on")

	# Both raiders home: now, once, the dawn, for all three. (The raid's own timer is stopped: this dawn would end it.)
	run.stop()
	h.raid.home_fn = func() -> void: pass
	_nets[1].raid.home_fn = func() -> void: pass
	h.raid._server_finished(1, "clean")
	_check(int(gs.state["day"]) == day, "the night passed with one raider still out")
	h.raid._server_finished(_nets[1].my_id(), "clean")
	_check(await _until(func(): return int(gs.state["day"]) == day + 1), "no dawn when the last raider is home")
	_check(absf(float(gs.state["minutes"]) - 360.0) < 5.0, "dawn at %.0f" % gs.state["minutes"])
	_check(await _until(func(): return int(_states[1].state["day"]) == day + 1 and int(_states[2].state["day"]) == day + 1), "guests' days")
	_check(await _until(func(): return absf(float(_states[1].state["minutes"]) - float(gs.state["minutes"])) < 5.0 and absf(float(_states[2].state["minutes"]) - float(gs.state["minutes"])) < 5.0), "guests' hours")
	for i in 30:
		await process_frame
	_check(int(gs.state["day"]) == day + 1, "the night passed twice")

	# The host raids alone (the guest is one more at home): the raid stops and goes on by itself, no hand on `paused`.
	gs.state["elevator"] = {"stage": 6, "donated": {}, "launched": false, "launchDay": 0, "heard": 0, "heardDay": 0}
	gs.state["minutes"] = 1320.0
	h.state_sync.flush()
	_check(await _until(func(): return not _states[2].state["elevator"]["launched"]), "reset did not reach the home player")
	_raid_of([1])
	home.get_parent().free()
	run.free()   # a new raid tonight
	run = RaidRunScript.new()
	run.place_id = "depot"
	run.vehicle_position = Vector3(60, 0, 60)
	scene.add_child(run)
	_nets[1].state_sync.film_on = false
	_nets[1].leave()
	# one at a time: two closed in the same frame and the host still writes to the second while he hears of the first
	_check(await _until(func(): return h.players.size() == 2), "the first guest did not leave")
	_nets[2].leave()
	_check(await _until(func(): return h.players.size() == 1), "the guests did not leave")
	var time := float(run.remaining)
	h.state_sync.ask_launch()
	_check(await _until(func(): return _away().size() == 1 and _away()[0].film != null, 30000), "no film for the lone raider")
	_check(paused, "the raid runs under the film")
	time = float(run.remaining)
	var one: Node = _away()[0].film
	for i in 400:
		await process_frame
	_esc(one)
	_check(await _until(func(): return _away().is_empty(), 60000), "the film does not end")
	_check(not paused and not root.disable_3d, "the raid stays frozen")
	_check(absf(float(run.remaining) - time) < 0.1, "raid time %.1f -> %.1f" % [time, run.remaining])
	for i in 30:
		await physics_frame
	_check(float(run.remaining) < time - 0.3, "the raid clock does not run again")

	h.leave()
	DirAccess.remove_absolute("user://save.json")
	for i in [1, 2]:
		_states[i].free()
	if _fails.is_empty():
		print("NET LAUNCH RAID OK")
		quit(0)
	else:
		print("NET LAUNCH RAID FAIL: " + "; ".join(_fails))
		quit(1)
