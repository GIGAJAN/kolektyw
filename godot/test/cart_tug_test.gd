# Headless test of the tug (#1234, scripts/cart_tug.gd): a hand-held cart that no key moves is offered a jerk with
# Space, and after one it drives again. 1. the poses the third audit found wedged; 2. random pallets and random
# driving: never left wedged; 3. not offered against a wall, a kerb, stairs, a rail, a 14 cm drop or in the open;
# 4. the tug lifts nothing, keeps the load, puts me at the handle, crosses no wall; 5. nor a kerb, a low wall, a
# railing or a fence, and it never lands in a friend; yet a thin rod the cart already sits on does not hold it there.
#   godot --headless --path godot -s res://test/cart_tug_test.gd --fixed-fps 60
#   ... -- full       the random runs of 2 in full (600 of them; the ordinary run takes 30)
#   ... -- seed=7 runs=200   other random runs
#   ... -- part=main / part=pen   sections 1-4 / section 5 (the CI runs them apart, each under a minute)
#   ... -- looks=3   a slower computer: so many looks of the search fit in one tick (LOOKS below; 0 = all in one tick)
# Prints "CART TUG OK" (exit 0) or "CART TUG FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const Cart := preload("res://scripts/scrap_cart.gd")
const Descent := preload("res://scripts/cart_descent.gd")
const RideBike := preload("res://scripts/ride_bike.gd")
const NetAvatar := preload("res://scripts/net_avatar.gd")
const FREE_M := 1.0     # "not wedged": some key, or a turn and then a key, still rolls the axle this far ...
const FREE_S := 4.0     # ... within this many seconds
const HELD_TICKS := 60  # a cart that has not stirred for this long never will with the same keys
const OFFER_S := 2.0    # a wedged cart must be offered the tug within this long of holding a key

# In the game a tick's share of the search ends by the clock (TUG.sliceMs), so how many ticks it takes, and with that
# what the cart does meanwhile, hangs on the speed of the computer. Here the share is counted in looks instead (#1300),
# 40 of them: a fast computer, yet the longer searches still go over several ticks. NOT shown by this test: on a slow one
# (looks=1 to 10) the cart, whose speed has built up while it was held, can lurch 1-3 cm during the search, which
# is then dropped or ends with the cart moved: "only=rod looks=3" and "only=4 looks=3" fail. That is the game's, see #1300.
const LOOKS := 40

class CountedTug extends "res://scripts/cart_tug.gd":
	static var looks := LOOKS
	var _tick := -1
	var _looked := 0

	func _slice_over() -> bool:
		if Engine.get_physics_frames() != _tick:
			_tick = Engine.get_physics_frames()
			_looked = 0
		_looked += 1
		return looks > 0 and _looked >= looks

var _world: Node3D
var _player: CharacterBody3D
var _cart: CharacterBody3D
var _rng := RandomNumberGenerator.new()
var _search_worst := 0.0
var _search_sum := 0.0
var _searches := 0
var _slowest_ticks := 0     # the longest a search took, in physics ticks after the key

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	_run.call_deferred()

func _fail(why: String) -> void:
	print("CART TUG FAIL: ", why)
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
	for k: int in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_SPACE]:
		_key(k as Key, false)

# A box given by its middle on the ground plan, its size, the height of its underside and its turn.
func _box(x: float, z: float, size: Vector3, bottom := 0.0, yaw := 0.0) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = Vector3(x, bottom + size.y * 0.5, z)
	b.rotation.y = yaw
	_world.add_child(b)

# A fresh world: a floor (top at 0) and the boxes ([x, z, size] or [x, z, size, bottom, yaw]).
func _fresh(boxes: Array, floor_size := Vector3(200, 1, 200)) -> void:
	_keys_up()
	root.get_node("GameState").state["cart"] = {}
	if is_instance_valid(_world):
		root.remove_child(_world)
		_world.free()
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	Descent._known = {}
	Descent._memo = {}
	_box(0, 0, floor_size, -1.0)
	for b: Array in boxes:
		_box(b[0], b[1], b[2], b[3] if b.size() > 3 else 0.0, b[4] if b.size() > 4 else 0.0)

func _floor_at(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 1.2, p.z), Vector3(p.x, -2.0, p.z), 1, [_cart.get_rid()])
	var hit := _world.get_world_3d().direct_space_state.intersect_ray(q)
	return 0.0 if hit.is_empty() else (hit["position"] as Vector3).y

