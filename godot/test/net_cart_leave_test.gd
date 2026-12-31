# Leaving and dropping with the shared home cart (#1186 audit): a guest's own save never gets the room's cart, the host's
# save is right when a rider drops while he is away, and the host does not take a guest's numbers on trust.
# Two computers (sometimes three) in one process, as test/net_bike_cart_test.gd, whose helpers this uses. Every case
# opens a room of its own.
#   godot --headless --path godot -s res://test/net_cart_leave_test.gd --fixed-fps 60
# Prints the measured numbers and "NET CART LEAVE OK" (exit 0) or "NET CART LEAVE FAIL: <reason>" (exit 1).
extends "res://test/net_bike_cart_test.gd"

const OWN_AT := Vector3(9.0, 0.0, 9.0)   # the guest's own cart, in his own save
const OWN_YAW := 0.3
const OWN_LOAD := ["tin_can", "bottle"]
const HOST_LOAD := ["medal"]
const GUEST_AT := Vector3(-1.6, 0.02, -0.8)

var _port := 0
var _rooms := 0
var _only := ""   # `-- 1`, `-- 4` ...: run one part only

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)
		print("NET CART LEAVE FAIL: ", why)

func _end() -> void:
	_keys([])
	if _fails.is_empty():
		print("NET CART LEAVE OK")
		quit(0)
	else:
		print("NET CART LEAVE FAIL: %d checks" % _fails.size())
		quit(1)

func _run() -> void:
	root.get_node("Places").autostart = false
	root.get_node("WorldClock").set_process(false)
	root.get_node("GameState").reset_state()
	_port = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 500 + OS.get_process_id() % 300
	var scene := Node3D.new()
	root.add_child(scene)
	current_scene = scene
	var args := OS.get_cmdline_user_args()
	_only = args[0] if args.size() > 0 else ""
	if _only in ["", "1"]:
		for state: String in ["empty", "holding", "rides", "watches"]:
			for how: String in ["host quits", "line drops", "guest leaves"]:
				await _leave_case(state, how)
	if _only in ["", "2"]:
		await _rider_drops_host_on_raid()
	if _only in ["", "3"]:
		await _rider_drops_host_away()
	if _only in ["", "4"]:
		await _far_pose()
		await _unknown_bike()
		await _bike_numbers()
	_end()

# ---- a room per case ----

# A host with his cart built, and a guest whose allotments are built BEFORE he joins (he opens the menu at home).
func _room(host_bike := true) -> Array:
	_rooms += 1
	var h := _side("H%d" % _rooms, CART_AT, Vector3(-1.6, 0.02, 0.6), {"plots": {"pos": [CART_AT.x, 0.0, CART_AT.z], "yaw": 0.0, "load": HOST_LOAD.duplicate()}})
	var g := _side("G%d" % _rooms, OWN_AT, GUEST_AT, {"plots": {"pos": [OWN_AT.x, 0.0, OWN_AT.z], "yaw": OWN_YAW, "load": OWN_LOAD.duplicate()}})
	_sides = [h, g]
	_port += 1
	_check(h["net"].host("Gospodarz", _port) == OK, "host() failed (is port %d taken?)" % _port)
	_build(h)
	if not host_bike:   # gone before its first tick: the host has never said where the bike stands
		(h["bike"] as Node).free()
	_build(g)
	await _ticks(20)
	g["before"] = JSON.stringify((g["gs"] as Node).state["cart"]["plots"])
	_check(await _join(g), "the guest did not join")
	return [h, g]

func _join(g: Dictionary) -> bool:
	(g["net"] as Node).join("127.0.0.1:%d" % _port, "Kolega")
	var ok := await _until(func(): return g["net"].online and (g["gs"] as Node).net_guest and _cart(g).get("load_ids") == HOST_LOAD)
	await _ticks(30)
	return ok

