# Headless test of the pushed scrap cart on low ledges (#1234, scripts/cart_descent.gd), on its own floor: it rolls
# DOWN off a thing up to 13 cm high (pallets 8 / 12 / 13 cm, across and along, me on the ground or up on it, pushing
# and pulling), and everything else stays as it was: stairs, a thin rod, kerbs, a block under one wheel, a drop of
# 14 / 16 cm, no room below, and never up.
#   godot --headless --path godot -s res://test/cart_ledge_test.gd --fixed-fps 60
#   ... -- old    only the checks that must also hold without the way down (run on the code before #1234)
#   ... -- wedge  only checks 14 to 16 (never wedged; while working on them)
#   ... -- full   checks 14 and 15 on their whole grids (the ordinary run takes a part of each)
#   ... -- part=main / part=pockets   all but check 12 / check 12 alone: two lines of ci_tests.txt, each under a minute
# Prints "CART LEDGE OK" (exit 0) or "CART LEDGE FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const Cart := preload("res://scripts/scrap_cart.gd")
const NOSE := 0.66   # the cart's front floor points are this far ahead of the axle
const TAIL := 0.45   # and its rear ones this far behind
const TICK := 0.05   # metres: a bit more than one tick's roll at full speed
const Descent := preload("res://scripts/cart_descent.gd")
# The ordinary run takes some of checks 14 and 15, `-- full` all of them: these angles of 14, and of 15 every 25th of
# the grid, every 6th of the starts over the edge, and these [deg, aside, along] that hands could not move before.
const CI_DEGS := [0, 15, 35]
const CI_POSES := [[20, 0.3, -0.4], [35, 0.0, -0.4], [35, 0.3, 0.0], [40, 0.15, -0.2]]

var _world: Node3D
var _player: CharacterBody3D
var _cart: CharacterBody3D
var _old := false
var _low := 0.0      # the lowest and the highest the axle was during the last _drive
var _high := 0.0
var _worst_ms := 0.0
var _probes := 0
var _probe_ms := 0.0
var _probe_worst_ms := 0.0
var _moved_by_probe := 0
const FREE_M := 1.0   # "not wedged": some key, or a turn and then a key, still rolls the axle this far ...
const FREE_S := 4.0   # ... within this many seconds
const HELD_TICKS := 60   # a cart that has not stirred for this long never will with the same keys: stop waiting

func _initialize() -> void:
	_old = OS.get_cmdline_user_args().has("old")
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	_run.call_deferred()

func _fail(why: String) -> void:
	print("CART LEDGE FAIL: ", why)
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

# A box given by its middle on the ground plan, its size, and the height of its underside.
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

# A fresh world: a big floor (top at 0), the given boxes ([x, z, size] or [x, z, size, bottom, yaw]), the cart with its
# axle at `at` (nose to -z turned by `yaw`), and me at its handle, standing at the height `me_y`, holding it.
func _make(boxes: Array, at: Vector3, me_y: float, yaw := 0.0) -> bool:
	root.get_node("GameState").state["cart"] = {}
	for k in [KEY_W, KEY_S, KEY_A, KEY_D]:
		_key(k, false)
	if is_instance_valid(_world):
		root.remove_child(_world)
		_world.free()
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	_box(0, 0, Vector3(200, 1, 200), -1.0)
	for b: Array in boxes:
		_box(b[0], b[1], b[2], b[3] if b.size() > 3 else 0.0, b[4] if b.size() > 4 else 0.0)
	_cart = Cart.placed("ledge_test")
	_world.add_child(_cart)
	_cart.global_position = at
	_cart.rotation.y = yaw
	_player = PlayerScene.instantiate() as CharacterBody3D
	_world.add_child(_player)
	var stand: Vector3 = at + Basis(Vector3.UP, yaw).z * Cart.HANDLE_Z
	_player.global_position = Vector3(stand.x, me_y + 0.02, stand.z)
	await _ticks(20)
	return _cart.grab(_player)

var _last := Transform3D.IDENTITY
var _still := 0

func _held() -> bool:
	_still = _still + 1 if _cart.transform == _last else 0
	_last = _cart.transform
	return _still >= HELD_TICKS

