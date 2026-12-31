# The bike and the scrap cart in a room, at home on the allotments (#1186, stage 3). A host and a guest in ONE process on
# 127.0.0.1, each with a world of his own (two computers): a floor, a player, the bike and the cart. Only the line joins
# them. One player is driven at a time by the keys.
#   godot --headless --path godot -s res://test/net_bike_cart_test.gd --fixed-fps 60
# Prints the measured numbers and "NET BIKE CART OK" (exit 0) or "NET BIKE CART FAIL: <reason>" (exit 1).
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const PlayerScene := preload("res://scenes/player.tscn")
const RideBike := preload("res://scripts/ride_bike.gd")
const Cart := preload("res://scripts/scrap_cart.gd")

const BIKE_AT := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO)   # its nose towards -z
const CART_AT := Vector3(4.0, 0.0, 6.0)      # the host's cart: beside the bike's way
const OTHER_AT := Vector3(7.0, 0.0, 7.0)     # the guest's own cart, before the room's word arrives

var _fails: Array[String] = []
var _sides := []

func _initialize() -> void:
	Input.use_accumulated_input = false
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)
		print("NET BIKE CART FAIL: ", why)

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

# ---- two computers ----

func _side(label: String, cart_at: Vector3, at: Vector3, saved := {}) -> Dictionary:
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
	gs.save_path = "user://save_bikecart_%s.json" % label
	gs.state["cart_repaired"] = true
	gs.state["cart"] = saved.duplicate(true)
	n.state_sync.bind(gs)
	n.state_sync.autosave = false
	n.state_sync.clock_every = 1000.0
	n.state_sync.flush_every = 0.1
	return {"net": n, "gs": gs, "label": label, "cart_at": cart_at, "at": at}

# The allotments as this computer has them: a floor, his player, his bike and his cart.
func _build(s: Dictionary) -> void:
	var world := SubViewport.new()
	world.own_world_3d = true
	(s["net"] as Node).get_parent().add_child(world)
	s["world"] = world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 1, 600)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	world.add_child(floor_body)
	var player := PlayerScene.instantiate() as CharacterBody3D
	player.position = s["at"]
	world.add_child(player)
	player.remove_from_group("player")
	player.process_mode = Node.PROCESS_MODE_DISABLED
	s["player"] = player
	var bike := RideBike.stand(world, BIKE_AT)
	bike.set("net_bike", s["net"].bike)
	s["bike"] = bike
	var cart := Cart.placed("plots") as CharacterBody3D
	cart.set("net_loot", s["net"].loot)
	cart.set("gs_node", s["gs"])
	cart.set("spot_override", {"pos": [s["cart_at"].x, 0.0, s["cart_at"].z], "yawDeg": 0.0})
	world.add_child(cart)
	s["cart"] = cart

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

func _cart(s: Dictionary) -> CharacterBody3D:
	return s["cart"]

# How far apart the two have it: metres and degrees, of the bodies and of the pictures.
func _apart(a: Dictionary, b: Dictionary) -> Array:
	var seen_a := (_cart(a).get("_look") as Node3D).global_transform
	var seen_b := (_cart(b).get("_look") as Node3D).global_transform
	var metres := maxf(_cart(a).global_position.distance_to(_cart(b).global_position), seen_a.origin.distance_to(seen_b.origin))
	var turned := maxf(absf(angle_difference(_cart(a).global_rotation.y, _cart(b).global_rotation.y)),
			absf(angle_difference(seen_a.basis.get_euler().y, seen_b.basis.get_euler().y)))
	return [metres, rad_to_deg(turned)]

func _same(a: Dictionary, b: Dictionary, what: String, note := true) -> Array:
	var d := _apart(a, b)
	_check(d[0] < 0.02 and d[1] < 1.0, "%s: the cart is %.3f m and %.2f deg apart" % [what, d[0], d[1]])
	if note:
		print("OK: %s: the cart is %.4f m and %.3f deg apart on the two screens" % [what, d[0], d[1]])
	return d

func _run() -> void:
	root.get_node("Places").autostart = false
	root.get_node("WorldClock").set_process(false)
	root.get_node("GameState").reset_state()
	var port := int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 80 + OS.get_process_id() % 400
	var h := _side("HostSide", CART_AT, Vector3(-1.6, 0.02, 0.6))
	var g := _side("GuestSide", OTHER_AT, Vector3(-1.6, 0.02, -0.8), {"plots": {"pos": [OTHER_AT.x, 0.0, OTHER_AT.z], "yaw": 0.3, "load": []}})
	_sides = [h, g]
	var host: Node = h["net"]
	var guest: Node = g["net"]
	_check(host.host("Rowerzysta", port) == OK, "host() failed (is port %d taken?)" % port)
	# The host stands on his allotments before he opens the door; the guest comes with a cart of his own.
	guest.join("127.0.0.1:%d" % port, "Kolega")
	var ok := await _until(func(): return guest.online and host.players.size() == 2 and (g["gs"] as Node).net_guest)
	_check(ok, "the guest did not join")
	if not ok:
		return _end()
	var scene := Node3D.new()
	root.add_child(scene)
	current_scene = scene
	_build(h)
	_build(g)
	await _ticks(60)

	await _part_a(h, g)
	await _part_b(h, g)
	await _part_late(h, g, port)
	await _part_away(h, g)
	_end()

# a: one cart, in the same spot for both.
func _part_a(h: Dictionary, g: Dictionary) -> void:
	_same(h, g, "a: at rest after joining")
	_check(_cart(g).global_position.distance_to(CART_AT) < 0.02, "a: the guest's cart is not at the host's spot: %s" % _cart(g).global_position)