func _close() -> void:
	_keys([])
	_drive(null)
	for i in range(_sides.size() - 1, -1, -1):   # guests first
		var net: Node = _sides[i]["net"]
		if net.online:
			net.leave()
	await _ticks(3)
	for s: Dictionary in _sides:
		(s["net"] as Node).get_parent().queue_free()
	_sides = []
	await _ticks(3)

func _saved(s: Dictionary) -> Dictionary:
	return (s["gs"] as Node).state["cart"].get("plots", {})

func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _mount(s: Dictionary) -> bool:
	_drive(s)
	await _ticks(10)
	return _bike(s).call("mount", s["player"])

# ---- 1: the guest leaves in any state ----

func _leave_case(state: String, how: String) -> void:
	var what := "1 %s, %s" % [state, how]
	var pair: Array = await _room()
	var h: Dictionary = pair[0]
	var g: Dictionary = pair[1]
	var player := g["player"] as CharacterBody3D
	var home_bike := BIKE_AT
	if state in ["empty", "holding"]:   # the host takes the room's bike elsewhere first
		_check(await _mount(h), "%s: the host cannot get on" % what)
		await _go(h, 3.0)
		_bike(h).call("dismount")
		await _ticks(40)
	if state == "holding":
		_drive(g)
		await _ticks(10)
		_stand_at(g)
		await _ticks(3)
		_cart(g).call("_on_handle")
		_check(await _until(func(): return _cart(g).get("pusher") == player), "%s: no handles" % what)
		_keys(["move_forward"])
		await _ticks(90)
	elif state in ["rides", "watches"]:
		var rider: Dictionary = g if state == "rides" else h
		_behind(h)
		await _ticks(30)
		_check(await _hitch(rider), "%s: cannot hitch: %s" % [what, _bike(rider).get("last_note")])
		_check(await _until(func(): return _hooked(h) and _hooked(g)), "%s: not hitched on both" % what)
		_check(await _mount(rider), "%s: cannot get on: %s" % [what, _bike(rider).get("last_note")])
		_keys(["move_forward"])
		await _ticks(150)
	var moved_bike := (_bike(g).get("look") as Node3D).global_position.distance_to(home_bike.origin)
	_check(moved_bike > 1.0, "%s: the room's bike has not moved, nothing to put back (%.2f m)" % [what, moved_bike])
	var room_cart := _cart(g).global_position
	match how:
		"host quits":
			h["net"].leave()
		"line drops":
			(h["net"] as Node).multiplayer.multiplayer_peer.disconnect_peer(g["net"].my_id())
		"guest leaves":   # from the menu: a physics tick runs before anything notices
			g["net"].leave()
	_check(await _until(func(): return not g["net"].online), "%s: the guest is still in the room" % what)
	await _ticks(5)
	_keys([])
	await _ticks(40)
	var after := JSON.stringify(_saved(g))
	_check(after == g["before"], "%s: his save has changed\n    before %s\n    after  %s" % [what, g["before"], after])
	var cart := _cart(g)
	var look := cart.get("_look") as Node3D
	var off := maxf(cart.global_position.distance_to(OWN_AT), look.global_position.distance_to(OWN_AT))
	_check(off < 0.01 and absf(angle_difference(cart.rotation.y, OWN_YAW)) < 0.001 and cart.get("load_ids") == OWN_LOAD,
			"%s: his cart is %.3f m from his own spot (room's was at %s), yaw %.3f, load %s" % [what, off, room_cart, cart.rotation.y, cart.get("load_ids")])
	_check(cart.get("holder") == 0 and cart.get("pusher") == null and player.get("cart") == null and player.get("bike") == null
			and bool(player.get("hands_free")), "%s: hands not free: holder %s, pusher %s, cart %s, bike %s" % [what, cart.get("holder"),
			cart.get("pusher") != null, player.get("cart") != null, player.get("bike") != null])
	_check(_off_hook(g), "%s: something is still on the hook" % what)
	var bike := _bike(g)
	var shown := bike.get("look") as Node3D
	var bike_off := shown.global_position.distance_to(home_bike.origin)
	var bike_turned := rad_to_deg(absf(angle_difference(shown.global_rotation.y, home_bike.basis.get_euler().y)))
	_check(bike_off < 0.01 and bike_turned < 0.5 and bike.get("rider") == null and bool(bike.get("seat").get("enabled"))
			and not (bike.call("_solid_shape") as CollisionShape3D).disabled,
			"%s: his bike is %.3f m and %.1f deg from its own spot (was %.2f m off in the room), rider %s" % [what, bike_off, bike_turned, moved_bike, bike.get("rider") != null])
	var mounted := await _mount(g)
	await _ticks(10)
	_check(mounted and bike.call("dismount"), "%s: the bike cannot be got on and off: %s" % [what, bike.get("last_note")])
	await _ticks(20)
	# One ordinary push of his own cart, offline.
	_stand_at(g)
	await _ticks(3)
	cart.call("_on_handle")
	var taken: bool = cart.get("pusher") == player
	_keys(["move_forward"])
	await _ticks(60)
	_keys([])
	await _ticks(10)
	cart.call("release")
	var pushed := _v(_saved(g)["pos"]).distance_to(OWN_AT)
	_check(taken and pushed > 0.3 and _saved(g)["load"] == OWN_LOAD, "%s: the offline push: taken %s, saved %.2f m on, load %s" % [what, taken, pushed, _saved(g)["load"]])
	print("%s: save before %s / after %s; cart %.4f m from its spot, bike %.4f m (%.2f m off in the room); offline push %.2f m" % [
			what, g["before"], after, off, bike_off, moved_bike, pushed])
	await _close()

