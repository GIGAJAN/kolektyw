# Riding the bike with a friend in the room (#1178 audit, E4): what the friend sees. A host and a guest in ONE process on
# 127.0.0.1 (as net_test.gd), one bike and one rider in the world: first the host's side sends his pose and the guest's
# side shows his figure, then the other way round. The rider gets on and rides a slalom for 5 s, then stops.
#   godot --headless --path godot -s res://test/net_bike_test.gd --fixed-fps 60
# The figure aims where the rider should be by now (net_avatar.gd, NET.predict*), so it must be within 0.5 m of him
# (flat) in every frame after the first second of the slalom, never more than 0.3 m AHEAD of him while he brakes to a
# stop, and within 0.1 m a second after it. Walking and lost poses: net_predict_test.gd.
# The line here drops nothing on purpose: run fast-forward, ENet's own throttle takes the join's hitch for a bad line,
# throws away every other pose the HOST sends and gets no real time to recover (22 of 43 arrived; the line delivers
# 300 of 300 otherwise). Prints "NET BIKE OK" (exit 0) or "NET BIKE FAIL: <reason>" (exit 1).
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const PlayerScene := preload("res://scenes/player.tscn")
const RideBike := preload("res://scripts/ride_bike.gd")

var _fails: Array[String] = []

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
	gs.save_path = "user://save_bike_%s.json" % label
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

# ENet must not throw poses away here (see the header): never slow down, and climb back at the next answer.
func _unthrottle(net: Node) -> void:
	for p: ENetPacketPeer in (net.multiplayer.multiplayer_peer as ENetMultiplayerPeer).host.get_peers():
		p.throttle_configure(1000, 32, 0)

func _flat_off(figure: Node3D, player: Node3D) -> Vector2:
	return Vector2(figure.global_position.x - player.global_position.x, figure.global_position.z - player.global_position.z)

# How far the figure is in front of the rider, along the way he points (minus = behind).
func _ahead(figure: Node3D, player: Node3D) -> float:
	var way := Vector3.FORWARD.rotated(Vector3.UP, player.rotation.y)
	return _flat_off(figure, player).dot(Vector2(way.x, way.z))

func _keys(held: Array) -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right"]:
		if held.has(a):
			Input.action_press(a)
		else:
			Input.action_release(a)

func _run() -> void:
	root.get_node("Places").autostart = false
	root.get_node("GameState").reset_state()
	var host := _make("HostSide")
	var guest := _make("GuestSide")
	var port := int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"])
	_check(host.host("Rowerzysta") == OK, "host() failed (is port %d taken?)" % port)
	guest.join("127.0.0.1:%d" % port, "Kolega")
	var ok := await _until(func(): return guest.online and host.players.size() == 2)
	_check(ok, "the guest did not join")
	if not ok:
		return _end()
	_unthrottle(host)
	_unthrottle(guest)
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 1, 600)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(0, -0.5, 0)
	world.add_child(ground)
	var player := PlayerScene.instantiate() as CharacterBody3D
	player.position = Vector3(-1.6, 0.02, 0.6)
	world.add_child(player)
	var bike := RideBike.stand(world, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO))
	for i in 20:
		await physics_frame
	for who: Array in [["the host rides, the guest watches", host, guest, 1], ["the guest rides, the host watches", guest, host, guest.my_id()]]:
		var rider: Node = who[1]
		var watcher: Node = who[2]
		host.get_node("NetView").send_local = false
		guest.get_node("NetView").send_local = false
		rider.get_node("NetView").send_local = true   # the one player of this process is his
		if bike.get("rider") != null:
			bike.call("dismount")
		for i in 30:
			await physics_frame
		_check(bike.call("mount", player), "%s: could not get on" % who[0])
		ok = await _until(func(): return (watcher.get_node("NetView").avatars as Dictionary).has(who[3]) and (watcher.get_node("NetView").avatars[who[3]] as Node3D).get("_have_pose"))
		_check(ok, "%s: the watcher has no figure of the rider" % who[0])
		if not ok:
			continue
		var figure := watcher.get_node("NetView").avatars[who[3]] as Node3D
		(figure.get("_body") as CollisionObject3D).collision_layer = 0   # in one process the figure stands in the rider's own world: not solid here
		var got := [0]
		var count := func(id: int, _pl: String, _po: Vector3, _y: float, _c: bool) -> void:
			if id == who[3]:
				got[0] += 1
		watcher.pose_received.connect(count)
		for i in 60:   # the figure has glided to the saddle
			await physics_frame
		got[0] = 0
		var worst := 0.0
		var worst_at := 0.0
		var sum := 0.0
		var top := 0.0
		for t in 300:   # 5 s: W, the bar left and right by turns
			_keys(["move_forward", "move_left" if (t / 50) % 2 == 0 else "move_right"])
			await physics_frame
			var speed := float(bike.get("speed"))
			top = maxf(top, speed)
			if t < 60:
				continue
			var lag := _flat_off(figure, player).length()
			sum += lag
			if lag > worst:
				worst = lag
				worst_at = speed
		var poses: int = got[0]
		watcher.pose_received.disconnect(count)
		var ahead := 0.0
		var braked := 0
		_keys(["move_back"])   # held only until he stands: longer and the bike backs up
		while float(bike.get("speed")) > 0.05 and braked < 300:
			await physics_frame
			braked += 1
			ahead = maxf(ahead, _ahead(figure, player))
		_keys([])
		for t in 60:
			await physics_frame
			ahead = maxf(ahead, _ahead(figure, player))
		var rest := _flat_off(figure, player).length()
		var turned := rad_to_deg(absf(angle_difference(figure.rotation.y, player.rotation.y)))
		var mean := sum / 240.0
		_check(top > 5.0 and worst <= 0.5 and ahead <= 0.3 and braked < 300 and rest <= 0.1 and turned < 5.0 and bool(figure.call("is_shown")),
				"%s: the figure is up to %.2f m off at %.2f m/s (mean %.2f), %.2f m ahead while he stops, %.3f m and %.1f deg off a second later, top speed %.2f, %d poses" % [
				who[0], worst, worst_at, mean, ahead, rest, turned, top, poses])
		print("OK: %s, a slalom for 5 s up to %.2f m/s: the figure is at most %.2f m from the rider (mean %.2f m), %.2f m ahead of him as he stops, %.3f m and %.1f deg off a second later (%d poses)" % [
				who[0], top, worst, mean, ahead, rest, turned, poses])
	_keys([])
	_end(host, guest)

func _end(host: Node = null, guest: Node = null) -> void:
	if guest != null:
		guest.leave()
	if host != null:
		host.leave()
	if _fails.is_empty():
		print("NET BIKE OK")
		quit(0)
	else:
		for f in _fails:
			print("NET BIKE FAIL: " + f)
		quit(1)