# b: pushed by hand by one, seen by the other; both ways.
func _part_b(h: Dictionary, g: Dictionary) -> void:
	for pair: Array in [[h, g], [g, h]]:
		var pusher: Dictionary = pair[0]
		var watcher: Dictionary = pair[1]
		var what := "b: %s pushes" % ("host" if pusher == h else "guest")
		_drive(pusher)
		await _ticks(10)
		var player := pusher["player"] as CharacterBody3D
		player.global_position = _cart(pusher).call("handle_spot") + Vector3(0.0, 0.02, 0.4)
		_cart(pusher).call("_on_handle")
		var id: int = pusher["net"].my_id()
		var ok := await _until(func(): return _cart(pusher).get("pusher") == player and _cart(watcher).get("holder") == id)
		_check(ok, "%s: no handles, or the other does not know (holder %s)" % [what, _cart(watcher).get("holder")])
		var from := _cart(pusher).global_position
		var worst := 0.0
		_keys(["move_forward"])
		for i in 150:
			await process_frame
			var seen := (_cart(watcher).get("_look") as Node3D).global_position
			worst = maxf(worst, seen.distance_to(_cart(pusher).global_position))
		_keys([])
		await _ticks(90)
		var went := _cart(pusher).global_position.distance_to(from)
		_check(went > 2.0 and worst < 0.5, "%s: went %.2f m, seen up to %.2f m off" % [what, went, worst])
		print("OK: %s: %.2f m, the other sees it at most %.3f m behind" % [what, went, worst])
		_same(pusher, watcher, what + ", stopped with the handle")
		_cart(pusher).call("release")
		ok = await _until(func(): return _cart(watcher).get("holder") == 0 and _cart(pusher).get("holder") == 0)
		_check(ok, "%s: the handles stayed taken" % what)
		await _ticks(60)
		_same(pusher, watcher, what + ", let go")
		player.global_position = pusher["at"]

# a, late: a friend who comes later gets the spot and the load.
func _part_late(h: Dictionary, g: Dictionary, port: int) -> void:
	_drive(null)
	_cart(h).call("add_item", "medal")
	_check(await _until(func(): return _cart(g).get("load_ids") == ["medal"]), "a: the guest does not see the load")
	var late := _side("LateSide", OTHER_AT, Vector3(-3.0, 0.02, 0.6))
	(late["net"] as Node).join("127.0.0.1:%d" % port, "Spozniony")
	var ok := await _until(func(): return late["net"].online and (late["gs"] as Node).net_guest)
	_check(ok, "a: the late friend did not join")
	_build(late)
	ok = await _until(func(): return _cart(late).get("load_ids") == ["medal"])
	_check(ok, "a: the late friend got no load")
	await _ticks(60)
	_same(h, late, "a: a friend who joins late (with the load)")
	(late["net"] as Node).leave()
	_check(await _until(func(): return h["net"].players.size() == 2), "a: the late friend did not leave")
	await _ticks(10)
	_check(_cart(late).get("load_ids") == [] and _cart(late).global_position.distance_to(OTHER_AT) < 0.02,
			"a: after leaving his cart is not his own again: %s %s" % [_cart(late).global_position, _cart(late).get("load_ids")])
	_check((late["gs"] as Node).state["cart"].is_empty(), "a: the guest's own save got the room's cart: %s" % [(late["gs"] as Node).state["cart"]])
	print("OK: a: the late friend leaves: his cart is at his own spot, empty, and nothing of the room's is in his state")
	(late["net"] as Node).get_parent().queue_free()

func _new_cart(s: Dictionary) -> void:
	var cart := Cart.placed("plots") as CharacterBody3D
	cart.set("net_loot", s["net"].loot)
	cart.set("gs_node", s["gs"])
	cart.set("spot_override", {"pos": [s["cart_at"].x, 0.0, s["cart_at"].z], "yawDeg": 0.0})
	(s["world"] as Node).add_child(cart)
	s["cart"] = cart

# The host is not on the allotments (he is in the cellar): the friend there still has the one cart.
func _part_away(h: Dictionary, g: Dictionary) -> void:
	_cart(h).free()
	await _ticks(10)
	_drive(g)
	await _ticks(10)
	var player := g["player"] as CharacterBody3D
	player.global_position = _cart(g).call("handle_spot") + Vector3(0.0, 0.02, 0.4)
	_cart(g).call("_on_handle")
	_check(await _until(func(): return _cart(g).get("pusher") == player), "away: the guest alone cannot take the handles")
	var from := _cart(g).global_position
	_keys(["move_back"])
	await _ticks(90)
	_keys([])
	await _ticks(60)
	# The host walks in while the friend still holds it.
	_new_cart(h)
	await _ticks(30)
	_check(_cart(h).get("holder") == g["net"].my_id(), "away: the host, coming back, does not know the friend holds it")
	_same(h, g, "away: the host walks in on the friend holding the cart")
	_cart(h).free()
	_cart(g).call("release")
	_check(_cart(g).call("add_item", "medal"), "away: the guest cannot load")
	await _ticks(60)
	_new_cart(h)
	await _ticks(30)
	var went := _cart(g).global_position.distance_to(from)
	_check(went > 1.0 and _cart(h).get("holder") == 0 and _cart(h).get("load_ids") == _cart(g).get("load_ids"),
			"away: moved %.2f m, holder %s, loads %s / %s" % [went, _cart(h).get("holder"), _cart(h).get("load_ids"), _cart(g).get("load_ids")])
	_same(h, g, "away: after %.2f m pushed while the host was elsewhere" % went)

func _end() -> void:
	_keys([])
	for s: Dictionary in _sides:
		if s["net"].online:
			(s["net"] as Node).leave()
	if _fails.is_empty():
		print("NET BIKE CART OK")
		quit(0)
	else:
		quit(1)