# ---- 2 and 3: the rider drops while the host is elsewhere ----

# The guest hitches and rides on; the host's allotments are then gone from his computer. Stops, still in the saddle.
func _tow_then_host_leaves(h: Dictionary, g: Dictionary) -> void:
	_behind(h)
	await _ticks(30)
	_check(await _hitch(g), "the guest cannot hitch: %s" % _bike(g).get("last_note"))
	_check(await _until(func(): return _hooked(h) and _hooked(g)), "not hitched on both")
	_check(await _mount(g), "the guest cannot get on: %s" % _bike(g).get("last_note"))
	_check(await _seated(g, h), "the host never saw him")
	_keys(["move_forward"])
	await _ticks(60)
	_cart(h).free()
	(h["bike"] as Node).free()
	await _ticks(60)
	_keys([])
	for t in 300:
		_keys(["move_back"] if float(_bike(g).get("speed")) > 0.05 else [])
		await process_frame
		if absf(float(_bike(g).get("speed"))) <= 0.05:
			break
	_keys([])
	await _ticks(40)

# Where the host's save must have the cart once it is off the hook: unhitchBackM back along its drawbar.
func _rolled_back(e: Dictionary) -> Vector3:
	var back := float(GameData.load_data("bike")["TOW"]["unhitchBackM"])
	return _v(e["pos"]) - Basis(Vector3.UP, float(e["yaw"])) * Vector3(0.0, 0.0, back)

const GameData := preload("res://scripts/game_data.gd")