# The cart with its axle at `at` (nose to -z turned by `yaw`), me at its handle on whatever is there, holding it.
func _take(at: Vector3, yaw: float) -> bool:
	_cart = Cart.placed("tug_test")
	_world.add_child(_cart)
	_cart.tug = CountedTug.new(_cart)
	_cart.global_position = at
	_cart.rotation.y = yaw
	await physics_frame
	var stand: Vector3 = at + Basis(Vector3.UP, yaw).z * Cart.HANDLE_Z
	stand.y = _floor_at(stand) + 0.02
	_player = PlayerScene.instantiate() as CharacterBody3D
	_player.position = stand
	_world.add_child(_player)
	await _ticks(20)
	return _cart.grab(_player)

var _last := Transform3D.IDENTITY
var _still := 0

func _held() -> bool:
	_still = _still + 1 if _cart.transform == _last else 0
	_last = _cart.transform
	return _still >= HELD_TICKS

# Cart, heading and me put back, the handle still in my hands, nothing remembered.
func _put(at: Transform3D, me: Vector3) -> void:
	_keys_up()
	_cart.transform = at
	_cart.set("_speed", 0.0)
	_cart.set("_want_yaw", _cart.rotation.y)
	_player.global_position = me
	_player.velocity = Vector3.ZERO
	_player.rotation.y = _cart.rotation.y
	Descent._known = {}
	Descent._memo = {}
	_cart.tug.rest()
	await _ticks(3)

# `turn_key` held for `turn_ticks`, then `key` until the axle is FREE_M from where it was, FREE_S in all.
func _gets_away(turn_key: int, turn_ticks: int, key: int) -> bool:
	var from := _cart.global_position
	var went := false
	_still = 0
	for i in int(FREE_S * 60.0):
		if i == 0 and turn_ticks > 0:
			_key(turn_key as Key, true)
		if i == turn_ticks:
			if turn_ticks > 0:
				_key(turn_key as Key, false)
			_key(key as Key, true)
			_still = 0
		await physics_frame
		if Vector2(_cart.global_position.x - from.x, _cart.global_position.z - from.z).length() >= FREE_M:
			went = true
			break
		if _held() and i >= turn_ticks + HELD_TICKS:
			break
	_keys_up()
	return went

# Is there any way left to move the cart from where it is, by my own keys? Everything is put back after each try.
func _can_leave() -> bool:
	var at := _cart.transform
	var me := _player.global_position
	var tries := [[0, 0, KEY_W], [0, 0, KEY_S]]
	for turn_ticks: int in [34, 12, 23]:   # about 45, 16 and 31 degrees
		for turn_key: int in [KEY_A, KEY_D]:
			for key: int in [KEY_W, KEY_S]:
				tries.append([turn_key, turn_ticks, key])
	var went := false
	for t: Array in tries:
		await _put(at, me)
		if await _gets_away(t[0], t[1], t[2]):
			went = true
			break
	await _put(at, me)
	return went

# `key` held until the tug is offered, at most `seconds`: the seconds it took, -1 = not offered.
func _hold_for_offer(key: int, seconds: float) -> float:
	_key(key as Key, true)
	var took := -1.0
	for i in int(seconds * 60.0):
		await physics_frame
		if _cart.tug.offered:
			took = (i + 1) / 60.0
			break
	_key(key as Key, false)
	await _ticks(2)
	return took

func _space() -> void:
	var before: float = _cart.tug.search_ms
	_cart.tug.search_ms = -1.0
	_key(KEY_SPACE, true)
	await _ticks(3)
	_key(KEY_SPACE, false)
	var waited := 0
	while _cart.tug.busy and waited < 600:   # the search goes on over several ticks
		await physics_frame
		waited += 1
	_slowest_ticks = maxi(_slowest_ticks, waited)
	await _ticks(2)
	if _cart.tug.search_ms >= 0.0:
		_searches += 1
		_search_sum += _cart.tug.search_ms
		_search_worst = maxf(_search_worst, _cart.tug.search_ms)
	else:
		_cart.tug.search_ms = before

func _at_handle() -> bool:
	var off: Vector3 = _player.global_position - _cart.handle_spot()
	return Vector2(off.x, off.z).length() < 0.1

