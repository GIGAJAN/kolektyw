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
	await _part_c(h, g)
	await _part_ride(h, g)
	await _part_ride(g, h)
	await _part_g(h, g)
	await _part_g(g, h)
	await _part_h(h, g, port)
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

# A friend can only get on a bike he stands by (the host looks, #1186): he is put beside it first.
func _by_bike(s: Dictionary) -> void:
	var ahead: Vector3 = _bike(s).call("ahead")
	var mid: Vector3 = _bike(s).call("middle")
	var player := s["player"] as CharacterBody3D
	player.global_position = Vector3(mid.x, 0.02, mid.z) + ahead.cross(Vector3.UP) * 0.9
	player.velocity = Vector3.ZERO
	await _ticks(20)

# The bike is stood back at its start, so that no ride ends past the allotments' fence (this floor has none, the host
# refuses a cart out there).
func _bike_home() -> void:
	(_sides[0]["net"].bike as Node).call("_free", BIKE_AT.origin, BIKE_AT.basis.get_euler().y)
	await _ticks(20)

# ---- the hitch ----

func _bike(s: Dictionary) -> Node3D:
	return s["bike"]

func _hooked(s: Dictionary) -> bool:
	return bool(_cart(s).get("hitched")) and _cart(s).get("hitch") == _bike(s) and _bike(s).get("tow") != null

func _off_hook(s: Dictionary) -> bool:
	return not bool(_cart(s).get("hitched")) and _cart(s).get("hitch") == null and _bike(s).get("tow") == null

func _bar(s: Dictionary) -> bool:
	var tow: Variant = _bike(s).get("tow")
	return tow != null and is_instance_valid(tow.link) and tow.link.is_visible_in_tree()

# The host puts the cart behind the standing bike, `back` metres behind its middle, handle towards it.
func _behind(h: Dictionary, back := 2.3) -> void:
	var ahead: Vector3 = _bike(h).call("ahead")
	var at: Vector3 = (_bike(h).call("middle") as Vector3) - ahead * back
	_cart(h).global_position = Vector3(at.x, 0.0, at.z)
	_cart(h).rotation.y = atan2(ahead.x, ahead.z)
	_cart(h).call("_changed")

# This side's player stands `beside` metres to the side of the cart's handle, at rest.
func _stand_at(s: Dictionary, beside := 0.0) -> void:
	var player := s["player"] as CharacterBody3D
	var handle: Vector3 = _cart(s).call("handle_spot")
	player.global_position = Vector3(handle.x, 0.02, handle.z) + _cart(s).global_basis.x * beside
	player.rotation.y = _cart(s).rotation.y
	player.velocity = Vector3.ZERO

# Take the handle and press E on the bike.
func _hitch(s: Dictionary) -> bool:
	_drive(s)
	await _ticks(10)
	var player := s["player"] as CharacterBody3D
	_stand_at(s)
	await _ticks(3)
	_cart(s).call("_on_handle")
	if not await _until(func(): return _cart(s).get("pusher") == player):
		return false
	await _ticks(5)
	_bike(s).call("_on_used")
	return _bike(s).get("tow") != null