func _rider_drops_host_on_raid() -> void:
	var pair: Array = await _room()
	var h: Dictionary = pair[0]
	var g: Dictionary = pair[1]
	await _tow_then_host_leaves(h, g)
	# The host is in the depot now, with that raid's cart.
	var raid := Cart.placed("depot") as CharacterBody3D
	raid.set("net_loot", h["net"].loot)
	raid.set("gs_node", h["gs"])
	raid.set("spot_override", {"pos": [20.0, 0.0, 20.0], "yawDeg": 0.0})
	(h["world"] as Node).add_child(raid)
	await _ticks(30)
	var before := _saved(h).duplicate(true)
	var want := _rolled_back(before)
	var raid_at := raid.global_position
	g["net"].leave()
	await _ticks(60)
	var got := _v(_saved(h)["pos"])
	var went := got.distance_to(_v(before["pos"]))
	_check(got.distance_to(want) < 0.02 and not bool(h["net"].loot.home["hitched"]),
			"2: the home cart in the host's save went %.3f m (0.5 wanted), %.3f m from where it should be, hitched %s" % [went, got.distance_to(want), h["net"].loot.home["hitched"]])
	_check(raid.global_position.distance_to(raid_at) < 0.001 and not bool(raid.get("hitched")) and raid.get("load_ids") == [],
			"2: the raid cart was touched: moved %.3f m, hitched %s, load %s" % [raid.global_position.distance_to(raid_at), raid.get("hitched"), raid.get("load_ids")])
	print("2: rider drops, host on the raid: home cart %s -> %s (%.3f m back), hitched %s; raid cart moved %.3f m" % [
			_v(before["pos"]), got, went, h["net"].loot.home["hitched"], raid.global_position.distance_to(raid_at)])
	await _close()

func _rider_drops_host_away() -> void:
	var pair: Array = await _room()
	var h: Dictionary = pair[0]
	var g: Dictionary = pair[1]
	var third := _side("T%d" % _rooms, OWN_AT, Vector3(-4.0, 0.02, 0.6))
	(third["net"] as Node).join("127.0.0.1:%d" % _port, "Trzeci")
	_check(await _until(func(): return third["net"].online and (third["gs"] as Node).net_guest), "3: the third did not join")
	_build(third)
	_sides.append(third)
	await _ticks(30)
	await _tow_then_host_leaves(h, g)
	_check(_hooked(third), "3: the third does not see it hitched")
	var want := _rolled_back(_saved(h))
	g["net"].leave()
	var took := -1
	for t in 60:
		await process_frame
		if _off_hook(third) and _cart(third).global_position.distance_to(_v(_saved(h)["pos"])) < 0.02:
			took = t + 1
			break
	await _ticks(40)
	var off := _cart(third).global_position.distance_to(_v(_saved(h)["pos"]))
	_check(took > 0 and off < 0.02 and _off_hook(third) and _v(_saved(h)["pos"]).distance_to(want) < 0.02,
			"3: the third's cart is %.3f m from the host's saved spot, off the hook %s" % [off, _off_hook(third)])
	print("3: rider drops, host away: third's cart off the hook %s, %.4f m from the host's saved spot, after %.2f s" % [_off_hook(third), off, took / 60.0])
	await _close()

# ---- 4: a guest's numbers ----

func _msg(pos: Vector3, yaw: float) -> Dictionary:
	return {"pos": [pos.x, pos.y, pos.z], "yaw": yaw, "slow": false, "clank": false}

func _take_handle(g: Dictionary) -> void:
	_drive(g)
	await _ticks(10)
	_stand_at(g)
	await _ticks(3)
	_cart(g).call("_on_handle")
	_check(await _until(func(): return _cart(g).get("pusher") == g["player"]), "4: the guest gets no handles")

