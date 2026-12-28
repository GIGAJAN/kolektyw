# Headless test of the scrap cart towed by the bike (#1179, scripts/bike_tow.gd), on its own flat floor:
# hitching with E, the cart straight behind, the smaller circle it runs on, slower with a load, a post only the cart
# would hit, the drawbar's limit when backing up, taking it off the hook again; last, the real allotments: the repaired
# cart at home can be taken and hooked onto the bike by the gate.
#   godot --headless --path godot -s res://test/bike_cart_test.gd --fixed-fps 60
# Prints the measured numbers and "BIKE CART OK" (exit 0) or "BIKE CART FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const RideBike := preload("res://scripts/ride_bike.gd")
const BikeTow := preload("res://scripts/bike_tow.gd")
const Cart := preload("res://scripts/scrap_cart.gd")
const GameData := preload("res://scripts/game_data.gd")

var _world: Node3D
var _player: CharacterBody3D
var _bike: Node3D
var _cart: CharacterBody3D
var _cfg: Dictionary
var _tow_cfg: Dictionary
var _failed := false

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	_run.call_deferred()

func _fail(why: String) -> void:
	_failed = true
	print("BIKE CART FAIL: ", why)
	quit(1)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _keys_up() -> void:
	for k in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_SHIFT, KEY_E]:
		_key(k, false)

func _box(at: Vector3, size: Vector3, yaw := 0.0) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	b.rotation.y = yaw
	_world.add_child(b)

# A fresh world: floor, the bike at the origin pointing to -z, the cart 1.8 m behind its tail, nose to the bike, the
# player holding its handle. `hitched`: the cart on the hook; `mounted`: and the player in the saddle.
func _make(hitched := true, mounted := true) -> void:
	_keys_up()
	root.get_node("GameState").state["cart"] = {}
	if is_instance_valid(_world):
		root.remove_child(_world)
		_world.free()
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	_box(Vector3(0, -0.5, 0), Vector3(400, 1, 400))
	_player = PlayerScene.instantiate() as CharacterBody3D
	_player.position = Vector3(0, 0.02, 4.4)
	_world.add_child(_player)
	_bike = RideBike.stand(_world, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO))
	_bike.set("cfg", (_cfg as Dictionary).duplicate(true))   # a check may change a number for itself
	_cart = Cart.placed("plots")
	_cart.position = Vector3(0, 0, 2.6)
	_world.add_child(_cart)
	await _ticks(20)
	if not _cart.grab(_player):
		return _fail("could not take the cart")
	if hitched and not _bike.call("hitch", _cart, _player):
		return _fail("could not hitch: %s" % _bike.get("last_note"))
	if mounted and not _bike.call("mount", _player):
		return _fail("could not get on")

func _tow() -> RefCounted:
	return _bike.get("tow") as RefCounted

func _speed() -> float:
	return float(_bike.get("speed"))

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# Handle to hook, metres.
func _gap() -> float:
	return _flat(_cart.handle_spot(), _tow().call("hitch_point"))

func _real_speed(n := 30) -> float:
	var from := _player.global_position
	await _ticks(n)
	return from.distance_to(_player.global_position) * 60.0 / n

func _fill_cart() -> void:
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var heavy := ""
	for id in items:
		if heavy == "" or float(items[id]["weightKg"]) > float(items[heavy]["weightKg"]):
			heavy = id
	while _cart.add_item(heavy):
		pass
	while _cart.add_item("medal"):
		pass

# One full turn with the keys as they are: where the body, the hook and the cart's axle ran.
func _circle() -> Dictionary:
	var body: Array[Vector3] = []
	var hook: Array[Vector3] = []
	var axle: Array[Vector3] = []
	var turned := 0.0
	var last := _player.rotation.y
	var fold := 0.0
	var gap := 0.0
	while absf(turned) < TAU and body.size() < 6000:
		await physics_frame
		turned += angle_difference(last, _player.rotation.y)
		last = _player.rotation.y
		body.append(_player.global_position)
		hook.append(_tow().call("hitch_point"))
		axle.append(_cart.global_position)
		fold = maxf(fold, float(_tow().get("angle")))
		gap = maxf(gap, _gap())
	var mid := Vector3.ZERO
	for p in body:
		mid += p / body.size()
	var r := [0.0, 0.0, 0.0]
	for i in body.size():
		r[0] += _flat(body[i], mid) / body.size()
		r[1] += _flat(hook[i], mid) / body.size()
		r[2] += _flat(axle[i], mid) / body.size()
	return {"mid": mid, "body": r[0], "hook": r[1], "axle": r[2], "fold": rad_to_deg(fold), "gap": gap, "whole": absf(turned) >= TAU, "left": turned > 0.0}

