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

func _frames(n: int) -> void:
	for i in n:
		await process_frame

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

# Ride forward until the cart's axle is at `z`, then stop.
func _ride_cart_to(z: float) -> bool:
	_key(KEY_W, true)
	for i in 1800:
		await physics_frame
		if _cart.global_position.z <= z:
			break
	_key(KEY_W, false)
	_key(KEY_S, true)
	for i in 180:
		await physics_frame
		if _speed() <= 0.05:
			break
	_key(KEY_S, false)
	await _ticks(30)
	return _cart.global_position.z <= z + 0.05

# Push the cart by hand with `key` until it has gone `metres` (or 3 s are up): how far it went.
func _push(key: Key, metres: float) -> float:
	var from := _cart.global_position
	_key(key, true)
	for i in 180:
		await physics_frame
		if _flat(from, _cart.global_position) >= metres:
			break
	_key(key, false)
	await _ticks(30)
	return _flat(from, _cart.global_position)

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
	var to_saddle := _flat(_player.global_position, _bike.global_position)
	if to_saddle > float(_cfg["mountReach"]) - 0.5:
		return _fail("1. hitched: I stand %.2f m from the bike's middle, 'Wsiądź na rower' reaches %.1f m" % [to_saddle, _cfg["mountReach"]])
	print("1. OK: E on the bike with the cart in hand: handle %.3f m from the hook (%.2f m behind the bike's middle), cart solid, I stand free at %s, %.2f m from the bike's middle ('Wsiądź' reaches %.1f m)" % [gap1, want_hook.z, _player.global_position, to_saddle, _cfg["mountReach"]])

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

	# 3b. With the cart the pair leans less and turns wider (TOW.maxLateralAccel).
	var tow_pull := float(_tow_cfg["maxLateralAccel"])
	var lean_now := rad_to_deg(absf(float(_bike.get("lean"))))
	var want_r := _speed() * _speed() / tow_pull
	if lean_now > 8.5 or absf(float(ring["body"]) - want_r) > want_r * 0.1:
		return _fail("3. with the cart: lean %.2f deg (at most 8.5), circle %.2f m (should be %.2f)" % [lean_now, ring["body"], want_r])
	print("3. OK: with the cart the pair leans %.2f deg (alone 19.6) on a circle of %.2f m (v2 / %.1f = %.2f)" % [lean_now, ring["body"], tow_pull, want_r])

	# 5. Two posts the bike passes between but the cart's corner meets (#1185). With 0.3 m of room on the other side the
	# cart swings past and the pair rides on; with a gap narrower than the cart it stops, the cart's box in nothing.
	for room: float in [0.3, -0.02]:
		await _make()
		var half := Cart.BOX_SIZE.x * 0.5
		_box(Vector3(half - 0.04 + 0.1, 1.0, -14.0), Vector3(0.2, 2.0, 0.2))    # 4 cm into the cart's way on the right
		_box(Vector3(-half - room - 0.1, 1.0, -14.0), Vector3(0.2, 2.0, 0.2))   # `room` beside the cart on the left
		_key(KEY_W, true)
		var touched := 0
		var fastest := 0.0
		var slowest := 99.0
		var worst_step := 0.0
		for i in 9 * 60:
			var was := [_player.global_position, _cart.global_position]
			var n := int(_tow().get("refused"))
			await physics_frame
			if not _cart.call("_clear", _player, _cart.global_position, _cart.rotation.y):
				touched += 1
			if int(_tow().get("refused")) > n:
				worst_step = maxf(worst_step, maxf(_player.global_position.distance_to(was[0]), _cart.global_position.distance_to(was[1])))
			fastest = maxf(fastest, _speed())
			if _player.global_position.z < -12.0:
				slowest = minf(slowest, _speed())
		var through := _cart.global_position.z < -16.0
		if room > 0.0:
			if not through or touched > 0 or int(_tow().get("scraped")) == 0 or int(_tow().get("refused")) > 0 or slowest < fastest * 0.5 or _gap() > 0.02 or int(_cart.clanks) != 1:
				return _fail("5. posts with %.1f m of room: through: %s, cart box in a post on %d ticks, %d ticks scraped, %d taken back, slowest %.2f of %.2f m/s, knocks %d" % [
						room, through, touched, _tow().get("scraped"), _tow().get("refused"), slowest, fastest, _cart.clanks])
			print("5. OK: a post 4 cm into the cart's way, 0.3 m of room on the other side: the cart swung past in %d ticks, one knock, never in the post; %.2f m/s before, never slower than %.2f" % [_tow().get("scraped"), fastest, slowest])
		else:
			if through or touched > 0 or _speed() != 0.0 or int(_tow().get("refused")) == 0 or worst_step > 0.00001 or _player.global_position.z > -14.2:   # (the rider is between the posts: the space behind him must be free too)
				return _fail("5. posts with no room: through: %s, cart box in a post on %d ticks, speed %.2f, %d ticks taken back, moved %.5f in them, I am at z %.2f" % [
						through, touched, _speed(), _tow().get("refused"), worst_step, _player.global_position.z])
			print("5. OK: a gap 2 cm narrower than the cart: the bike is through, the cart is not: stopped from %.2f m/s, the cart's box never in a post, nothing moved in the %d ticks taken back" % [fastest, _tow().get("refused")])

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
	if bad != "" or fold > limit + 0.01 or fold < limit - 1.0 or moved_when_refused > 0.00001 or _gap() > 0.02:
		return _fail("6. %s; drawbar up to %.2f deg (limit %.0f), %d ticks taken back, moved %.6f in them, handle %.3f m off the hook" % [bad, fold, limit, taken_back, moved_when_refused, _gap()])
	print("6. OK: 1.5 m/s, full bar 10 s, then backing up 3 s: drawbar never past %.2f deg (limit %.0f); backing up folded it to the limit, where it is pushed round (%d ticks taken back, nothing moved in them: %.6f)" % [fold, limit, taken_back, moved_when_refused])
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

	# 9. Low things on the hook (#1185): the pair crosses what the bike alone crosses, and pays for each once.
	for thing: Array in [["8 cm block", 0.08, 0.5], ["12 cm board", 0.12, 0.03]]:
		await _make()
		(_bike.get("cfg") as Dictionary)["coastDecel"] = 0.0   # so that what is lost is what the thing took
		var tall := float(thing[1])
		_box(Vector3(0, tall * 0.5, -14.0 - float(thing[2]) * 0.5), Vector3(6, tall, float(thing[2])))
		_key(KEY_W, true)
		while _player.global_position.z > -12.0:
			await physics_frame
		_key(KEY_W, false)
		var came := _speed()
		var cart_top := 0.0
		var in_it := 0
		while _cart.global_position.z > -17.0 and _speed() > 0.01:
			await physics_frame
			cart_top = maxf(cart_top, _cart.global_position.y)
			if not _cart.call("_clear", _player, _cart.global_position, _cart.rotation.y):
				in_it += 1
		var keep := float(_cfg["rollOverKeep"])
		if _cart.global_position.z > -17.0 or absf(_speed() - came * keep) > 0.15 or int(_tow().get("refused")) > 0 or in_it > 0 or cart_top > tall + 0.02 \
				or absf(_cart.global_position.y) > 0.01 or _gap() > 0.02:
			return _fail("9. %s with the cart: cart at z %.2f, %.2f m/s after %.2f (should be %.2f), %d ticks taken back, cart box in it on %d ticks, cart rose to %.3f m" % [
					thing[0], _cart.global_position.z, _speed(), came, came * keep, _tow().get("refused"), in_it, cart_top])
		print("9. OK: a %s with the cart on the hook: both over it, %.2f m/s before, %.2f after (one loss of %.0f%%), the cart rose to %.3f m, never in it, no tick taken back" % [
				thing[0], came, _speed(), (1.0 - keep) * 100.0, cart_top])

	# 10. Getting free (#1185). A post that the cart, cutting the corner of a tight turn, meets squarely used to hold the
	# pair for good. Now the cart is swung round it. Then, as a rider would: S for 1.5 s, W and steering away.
	await _make()
	(_bike.get("cfg") as Dictionary)["cruiseSpeed"] = 1.5 / float(_tow_cfg["towEmptyShare"])
	_key(KEY_W, true)
	_key(KEY_A, true)
	await _ticks(6 * 60)
	var turn: Dictionary = await _circle()
	var centre: Vector3 = turn["mid"]
	var out := _cart.global_position - centre
	var spot := atan2(out.x, out.z) + deg_to_rad(80.0)
	var post_at := centre + Vector3(sin(spot), 0.0, cos(spot)) * float(turn["axle"])   # on the line the cart's middle runs
	_box(Vector3(post_at.x, 1.0, post_at.z), Vector3(0.06, 2.0, 0.06))
	var in_post := 0
	var slowest_by := 99.0
	var met_at := Vector3.ZERO
	for i in 4 * 60:
		await physics_frame
		if not _cart.call("_clear", _player, _cart.global_position, _cart.rotation.y):
			in_post += 1
		if int(_tow().get("scraped")) > 0:
			if met_at == Vector3.ZERO:
				met_at = _player.global_position
			slowest_by = minf(slowest_by, _speed())
	var swung := int(_tow().get("scraped"))
	if swung == 0 or int(_tow().get("refused")) > 0 or slowest_by < 0.3 or in_post > 0:
		return _fail("10. a post in the cart's way in a tight turn: swung past in %d ticks, %d taken back, slowest %.2f m/s, cart box in it on %d ticks" % [swung, _tow().get("refused"), slowest_by, in_post])
	_key(KEY_W, false)
	_key(KEY_A, false)
	_key(KEY_S, true)
	var from_here := _player.global_position
	await _ticks(90)
	_key(KEY_S, false)
	_key(KEY_W, true)
	_key(KEY_D, true)
	for i in 5 * 60:
		await physics_frame
		if not _cart.call("_clear", _player, _cart.global_position, _cart.rotation.y):
			in_post += 1
	var away := _flat(from_here, _player.global_position)
	if away < 2.0 or in_post > 0 or _gap() > 0.02 or int(_tow().get("refused")) > 0:
		return _fail("10. after the post: S 1.5 s, W + steering away 5 s: %.2f m away (at least 2), %d ticks taken back, cart box in the post on %d ticks" % [away, _tow().get("refused"), in_post])
	print("10. OK: a post square in the cart's way in a tight turn: swung round it in %d ticks, never slower than %.2f m/s, none taken back; then S 1.5 s, W + steering away: %.2f m off after 5 s; the cart's box never in the post" % [swung, slowest_by, away])
	# What still catches it is a gap it cannot pass. From there S must be free: backing out is the way.
	await _make()
	var half_cart := Cart.BOX_SIZE.x * 0.5
	_box(Vector3(half_cart - 0.04 + 0.1, 1.0, -14.0), Vector3(0.2, 2.0, 0.2))
	_box(Vector3(-half_cart + 0.02 - 0.1, 1.0, -14.0), Vector3(0.2, 2.0, 0.2))
	_key(KEY_W, true)
	await _ticks(7 * 60)
	var caught_at := _player.global_position
	var taken := int(_tow().get("refused"))
	_key(KEY_W, false)
	_key(KEY_S, true)
	await _ticks(3 * 60)
	var backed := _flat(caught_at, _player.global_position)
	if taken == 0 or backed < 2.0 or int(_tow().get("refused")) > taken or _gap() > 0.02:
		return _fail("10. caught in a gap (%d ticks taken back): S for 3 s backed %.2f m, %d more taken back" % [taken, backed, int(_tow().get("refused")) - taken])
	print("10. OK: caught in a gap narrower than the cart (%d ticks taken back): S backs the pair out, %.2f m in 3 s, none taken back" % [taken, backed])

	# 11. Backing up straight, bar centred: the drawbar is steadied.
	await _make()
	var from_z := _player.global_position.z
	_key(KEY_S, true)
	var folded := 0.0
	for i in 5 * 60:
		await physics_frame
		folded = maxf(folded, rad_to_deg(float(_tow().get("angle"))))
	var back_m := _player.global_position.z - from_z
	if back_m < 3.0 or folded > 15.0 or int(_tow().get("refused")) > 0 or _gap() > 0.02:
		return _fail("11. backing straight 5 s: %.2f m (at least 3), drawbar up to %.1f deg (at most 15), %d ticks taken back" % [back_m, folded, _tow().get("refused")])
	print("11. OK: backing up straight for 5 s: %.2f m, the drawbar never folded more than %.2f deg, no tick taken back" % [back_m, folded])
	# The same after a turn has left the drawbar folded: it comes straight instead of folding up.
	await _make()
	_key(KEY_W, true)
	_key(KEY_A, true)
	await _ticks(4 * 60)
	_key(KEY_W, false)
	_key(KEY_A, false)
	_key(KEY_S, true)
	await _ticks(60)   # brakes to a stop
	_key(KEY_S, false)
	await _ticks(20)
	var fold_was := rad_to_deg(float(_tow().get("angle")))
	_key(KEY_S, true)
	await _ticks(5 * 60)
	var fold_is := rad_to_deg(float(_tow().get("angle")))
	if fold_was < 2.0 or fold_is > fold_was * 0.5 or int(_tow().get("refused")) > 0:
		return _fail("11. backing up with the drawbar at %.1f deg: %.1f deg after 5 s, %d ticks taken back" % [fold_was, fold_is, _tow().get("refused")])
	print("11. OK: backing up with the drawbar folded %.1f deg: %.1f deg after 5 s" % [fold_was, fold_is])

	# 12. Folded to the limit by backing up with full lock: riding forward unfolds it at once.
	await _make()
	_key(KEY_S, true)
	_key(KEY_A, true)
	await _ticks(4 * 60)
	var at_limit := rad_to_deg(float(_tow().get("angle")))
	var took := int(_tow().get("refused"))
	_key(KEY_S, false)
	_key(KEY_A, false)
	_key(KEY_W, true)
	await _ticks(3 * 60)
	var unfolded := rad_to_deg(float(_tow().get("angle")))
	if at_limit < limit - 1.0 or took > 0 or int(_tow().get("refused")) > took or unfolded > 10.0 or _speed() < 2.0:
		return _fail("12. full lock backwards folded to %.1f deg (%d ticks taken back); forward: %d more taken back, %.1f deg after 3 s at %.2f m/s" % [
				at_limit, took, int(_tow().get("refused")) - took, unfolded, _speed()])
	print("12. OK: full lock backwards folds the drawbar to %.1f deg; there it is pushed round at the limit (%d ticks taken back in 4 s); riding forward: none taken back, %.1f deg after 3 s" % [at_limit, took, unfolded])

	# 16. A trap like the hut's door leaf (#1185 audit): stopped at a wall with the drawbar a little folded and a post
	# close on each side of the cart's front corners. Easing the drawbar straight, or swinging the cart, would turn a
	# corner into a post; the cart can only go back as it stands. S for 1.5 s must back the pair out.
	await _make()
	var hook_now: Vector3 = _tow().call("hitch_point")
	var folded_bar := (_bike.call("ahead") as Vector3).rotated(Vector3.UP, deg_to_rad(2.0))
	var as_left: Array = _tow().call("_pose", hook_now, folded_bar)
	_cart.global_position = as_left[0]
	_cart.rotation.y = as_left[1]
	var tyre_z := _player.global_position.z - float(_cfg["seatBackM"]) - 0.755
	_box(Vector3(0, 1.5, tyre_z - 0.02 - 0.5), Vector3(8, 3, 1))   # the wall, 2 cm ahead of the front tyre
	for side: float in [-1.0, 1.0]:
		var corner := _cart.global_transform * Vector3(side * (Cart.BOX_SIZE.x * 0.5 + 0.005 + 0.03), 1.0, Cart.BOX_AT.z + Cart.BOX_SIZE.z * 0.5 - 0.03)
		_box(corner, Vector3(0.06, 2.0, 0.06), _cart.rotation.y)   # 5 mm from the cart's side
	await _ticks(5)
	if not _cart.call("_clear", _player, _cart.global_position, _cart.rotation.y):
		return _fail("16. the trap was built into the cart")
	_key(KEY_W, true)
	await _ticks(60)
	_key(KEY_W, false)
	var trapped_at := _player.global_position
	_key(KEY_S, true)
	var in_trap := 0
	var fold_most := 0.0
	for i in 90:
		await physics_frame
		if not _cart.call("_clear", _player, _cart.global_position, _cart.rotation.y):
			in_trap += 1
		fold_most = maxf(fold_most, rad_to_deg(float(_tow().get("angle"))))
	var out_by := _flat(trapped_at, _player.global_position)
	if out_by < 0.3 or in_trap > 0 or fold_most > limit or _gap() > 0.02 or _flat(trapped_at, Vector3(0, 0, float(_cfg["seatBackM"]))) > 0.05:
		return _fail("16. trapped at a wall with posts at the cart's corners: S for 1.5 s backed %.2f m (at least 0.3), cart box in a post on %d ticks, fold up to %.1f deg, W had moved it %.2f m" % [
				out_by, in_trap, fold_most, _flat(trapped_at, Vector3(0, 0, float(_cfg["seatBackM"])))])
	print("16. OK: at a wall, the drawbar folded 2 deg, posts 5 mm from the cart's front corners: S for 1.5 s backs the pair %.2f m, the cart's box never in a post, fold never over %.1f deg, %d ticks taken back" % [out_by, fold_most, _tow().get("refused")])

	# 13. A look over the shoulder (#1185): a crouch key held turns the head round to the cart, the bike rides on.
	await _make()
	_key(KEY_W, true)
	await _ticks(4 * 60)
	var cam := _player.get_node("Head/Camera3D") as Camera3D
	var want_back := float(_cfg["lookBackDeg"])
	var heading := _player.rotation.y
	var looks := []
	for side: Array in [["left", -120.0], ["right", 300.0]]:
		await _ticks(30)   # the side is taken anew only once the head is all the way back (about 1 s after letting go)
		_player.call("look", Vector2(side[1], 40))   # the head a little to that side and down, as the mouse leaves it
		await _ticks(5)
		var head_was := rad_to_deg(float(_bike.get("head_yaw")))
		var before_turn := _player.rotation.y
		_key(KEY_CTRL, true)
		await _ticks(36)       # 0.6 s
		var seen := rad_to_deg(float(_bike.call("looking_yaw")))
		var cam_yaw := rad_to_deg(Vector3.FORWARD.rotated(Vector3.UP, _player.rotation.y).signed_angle_to(-cam.global_basis.z * Vector3(1, 0, 1), Vector3.UP))
		var to_cart := rad_to_deg((-cam.global_basis.z).angle_to(_cart.global_position + Vector3.UP * 0.5 - cam.global_position))
		_player.call("look", Vector2(900, 0))   # the mouse is not read meanwhile
		await _ticks(30)
		_key(KEY_CTRL, false)
		await _ticks(36)
		var back_at := rad_to_deg(float(_bike.call("looking_yaw")))
		var sign := 1.0 if side[0] == "left" else -1.0
		if absf(seen - sign * want_back) > 2.0 or absf(absf(cam_yaw) - want_back) > 6.0 or to_cart > 40.0 or absf(back_at - head_was) > 2.0 \
				or absf(rad_to_deg(float(_bike.get("head_yaw"))) - head_was) > 0.001 or absf(angle_difference(before_turn, _player.rotation.y)) > 0.0001:
			return _fail("13. look back %s: head at %.1f deg after 0.6 s (should be %.0f), the camera %.1f, the cart %.1f deg off the middle of the view; %.1f deg 0.6 s after letting go (was %.1f); the bike turned %.3f deg" % [
					side[0], seen, sign * want_back, cam_yaw, to_cart, back_at, head_was, rad_to_deg(angle_difference(before_turn, _player.rotation.y))])
		looks.append("%s: head %.1f deg after 0.6 s, the cart %.0f deg off the middle of the view, back at %.1f deg 0.6 s after letting go" % [side[0], seen, to_cart, back_at])
	if absf(rad_to_deg(angle_difference(heading, _player.rotation.y))) > 1.0 or _speed() < 4.0:
		return _fail("13. looking back the bike turned %.2f deg or slowed to %.2f m/s" % [rad_to_deg(angle_difference(heading, _player.rotation.y)), _speed()])
	print("13. OK: a crouch key held, riding at %.2f m/s: %s; the bike's heading did not change while looking, the mouse was not read" % [_speed(), "; ".join(looks)])

	# 18. Let go of the look back, then at once steer and turn the mouse the other way: the head comes back the way it
	# went, it does not jump over to the other shoulder. The side changes only once the head is back, to the side
	# steered and looked to meanwhile (#1185 audit: it used to be forgotten).
	await _make()
	_key(KEY_W, true)
	await _ticks(2 * 60)
	_key(KEY_CTRL, true)
	var ticks_held := 0
	while float((_bike.get("look_back") as RefCounted).get("share")) <= 0.95 and ticks_held < 120:
		await physics_frame
		ticks_held += 1
	var was := rad_to_deg(float(_bike.call("looking_yaw")))
	_key(KEY_CTRL, false)
	_key(KEY_D, true)
	var jump := 0.0
	var flipped := false
	# The easing itself moves at most this far in one tick (the first after letting go), plus the mouse's few degrees.
	var step_most := float(_cfg["lookBackDeg"]) * (1.0 - exp(-float(_cfg["lookBackEase"]) / 60.0)) + 2.0
	for i in 90:
		if i < 20:
			_player.call("look", Vector2(20, 0))   # to the right
		await physics_frame
		var now_at := rad_to_deg(float(_bike.call("looking_yaw")))
		jump = maxf(jump, absf(now_at - was))
		flipped = flipped or (absf(was) > 90.0 and absf(now_at) > 90.0 and signf(was) != signf(now_at))
		was = now_at
	_key(KEY_D, false)
	var left_share := float((_bike.get("look_back") as RefCounted).get("share"))
	await _ticks(60)   # nothing more is pressed: the side steered and looked to DURING the way back must count
	_key(KEY_CTRL, true)
	await _ticks(36)
	var other := rad_to_deg(float(_bike.call("looking_yaw")))
	_key(KEY_CTRL, false)
	if ticks_held >= 120 or jump > step_most or flipped or left_share != 0.0 or absf(other + float(_cfg["lookBackDeg"])) > 2.0:
		return _fail("18. released over the left shoulder, then D and the mouse to the right: the view moved up to %.1f deg in one tick (at most %.1f), jumped shoulders: %s, share left %.3f; D again once back and the key held: %.1f deg (should be -%.0f)" % [
				jump, step_most, flipped, left_share, other, float(_cfg["lookBackDeg"])])
	print("18. OK: released over the left shoulder, D and the mouse to the right at once: at most %.1f deg in one tick (the easing itself: under %.1f), no jump to the other shoulder; once back, the key alone: %.1f deg, over the right shoulder" % [jump, step_most, other])

	# 19. What the bike takes the cart up, the hands take down (#1234): up on a pallet (12 cm, or 8; on the hook it
	# rides over 13, by hand up only 5) it comes off the hook where it stands, and pushed on it rolls down to the ground.
	var on_pallet := []
	# name, the pallet, where the cart's axle is taken (from the pallet's middle), where I stand (x) and whether up on it
	for pallet: Array in [["across, 12 cm, I on the ground", Vector3(2.5, 0.12, 1.3), -0.55, 1.7, false],
			["along, 12 cm, I up on it", Vector3(1.3, 0.12, 2.5), 0.1, 0.55, true],
			["across, 8 cm, I on the ground", Vector3(2.5, 0.08, 1.3), -0.55, 1.7, false]]:
		await _make()
		_bike.get("cfg")["cruiseSpeed"] = 1.2
		var at_z := -6.0
		var size: Vector3 = pallet[1]
		_box(Vector3(0, size.y * 0.5, at_z), size)
		if not await _ride_cart_to(at_z + float(pallet[2])):
			return _fail("19. %s: could not ride the cart onto the pallet (cart at z %.2f)" % [pallet[0], _cart.global_position.z])
		var up := _cart.global_position.y
		if not _bike.call("dismount"):
			return _fail("19. %s: could not get off" % pallet[0])
		await _ticks(20)
		_player.global_position = Vector3(float(pallet[3]), (size.y if pallet[4] else 0.0) + 0.02, _cart.handle_spot().z)
		await _ticks(20)
		_bike.set("last_note", "")
		_cart.call("_on_handle")
		if up < size.y - 0.01 or _tow() != null or _player.get("cart") != _cart:
			return _fail("19. %s: cart at %.3f m, not unhitched into my hands: the bike says '%s', the cart '%s'" % [pallet[0], up, _bike.get("last_note"), _cart.get("last_note")])
		var went := await _push(KEY_W, 2.0)   # away from the bike
		var down := _cart.global_position.y
		if went < 1.5 or absf(down) > 0.005:
			return _fail("19. %s: by hand off it: %.2f m (at least 1.5), the cart's floor at %.3f m (0.00)" % [pallet[0], went, down])
		on_pallet.append("%s (cart %.2f m up): %.2f m by hand, down to %.3f m" % [pallet[0], up, went, down])
	# Askew over a corner: the axle on a 12 cm pallet turned 35 deg to the cart and 0.3 m to its side. The pallet is
	# put under the cart where the unhitching leaves it (unhitchBackM from the bike). It comes off the hook like anywhere;
	# by hand it will not stir there, and the tug (scripts/cart_tug.gd) jerks it free.
	var tugged := []
	for up_on_it: bool in [false, true]:
		await _make()
		_bike.get("cfg")["cruiseSpeed"] = 1.2
		if not await _ride_cart_to(-6.0) or not _bike.call("dismount"):
			return _fail("19. askew: could not ride the pair on and get off")
		await _ticks(20)
		var left_at: Vector3 = _cart.global_position - _cart.global_basis.z * float(_tow_cfg["unhitchBackM"])
		var turned := _cart.rotation.y - deg_to_rad(35.0)
		var middle: Vector3 = left_at - Basis(Vector3.UP, turned) * Vector3(0.3, 0.0, 0.0)
		_box(Vector3(middle.x, 0.06, middle.z), Vector3(0.8, 0.12, 1.2), turned)
		_cart.global_position.y = 0.12
		_player.global_position = Vector3(middle.x, 0.14, middle.z) if up_on_it else Vector3(1.7, 0.02, _cart.handle_spot().z)
		await _ticks(20)
		_cart.call("_on_handle")
		if _tow() != null or _player.get("cart") != _cart:
			return _fail("19. askew over a corner, I at %.2f m: not unhitched into my hands: '%s'" % [_player.global_position.y, _bike.get("last_note")])
		var stirred := maxf(await _push(KEY_W, 1.0), await _push(KEY_S, 1.0))
		if stirred > 0.3 or not _cart.tug.offered:
			return _fail("19. askew: by hand %.2f m (wedged: under 0.3), the tug offered: %s" % [stirred, _cart.tug.offered])
		var said: String = _cart.last_note
		_key(KEY_SPACE, true)
		await _ticks(3)
		_key(KEY_SPACE, false)
		await _ticks(90)
		var after := maxf(await _push(KEY_W, 1.0), await _push(KEY_S, 1.0))
		if _cart.tug.tugs != 1 or after < 1.0:
			return _fail("19. askew: '%s', Space: %d tugs, then %.2f m by hand (at least 1)" % [said, _cart.tug.tugs, after])
		tugged.append("I at %.2f m: '%s', then %.2f m" % [0.12 if up_on_it else 0.0, said, after])
	# Flat ground in a 1.2 m wide passage with a wall 1.6 m beyond the cart: it comes off the hook (a dry try used to refuse).
	await _make()
	if not await _ride_cart_to(-14.0) or not _bike.call("dismount"):
		return _fail("19. passage: could not ride the pair on and get off")
	await _ticks(20)
	var axle: Vector3 = _cart.global_position - _cart.global_basis.z * float(_tow_cfg["unhitchBackM"])
	var beyond := -_cart.global_basis.z
	for side: float in [-1.0, 1.0]:
		_box(Vector3(axle.x + side * 0.7, 1.0, axle.z), Vector3(0.2, 2.0, 3.4))
	_box(Vector3(axle.x, 1.0, axle.z + signf(beyond.z) * 1.7), Vector3(1.6, 2.0, 0.2))
	_player.global_position = Vector3(1.7, 0.02, axle.z)
	await _ticks(10)
	_cart.call("_on_handle")
	if _tow() != null or _player.get("cart") != _cart:
		return _fail("19. a 1.2 m passage, a wall 1.6 m beyond the cart: not unhitched: '%s'" % _bike.get("last_note"))
	# On flat ground it comes off too, and by hand goes 1 m back, forth, left and right.
	await _make()
	if not await _ride_cart_to(-14.0):
		return _fail("19. could not ride the pair on (cart at z %.2f)" % _cart.global_position.z)
	_bike.call("dismount")
	await _ticks(20)
	_cart.call("_on_handle")
	if _tow() != null or _player.get("cart") != _cart:
		return _fail("19. on flat ground: could not unhitch (%s)" % _bike.get("last_note"))
	var ways := []
	var hand_fwd := await _push(KEY_W, 2.0)   # away from the bike, which stands just behind the one pushing
	var hand_back := await _push(KEY_S, 1.0)
	ways = [hand_fwd, hand_back]
	for by_deg: float in [90.0, 180.0]:
		_cart.call("turn", deg_to_rad(by_deg))
		for i in 240:
			await physics_frame
		ways.append(await _push(KEY_W, 1.0))
		await _push(KEY_S, 1.0)
	if ways.min() < 1.0:
		return _fail("19. unhitched on flat ground: by hand forward %.2f, back %.2f, one side %.2f, the other %.2f m (each at least 1)" % ways)
	print("19. OK: unhitched up on a pallet and rolled off it by hand: %s; askew over a corner it comes off and is tugged free (%s); comes off in a 1.2 m passage with a wall 1.6 m beyond; on flat ground by hand %.2f m forward, %.2f back, %.2f and %.2f to the sides" % (["; ".join(on_pallet), "; ".join(tugged)] + ways))

	# 23. On a slope, with the one unhitching lower than the cart, it comes off the hook as on the flat.
	var slopes := []
	for deg: float in [2.5, 6.0]:
		await _make()
		var floor_body := _world.get_child(0) as StaticBody3D
		_bike.call("dismount")
		await _ticks(20)
		var pivot := Vector3(_cart.global_position.x, 0.0, _cart.global_position.z)
		var tilt := Basis(Vector3.RIGHT, -deg_to_rad(deg))   # the ground falls away towards the bike
		floor_body.global_transform = Transform3D(tilt, pivot + tilt * (Vector3(0, -0.5, 0) - pivot))
		await _ticks(5)
		var hook_at: Vector3 = _tow().call("hitch_point")
		_player.global_position = Vector3(hook_at.x + 0.9, (hook_at.z - pivot.z) * tan(deg_to_rad(deg)) + 0.03, hook_at.z)
		await _ticks(30)
		var lower := _cart.global_position.y - _player.global_position.y
		_bike.set("last_note", "")
		_cart.call("_on_handle")
		if lower < 0.03 or _tow() != null or _player.get("cart") != _cart:
			return _fail("23. slope of %.1f deg, I stand %.3f m below the cart: the bike says '%s'" % [deg, lower, _bike.get("last_note")])
		slopes.append("%.1f deg, I %.2f m below the cart" % [deg, lower])
	print("23. OK: on a slope the cart comes off the hook: " + "; ".join(slopes))

	# 20. A cart left half up on an 8 cm block is fetched by the bike; and since #1234 the hands roll it off as well.
	var by_hand := 0.0
	for with_bike: bool in [true, false]:
		await _make(false, false)
		_cart.release()
		_cart.global_position = Vector3(1.6, 0.08, 1.9)
		_cart.rotation.y = 0.0
		_box(Vector3(1.83, 0.04, 1.9), Vector3(0.5, 0.08, 0.04))   # under the axle and the right-hand side
		_player.global_position = Vector3(1.6, 0.02, 3.6)
		await _ticks(10)
		if not _cart.grab(_player):
			return _fail("20. could not take the cart by its handle: %s" % _cart.get("last_note"))
		if with_bike:
			if not _bike.call("hitch", _cart, _player) or _cart.global_position.y > 0.01 or _gap() > 0.02:
				return _fail("20. could not hitch it: '%s', cart at %.3f m, hooked: %s" % [_bike.get("last_note"), _cart.global_position.y, _tow() != null])
		else:
			by_hand = await _push(KEY_W, 1.0)
			if by_hand < 1.0 or absf(_cart.global_position.y) > 0.005:
				return _fail("20. by hand off the block: %.2f m, the cart's floor at %.3f m" % [by_hand, _cart.global_position.y])
	print("20. OK: a cart half on an 8 cm block hooks onto the bike and comes down; by hand it rolls off it too (%.2f m)" % by_hand)
	# A hook-on that is refused (a wall behind the bike) leaves the cart its own step.
	await _make(false, false)
	_cart.release()
	_box(Vector3(0, 0.5, 1.4), Vector3(2, 1, 0.1))
	_cart.global_position = Vector3(1.6, 0.0, 1.9)
	await _ticks(10)
	var hooked: bool = _bike.call("hitch", _cart, _player)
	if hooked or absf(float((_cart.get("cfg") as Dictionary)["maxStepM"]) - float(GameData.load_data("cart")["CART"]["maxStepM"])) > 0.0001:
		return _fail("20. a refused hook-on: hooked %s, the cart's step left at %.2f m" % [hooked, (_cart.get("cfg") as Dictionary)["maxStepM"]])

	# 21. Wedged, then free (#1185 audit): a gap the bike passes and the cart does not, for good (30 ticks refused in a row,
	# the bike still). The bike is through the gap, so it must back out of it whole before it can turn away: S for 3 s
	# (1 s or 2 s leave its front wheel between the posts and W wedges it again), then W and steering away: 3 m off after 5 s.
	var half_w := Cart.BOX_SIZE.x * 0.5
	var free_runs := []
	var free_ok := true
	for loaded: bool in [false, true]:
		for side: float in [-1.0, 1.0]:
			await _make()
			if loaded:
				_fill_cart()
			_box(Vector3(side * (half_w - 0.04 + 0.1), 1.0, -14.0), Vector3(0.2, 2.0, 0.2))
			_box(Vector3(-side * (half_w - 0.02 + 0.1), 1.0, -14.0), Vector3(0.2, 2.0, 0.2))
			_key(KEY_W, true)
			var in_row := 0
			var ran: Array[Vector3] = []
			for i in 9 * 60:
				var n := int(_tow().get("refused"))
				await physics_frame
				in_row = in_row + 1 if int(_tow().get("refused")) > n else 0
				ran.append(_player.global_position)
			var stirred := 0.0
			for i in range(ran.size() - 60, ran.size()):
				stirred = maxf(stirred, _flat(ran[-61], ran[i]))
			var wedged_at := _player.global_position
			if in_row < 30 or stirred >= 0.05:
				return _fail("21. no true wedge: %d ticks refused in a row, moved %.3f m in the last second" % [in_row, stirred])
			_key(KEY_W, false)
			_key(KEY_S, true)
			await _ticks(3 * 60)
			_key(KEY_S, false)
			_key(KEY_W, true)
			_key(KEY_A if side > 0.0 else KEY_D, true)
			var gap_most := 0.0
			for i in 5 * 60:
				await physics_frame
				gap_most = maxf(gap_most, _gap())
			var got := _flat(wedged_at, _player.global_position)
			free_ok = free_ok and got >= 3.0 and gap_most <= 0.02
			free_runs.append("%.1f kg, post on the %s: %.2f m" % [_cart.load_kg(), "right" if side > 0.0 else "left", got])
	if not free_ok:
		return _fail("21. wedged in a gap, S 3 s, then W + steering away 5 s (at least 3 m): " + "; ".join(free_runs))
	print("21. OK: wedged in a gap, S 3 s, then W + steering away 5 s: " + "; ".join(free_runs))

	# 22. Full lock backwards goes on (#1185 audit): from rest S with A or D for 6 s, the drawbar never past its limit
	# and the bike still moving in the last 2 s; then W for 3 s straightens it (under 10 deg; a full cart needs 2.3 s), no tick refused.
	var lock_runs := []
	var lock_ok := true
	for loaded: bool in [false, true]:
		for key: Key in [KEY_A, KEY_D]:
			await _make()
			if loaded:
				_fill_cart()
			_key(KEY_S, true)
			_key(key, true)
			var most_fold := 0.0
			var marks: Array[Vector3] = [_player.global_position]
			for i in 6 * 60:
				await physics_frame
				most_fold = maxf(most_fold, rad_to_deg(float(_tow().get("angle"))))
				if i % 120 == 119:
					marks.append(_player.global_position)
			var taken_6s := int(_tow().get("refused"))
			_key(KEY_S, false)
			_key(key, false)
			_key(KEY_W, true)
			await _ticks(3 * 60)
			var after := rad_to_deg(float(_tow().get("angle")))
			var more := int(_tow().get("refused")) - taken_6s
			var first_m := _flat(marks[0], marks[1])
			var last_m := _flat(marks[2], marks[3])
			lock_ok = lock_ok and most_fold <= limit + 0.01 and last_m >= 0.3 and after < 10.0 and more == 0
			lock_runs.append("%.1f kg %s: fold up to %.2f deg, %.2f m in 0-2 s, %.2f m in 4-6 s, %d refused; W 3 s: %.1f deg, %d refused" % [
					_cart.load_kg(), "S+A" if key == KEY_A else "S+D", most_fold, first_m, last_m, taken_6s, after, more])
	if not lock_ok:
		return _fail("22. full lock backwards: " + "; ".join(lock_runs))
	print("22. OK: full lock backwards: " + "; ".join(lock_runs))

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

	# 14. Save (#1178 audit): taking the cart off the hook rolls it back 0.5 m; the save must have it where it stands.
	if not _bike.call("dismount"):
		return _fail("14. could not get off at home")
	await _ticks(20)
	var hung := _cart.global_position
	_cart.call("_on_handle")
	await _ticks(5)
	var kept: Array = (gs.state["cart"] as Dictionary)["plots"]["pos"]
	var stale := _flat(Vector3(kept[0], kept[1], kept[2]), _cart.global_position)
	if _player.get("cart") != _cart or stale > 0.01:
		return _fail("14. unhitched: the cart stands %.2f m from where the save has it (it rolled %.2f m back)" % [stale, _flat(hung, _cart.global_position)])
	print("14. OK: unhitched at home: the cart rolled %.2f m back and the save has it there (%.3f m off)" % [_flat(hung, _cart.global_position), stale])

	# 15. Load: the bike's place is not saved, the cart's is. With the cart left on the bike's own spot the bike used to
	# load inside it; now the bike stands further up the path and the cart is where it was saved.
	_cart.release()
	var park: Dictionary = GameData.load_data("plots/site")["vehicle"]
	var left_at := Vector3(park["at"][0], 0.0, park["at"][1])
	(gs.state["cart"] as Dictionary)["plots"] = {"pos": [left_at.x, 0.0, left_at.z], "yaw": deg_to_rad(float(park["yaw"]) - 90.0), "load": ["medal"]}
	root.remove_child(home)
	home.free()
	home = (load("res://scenes/places/plots.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(home)
	current_scene = home
	await _ticks(20)
	_cart = Cart.of(home) as CharacterBody3D
	_bike = home.get_node("BikeRide")
	_player = home.get_node("Player") as CharacterBody3D
	var apart := _flat(_bike.global_position, _cart.global_position)
	var moved := _flat(_bike.global_position, left_at)
	var cart_off := _flat(_cart.global_position, left_at)
	var free: bool = _cart.call("_clear", _player, _cart.global_position, _cart.rotation.y)
	_player.global_position = _bike.global_position + Vector3(1.2, 0.05, 0.0)
	if not free or cart_off > 0.01 or moved < 0.5 or moved > 4.01 or absf(fmod(moved + 0.001, 0.5)) > 0.01 or not _bike.call("mount", _player):
		return _fail("15. loaded with the cart on the bike's spot: bike and cart %.2f m apart, the cart's box free: %s, the cart %.2f m from where it was saved, the bike %.2f m from its spot" % [apart, free, cart_off, moved])
	print("15. OK: loaded with the cart saved on the bike's spot: the cart is where it was saved (%.3f m off), the bike stands %.1f m further up the path, %.2f m from the cart (was 0.00), the cart's box free, the bike can be ridden" % [cart_off, moved, apart])

	# 17. The cart at home with things on it (#1178 audit): the things on the bed are freed and made anew whenever the load
	# changes; plots_cart.gd kept them in its list of meshes and then wrote to freed ones every frame (a script error in
	# the log, which the "all" kind of this test's line in ci_tests.txt would catch) and stopped switching the shadows.
	_bike.call("dismount")
	var keeper := home.get_node("CartWreck")
	var bed := _cart.get("_load_view") as Node3D
	var wood := (_cart.get("_look") as Node3D).find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var loaded_with := bed.get_child_count()
	_cart.add_item("medal")
	await _frames(60)
	(_cart.get("load_ids") as Array).pop_back()
	_cart.call("_changed")
	await _frames(60)
	var near_m := float(GameData.load_data("cart")["WRECK"]["near_m"])
	var on := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var near_ok := wood.cast_shadow == on and (bed.get_child(0) as MeshInstance3D).cast_shadow == on
	_player.global_position = _cart.global_position + Vector3(near_m + 6.0, 0.05, 0.0)
	await _frames(10)
	var far_ok := wood.cast_shadow != on and (bed.get_child(0) as MeshInstance3D).cast_shadow != on
	_player.global_position = _cart.global_position + Vector3(2.0, 0.05, 0.0)
	await _frames(10)
	var back_ok := wood.cast_shadow == on and (bed.get_child(0) as MeshInstance3D).cast_shadow == on
	var freed := (keeper.get("_meshes") as Array).filter(func(m: Variant) -> bool: return not is_instance_valid(m)).size()
	if loaded_with != 1 or bed.get_child_count() != 1 or freed > 0 or not near_ok or not far_ok or not back_ok:
		return _fail("17. the loaded cart at home: %d things loaded from the save, %d on the bed now, %d freed meshes still listed, shadows near %s, far %s, near again %s" % [loaded_with, bed.get_child_count(), freed, near_ok, far_ok, back_ok])
	print("17. OK: the cart loaded from the save with 1 thing on it; one more put on and taken off, 120 frames: no freed mesh in the list (%d kept), its shadows and the thing's still switch off beyond %.0f m and on again" % [(keeper.get("_meshes") as Array).size(), near_m])
	if not _failed:
		print("BIKE CART OK")
		quit(0)