# `keys` held for `seconds`: how far the axle went on the ground plan. _low / _high: the axle's heights on the way.
func _drive(keys: Array, seconds: float) -> float:
	var from := _cart.global_position
	_low = from.y
	_high = from.y
	for k: int in keys:
		_key(k as Key, true)
	_still = 0
	for i in int(seconds * 60.0):
		var t0 := Time.get_ticks_usec()
		await physics_frame
		_worst_ms = maxf(_worst_ms, (Time.get_ticks_usec() - t0) / 1000.0)
		_low = minf(_low, _cart.global_position.y)
		_high = maxf(_high, _cart.global_position.y)
		if _held():
			break
	for k: int in keys:
		_key(k as Key, false)
	await _ticks(15)
	return Vector2(_cart.global_position.x - from.x, _cart.global_position.z - from.z).length()

func _at_handle() -> bool:
	var off: Vector3 = _player.global_position - _cart.handle_spot()
	return Vector2(off.x, off.z).length() < 0.1

# After a way down: the cart stands on the floor, I am at its handle on the floor too, and it rolls on a metre both ways.
func _down_and_free(what: String) -> String:
	if absf(_cart.global_position.y) > 0.005:
		return "%s: the cart is at %.3f m, not on the ground" % [what, _cart.global_position.y]
	var on := await _drive([KEY_W], 1.5)
	var back := await _drive([KEY_S], 1.0)
	if on < 1.0 or back < 0.5 or not _at_handle() or _player.global_position.y > 0.03:
		return "%s: down, then %.2f m on and %.2f m back; me %.2f m off the handle at height %.3f" % [what, on, back, (_player.global_position - _cart.handle_spot()).length(), _player.global_position.y]
	return ""

# Cart, heading and me put back (or somewhere new) in the same world, the handle still in my hands.
func _put(at: Vector3, yaw: float, me: Vector3) -> void:
	for k in [KEY_W, KEY_S, KEY_A, KEY_D]:
		_key(k, false)
	_cart.global_position = at
	_cart.rotation.y = yaw
	_cart.set("_speed", 0.0)
	_cart.set("_want_yaw", yaw)
	_player.global_position = me
	_player.velocity = Vector3.ZERO
	_player.rotation.y = yaw
	_cart.tug.rest()
	await _ticks(3)

# Where I stand at the handle of a cart at `at`, `yaw`: on whatever is under me there.
func _me_at(at: Vector3, yaw: float) -> Vector3:
	var p: Vector3 = at + Basis(Vector3.UP, yaw).z * Cart.HANDLE_Z
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 1.0, p.z), Vector3(p.x, -1.0, p.z), 1, [_cart.get_rid(), _player.get_rid()])
	var hit := _world.get_world_3d().direct_space_state.intersect_ray(q)
	return Vector3(p.x, (0.0 if hit.is_empty() else (hit["position"] as Vector3).y) + 0.02, p.z)

# `turn_key` held for `turn_ticks`, then `key` until the axle is FREE_M from where it was, FREE_S in all.
func _gets_away(turn_key: int, turn_ticks: int, key: int) -> bool:
	var from := _cart.global_position
	var went := false
	for i in int(FREE_S * 60.0):
		if i == 0 and turn_ticks > 0:
			_key(turn_key as Key, true)
		if i == turn_ticks:
			if turn_ticks > 0:
				_key(turn_key as Key, false)
			_key(key as Key, true)
		await physics_frame
		if Vector2(_cart.global_position.x - from.x, _cart.global_position.z - from.z).length() >= FREE_M:
			went = true
			break
		if i == turn_ticks:
			_still = 0
		if _held() and i >= turn_ticks + HELD_TICKS:
			break
	for k: int in [KEY_W, KEY_S, KEY_A, KEY_D]:
		_key(k as Key, false)
	return went

# Is there any way left to move the cart from where it is now, by my own keys? Everything is put back after each try,
# and the way down found last is forgotten, as after a load.
func _can_leave() -> bool:
	var at := _cart.global_position
	var yaw := _cart.rotation.y
	var me := _player.global_position
	var tries := [[0, 0, KEY_W], [0, 0, KEY_S]]
	for turn_ticks: int in [34, 12, 23]:   # about 45, 16 and 31 degrees
		for turn_key: int in [KEY_A, KEY_D]:
			for key: int in [KEY_W, KEY_S]:
				tries.append([turn_key, turn_ticks, key])
	var went := false
	for t: Array in tries:
		await _put(at, yaw, me)
		Descent._known = {}
		Descent._memo = {}
		if await _gets_away(t[0], t[1], t[2]):
			went = true
			break
	await _put(at, yaw, me)
	return went