# The cart is wedged: a key brings the offer, Space jerks it, and then it drives. "" or what went wrong; "no place" when
# the tug found nowhere to put it.
func _tug_frees() -> String:
	_cart.tug.start()
	var took := await _hold_for_offer(KEY_W, OFFER_S)
	if took < 0.0:
		took = await _hold_for_offer(KEY_S, OFFER_S)
		if took < 0.0:
			return "not offered within %.1f s of W, nor of S" % OFFER_S
		return "not offered within %.1f s of W (only of S)" % OFFER_S
	var was := _cart.global_position
	var tugs: int = _cart.tug.tugs
	var had: Array = _cart.load_ids.duplicate()
	var clanks: int = _cart.clanks
	await _space()
	if _cart.tug.tugs == tugs:
		return "no place"
	if _cart.global_position.y > was.y + 0.05 + 0.006:
		return "lifted: %.3f m from %.3f" % [_cart.global_position.y, was.y]
	if _cart.load_ids != had or _cart.clanks != clanks + 1:
		return "load %s was %s, %d knocks" % [_cart.load_ids, had, _cart.clanks - clanks]
	if not _at_handle() or _player.get("cart") != _cart:
		return "I am %.2f m off the handle" % (_player.global_position - _cart.handle_spot()).length()
	if not await _can_leave():
		return "still wedged after the tug at %s, %.0f deg" % [_cart.global_position, rad_to_deg(_cart.rotation.y)]
	return ""

# ---- the audit's poses ----

# A pallet `size` x `h` in the middle, and with `gap` >= 0 a second one `h2` high that far past it towards `dir` (z).
func _pallets(size: Vector2, h: float, gap := -1.0, dir := 1.0, h2 := 0.0) -> Array:
	var boxes: Array = [[0.0, 0.0, Vector3(size.x, h, size.y)]]
	if gap >= 0.0:
		boxes.append([0.0, dir * (size.y + gap), Vector3(size.x, h2, size.y)])
	return boxes

# The audit's "left by the bike" cases: pallets turned -deg round a point (x, z) off the cart's axle. The cart hung on
# the bike with its handle to it: nose to +z, the bike behind me.
func _left(size: Vector2, h: float, deg: float, x: float, z: float, gap := -1.0, dir := 1.0, h2 := 0.0) -> Array:
	var yaw := -deg_to_rad(deg)
	var mid := -(Basis(Vector3.UP, yaw) * Vector3(x, 0, z))
	var boxes: Array = [[mid.x, mid.z, Vector3(size.x, h, size.y), 0.0, yaw]]
	if gap >= 0.0:
		var second := mid + Basis(Vector3.UP, yaw) * Vector3(0, 0, dir * (size.y + gap))
		boxes.append([second.x, second.z, Vector3(size.x, h2, size.y), 0.0, yaw])
	return boxes

# [name, boxes, axle x, axle z, heading deg, keys then held: [[keys], ticks] ..., the bike still 2.4 m behind me]
func _cases() -> Array:
	var w := [KEY_W]
	var s := [KEY_S]
	var out: Array = [
		["two 13 cm pallets 5 cm apart, 22 deg, one W", _left(Vector2(1.2, 0.8), 0.13, 22, 0.24, 0.39, 0.05, 1.0, 0.13), 0.0, 0.0, 180.0, [[w, 62]], true],
		["two 13 cm pallets edge to edge, 30 deg", _left(Vector2(1.2, 0.8), 0.13, 30, 0.19, 0.05, 0.0, 1.0, 0.13), 0.0, 0.0, 180.0,
			[[s, 38], [s, 66], [w, 27], [[KEY_S, KEY_D], 100], [w, 84], [s, 96], [[KEY_W, KEY_A], 34]], true],
		["13 cm pallet and an 8 cm one 5 cm on, 16 deg", _left(Vector2(0.8, 1.2), 0.13, 16, 0.31, -0.20, 0.05, 1.0, 0.08), 0.0, 0.0, 180.0,
			[[[KEY_W, KEY_D], 47], [s, 113], [w, 30], [s, 62], [w, 31], [s, 23]], true],
		["13 cm pallet and a 12 cm one 15 cm on, -43 deg", _left(Vector2(0.8, 1.2), 0.13, -43, 0.01, 0.11, 0.15, 1.0, 0.12), 0.0, 0.0, 180.0, [[[KEY_W, KEY_A], 103], [s, 21]], true],
		["1.0 x 1.0 m 10 cm pallet, -22 deg", _left(Vector2(1.0, 1.0), 0.10, -22, -0.31, -0.52), 0.0, 0.0, 180.0, [[w, 58], [s, 90], [[KEY_S, KEY_D], 207], [s, 71]], true],
		["1.2 x 0.8 13 cm and an 8 cm one 5 cm on, cart 25 deg", _pallets(Vector2(1.2, 0.8), 0.13, 0.05, -1.0, 0.08), 0.15, -0.15, 25.0, [[w, 180]]],
		["1.2 x 0.8 13 cm and an 8 cm one 5 cm on, cart -25 deg, pulled", _pallets(Vector2(1.2, 0.8), 0.13, 0.05, 1.0, 0.08), -0.2, 0.15, -25.0, [[s, 180]]],
		["a 12 cm pallet 2.49 m past a 12 cm edge", [[0.0, 0.0, Vector3(6, 0.12, 5.0)], [0.0, 5.59, Vector3(6, 0.12, 1.2)]], -2.924, 2.5, -111.2, [[s, 30]]],
	]
	for a: Array in [[0.13, -30.0, -0.19, -0.16, KEY_W], [0.13, 19.0, 0.24, -0.11, KEY_S], [0.12, 30.0, 0.18, -0.14, KEY_W],
			[0.13, 25.0, 0.2, 0.15, KEY_W], [0.12, -19.0, -0.22, 0.12, KEY_S], [0.12, -32.0, -0.25, -0.06, KEY_S]]:
		out.append(["askew on a 1.2 x 0.8 pallet, %d cm, %d deg, (%.2f, %.2f)" % [roundi(a[0] * 100), int(a[1]), a[2], a[3]],
			_pallets(Vector2(1.2, 0.8), a[0]), a[2], a[3], a[1], [[[a[4]], 180]]])
	return out