func _run() -> void:
	root.get_node("Places").autostart = false
	root.get_node("GameState").reset_state()
	_cfg = GameData.load_data("bike")["BIKE"]
	_tow_cfg = GameData.load_data("bike")["TOW"]
	var cruise := float(_cfg["cruiseSpeed"])
	var bar := Cart.HANDLE_Z
	var limit := float(_tow_cfg["maxHitchAngleDeg"])

	# 1. Pushing the cart up behind the bike, E on the bike hooks it on.
	await _make(false, false)
	var seat := _bike.get("seat") as Node3D
	var head := _player.get_node("Head") as Node3D
	head.rotation.x = atan2(0.7 - 1.7, _player.global_position.z - 0.825)
	await _ticks(20)
	if _player.get("aimed") != seat or String(seat.get("prompt_text")) != "Podczep wózek":
		return _fail("1. holding the cart, the bike is not '[E] Podczep wózek' (aimed %s, '%s')" % [_player.get("aimed"), seat.get("prompt_text")])
	_key(KEY_E, true)
	await _ticks(5)
	_key(KEY_E, false)
	await _ticks(20)
	if _tow() == null or _player.get("cart") != null or _player.get("bike") != null or _cart.get("hitch") != _bike or _cart.pusher != null:
		return _fail("1. E did not hook the cart on (note: %s)" % _bike.get("last_note"))
	var want_hook := Vector3(0, 0, float(_tow_cfg["hitchBackM"]))
	var gap1 := _flat(_cart.handle_spot(), want_hook)
	var ray := PhysicsRayQueryParameters3D.create(Vector3(3, 0.5, _cart.global_position.z), Vector3(-3, 0.5, _cart.global_position.z), 1)
	var hit := _world.get_world_3d().direct_space_state.intersect_ray(ray)
	var me_free: bool = BikeTow._fits(_player, _player.global_position)
	var handle_says := String(_cart.get_node("Handle").get("prompt_text"))
	if gap1 > 0.02 or hit.get("collider") != _cart or not me_free or handle_says != "Odczep wózek" or String(seat.get("prompt_text")) != "Wsiądź na rower":
		return _fail("1. hitched: handle %.3f m from the hook, solid: %s, I am free: %s, handle says '%s'" % [gap1, hit.get("collider") == _cart, me_free, handle_says])
	print("1. OK: E on the bike with the cart in hand: handle %.3f m from the hook (%.2f m behind the bike's middle), cart solid, I stand free at %s" % [gap1, want_hook.z, _player.global_position])

	# 2 + 4. Straight 20 m: the cart stays on the hook, straight behind; the empty cart's top speed.
	if not _bike.call("mount", _player):
		return _fail("2. could not get on with the cart hitched")
	_key(KEY_W, true)
	var worst_gap := 0.0
	var worst_fold := 0.0
	while _player.global_position.z > -20.0:
		await physics_frame
		worst_gap = maxf(worst_gap, _gap())
		worst_fold = maxf(worst_fold, rad_to_deg(float(_tow().get("angle"))))
		if _player.global_position.z > 10.0 or is_nan(_player.global_position.z):
			return _fail("2. the bike went the wrong way")
	var yaw_off := rad_to_deg(absf(angle_difference(_cart.rotation.y, _player.rotation.y + PI)))
	if worst_gap > 0.02 or worst_fold > 1.0 or yaw_off > 1.0 or absf(_cart.global_position.x) > 0.02:
		return _fail("2. straight: handle up to %.3f m off the hook, drawbar up to %.2f deg, cart yaw %.2f deg off" % [worst_gap, worst_fold, yaw_off])
	await _ticks(120)
	var empty := await _real_speed()
	var want_empty := cruise * float(_tow_cfg["towEmptyShare"])
	if absf(empty - want_empty) > want_empty * 0.03:
		return _fail("4. empty cart: %.2f m/s, should be %.2f" % [empty, want_empty])
	print("2. OK: 20 m straight: handle never more than %.4f m off the hook, drawbar within %.2f deg, cart yaw %.2f deg off the bike's" % [worst_gap, worst_fold, yaw_off])

	# 3. A full circle at that speed: the cart runs inside the hook's circle, by Pythagoras.
	_key(KEY_A, true)
	await _ticks(5 * 60)
	var ring: Dictionary = await _circle()
	var want_axle := sqrt(float(ring["hook"]) * float(ring["hook"]) - bar * bar)
	var want_fold := rad_to_deg(asin(bar / float(ring["hook"])))
	if not ring["whole"] or float(ring["axle"]) >= float(ring["hook"]) or absf(float(ring["axle"]) - want_axle) > want_axle * 0.05 or float(ring["fold"]) > limit or float(ring["gap"]) > 0.02:
		return _fail("3. circle: hook on %.3f m, cart on %.3f m (should be %.3f), drawbar %.1f deg, handle %.3f m off" % [ring["hook"], ring["axle"], want_axle, ring["fold"], ring["gap"]])
	print("3. OK: circle at %.2f m/s: hook on %.3f m, cart's axle on %.3f m (sqrt(R2 - %.1f2) = %.3f), drawbar folded %.1f deg (asin = %.1f, limit %.0f)" % [
			_speed(), ring["hook"], ring["axle"], bar, want_axle, ring["fold"], want_fold, limit])

	# 5. A post that only the cart's box would hit, inside the turn: the bike stops, the cart never touches it.
	var mid: Vector3 = ring["mid"]
	var inner_cart := float(ring["axle"]) - Cart.BOX_SIZE.x * 0.5   # the inside edge of the cart's path
	var inner_me := float(ring["body"]) - float(GameData.load_data("player")["PLAYER"]["radius"])
	var post_r := inner_cart + 0.02   # its middle; it is 0.1 m thick across the path
	if post_r + 0.05 > inner_me - 0.08:
		return _fail("5. no room for a post between the cart's path (%.2f m) and mine (%.2f m)" % [inner_cart, inner_me])
	var from_mid := _cart.global_position - mid
	var where := atan2(from_mid.x, from_mid.z) + (1.0 if ring["left"] else -1.0) * deg_to_rad(80.0)
	var post := mid + Vector3(sin(where), 0.0, cos(where)) * post_r
	_box(Vector3(post.x, 1.0, post.z), Vector3(0.3, 2.0, 0.1), where)   # 0.1 across the path
	var refused_before := int(_tow().get("refused"))
	var touched := 0
	var nearest := 1e9
	var top := 0.0
	var clanks_before := int(_cart.clanks)
	for i in 6 * 60:
		await physics_frame
		if not _cart.call("_clear", _player, _cart.global_position, _cart.rotation.y):
			touched += 1
		nearest = minf(nearest, _flat(_player.global_position, post))
		top = maxf(top, _speed())
	var still := 0.0
	for i in 60:
		var was := _player.global_position
		var cart_was := _cart.global_position
		await physics_frame
		still = maxf(still, maxf(was.distance_to(_player.global_position), cart_was.distance_to(_cart.global_position)))
	var stops := int(_tow().get("refused")) - refused_before
	if stops == 0 or touched > 0 or _speed() != 0.0 or still > 0.01 or nearest < 0.42 or int(_cart.clanks) != clanks_before + 1:
		return _fail("5. post: %d ticks taken back, cart box in the post on %d ticks, speed after %.2f, moves %.4f m a tick, I came within %.2f m, knocks %d" % [
				stops, touched, _speed(), still, nearest, int(_cart.clanks) - clanks_before])
	print("5. OK: a post %.2f m inside my path (cart's inner edge %.2f m, mine %.2f m from the middle): bike stopped from %.2f m/s, the cart's box never in the post, %.5f m of movement a tick with W held, one knock; I passed %.2f m from it" % [
			float(ring["body"]) - post_r, inner_cart, inner_me, top, still, nearest])

	# 4b. A full cart.
	await _make()
	_fill_cart()
	var share := float(_cart.load_share())
	_key(KEY_W, true)
	await _ticks(8 * 60)
	var full := await _real_speed()
	var want_full := cruise * lerpf(float(_tow_cfg["towEmptyShare"]), float(_tow_cfg["towFullShare"]), share)
	if share < 0.98 or absf(full - want_full) > want_full * 0.03 or absf(full - cruise * float(_tow_cfg["towFullShare"])) > cruise * float(_tow_cfg["towFullShare"]) * 0.03:
		return _fail("4. full cart (%.0f%%): %.2f m/s, should be %.2f" % [share * 100.0, full, want_full])
	print("4. OK: cruise with the cart: empty %.2f m/s (%.0f%% of %.2f = %.2f), full (%.1f kg) %.2f m/s (%.0f%% = %.2f)" % [
			empty, float(_tow_cfg["towEmptyShare"]) * 100.0, cruise, want_empty, _cart.load_kg(), full, float(_tow_cfg["towFullShare"]) * 100.0, cruise * float(_tow_cfg["towFullShare"])])

	# 6. Walking pace, full bar for 10 s, then backing up for 3 s: the drawbar never folds past its limit.
	await _make()
	(_bike.get("cfg") as Dictionary)["cruiseSpeed"] = 1.5 / float(_tow_cfg["towEmptyShare"])
	_key(KEY_W, true)
	_key(KEY_A, true)
	var fold := 0.0
	var bad := ""
	var taken_back := 0
	var moved_when_refused := 0.0
	for phase in 3:
		if phase == 1:   # stop, let S go, then S again backs up; with the bar let go the folded drawbar folds further
			_key(KEY_W, false)
			_key(KEY_A, false)
			_key(KEY_S, true)
			await _ticks(90)
			_key(KEY_S, false)
			await _ticks(3)
			_key(KEY_S, true)
		for i in [600, 0, 180][phase]:
			var me := _player.global_transform
			var cart := _cart.global_transform
			var n := int(_tow().get("refused"))
			await physics_frame   # one tick lies between two of these signals
			fold = maxf(fold, rad_to_deg(float(_tow().get("angle"))))
			if int(_tow().get("refused")) - n == 1:
				taken_back += 1
				moved_when_refused = maxf(moved_when_refused, maxf(me.origin.distance_to(_player.global_position), cart.origin.distance_to(_cart.global_position)))
				moved_when_refused = maxf(moved_when_refused, maxf(absf(angle_difference(me.basis.get_euler().y, _player.rotation.y)), absf(angle_difference(cart.basis.get_euler().y, _cart.rotation.y))))
			if not (_player.global_position.is_finite() and _cart.global_position.is_finite() and is_finite(_cart.rotation.y) and is_finite(_speed())):
				bad = "not a number at tick %d of phase %d" % [i, phase]
		if phase == 0 and (fold > limit or _speed() < 1.4):
			return _fail("6. tight circle forward: drawbar up to %.1f deg at %.2f m/s" % [fold, _speed()])
	if bad != "" or fold > limit + 0.01 or taken_back == 0 or moved_when_refused > 0.00001 or _gap() > 0.02:
		return _fail("6. %s; drawbar up to %.2f deg (limit %.0f), %d ticks taken back, moved %.6f in them, handle %.3f m off the hook" % [bad, fold, limit, taken_back, moved_when_refused, _gap()])
	print("6. OK: 1.5 m/s, full bar 10 s, then backing up 3 s: drawbar never past %.2f deg (limit %.0f); backing up folded it to the limit and %d ticks were taken back, nothing moved in them (%.6f)" % [fold, limit, taken_back, moved_when_refused])
	# Forward again straightens it out.
	_key(KEY_S, false)
	_key(KEY_W, true)
	await _ticks(240)
	if _speed() < 1.4 or rad_to_deg(float(_tow().get("angle"))) > 10.0:
		return _fail("6. cannot ride out of the folded drawbar: %.2f m/s, %.1f deg" % [_speed(), rad_to_deg(float(_tow().get("angle")))])

	# 7. Off the bike, E on the handle: in your hands again, it pushes as before; the bike alone is fast again.
	await _make()
	_key(KEY_W, true)
	await _ticks(120)
	_key(KEY_W, false)
	_key(KEY_S, true)
	await _ticks(120)
	_key(KEY_S, false)
	if not _bike.call("dismount"):
		return _fail("7. could not get off with the cart hitched")
	await _ticks(10)
	var parked_gap := _gap()
	var cart_at := _cart.global_position
	if parked_gap > 0.02 or _cart.collision_layer != 1 or (_world.get_node("Vehicle").get_child(0) as CollisionShape3D).disabled or not BikeTow._fits(_player, _player.global_position):
		return _fail("7. parked with the cart: handle %.3f m off the hook, or something is not solid, or I stand in it" % parked_gap)
	_cart.call("_on_handle")
	await _ticks(5)
	var rolled_back := _flat(cart_at, _cart.global_position)
	if _player.get("cart") != _cart or _tow() != null or _cart.get("hitch") != null or String(_cart.get_node("Handle").get("prompt_text")) != "Złap wózek":
		return _fail("7. E on the handle did not take the cart off the hook (note: %s)" % _bike.get("last_note"))
	if _player.global_position.distance_to(_cart.handle_spot()) > 0.05 or absf(rolled_back - float(_tow_cfg["unhitchBackM"])) > 0.01:
		return _fail("7. unhitched: I am %.2f m off the handle, the cart rolled back %.2f m" % [_player.global_position.distance_to(_cart.handle_spot()), rolled_back])
	_key(KEY_W, true)
	await _ticks(5 * 60)
	var push := Vector2(_player.velocity.x, _player.velocity.z).length()
	var push_want := float(GameData.load_data("cart")["CART"]["pushSpeed"])
	if absf(push - push_want) > 0.02 or _player.global_position.distance_to(_cart.handle_spot()) > 0.05:
		return _fail("7. pushing after unhitching: %.2f m/s, should be %.2f" % [push, push_want])
	_key(KEY_W, false)
	await _ticks(20)
	_cart.release()
	if not _bike.call("mount", _player):
		return _fail("7. could not get on the bike after unhitching")
	_key(KEY_W, true)
	await _ticks(8 * 60)
	var alone := await _real_speed()
	if absf(alone - cruise) > cruise * 0.03 or _flat(cart_at, _cart.global_position) < 5.0:
		return _fail("7. the bike alone: %.2f m/s, should be %.2f" % [alone, cruise])
	print("7. OK: parked, both solid, handle %.4f m off the hook; E on the handle: cart rolls %.2f m back into my hands, pushes at %.2f m/s (as before: %.2f); the bike alone rides at %.2f m/s again" % [parked_gap, rolled_back, push, push_want, alone])
	# No room behind the cart: it stays on the hook.
	await _make(true, false)
	_box(Vector3(0, 1.0, _cart.global_position.z + 0.95), Vector3(4, 2, 0.2))
	await _ticks(3)
	_cart.call("_on_handle")
	if _tow() == null or _player.get("cart") != null or String(_bike.get("last_note")) != String(_tow_cfg["text"]["noRoomOff"]):
		return _fail("7. unhitched into a wall")

	# 8. At home: the repaired cart is the real one, and it hooks onto the bike by the gate.
	_keys_up()
	root.remove_child(_world)
	_world.free()
	var gs := root.get_node("GameState")
	gs.reset_state()
	gs.state["cart_repaired"] = true
	root.get_node("Places").set("current", "plots")
	var home := (load("res://scenes/places/plots.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(home)
	current_scene = home
	await _ticks(20)
	_cart = Cart.of(home) as CharacterBody3D
	_bike = home.get_node("BikeRide")
	_player = home.get_node("Player") as CharacterBody3D
	if _cart == null or not home.has_node("CartWreck/Cart"):
		return _fail("8. no cart to push at home once it is repaired")
	var stood := _cart.global_position
	_player.global_position = _cart.handle_spot()
	if not _cart.grab(_player) or not _bike.call("hitch", _cart, _player):
		return _fail("8. at home: could not take the cart and hook it on (%s / %s)" % [_cart.get("last_note"), _bike.get("last_note")])
	if _gap() > 0.02 or not _bike.call("mount", _player) or (gs.state["cart"] as Dictionary).get("plots", {}).is_empty():
		return _fail("8. at home: handle %.3f m off the hook, or could not get on, or the cart's place is not kept" % _gap())
	print("8. OK: at home the repaired cart (it stood at %.1f, %.1f) hooks onto the bike by the gate: handle %.4f m from the hook, cart at %.1f, %.1f" % [stood.x, stood.z, _gap(), _cart.global_position.x, _cart.global_position.z])
	if not _failed:
		print("BIKE CART OK")
		quit(0)