# The tug's dry try here (cart_tug.gd can_leave): could the hands get it away? Asked as it is in the game, and nothing
# may have moved for it.
func _hands_could() -> bool:
	var was := [_cart.transform, _player.global_transform, _cart.get("_speed"), _cart.get("_want_yaw")]
	Descent._known = {}
	Descent._memo = {}
	var t0 := Time.get_ticks_usec()
	var found: bool = await _cart.tug.can_leave(_player, _cart.global_position, _cart.rotation.y)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	_probes += 1
	_probe_ms += ms
	_probe_worst_ms = maxf(_probe_worst_ms, ms)
	if was != [_cart.transform, _player.global_transform, _cart.get("_speed"), _cart.get("_want_yaw")]:
		_moved_by_probe += 1
	return found

# Both wheels and the axle between them over a pallet `size` in the middle, the axle `off` aside, the cart turned `yaw`.
func _wheels_on(size: Vector2, off: float, yaw: float) -> bool:
	for x: float in [-0.38, 0.0, 0.38]:
		var p := Vector3(off, 0, 0) + Basis(Vector3.UP, yaw) * Vector3(x, 0, 0)
		if absf(p.x) > size.x * 0.5 + 0.001 or absf(p.z) > size.y * 0.5 + 0.001:
			return false
	return true

# The cart is wedged where it stands: W held brings the offer, Space jerks it, and then a key rolls it again.
func _tugged_free() -> bool:
	_cart.tug.start()
	_key(KEY_W, true)
	for i in 120:
		await physics_frame
		if _cart.tug.offered:
			break
	_key(KEY_W, false)
	await _ticks(2)
	var tugs: int = _cart.tug.tugs
	_key(KEY_SPACE, true)
	await _ticks(3)
	_key(KEY_SPACE, false)
	for i in 600:
		await physics_frame
		if not _cart.tug.busy:
			break
	return _cart.tug.tugs == tugs + 1 and await _can_leave()