# c: hitch and unhitch seen on both, and what the host refuses.
func _part_c(h: Dictionary, g: Dictionary) -> void:
	_new_cart(h)
	await _ticks(20)
	for pair: Array in [[h, g], [g, h]]:
		var doer: Dictionary = pair[0]
		var other: Dictionary = pair[1]
		var who := "host" if doer == h else "guest"
		_behind(h)
		await _ticks(30)
		_check(await _hitch(doer), "c: %s cannot hitch: %s" % [who, _bike(doer).get("last_note")])
		var ok := await _until(func(): return _hooked(h) and _hooked(g))
		_check(ok, "c: %s hitched, host %s, guest %s" % [who, _hooked(h), _hooked(g)])
		await _ticks(60)
		_check(_bar(h) and _bar(g), "c: %s hitched, bar seen: host %s, guest %s" % [who, _bar(h), _bar(g)])
		_same(h, g, "c: %s hitched" % who, false)
		print("OK: c: %s hitches: both say hitched, the bar is on both" % who)
		# Nobody takes it by hand while it hangs: not by calling grab, not by asking the host.
		var held: bool = _cart(other).call("grab", other["player"])
		if other == g:
			g["net"].loot.cart_send("grab", {})
		else:
			_cart(h).call("net_op", g["net"].my_id(), "grab", {})
		await _ticks(30)
		_check(not held and _cart(h).get("holder") == 0 and _cart(g).get("holder") == 0 and _hooked(h) and _hooked(g),
				"c: a hitched cart was taken: %s, holder %s / %s" % [held, _cart(h).get("holder"), _cart(g).get("holder")])
		print("OK: c: the other cannot take the hitched cart by hand (grab refused by the cart and by the host)")
		# E on the handle by the one who did not hitch: off the hook and into his hands.
		_drive(other)
		await _ticks(10)
		var player := other["player"] as CharacterBody3D
		_stand_at(other, 0.9)
		await _ticks(3)
		_cart(other).call("_on_handle")
		ok = await _until(func(): return _off_hook(h) and _off_hook(g) and _cart(other).get("pusher") == player)
		_check(ok, "c: unhitch by the %s: host off %s, guest off %s, in hand %s" % ["host" if other == h else "guest", _off_hook(h), _off_hook(g), _cart(other).get("pusher") == player])
		_cart(other).call("release")
		await _ticks(60)
		_check(not _bar(h) and not _bar(g), "c: the bar is still there")
		_same(h, g, "c: unhitched by the other and let go")
	# Hitching a cart somebody holds: the host says no.
	_behind(h)
	await _ticks(30)
	_drive(h)
	await _ticks(10)
	_stand_at(h)
	await _ticks(3)
	_cart(h).call("_on_handle")
	_check(await _until(func(): return _cart(g).get("holder") == 1), "c: the host did not get the handles")
	var hook: Vector3 = (_bike(h).call("middle") as Vector3) - (_bike(h).call("ahead") as Vector3) * 0.8
	var good := _on_hook(h)
	g["net"].loot.cart_send("hitch", good)
	await _ticks(40)
	_check(_off_hook(h) and _off_hook(g) and _cart(h).get("holder") == 1, "c: the guest hitched a cart the host holds")
	print("OK: c: hitching a cart the friend holds is refused")
	_cart(h).call("release")
	await _ticks(30)
	# ... and with the bike not next to it.
	_behind(h, 9.0)
	await _ticks(30)
	var far := _cart(h).global_position
	g["net"].loot.cart_send("hitch", good)
	await _ticks(40)
	_check(_off_hook(h) and _off_hook(g) and _cart(h).global_position.distance_to(far) < 0.02,
			"c: hitched from %.1f m: host %s, moved %.2f" % [far.distance_to(hook), _off_hook(h), _cart(h).global_position.distance_to(far)])
	_same(h, g, "c: after the refusals", false)
	print("OK: c: hitching with the bike %.1f m away is refused, the cart has not moved" % far.distance_to(hook))

# Where the cart stands when it hangs on this side's standing bike, as a message.
func _on_hook(s: Dictionary) -> Dictionary:
	var ahead: Vector3 = _bike(s).call("ahead")
	var at: Vector3 = (_bike(s).call("middle") as Vector3) - ahead * 1.9
	return {"pos": [at.x, 0.0, at.z], "yaw": atan2(ahead.x, ahead.z), "slow": false, "clank": false}

# Wait for the watcher to have the friend's figure in the saddle.
func _seated(rider: Dictionary, watcher: Dictionary) -> bool:
	var id: int = rider["net"].my_id()
	return await _until(func():
		var figure := watcher["net"].get_node("NetView").avatars.get(id) as NetAvatar
		return int(_bike(watcher).get("remote").get("rider")) == id and figure != null and figure.riding)