# 4a: a cart pose far off, and one that is not a number: from the holder, with the host at home and away.
func _far_pose() -> void:
	for away: bool in [false, true]:
		var pair: Array = await _room()
		var h: Dictionary = pair[0]
		var g: Dictionary = pair[1]
		if away:
			_cart(h).free()
			await _ticks(10)
		var where := "host away" if away else "host at home"
		for bad: Array in [["50 m away", CART_AT + Vector3(50.0, 0.0, 0.0)], ["past the fence", Vector3(31.0, 0.0, CART_AT.z)], ["NaN", Vector3(NAN, 0.0, NAN)]]:
			await _take_handle(g)
			_drive(null)   # his own honest poses stop, so that only the bad one arrives
			await _ticks(20)
			var before := _v(_saved(h)["pos"]) if away else _cart(h).global_position
			if bad[0] == "past the fence":
				# Within a step of the last accepted pose, so only the fence can refuse it.
				before = Vector3(29.0, 0.0, CART_AT.z)
				if away:
					_saved(h)["pos"] = [before.x, before.y, before.z]
				else:
					_cart(h).position = before
			g["net"].loot.cart_send("pose", _msg(bad[1], 0.0))
			var moved := 0.0
			for t in 40:
				await process_frame
				var now := _v(_saved(h)["pos"]) if away else _cart(h).global_position
				moved = maxf(moved, now.distance_to(before))
			var after := _v(_saved(h)["pos"]) if away else _cart(h).global_position
			var holds: bool = _cart(g).get("pusher") != null
			var apart := _cart(g).global_position.distance_to(after)
			_check(moved < 0.001, "4a: %s, %s: the host's cart went %.2f m from %s" % [where, bad[0], moved, before])
			_check(not holds and apart < 0.02, "4a: %s, %s: the sender is not corrected: still holds %s, %.3f m from the host's" % [where, bad[0], holds, apart])
			print("4a: %s, pose %s: host's cart %s -> %s (moved at most %.3f m); the sender holds it: %s, %.4f m from the host's" % [where, bad[0], before, after, moved, holds, apart])
			_cart(g).call("release")
			await _ticks(20)
		await _close()

# 4b: the host has never seen the bike: no hitching.
func _unknown_bike() -> void:
	var pair: Array = await _room(false)
	var h: Dictionary = pair[0]
	var g: Dictionary = pair[1]
	_check(not h["net"].bike.known, "4b: the host does know the bike")
	var before := _cart(h).global_position
	g["net"].loot.cart_send("hitch", _msg(before + Vector3(20.0, 0.0, 0.0), 0.0))
	await _ticks(40)
	var after := _cart(h).global_position
	_check(after.distance_to(before) < 0.001 and not bool(_cart(h).get("hitched")), "4b: hitched with the bike unknown: %s -> %s, hitched %s" % [before, after, _cart(h).get("hitched")])
	_check(_off_hook(g) and _cart(g).global_position.distance_to(after) < 0.02, "4b: the sender is not corrected")
	print("4b: bike unknown, hitch: host's cart %s -> %s, hitched %s; sender off the hook %s, %.4f m from the host's" % [
			before, after, _cart(h).get("hitched"), _off_hook(g), _cart(g).global_position.distance_to(after)])
	# The same by the game's own way (the handle, then E on the bike): refused, and nobody is left "pushing".
	_cart(h).position = Vector3(2.0, 0.0, 2.5)
	_cart(h).call("_changed")
	await _ticks(30)
	await _take_handle(g)
	_bike(g).call("_on_used")
	await _ticks(40)
	_check(_off_hook(g) and not bool(_cart(h).get("hitched")) and _cart(h).get("holder") == 0 and _cart(g).get("holder") == 0 and _cart(g).global_position.distance_to(_cart(h).global_position) < 0.02,
			"4b: by the bike itself: off the hook %s, the host's hitched %s, holder %s / %s" % [_off_hook(g), _cart(h).get("hitched"), _cart(h).get("holder"), _cart(g).get("holder")])
	print("4b: handle and E on the unknown bike: hitched host %s guest %s, holder %s / %s" % [_cart(h).get("hitched"), _cart(g).get("hitched"), _cart(h).get("holder"), _cart(g).get("holder")])
	await _close()