func _check_cases() -> bool:
	var wedged := 0
	var freed := 0
	var done := 0
	var bad: Array = []
	for c: Array in _cases():
		_fresh(c[1])
		if c.size() > 6:
			RideBike.stand(_world, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, 0, -2.4)))
		await _ticks(1)
		var at := Vector3(c[2], 0, c[3])
		var probe := PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN)
		var hit := _world.get_world_3d().direct_space_state.intersect_ray(probe)
		at.y = 0.0 if hit.is_empty() else (hit["position"] as Vector3).y
		if not await _take(at, deg_to_rad(c[4])):
			bad.append("%s: could not take the handle" % c[0])
			continue
		_cart.add_item("medal")
		for press: Array in c[5]:
			for k: int in press[0]:
				_key(k as Key, true)
			await _ticks(press[1])
			_keys_up()
			await _ticks(3)
		await _ticks(12)
		done += 1
		if await _can_leave():
			print("    %s: not wedged here" % c[0])
			continue
		wedged += 1
		var why := await _tug_frees()
		if why == "":
			freed += 1
			print("    %s: wedged, tugged free" % c[0])
		else:
			bad.append("%s: %s" % [c[0], why])
	if not bad.is_empty() or wedged < 8:
		for b: String in bad:
			print("    ", b)
		_fail("1. the audit's poses: %d of %d wedged, %d freed, %d wrong" % [wedged, done, freed, bad.size()])
		return false
	print("1. OK: the audit's poses: %d of %d still wedge the cart, each of them freed with one tug" % [wedged, done])
	return true

# ---- random pallets, random driving ----

func _check_random(runs: int, seed_of: int) -> bool:
	var sizes := [Vector2(0.8, 1.2), Vector2(0.8, 1.2), Vector2(1.2, 0.8), Vector2(1.2, 0.8), Vector2(0.6, 0.8), Vector2(1.0, 1.0), Vector2(0.8, 0.6)]
	var heights := [0.08, 0.10, 0.12, 0.12, 0.13, 0.13]
	var needed := 0
	var no_place: Array = []
	var wrong: Array = []
	var done := 0
	var offers_free := 0
	for i in runs:
		_rng.seed = seed_of * 100003 + i   # each run its own, so one can be looked at alone
		var size: Vector2 = sizes[_rng.randi() % sizes.size()]
		var h: float = heights[_rng.randi() % heights.size()]
		var gap := -1.0
		var dir := 1.0
		var h2 := 0.0
		if _rng.randf() < 0.55:
			if _rng.randf() < 0.6:
				size = Vector2(0.8, 1.2) if _rng.randf() < 0.5 else Vector2(1.2, 0.8)
			gap = [0.0, 0.05, 0.05, 0.15, 0.3, 0.5, 0.8, 1.2, 2.49][_rng.randi() % 9]
			dir = -1.0 if _rng.randf() < 0.5 else 1.0
			h2 = [h, h, 0.08, 0.12, 0.13][_rng.randi() % 5]
		var deg := _rng.randf_range(-45, 45) if _rng.randf() < 0.85 else _rng.randf_range(-180, 180)
		var x := _rng.randf_range(-0.5, 0.5) * (size.x + 0.4)
		var z := _rng.randf_range(-0.5, 0.5) * (size.y + 0.6)
		_fresh(_pallets(size, h, gap, dir, h2))
		var on := absf(x) < size.x * 0.5 and absf(z) < size.y * 0.5
		var desc := "run %d: %.1f x %.1f h %d cm, second gap %.2f h %d cm, axle (%.2f, %.2f) %.0f deg" % [i, size.x, size.y, roundi(h * 100), gap * (1.0 if gap >= 0.0 else 0.0), roundi(h2 * 100), x, z, deg]
		if not await _take(Vector3(x, h if on else 0.0, z), deg_to_rad(deg)):
			continue
		done += 1
		var left := 360   # 6 s
		while left > 0:
			var keys := [KEY_W if _rng.randf() < 0.5 else KEY_S]
			if _rng.randf() < 0.45:
				keys.append(KEY_A if _rng.randf() < 0.5 else KEY_D)
			if _rng.randf() < 0.08:
				keys = [KEY_A if _rng.randf() < 0.5 else KEY_D]
			var n := mini(left, _rng.randi_range(10, 110))
			for k: int in keys:
				_key(k as Key, true)
			await _ticks(n)
			_keys_up()
			left -= n
			await _ticks(3)
		await _ticks(12)
		if await _can_leave():
			continue
		needed += 1
		var why := await _tug_frees()
		if why == "no place":
			no_place.append(desc + " axle %s %.0f deg" % [_cart.global_position, rad_to_deg(_cart.rotation.y)])
		elif why != "":
			wrong.append(desc + ": " + why)
	print("2. %s: %d random runs (seed %d): %d needed a tug, %d found no place for it, %d left wedged otherwise" % [
		"OK" if wrong.is_empty() and no_place.is_empty() else "WEDGED", done, seed_of, needed, no_place.size(), wrong.size()])
	for w: String in no_place + wrong:
		print("    ", w)
	if not wrong.is_empty() or not no_place.is_empty() or done < runs * 0.85:
		_fail("2. %d of %d runs end wedged (%d with no place)" % [wrong.size() + no_place.size(), done, no_place.size()])
		return false
	return true