# f, d, e: hitched, a 5 s slalom, a stop, getting off, unhitching.
func _part_ride(rider: Dictionary, watcher: Dictionary) -> void:
	var h: Dictionary = _sides[0]
	var who := "host rides" if rider == h else "guest rides"
	await _bike_home()
	_behind(h)
	await _ticks(30)
	_check(await _hitch(rider), "f: %s: cannot hitch: %s" % [who, _bike(rider).get("last_note")])
	await _until(func(): return _hooked(h) and _hooked(watcher))
	var player := rider["player"] as CharacterBody3D
	await _ticks(20)
	_check(_bike(rider).call("mount", player), "f: %s: cannot get on: %s" % [who, _bike(rider).get("last_note")])
	_check(await _seated(rider, watcher), "f: %s: the other never saw him on the bike" % who)
	await _ticks(2)
	var from := _cart(rider).global_position
	var worst := 0.0          # f: the other's cart body from the rider's
	var total := 0.0
	var seen_worst := 0.0     # d: the other's drawn cart from the rider's true one
	var seen_total := 0.0
	var hook_worst := 0.0     # d: the drawn handle from the hook of the drawn bike
	var eye_worst := 0.0      # d: the link's eye from the pin on the drawn bike's bracket
	var bar_gone := 0
	var top := 0.0
	var frames := 0
	var look := _cart(watcher).get("_look") as Node3D
	var wheels := look.get_node("Wheels")
	var turned := {"L": 0.0, "R": 0.0}
	var covered := {"L": 0.0, "R": 0.0}
	var angle := {"L": wheels.get("spins")["L"].angle, "R": wheels.get("spins")["R"].angle}
	var spot := {"L": wheels.call("_spot", look, "L"), "R": wheels.call("_spot", look, "R")}
	var stopped_at := -1   # e: the frame the rider came to a stand, and the frame the two agreed from then on
	var agreed_at := -1
	for t in 300 + 150:
		if t < 300:
			_keys(["move_forward", "move_left" if ((t + 37) / 75) % 2 == 0 else "move_right"])
		else:
			_keys(["move_back"] if float(_bike(rider).get("speed")) > 0.05 else [])
		await process_frame
		frames += 1
		top = maxf(top, float(_bike(rider).get("speed")))
		var apart := _cart(watcher).global_position.distance_to(_cart(rider).global_position)
		worst = maxf(worst, apart)
		total += apart
		if t >= 300 and stopped_at < 0 and absf(float(_bike(rider).get("speed"))) <= 0.05:
			stopped_at = t
		if stopped_at >= 0:
			var d := _apart(rider, watcher)
			if d[0] >= 0.02 or d[1] >= 1.0:
				agreed_at = -1
			elif agreed_at < 0:
				agreed_at = t
		var seen := look.global_position.distance_to(_cart(rider).global_position)
		seen_worst = maxf(seen_worst, seen)
		seen_total += seen
		var tow: RefCounted = _bike(watcher).get("tow")
		var moving := float(_bike(watcher).get("remote").get("speed")) > 0.5
		if moving:
			var handle: Vector3 = look.global_transform * Vector3(0.0, 0.0, 1.1)
			var hook: Vector3 = tow.call("hitch_point")
			hook_worst = maxf(hook_worst, Vector2(handle.x - hook.x, handle.z - hook.z).length())
			var pin := (_bike(watcher).get("look") as Node3D).get_node("Look/Hitch/Pin") as Node3D
			var ends: Array = tow.get("link").call("ends")
			eye_worst = maxf(eye_worst, (ends[0] as Vector3).distance_to(pin.global_position))
			if not _bar(watcher):
				bar_gone += 1
		for side: String in ["L", "R"]:
			var now: float = wheels.get("spins")[side].angle
			var at: Vector3 = wheels.call("_spot", look, side)
			turned[side] += absf(now - angle[side])
			covered[side] += at.distance_to(spot[side])
			angle[side] = now
			spot[side] = at
	_keys([])
	var went := _cart(rider).global_position.distance_to(from)
	_check(worst < 0.6 and top > 2.5 and went > 5.0, "f: %s: up to %.2f m/s, %.1f m from the start, the other's cart body up to %.3f m off" % [who, top, went, worst])
	print("OK: f: %s: %.2f m/s, the other's own cart body is at most %.3f m (mean %.3f) from the rider's" % [who, top, worst, total / frames])
	_check(hook_worst < 0.05 and eye_worst < 0.05 and bar_gone == 0 and seen_worst < 0.6,
			"d: %s: handle %.3f m from the hook, eye %.3f m from the pin, bar gone %d frames, drawn cart up to %.3f m from the true one" % [who, hook_worst, eye_worst, bar_gone, seen_worst])
	print("OK: d: %s: drawn handle at most %.4f m from the drawn bike's hook, link eye %.4f m from the pin, bar seen every moving frame; drawn cart at most %.3f m (mean %.3f) from the rider's" % [
			who, hook_worst, eye_worst, seen_worst, seen_total / frames])
	for side: String in ["L", "R"]:
		var due: float = covered[side] / float(load("res://scripts/scrap_cart_art.gd").WHEEL_R)
		_check(covered[side] > 5.0 and absf(turned[side] - due) <= due * 0.1, "d: %s: wheel %s turned %.2f rad for %.2f m (%.2f due)" % [who, side, turned[side], covered[side], due])
		print("OK: d: %s: wheel %s covered %.2f m, turned %.2f rad = %.2f due (%.1f %% off)" % [who, side, covered[side], turned[side], due, absf(turned[side] - due) / due * 100.0])
	_check(_hooked(h) and _hooked(watcher), "f: %s: not hitched any more after the ride" % who)
	_check(stopped_at >= 0 and agreed_at >= 0 and agreed_at - stopped_at <= 90, "e: %s: stood at frame %d, agreed at %d" % [who, stopped_at, agreed_at])
	print("OK: e: %s: both screens agree %.2f s after the rider stands" % [who, (agreed_at - stopped_at) / 60.0])
	_same(rider, watcher, "e: %s, stopped" % who)
	_check(_bike(rider).call("dismount"), "f: %s: cannot get off: %s" % [who, _bike(rider).get("last_note")])
	await _until(func(): return int(_bike(watcher).get("remote").get("rider")) == 0)
	await _within(rider, watcher, "%s, got off" % who)
	_check(_bar(rider) and _bar(watcher), "f: %s: the bar on the standing bike: %s / %s" % [who, _bar(rider), _bar(watcher)])
	_stand_at(rider, 0.9)
	await _ticks(3)
	_cart(rider).call("_on_handle")
	await _until(func(): return _off_hook(h) and _off_hook(watcher) and _cart(rider).get("pusher") == player)
	_cart(rider).call("release")
	_check(_off_hook(rider) and _off_hook(watcher), "f: %s: still hitched" % who)
	await _within(rider, watcher, "%s, unhitched" % who)