# 4c: the bike: a pose that is not a number or jumps, getting on from far off, or with the bike far off.
func _bike_numbers() -> void:
	var pair: Array = await _room()
	var h: Dictionary = pair[0]
	var g: Dictionary = pair[1]
	var bike: NetBike = h["net"].bike
	_check(await _mount(g), "4c: cannot get on: %s" % _bike(g).get("last_note"))
	_check(await _seated(g, h), "4c: the host never saw him")
	await _ticks(30)
	_drive(null)
	await _ticks(20)
	var player := g["player"] as CharacterBody3D
	for bad: Array in [["NaN", Vector3(NAN, 0.0, NAN)], ["50 m on", player.global_position + Vector3(50.0, 0.0, 0.0)]]:
		var before := bike.spot
		for i in 3:
			if bad[0] == "NaN":   # straight into the bike's ear: over the line it would poison his figure too (net_avatar.gd)
				bike._on_pose(g["net"].my_id(), "", bad[1], 0.0, false)
			else:
				g["net"].send_pose("", bad[1], 0.0, false)
			await _ticks(5)
		_check(bike.spot.is_finite() and bike.spot.distance_to(before) < 0.001 and bike.rider == g["net"].my_id(),
				"4c: bike pose %s: the host's bike went from %s to %s" % [bad[0], before, bike.spot])
		print("4c: bike pose %s: host's bike %s -> %s" % [bad[0], before, bike.spot])
		g["net"].send_pose("", player.global_position, player.global_rotation.y, false)
		await _ticks(10)
	_bike(g).call("dismount", true)
	await _ticks(30)
	_check(bike.rider == 0, "4c: not off")
	# He is 30 m from it and says he gets on.
	var spot := bike.spot
	for i in 3:
		g["net"].send_pose("", spot + Vector3(0.0, 0.0, 30.0), 0.0, false)
		await _ticks(5)
	_check(_bike(g).call("mount", player), "4c: cannot get on locally: %s" % _bike(g).get("last_note"))
	await _ticks(40)
	var shown := (_bike(g).get("look") as Node3D).global_position
	_check(bike.rider == 0 and bike.spot.distance_to(spot) < 0.001, "4c: got on from 30 m: rider %d, bike %s -> %s" % [bike.rider, spot, bike.spot])
	_check(_bike(g).get("rider") == null and player.get("bike") == null and shown.distance_to(spot) < 0.02,
			"4c: the sender is not put off: rider %s, his bike %.2f m from the host's" % [_bike(g).get("rider") != null, shown.distance_to(spot)])
	print("4c: mount from 30 m: host rider %d, bike %s -> %s; sender in the saddle %s, his bike %.4f m from the host's" % [
			bike.rider, spot, bike.spot, _bike(g).get("rider") != null, shown.distance_to(spot)])
	# He stands by it and says it is 20 m off (getting on, and getting off).
	g["net"].send_pose("", spot + Vector3(1.0, 0.0, 0.0), 0.0, false)
	await _ticks(300)   # the bike has stood a while: that must not widen what he may claim
	(g["net"].bike as Node).rpc_id(1, "_mount", spot + Vector3(20.0, 0.0, 0.0), 0.0)
	await _ticks(30)
	_check(bike.rider == 0 and bike.spot.distance_to(spot) < 0.001, "4c: got on a bike '20 m off': rider %d, %s -> %s" % [bike.rider, spot, bike.spot])
	print("4c: mount claiming the bike 20 m off: host rider %d, bike %s -> %s" % [bike.rider, spot, bike.spot])
	_check(await _mount(g), "4c: cannot get on again")
	_check(await _seated(g, h), "4c: the host never saw him again")
	await _ticks(20)
	_drive(null)
	spot = bike.spot
	(g["net"].bike as Node).rpc_id(1, "_off", spot + Vector3(20.0, 0.0, 0.0), 0.0)
	await _ticks(30)
	_check(bike.rider == 0 and bike.spot.distance_to(spot) < 0.001, "4c: got off '20 m away': rider %d, %s -> %s" % [bike.rider, spot, bike.spot])
	print("4c: off claiming 20 m away: host rider %d, bike %s -> %s" % [bike.rider, spot, bike.spot])
	await _close()