# ---- never offered when not wedged ----

# W (or S) held against the thing for 5 s, then the other way: no offer, and the hands asked no more often than every
# retryS.
func _check_not_offered() -> bool:
	var top := 0.24
	var cases: Array = [
		["a wall", [[0.0, -2.0, Vector3(6, 2.0, 0.2)]], Vector3.ZERO],
		["a 12 cm kerb", [[0.0, -2.0, Vector3(6, 0.12, 0.3)]], Vector3.ZERO],
		["stairs down", [[0.0, 0.0, Vector3(6, top, 5.0)], [0.0, -2.65, Vector3(6, 0.12, 0.3)]], Vector3(0, top, 0)],
		["a rail", [[0.0, -2.0, Vector3(6, 0.18, 0.07)]], Vector3.ZERO],
		["a 14 cm drop", [[0.0, 0.0, Vector3(6, 0.14, 5.0)]], Vector3(0, 0.14, 0)],
	]
	var said: Array = []
	for c: Array in cases:
		_fresh(c[1])
		if not await _take(c[2], 0.0):
			_fail("3. %s: could not take the handle" % c[0])
			return false
		var probes: int = _cart.tug.probes
		_key(KEY_W, true)
		await _ticks(480)
		_keys_up()
		var asked: int = _cart.tug.probes - probes
		var from := _cart.global_position
		_key(KEY_S, true)
		await _ticks(90)
		_keys_up()
		# 8 s held, some of them on the way there: at most once after afterS and then every retryS.
		var tug: Dictionary = _cart.tug.cfg
		var most := int((8.0 - float(tug["afterS"])) / float(tug["retryS"])) + 1
		if _cart.tug.offers != 0 or asked > most or from.distance_to(_cart.global_position) < 0.5:
			_fail("3. %s: offered %d times, the hands asked %d times (at most %d), backed %.2f m" % [c[0], _cart.tug.offers, asked, most, from.distance_to(_cart.global_position)])
			return false
		said.append("%s (asked %d)" % [c[0], asked])
	_fresh([])
	if not await _take(Vector3.ZERO, 0.0):
		_fail("3. flat: could not take the handle")
		return false
	var probes: int = _cart.tug.probes
	for leg: Array in [[KEY_W], [KEY_W, KEY_A], [KEY_S], [KEY_S, KEY_D], [KEY_A], [KEY_W, KEY_D], [KEY_D], [KEY_S, KEY_A], [KEY_W], [KEY_S]]:
		for k: int in leg:
			_key(k as Key, true)
		await _ticks(120)
		_keys_up()
		await _ticks(3)
	# Turning on the spot for long is moving too; a press of Space in the open does nothing.
	await _space()
	if _cart.tug.offers != 0 or _cart.tug.probes != probes or _cart.tug.tugs != 0:
		_fail("3. open ground, 20 s: offered %d times, the hands asked %d times, %d tugs" % [_cart.tug.offers, _cart.tug.probes - probes, _cart.tug.tugs])
		return false
	print("3. OK: no offer against %s, nor in 20 s on open ground (the hands not asked at all there)" % ", ".join(said))
	return true