# e: the same cart on both screens, bodies and pictures, within 1.5 s (and the time it took).
func _within(a: Dictionary, b: Dictionary, what: String) -> void:
	var took := -1
	for t in 90:
		await process_frame
		var d := _apart(a, b)
		if d[0] < 0.02 and d[1] < 1.0:
			took = t + 1
			break
	await _ticks(10)
	var d := _apart(a, b)
	_check(took >= 0 and d[0] < 0.02 and d[1] < 1.0, "e: %s: still %.3f m and %.2f deg apart after 1.5 s" % [what, d[0], d[1]])
	print("OK: e: %s: the same on both after %.2f s: %.4f m, %.3f deg" % [what, took / 60.0, d[0], d[1]])

# Ride forward `metres` (or for `limit` frames); the top speed reached.
func _go(s: Dictionary, metres: float, limit := 600) -> float:
	var from := (s["player"] as Node3D).global_position
	var top := 0.0
	_keys(["move_forward"])
	for t in limit:
		await process_frame
		top = maxf(top, float(_bike(s).get("speed")))
		if (s["player"] as Node3D).global_position.distance_to(from) >= metres:
			break
	for t in 200:
		_keys(["move_back"] if float(_bike(s).get("speed")) > 0.05 else [])
		await process_frame
		if absf(float(_bike(s).get("speed"))) <= 0.05:
			break
	_keys([])
	return top