# 14 to 16 (#1234): never wedged. Returns false after _fail.
func _wedges(full: bool) -> bool:
	# 14. Off a 0.8 x 1.2 m pallet (lying along the way, or across it) of 12 and 13 cm, met at any angle, off to a
	# side, pushed and pulled: every start with both wheels up on it. The others only the bike can leave: check 15.
	var cases := 0
	var wedged: Array = []
	var astride: Array = []   # [pallet size, height, deg, off] with a wheel or the axle's middle off the pallet
	for size: Vector2 in [Vector2(0.8, 1.2), Vector2(1.2, 0.8)]:
		for h: float in [0.12, 0.13]:
			if not await _make([[0.0, 0.0, Vector3(size.x, h, size.y)]], Vector3(0, h, 0), 0.0):
				_fail("14. handle")
				return false
			for deg: int in [0, 5, 10, 15, 18, 25, 35]:
				for off: float in [0.0, 0.15, 0.3]:
					var yaw := deg_to_rad(float(deg))
					if not _wheels_on(size, off, yaw):
						astride.append([size, h, deg, off])
						continue
					for key: int in [KEY_W, KEY_S]:
						if not full and not (deg in CI_DEGS):
							continue
						var at := Vector3(off, h, 0)
						await _put(at, yaw, _me_at(at, yaw))
						await _drive([key], 3.0)
						cases += 1
						if not await _can_leave():
							wedged.append("%d cm %s, %d deg, %.2f aside, %s: axle (%.2f, %.3f, %.2f) yaw %.1f" % [roundi(h * 100), "along" if size.y > size.x else "across", deg, off, "pushed" if key == KEY_W else "pulled",
									_cart.global_position.x, _cart.global_position.y, _cart.global_position.z, rad_to_deg(_cart.rotation.y)])
	print("14. %s: off a 0.8 x 1.2 m pallet of 12 / 13 cm with both wheels on it, 0 to 35 deg, pushed and pulled: %d of %d wedged" % ["OK" if wedged.is_empty() else "WEDGED", wedged.size(), cases])
	for w: String in wedged:
		print("    ", w)

	# 15. Left astride as only the bike can leave it: the axle on a 12 cm pallet, any way round, off to a side
	# (250 poses), and check 14's starts with a wheel over the edge (42 more, 12 and 13 cm). Each is either moved by
	# hand, or the tug knows it is wedged and frees it. Never stuck for good.
	var sets: Array = []   # [pallet size, height, [[deg, aside, along], ...]]
	var grid: Array = []
	var n := 0
	for deg: int in range(0, 50, 5):
		for x: float in [-0.3, -0.15, 0.0, 0.15, 0.3]:
			for z: float in [-0.4, -0.2, 0.0, 0.2, 0.4]:
				n += 1
				if full or n % 25 == 1 or [deg, x, z] in CI_POSES:
					grid.append([deg, x, z])
	sets.append([Vector2(0.8, 1.2), 0.12, grid])
	for i in astride.size():
		if full or i % 6 == 0:
			var a: Array = astride[i]
			sets.append([a[0], a[1], [[a[2], a[3], 0.0]]])
	var poses := 0
	var free := 0
	var tugged: Array = []
	var stuck: Array = []
	var standing := Vector3.ZERO   # the pallet now in the world: (x, height, z)
	for one: Array in sets:
		var size: Vector2 = one[0]
		var h: float = one[1]
		if standing != Vector3(size.x, h, size.y):
			standing = Vector3(size.x, h, size.y)
			if not await _make([[0.0, 0.0, Vector3(size.x, h, size.y)]], Vector3(0, h, 0), 0.0):
				_fail("15. handle")
				return false
		for p: Array in one[2]:
			var at := Vector3(p[1], h, p[2])
			var yaw := deg_to_rad(float(p[0]))
			await _put(at, yaw, _me_at(at, yaw))
			poses += 1
			var could: bool = await _hands_could()
			var moves := await _can_leave()
			if moves:
				free += 1
			elif not could and await _tugged_free():
				tugged.append(p)
			else:
				stuck.append([roundi(h * 100), size, p, "the try says it can" if could else "the tug did not help"])
	print("15. %s: left astride a pallet: %d poses, %d free by hand, %d wedged and tugged free, %d stuck" % ["OK" if stuck.is_empty() else "STUCK", poses, free, tugged.size(), stuck.size()])
	print("    tugged [deg, aside, along]: ", tugged)
	if not stuck.is_empty():
		print("    stuck [cm, pallet, [deg, aside, along]]: ", stuck)

	# 16. The dry try says yes in the open, so no tug is offered there: flat ground, a big pallet, square on a small one.
	var no: Array = []
	var asked := 0
	for open: Array in [["flat ground", Vector2.ZERO, 0.0], ["2.5 x 2.5 m, 12 cm", Vector2(2.5, 2.5), 0.12], ["2.5 x 2.5 m, 13 cm", Vector2(2.5, 2.5), 0.13],
			["square on 0.8 x 1.2 m, 12 cm", Vector2(0.8, 1.2), 0.12], ["square on 0.8 x 1.2 m, 13 cm", Vector2(0.8, 1.2), 0.13]]:
		var size: Vector2 = open[1]
		var h: float = open[2]
		if not await _make([] if size == Vector2.ZERO else [[0.0, 0.0, Vector3(size.x, h, size.y)]], Vector3(0, h, 0), 0.0):
			_fail("16. handle")
			return false
		for deg: int in ([0] if size == Vector2(0.8, 1.2) else [0, 30, 90]):
			var at := Vector3(0, h, 0)
			await _put(at, deg_to_rad(float(deg)), _me_at(at, deg_to_rad(float(deg))))
			asked += 1
			if not await _hands_could():
				no.append("%s at %d deg" % [open[0], deg])
	print("16. %s: the dry try finds the cart free on flat ground, on a 2.5 x 2.5 m pallet and square on a 0.8 x 1.2 one (12 and 13 cm): %d of %d not %s" % ["OK" if no.is_empty() else "NO", no.size(), asked, no])
	print("    the question took %.1f ms on average, %.1f ms at worst (%d asked); it moved something %d times" % [_probe_ms / maxi(_probes, 1), _probe_worst_ms, _probes, _moved_by_probe])
	if not wedged.is_empty() or not stuck.is_empty() or not no.is_empty() or _moved_by_probe > 0:
		_fail("14-16: %d wedged, %d stuck for good, %d not free in the open, the dry try moved something %d times" % [wedged.size(), stuck.size(), no.size(), _moved_by_probe])
		return false
	return true