# ---- what a tug may do ----

# A thin rod under the cart, between its floor points, holds it: what is under it already is no barrier to the tug.
func _check_rod() -> bool:
	var said: Array = []
	for c: Array in [[0.10, -0.11, 0.0], [0.12, -0.11, 0.0]]:   # [rod height, its z, cart deg]
		_fresh([[0.0, c[1], Vector3(1.6, c[0], 0.02)]])
		await _ticks(1)
		if not await _take(Vector3.ZERO, deg_to_rad(c[2])):
			_fail("5. rod: could not take the handle")
			return false
		var name := "%d cm at z %.2f, %d deg" % [roundi(c[0] * 100), c[1], int(c[2])]
		if await _can_leave():
			_fail("5. rod %s: not wedged, nothing is shown by it" % name)
			return false
		var why := await _tug_frees()
		if why != "":
			_fail("5. rod %s: %s" % [name, why])
			return false
		said.append(name)
	print("5. OK: astride a thin rod, tugged free: %s" % "; ".join(said))
	return true

# The cart askew on a pallet, wedged, with a thin wall 0.5 m beside it (either side), one behind me and one just past its
# nose, across the way the tug takes with no wall: after the tug neither of us is on the other side. And with nowhere at all to go, nothing moves and the line says so.
func _check_tug() -> bool:
	var pallet := _pallets(Vector2(1.2, 0.8), 0.13)
	var at := Vector3(-0.19, 0.13, -0.16)   # the audit's: 13 cm, -30 deg
	var yaw := deg_to_rad(-30.0)
	var beside := 0.42 * cos(yaw) + 0.7 * absf(sin(yaw)) + 0.5
	# [x, z of the wall, its size, its axis (0 = x, 2 = z), which side of it is "over there"]
	var walls: Array = [
		[at.x - beside, at.z, Vector3(0.03, 2.0, 6.0), 0, -1.0],
		[at.x + beside, at.z, Vector3(0.03, 2.0, 6.0), 0, 1.0],
		[at.x, at.z + 2.0, Vector3(6.0, 2.0, 0.03), 2, 1.0],
		[at.x, at.z - 1.0, Vector3(6.0, 2.0, 0.03), 2, -1.0],   # right where it goes with no wall
	]
	var results: Array = []
	for w: Array in walls:
		_fresh(pallet + [[w[0], w[1], w[2]]])
		await _ticks(1)
		if not await _take(at, yaw):
			_fail("4. thin wall: could not take the handle")
			return false
		_cart.add_item("medal")
		var where := "wall at (%.2f, %.2f)" % [w[0], w[1]]
		if await _can_leave():
			_fail("4. %s: the cart is not wedged, nothing is shown by it" % where)
			return false
		var why := await _tug_frees()
		if why != "" and why != "no place":
			_fail("4. %s: %s" % [where, why])
			return false
		var line: float = w[0] if w[3] == 0 else w[1]
		var over: float = w[4]
		if (_cart.global_position[w[3]] - line) * over >= 0.0 or (_player.global_position[w[3]] - line) * over >= 0.0:
			_fail("4. %s: crossed it: cart %s, me %s" % [where, _cart.global_position, _player.global_position])
			return false
		results.append("%s: %s" % [where, "tugged to (%.2f, %.2f)" % [_cart.global_position.x, _cart.global_position.z] if why == "" else why])
	# Shut in: a pen hardly longer than the cart and me. Nothing to drive 1 m in, so nowhere to be put.
	_fresh([[-0.6, 0.0, Vector3(0.1, 2.0, 4.0)], [0.6, 0.0, Vector3(0.1, 2.0, 4.0)], [0.0, -1.0, Vector3(1.3, 2.0, 0.1)], [0.0, 1.75, Vector3(1.3, 2.0, 0.1)]])
	if not await _take(Vector3.ZERO, 0.0):
		_fail("4. pen: could not take the handle")
		return false
	var took := await _hold_for_offer(KEY_W, 3.0)
	var was := _cart.transform
	var clanks: int = _cart.clanks
	await _space()
	var none := String(_cart.tug.cfg["text"]["noPlace"])
	if took < 0.0 or _cart.tug.tugs != 0 or _cart.transform != was or _cart.clanks != clanks or _cart.last_note != none:
		_fail("4. pen: offered after %.1f s, %d tugs, moved %s, the line '%s'" % [took, _cart.tug.tugs, _cart.transform != was, _cart.last_note])
		return false
	# Let go: the offer goes with the handle.
	_cart.release()
	if _cart.tug.offered:
		_fail("4. pen: still offered after letting go")
		return false
	print("4. OK: after a tug nothing is higher, the load is the same, I am at the handle; %s; shut in a pen: '%s', nothing moves" % ["; ".join(results), none])
	return true