# How far the handle of the cart body is from the hook of the bike.
func _hook_off(s: Dictionary) -> float:
	var tow: Variant = _bike(s).get("tow")
	if tow == null:
		return INF
	var handle: Vector3 = _cart(s).call("handle_spot")
	var hook: Vector3 = tow.hitch_point()
	return Vector2(handle.x - hook.x, handle.z - hook.z).length()

# g: A hitches, B rides away 10 m and gets off; then A rides.
func _part_g(a: Dictionary, b: Dictionary) -> void:
	var h: Dictionary = _sides[0]
	var who := "%s hitches" % ("host" if a == h else "guest")
	await _bike_home()
	_behind(h)
	await _ticks(30)
	_check(await _hitch(a), "g: %s: cannot: %s" % [who, _bike(a).get("last_note")])
	await _until(func(): return _hooked(a) and _hooked(b))
	_drive(b)
	await _by_bike(b)
	_check(_bike(b).call("mount", b["player"]), "g: %s: the other cannot get on: %s" % [who, _bike(b).get("last_note")])
	_check(await _seated(b, a), "g: %s: the first never saw him on the bike" % who)
	# The handle offers the first nothing while the other sits on the bike the cart hangs on.
	await _ticks(10)
	var handle := _cart(a).get_node("Handle") as Area3D
	_cart(a).set("last_note", "")
	var offered: bool = handle.get("enabled")
	if offered:
		_cart(a).call("_on_handle")
	await _ticks(10)
	_check(not offered and _hooked(a) and _hooked(b), "g: %s: the handle still offers '%s' while a friend rides with the cart (E: '%s', hitched %s / %s)" % [
			who, handle.get("prompt_text"), _cart(a).get("last_note"), _cart(a).get("hitched"), _cart(b).get("hitched")])
	print("OK: g: %s: while the other sits on the bike the handle offers nothing: %s" % [who, not offered])
	var first := _cart(a).global_position
	var top_b: float = await _go(b, 10.0)
	await _ticks(60)
	_check(_cart(a).global_position.distance_to(first) > 7.0 and _cart(a).global_position.distance_to(_cart(b).global_position) < 0.02 and _hook_off(b) < 0.05,
			"g: %s: the other towed it %.1f m, the two %.3f m apart, handle %.3f m off the hook" % [who, _cart(a).global_position.distance_to(first),
			_cart(a).global_position.distance_to(_cart(b).global_position), _hook_off(b)])
	_check(_bike(b).call("dismount"), "g: %s: the other cannot get off: %s" % [who, _bike(b).get("last_note")])
	await _until(func(): return int(_bike(a).get("remote").get("rider")) == 0)
	await _ticks(60)
	_check(_cart(a).get_node("Handle").get("enabled"), "g: %s: the handle stayed dead after the other got off" % who)
	_drive(a)
	await _by_bike(a)
	_check(_bike(a).call("mount", a["player"]), "g: %s: the first cannot get on again: %s" % [who, _bike(a).get("last_note")])
	_check(await _seated(a, b), "g: %s: the second never saw him" % who)
	var second := _cart(b).global_position
	var top_a: float = await _go(a, 8.0)
	await _ticks(60)
	var moved := _cart(b).global_position.distance_to(second)
	_check(top_a > 3.0 and moved > 5.0 and _hook_off(a) < 0.05 and _cart(a).global_position.distance_to(_cart(b).global_position) < 0.02,
			"g: %s: the first rides %.2f m/s, cart moved %.1f m on the other screen, handle %.3f m off" % [who, top_a, moved, _hook_off(a)])
	print("OK: g: %s: the other rides off (%.2f m/s) and gets off; the first gets on and rides %.2f m/s, the cart follows %.1f m on both" % [who, top_b, top_a, moved])
	_check(_bike(a).call("dismount"), "g: %s: cannot get off: %s" % [who, _bike(a).get("last_note")])
	await _until(func(): return int(_bike(b).get("remote").get("rider")) == 0)
	await _ticks(60)
	_drive(a)
	var player := a["player"] as CharacterBody3D
	await _ticks(10)
	_stand_at(a, 0.9)
	await _ticks(3)
	_cart(a).call("_on_handle")
	await _until(func(): return _off_hook(a) and _off_hook(b) and _cart(a).get("pusher") == player)
	_cart(a).call("release")
	await _ticks(60)
	_same(a, b, "g: %s, unhitched again" % who, false)