# Check 12, a function of its own so that the check list can run it apart (part=pockets). False after _fail.
func _pockets() -> bool:
	# 12. No pocket (#1234 audit): the cart would fit below, but could not roll on from there. A wall, a 12 cm kerb, a
	# rod or a 30 cm drop a little more than a cart's length past the edge, pushed and pulled, ledges of 12 and 13 cm:
	# it stays up, or if it does go down it is free there (a metre on or back).
	var pockets := 0
	for h: float in [0.12, 0.13]:
		for gap: float in [1.14, 1.2, 1.3, 1.5, 1.7, 2.0, 2.4]:
			for what: String in ["wall", "kerb", "rod", "drop"]:
				for key: Key in [KEY_W, KEY_S]:
					var dir := -1.0 if key == KEY_W else 1.0
					var far := 2.5 + gap   # from the cart's start to the thing below, the top's edge being at 2.5
					var boxes: Array = [[0.0, 0.0, Vector3(6, h + 0.3, 5.0), -0.3]]   # the top: h above the floor at 0
					match what:
						"wall": boxes.append([0.0, dir * (far + 0.1), Vector3(6, 2.0, 0.2)])
						"kerb": boxes.append([0.0, dir * (far + 0.15), Vector3(6, 0.12, 0.3)])
						"rod": boxes.append([0.0, dir * (far + 0.01), Vector3(6, 0.10, 0.02)])
					if not await _make(boxes, Vector3(0, h, 0), h):
						_fail("12. handle")
						return false
					if what == "drop":   # the big floor is taken away past the pocket: a strip of it stays, 30 cm above nothing
						var ground := _world.get_child(0) as StaticBody3D
						(ground.get_child(0) as CollisionShape3D).shape.size = Vector3(200, 1, 2.0 * far)
						_box(0, 0, Vector3(200, 1, 400), -1.3)
						await _ticks(5)
					await _drive([key], 3.5)
					var low := _low
					var on := await _drive([key], 1.0)
					var back := await _drive([KEY_S if key == KEY_W else KEY_W], 1.5)
					if low < h - 0.005 and maxf(on, back) < 1.0:
						_fail("12. a %s %.2f m past a %d cm edge (%s): the cart went down and is held there: %.2f m on, %.2f m back" % [what, gap, roundi(h * 100), "pushed" if key == KEY_W else "pulled", on, back])
						return false
					if low >= h - 0.005 and back < 1.0:
						_fail("12. a %s %.2f m past a %d cm edge: stayed up but is stuck there (%.2f m back)" % [what, gap, roundi(h * 100), back])
						return false
					pockets += 1
	print("12. OK: %d pockets (wall, kerb, rod, drop 1.14 to 2.4 m past an edge of 12 or 13 cm; pushed and pulled): never held below" % pockets)
	return true