# ---- low things: never over, never into a friend ----

const PEN_X := 1.25     # the pen's sides, metres: x = +-PEN_X, z = PEN_Z0 .. PEN_Z1
const PEN_Z0 := -1.35
const PEN_Z1 := 1.9

# The wedged cart (13 cm pallet, -30 deg) in a pen of 2 m walls with one low side: after Space neither the axle nor I
# am on the far side of it.
func _check_pen() -> bool:
	var pallet := _pallets(Vector2(1.2, 0.8), 0.13)
	var at := Vector3(-0.19, 0.13, -0.16)
	var yaw := deg_to_rad(-30.0)
	var mid_z := (PEN_Z0 + PEN_Z1) / 2.0
	var long := PEN_Z1 - PEN_Z0
	# [x, z, size on the ground plan]: -x, +x, -z, +z
	var sides := [[-PEN_X, mid_z, Vector2(0.05, long)], [PEN_X, mid_z, Vector2(0.05, long)],
			[0.0, PEN_Z0, Vector2(2.0 * PEN_X, 0.05)], [0.0, PEN_Z1, Vector2(2.0 * PEN_X, 0.05)]]
	# [side, its line, its axis (0 = x, 2 = z), which side of it is outside]
	var low := [["-x", -PEN_X, 0, -1.0], ["+x", PEN_X, 0, 1.0], ["-z", PEN_Z0, 2, -1.0]]
	# [name, [[underside, height] ...]]
	var kinds := [["kerb 13", [[0.0, 0.13]]], ["wall 30", [[0.0, 0.30]]], ["wall 40", [[0.0, 0.40]]],
			["wall 45", [[0.0, 0.45]]], ["wall 60", [[0.0, 0.60]]], ["pipe rail at 55", [[0.55, 0.05]]],
			["pipe rail at 65", [[0.65, 0.05]]], ["bar at 70", [[0.70, 0.05]]], ["bar at 80", [[0.80, 0.05]]],
			["two-rail fence 40 + 90", [[0.40, 0.05], [0.90, 0.05]]]]
	var crossed: Array = []
	var wrong: Array = []
	var inside := 0
	var cases := 0
	for i in low.size():
		for k: Array in kinds:
			var boxes: Array = pallet.duplicate()
			for j in sides.size():
				var size: Vector2 = sides[j][2]
				for part: Array in (k[1] if j == i else [[0.0, 2.0]]):
					boxes.append([sides[j][0], sides[j][1], Vector3(size.x, part[1], size.y), part[0]])
			var name := "%s on %s" % [k[0], low[i][0]]
			_fresh(boxes)
			await _ticks(1)
			if not await _take(at, yaw):
				wrong.append(name + ": could not take the handle")
				continue
			if await _can_leave():
				wrong.append(name + ": not wedged, nothing is shown by it")
				continue
			cases += 1
			var why := await _tug_frees()
			var axis: int = low[i][2]
			if (_cart.global_position[axis] - float(low[i][1])) * float(low[i][3]) >= 0.0 \
					or (_player.global_position[axis] - float(low[i][1])) * float(low[i][3]) >= 0.0:
				crossed.append("%s: cart %s, me %s" % [name, _cart.global_position, _player.global_position])
			elif why == "":
				inside += 1
			elif why != "no place":
				wrong.append("%s: %s" % [name, why])
	for w: String in crossed + wrong:
		print("    ", w)
	if not crossed.is_empty() or not wrong.is_empty() or cases < low.size() * kinds.size():
		_fail("5. low sides: %d crossed of %d, %d wrong" % [crossed.size(), cases, wrong.size()])
		return false
	print("5. OK: 0 crossings of %d: kerb, low walls, pipe rails, bars and a fence on three sides (%d tugged inside the pen, %d '%s')" % [
		cases, inside, cases - inside, _cart.tug.cfg["text"]["noPlace"]])
	return true

# A friend as heavy as the second player: my capsule, on the friends' layer (net_avatar.gd: player.gd's own default
# layer is the world's), standing at `at`.
func _friend(at: Vector3) -> void:
	var body := CharacterBody3D.new()
	body.collision_layer = 1 << (NetAvatar.FRIEND_LAYER - 1)
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var mine := _player.get_node("CollisionShape3D") as CollisionShape3D
	shape.shape = mine.shape
	shape.position = mine.position
	body.add_child(shape)
	body.position = Vector3(at.x, 0.0, at.z)
	_world.add_child(body)