# h: the rider's line drops while towing. A third one watches as well.
func _part_h(h: Dictionary, g: Dictionary, port: int) -> void:
	_drive(null)
	var third := _side("ThirdSide", OTHER_AT, Vector3(-4.0, 0.02, 0.6))
	(third["net"] as Node).join("127.0.0.1:%d" % port, "Trzeci")
	_check(await _until(func(): return third["net"].online and (third["gs"] as Node).net_guest), "h: the third did not join")
	_build(third)
	await _bike_home()
	_behind(h)
	await _ticks(60)
	_check(await _hitch(g), "h: the guest cannot hitch: %s" % _bike(g).get("last_note"))
	_check(await _until(func(): return _hooked(h) and _hooked(third)), "h: not hitched on the others: %s %s" % [_hooked(h), _hooked(third)])
	await _ticks(20)
	_check(_bike(g).call("mount", g["player"]), "h: the guest cannot get on: %s" % _bike(g).get("last_note"))
	_check(await _seated(g, h), "h: the host never saw him")
	_keys(["move_forward"])
	await _ticks(150)
	var last := _cart(g).global_position
	(g["net"] as Node).leave()
	_keys([])
	var ok := await _until(func(): return _off_hook(h) and _off_hook(third) and int(h["net"].bike.rider) == 0)
	await _ticks(60)
	var off := _cart(h).global_position.distance_to(last)
	_check(ok and off < 1.0, "h: the line drops: off the hook host %s third %s, %.2f m from where he was" % [_off_hook(h), _off_hook(third), off])
	var rest := _cart(h).global_position
	await _ticks(60)
	_check(_cart(h).global_position.distance_to(rest) < 0.001, "h: the cart does not stand")
	_same(h, third, "h: the rider's line drops while towing: the cart stands, off the hook")
	_drive(h)
	await _ticks(10)
	var player := h["player"] as CharacterBody3D
	_stand_at(h)
	await _ticks(3)
	_cart(h).call("_on_handle")
	ok = await _until(func(): return _cart(h).get("pusher") == player and _cart(third).get("holder") == 1)
	_keys(["move_forward"])
	await _ticks(60)
	_keys([])
	_cart(h).call("release")
	await _ticks(60)
	_check(ok and _cart(h).global_position.distance_to(rest) > 0.5, "h: the cart cannot be used after: taken %s, moved %.2f m, %s" % [ok, _cart(h).global_position.distance_to(rest), _cart(h).get("last_note")])
	_same(h, third, "h: ... and can be pushed")
	(third["net"] as Node).leave()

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