func _run() -> void:
	root.get_node("Places").autostart = false
	root.get_node("GameState").reset_state()
	var pallet_sizes := {"across": Vector3(1.2, 0.0, 0.8), "along": Vector3(0.8, 0.0, 1.2), "big": Vector3(1.6, 0.0, 3.4)}
	var full := OS.get_cmdline_user_args().has("full")
	var part := ""
	for a: String in OS.get_cmdline_user_args():
		part = a.trim_prefix("part=") if a.begins_with("part=") else part
	if part == "pockets":
		if await _pockets():
			print("CART LEDGE OK (part: check 12)")
			quit(0)
		return
	if OS.get_cmdline_user_args().has("wedge"):
		if await _wedges(full):
			print("CART LEDGE OK (wedge: checks 14 to 16 only)")
			quit(0)
		return

	# 1. Off a pallet: 8, 12 and exactly 13 cm; across, along, and a big one I stand on too; pushing and pulling.
	if not _old:
		var done: Array = []
		for h: float in [0.08, 0.12, 0.13]:
			for kind: String in pallet_sizes:
				var size: Vector3 = pallet_sizes[kind] + Vector3(0, h, 0)
				for key: Key in [KEY_W, KEY_S]:
					var what := "1. pallet %d cm %s, %s" % [roundi(h * 100), kind, "pushed" if key == KEY_W else "pulled"]
					# The big one reaches from z -0.9 to 2.5: the cart and I both stand on it.
					if not await _make([[0.0, 0.8 if kind == "big" else 0.0, size]], Vector3(0, h, 0), h if kind == "big" else 0.0):
						return _fail(what + ": could not take the handle")
					var went := await _drive([key], 3.5)
					if went < 1.5 or absf(_low) > 0.005 or _high > h + 0.005:
						return _fail("%s: went %.2f m, axle between %.3f and %.3f m" % [what, went, _low, _high])
					var why := await _down_and_free(what)
					if why != "":
						return _fail(why)
			done.append("%d cm" % roundi(h * 100))
		print("1. OK: off pallets of %s (across, along, and with me on it; pushed and pulled) the cart rolls down and on" % ", ".join(done))

	# 2. Up nothing changes: a kerb or a pallet higher than a step stops the nose (and pulled, the tail) where it did.
	for h: float in [0.08, 0.10, 0.12, 0.13]:
		for key: Key in [KEY_W, KEY_S]:
			var edge := -2.0 if key == KEY_W else 3.5   # pulled, I walk into the kerb first where I cannot step on it
			if not await _make([[0.0, edge + (-0.5 if key == KEY_W else 0.5), Vector3(8, h, 1.0)]], Vector3.ZERO, 0.0):
				return _fail("2. handle")
			await _drive([key], 3.0)
			var z := _cart.global_position.z
			# 8 cm is under the rule's own slack between two floor points (8.1 cm): the nose goes on until the axle meets it.
			var most := NOSE if h > 0.085 else 0.0
			var bad := z < edge + most - TICK if key == KEY_W else z > edge - (TAIL if h > 0.085 else 0.0) + TICK
			if bad or _high > 0.005:
				return _fail("2. up a %d cm kerb at z %.2f (%s): the axle went to z %.3f, as high as %.3f m" % [roundi(h * 100), edge, "pushed" if key == KEY_W else "pulled", z, _high])
			var away := await _drive([KEY_S if key == KEY_W else KEY_W], 1.5)
			if away < 1.0:
				return _fail("2. %d cm kerb: stuck against it (%.2f m back)" % [roundi(h * 100), away])
	print("2. OK: up a kerb of 8, 10, 12, 13 cm the cart stops where it did, pushed and pulled, and rolls away again")

	# 3. Stairs down (steps of 8, 10, 12 cm, treads 30 cm, and wide treads of 1 m): never onto a tread; back off freely.
	for tread: float in [0.3, 1.0]:
		for h: float in [0.08, 0.10, 0.12]:
			for key: Key in [KEY_W, KEY_S]:
				var dir := -1.0 if key == KEY_W else 1.0
				# The top (3 steps up) is 8 m long around the cart; the stairs go down ahead of the nose (or behind me).
				var boxes: Array = [[0.0, 0.0, Vector3(6, h * 3.0, 5.0)]]
				for n in 2:
					boxes.append([0.0, dir * (2.5 + tread * (n + 0.5)), Vector3(6, h * (2 - n), tread)])
				if not await _make(boxes, Vector3(0, h * 3.0, 0), h * 3.0):
					return _fail("3. handle")
				await _drive([key], 3.0)
				var z := _cart.global_position.z
				var past := (-2.5 - z) if key == KEY_W else (z - 2.5)   # metres the axle is beyond the top edge
				if _low < h * 3.0 - 0.005 or past > TICK:
					return _fail("3. stairs of %d cm, tread %.1f m (%s): the axle is %.2f m past the top edge, as low as %.3f (top %.3f)" % [roundi(h * 100), tread, "pushed" if key == KEY_W else "pulled", past, _low, h * 3.0])
				if h > 0.085 and past > -(NOSE if key == KEY_W else TAIL) + TICK:
					return _fail("3. stairs of %d cm, tread %.1f m: the cart hangs out over the steps (axle %.2f m from the edge)" % [roundi(h * 100), tread, -past])
				var away := await _drive([KEY_S if key == KEY_W else KEY_W], 1.5)
				# Before #1234, pulled to stairs I walked down them and could not get back up to push (my step with the cart was 8 cm).
				if (away < 1.0 or not _at_handle()) and not (_old and key == KEY_S):
					return _fail("3. stairs of %d cm: stuck at the top (%.2f m back)" % [roundi(h * 100), away])
	# ... and up them from below.
	if not await _make([[0.0, -3.0, Vector3(6, 0.12, 0.3)], [0.0, -3.3, Vector3(6, 0.24, 0.3)], [0.0, -5.0, Vector3(6, 0.36, 3.1)]], Vector3.ZERO, 0.0):
		return _fail("3. handle")
	await _drive([KEY_W], 3.0)
	if _high > 0.005 or _cart.global_position.z < -2.85 + NOSE - TICK:
		return _fail("3. up stairs: axle at z %.2f, as high as %.3f" % [_cart.global_position.z, _high])
	print("3. OK: at stairs of 8, 10, 12 cm (treads 0.3 and 1 m) the cart stays on top, pushed and pulled, and backs off")

	# 4. A thin rod (2 cm wide, 10 cm high) across the way, five starts a centimetre apart: the wheels never cross it.
	var stops: Array = []
	for n in 5:
		if not await _make([[0.0, -2.0, Vector3(6, 0.10, 0.02)]], Vector3(0, 0, n * 0.011), 0.0):
			return _fail("4. handle")
		await _drive([KEY_W], 3.0)
		if _cart.global_position.z < -1.99 or _high > 0.005:
			return _fail("4. rod, start %d: the axle went to z %.3f (rod at -2), as high as %.3f" % [n, _cart.global_position.z, _high])
		stops.append("%.2f" % _cart.global_position.z)
		# Before #1234 the rod could slip between two floor points and hold the cart astride it for good.
		if await _drive([KEY_S], 1.5) < 1.0 and not _old:
			return _fail("4. rod, start %d: stuck on it" % n)
	print("4. OK: a 2 x 10 cm rod across the way at z -2: the axle stopped at z %s, never over it" % ", ".join(stops))

	# 5. A block (12 cm, and 10 cm) in the way of one wheel only: not driven over.
	for h: float in [0.10, 0.12]:
		if not await _make([[0.38, -2.0, Vector3(0.3, h, 0.3)]], Vector3.ZERO, 0.0):
			return _fail("5. handle")
		await _drive([KEY_W], 3.0)
		if _cart.global_position.z < -1.85 + NOSE - TICK or _high > 0.005:
			return _fail("5. %d cm block under one wheel: the axle went to z %.3f (block from -1.85), as high as %.3f" % [roundi(h * 100), _cart.global_position.z, _high])
	print("5. OK: a block of 10 or 12 cm in one wheel's way stops the nose")

	# 6. A drop of 14 and 16 cm: the cart stays up and does not hang out over it.
	for h: float in [0.14, 0.16]:
		for key: Key in [KEY_W, KEY_S]:
			if not await _make([[0.0, 0.0, Vector3(6, h, 5.0)]], Vector3(0, h, 0), h):
				return _fail("6. handle")
			await _drive([key], 3.0)
			var z := _cart.global_position.z
			var past := (-2.5 - z) if key == KEY_W else (z - 2.5)
			if _low < h - 0.005 or past > -(NOSE if key == KEY_W else TAIL) + TICK:
				return _fail("6. drop of %d cm (%s): the axle is %.2f m from the edge, as low as %.3f" % [roundi(h * 100), "pushed" if key == KEY_W else "pulled", -past, _low])
	print("6. OK: at a drop of 14 or 16 cm the cart stops with its nose (pulled: its tail) at the edge")

	if _old:
		print("CART LEDGE OK (old: checks 2-6 only)")
		quit(0)
		return

	# 7. A kerb down (12 and 13 cm, a wide platform edge): down it goes, pushed and pulled; and not back up.
	for h: float in [0.12, 0.13]:
		for key: Key in [KEY_W, KEY_S]:
			var what := "7. edge of %d cm, %s" % [roundi(h * 100), "pushed" if key == KEY_W else "pulled"]
			if not await _make([[0.0, 0.0, Vector3(6, h, 5.0)]], Vector3(0, h, 0), h):
				return _fail("7. handle")
			var went := await _drive([key], 4.0)
			if went < 3.5 or absf(_cart.global_position.y) > 0.005:
				return _fail("%s: went %.2f m, the axle is at %.3f m" % [what, went, _cart.global_position.y])
			await _drive([KEY_S if key == KEY_W else KEY_W], 4.0)
			var z := _cart.global_position.z
			var near := (-2.5 - z) if key == KEY_W else (z - 2.5)   # metres from the edge, on the low side
			if _high > 0.005 or near < (TAIL if key == KEY_W else NOSE) - TICK:
				return _fail("%s: and back up it: the axle is %.2f m from the edge, as high as %.3f" % [what, near, _high])
	print("7. OK: down an edge of 12 or 13 cm, pushed and pulled; not back up it")

	# 8. No room below: a wall 0.8 m past the pallet's edge, and a gap of 0.6 m between two pallets. The cart stays up
	# with its nose at the edge and backs off.
	for boxes: Array in [[[0.0, -0.9, Vector3(3, 0.12, 5.0)], [0.0, -4.3, Vector3(3, 2.0, 0.2)]],
			[[0.0, -0.9, Vector3(3, 0.12, 5.0)], [0.0, -5.5, Vector3(3, 0.12, 3.0)]]]:
		if not await _make(boxes, Vector3(0, 0.12, 0), 0.12):
			return _fail("8. handle")
		await _drive([KEY_W], 3.0)
		if _low < 0.115 or _cart.global_position.z < -3.4 + NOSE - TICK:
			return _fail("8. no room below: the axle went to z %.2f (edge at -3.4), as low as %.3f" % [_cart.global_position.z, _low])
		if await _drive([KEY_S], 1.5) < 1.0:
			return _fail("8. no room below: stuck at the edge")
	print("8. OK: with a wall 0.8 m past the edge, or only 0.6 m of floor before the next pallet, the cart stays up")

	if part != "main" and not await _pockets():
		return

	# 13. A thing of exactly 13 cm standing between the floor points (8 cm wide, off to one side) stops the box on
	# flat ground as it always did (#1234 audit).
	if not await _make([[0.45, -2.0, Vector3(0.08, 0.13, 0.3)]], Vector3.ZERO, 0.0):
		return _fail("13. handle")
	await _drive([KEY_W], 3.0)
	if _cart.global_position.z < -1.85 + 0.7 - TICK:
		return _fail("13. a 13 cm thing between the floor points: the axle went to z %.2f (the thing starts at -1.85)" % _cart.global_position.z)
	print("13. OK: a 13 cm thing between the floor points stops the cart's box at z %.2f" % _cart.global_position.z)

	# 9. Left astride an edge (as the bike may leave it): it goes on the way down, not the way up.
	for tail_up: bool in [true, false]:
		# The pallet's edge at z 0.1 (tail on it) or -0.1 (nose on it); the axle on the ground.
		var boxes: Array = [[0.0, 1.6 if tail_up else -1.6, Vector3(3, 0.12, 3.0)]]
		if not await _make(boxes, Vector3.ZERO, 0.12 if tail_up else 0.0):
			return _fail("9. handle")
		var up := await _drive([KEY_S if tail_up else KEY_W], 1.5)
		var down := await _drive([KEY_W if tail_up else KEY_S], 2.0)
		if up > 0.02 or down < 1.5 or _high > 0.005:
			return _fail("9. astride, %s on a 12 cm pallet: %.2f m towards it (should be 0), %.2f m off it, as high as %.3f" % ["tail" if tail_up else "nose", up, down, _high])
	print("9. OK: astride an edge with the axle on the ground, the cart rolls off the pallet and not onto it")

	# 10. A rod in the way just below the pallet (0.5 m past its edge), five starts: wherever it stops, it is not
	# stuck and the wheels are never over the rod.
	for n in 5:
		if not await _make([[0.0, 0.0, Vector3(3, 0.12, 3.0)], [0.0, -2.0, Vector3(6, 0.10, 0.02)]], Vector3(0, 0.12, n * 0.011), 0.12):
			return _fail("10. handle")
		await _drive([KEY_W], 3.0)
		var z := _cart.global_position.z
		var back := await _drive([KEY_S], 1.5)
		var on := await _drive([KEY_W], 1.0)
		if z < -1.99 or maxf(back, on) < 0.3:
			return _fail("10. rod below a pallet, start %d: the axle stopped at z %.3f; from there %.2f m back, %.2f m on" % [n, z, back, on])
	print("10. OK: a rod 0.5 m below a pallet's edge: the cart is never left where it cannot move")

	# 11. Steering on the way down, and an edge met at an angle: down, and free.
	for turn: Array in [[KEY_A, 0.0], [KEY_D, 0.0], [KEY_W, 0.5], [KEY_W, -0.9]]:
		if not await _make([[0.0, 0.0, Vector3(4, 0.12, 2.4)]], Vector3(0, 0.12, 0), 0.12 if absf(turn[1]) < 0.1 else 0.0, turn[1]):
			return _fail("11. handle")
		await _drive([KEY_W, turn[0]], 0.6)   # a short pull on the handle, then straight on over the edge at that angle
		await _drive([KEY_W], 3.5)
		var why := await _down_and_free("11. steering %s from yaw %.1f" % [OS.get_keycode_string(turn[0]), turn[1]])
		if why != "":
			return _fail(why)
	print("11. OK: steering on the way down and edges met at an angle")
	if not await _wedges(full):
		return
	print("worst tick while driving: %.2f ms" % _worst_ms)
	print("CART LEDGE OK")
	quit(0)