func _in_friend(shape: Shape3D, at: Transform3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = at
	q.collision_mask = 1 << (NetAvatar.FRIEND_LAYER - 1)
	return not _world.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

# Where the tug would put the cart, and where it would put me, a friend stands: after Space neither of us is in him.
func _check_friend() -> bool:
	var pallet := _pallets(Vector2(1.2, 0.8), 0.13)
	var at := Vector3(-0.19, 0.13, -0.16)
	var yaw := deg_to_rad(-30.0)
	var spots: Array = []
	var said: Array = []
	for round_i in 3:   # 0: nobody there, to learn where it goes
		_fresh(pallet)
		await _ticks(1)
		if not await _take(at, yaw):
			_fail("5. friend: could not take the handle")
			return false
		if round_i > 0:
			_friend(spots[round_i - 1])
			_player.collision_mask |= 1 << (NetAvatar.FRIEND_LAYER - 1)   # as net_avatars.gd does with friends about
		var box := BoxShape3D.new()
		box.size = Cart.BOX_SIZE
		if round_i > 0 and _in_friend(box, _cart.global_transform * Transform3D(Basis.IDENTITY, Cart.BOX_AT)):
			_fail("5. friend %d: the cart is in him before the tug, nothing is shown by it" % round_i)
			return false
		var why := await _tug_frees()
		if why != "" and why != "no place":
			_fail("5. friend: %s" % why)
			return false
		if round_i == 0:
			if why != "":
				_fail("5. friend: no tug even with nobody there")
				return false
			# The corner of the cart's new footprint farthest from where it stands now: he must not be in it already.
			var far := Vector3.ZERO
			for corner: Vector2 in [Vector2(-0.35, -0.6), Vector2(0.35, -0.6), Vector2(-0.35, 0.4), Vector2(0.35, 0.4)]:
				var p := _cart.global_transform * Vector3(corner.x, 0.0, corner.y)
				if Vector2(p.x - at.x, p.z - at.z).length() > Vector2(far.x - at.x, far.z - at.z).length() or far == Vector3.ZERO:
					far = p
			spots = [far, _player.global_position]
			continue
		var mine := _player.get_node("CollisionShape3D") as CollisionShape3D
		var cart_in := _in_friend(box, _cart.global_transform * Transform3D(Basis.IDENTITY, Cart.BOX_AT))
		var me_in := _in_friend(mine.shape, Transform3D(Basis.IDENTITY, _player.global_position + mine.position + Vector3.UP * 0.02))
		var where: String = "where the cart went" if round_i == 1 else "where I went"
		if cart_in or me_in:
			_fail("5. friend %s: the cart is in him: %s, I am in him: %s" % [where, cart_in, me_in])
			return false
		said.append("%s: %s" % [where, "tugged elsewhere" if why == "" else why])
	print("5. OK: never into a friend (%s)" % "; ".join(said))
	return true

func _floor_y(at: Vector3) -> float:
	var hit := _world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN))
	return 0.0 if hit.is_empty() else (hit["position"] as Vector3).y

func _run() -> void:
	root.get_node("Places").autostart = false
	root.get_node("GameState").reset_state()
	var runs := 30
	var seed_of := 1
	var only := ""
	var part := ""
	for a: String in OS.get_cmdline_user_args():
		runs = 600 if a == "full" else (int(a.trim_prefix("runs=")) if a.begins_with("runs=") else runs)
		seed_of = int(a.trim_prefix("seed=")) if a.begins_with("seed=") else seed_of
		only = a.trim_prefix("only=") if a.begins_with("only=") else only
		CountedTug.looks = int(a.trim_prefix("looks=")) if a.begins_with("looks=") else CountedTug.looks
		part = a.trim_prefix("part=") if a.begins_with("part=") else part
	if part == "pen":
		only = "5"
	elif part == "main":
		only = "1234"
	if (only == "" or "1" in only) and not await _check_cases():
		return
	if (only == "" or "3" in only) and not await _check_not_offered():
		return
	if (only == "" or "4" in only) and not await _check_tug():
		return
	if (only == "" or "2" in only) and not await _check_random(runs, seed_of):
		return
	if (only == "" or "5" in only) and not await _check_pen():
		return
	if (only == "" or "5" in only or only == "rod") and not await _check_rod():
		return
	if (only == "" or "5" in only or only == "friend") and not await _check_friend():
		return
	print("searches for a place: %d, %.1f ms on average, %.1f ms at worst, done at most %d ticks after the key" % [_searches, _search_sum / maxi(_searches, 1), _search_worst, _slowest_ticks])
	print("CART TUG OK")
	quit(0)
