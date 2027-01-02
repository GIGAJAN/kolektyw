# What the pushed cart's way down (#1234, scripts/cart_descent.gd) costs in the real depot 6: the cart is put facing
# three edges it does not go over, W is held 5 s into each, and the time of one call of Descent.ground and the longest
# physics frame are printed, and what the tug costs (cart_tug.gd): its dry try there, its search for a place, and both
# again at places round the cart's spot where the try says the cart is wedged.
# The three spots are looked for in the built place, so that they stay true when the depot changes.
#   godot --headless --path godot -s res://tools/cart_descent_cost.gd --fixed-fps 60
# Changes nothing and writes no save of yours. Ends "CART DESCENT COST DONE".
extends SceneTree

const Descent := preload("res://scripts/cart_descent.gd")
const TICKS := 300          # 5 s
const GRID := 0.35          # metres between two places tried in the search
const AROUND := 45.0        # ... this far from the cart's own spot, each way
const AHEAD := 0.3          # the edge is looked for this far ahead of the cart
const WEDGED := 20           # places the tug is timed at where the cart is wedged
const KINDS := ["a low drop (6-13 cm)", "a low step up (6-13 cm)", "a high edge (over 14 cm)"]

var _cart: CharacterBody3D
var _player: CharacterBody3D

func _initialize() -> void:
	_run.call_deferred()

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _key(pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_W
	ev.keycode = KEY_W
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _run() -> void:
	Input.use_accumulated_input = false
	var t0 := Time.get_ticks_msec()
	var gs := root.get_node("GameState")
	gs.save_path = "user://cart_cost_save.json"   # never the person's save
	root.get_node("Places").autostart = false
	gs.state["cart"] = {}
	gs.state["cart_repaired"] = true
	var scene: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await _ticks(60)
	_cart = get_first_node_in_group("scrap_cart") as CharacterBody3D
	_player = get_first_node_in_group("player") as CharacterBody3D
	if _cart == null or _player == null:
		print("CART DESCENT COST FAIL: no cart or no player in depot 6")
		quit(1)
		return
	for g: Node in get_nodes_in_group("guard") + get_nodes_in_group("dog"):
		g.process_mode = Node.PROCESS_MODE_DISABLED   # nobody walks up to the one who measures
	print("depot 6 built in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	var spots := await _find()
	print("standing still: %s" % await _frames(false))
	for kind: String in KINDS:
		if not spots.has(kind):
			print("%s: no such spot found" % kind)
			continue
		await _measure(kind, spots[kind])
	await _wedged()
	DirAccess.remove_absolute(gs.save_path)
	print("CART DESCENT COST DONE")
	quit(0)

# Places where the cart stands on an ordinary floor with its box free and me at its handle, and a little ahead the
# floor is an edge of one of the three kinds: {kind: [[pos, yaw], ...]}.
func _find() -> Dictionary:
	var out := {}
	var home := _cart.global_position
	var n := int(AROUND / GRID)
	var space := _cart.get_world_3d().direct_space_state
	for i in range(-n, n):
		for j in range(-n, n):
			if out.size() == KINDS.size():
				_cart.global_position = home
				return out
			var x := home.x + i * GRID
			var z := home.z + j * GRID
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, home.y + 2.0, z), Vector3(x, home.y - 2.0, z), 1, [_cart.get_rid(), _player.get_rid()]))
			if hit.is_empty():
				continue
			for k in 8:
				var at: Vector3 = hit["position"]
				var yaw := TAU * k / 8.0
				var ahead := -Basis(Vector3.UP, yaw).z
				_cart.global_position = at
				var here: Variant = _cart.call("_heights", _player, at, yaw)
				var there: Variant = _cart.call("_heights", _player, at + ahead * AHEAD, yaw)
				if here == null or there == null or _cart.call("_flat", here, at.y) == null or _cart.call("_flat", there, at.y) != null:
					continue
				var rise: float = _extreme(there, true) - at.y
				var fall: float = at.y - _extreme(there, false)
				var kind := ""
				if fall > 0.06 and fall < 0.13 and rise < 0.02:
					kind = KINDS[0]
				elif rise > 0.06 and rise < 0.13 and fall < 0.02:
					kind = KINDS[1]
				elif rise > 0.14 or fall > 0.14:
					kind = KINDS[2]
				if kind == "" or out.has(kind) or not _cart.call("_clear", _player, at, yaw):
					continue
				if await _takes(at, yaw) and await _refused():
					out[kind] = [at, yaw]
	_cart.global_position = home
	return out

func _extreme(h: Array, high: bool) -> float:
	var v: float = h[0][0]
	for row: Array in h:
		for y: float in row:
			v = maxf(v, y) if high else minf(v, y)
	return v

# The cart put there, me at its handle, holding it.
func _takes(at: Vector3, yaw: float) -> bool:
	_cart.call("release")
	_cart.global_position = at
	_cart.rotation.y = yaw
	var stand: Vector3 = _cart.call("handle_spot")
	_player.global_position = Vector3(stand.x, at.y + 0.05, stand.z)
	_player.velocity = Vector3.ZERO
	await _ticks(10)
	return _cart.call("grab", _player)

# Does W run into that edge: 3 s later the cart is no more than a metre on and no longer rolling.
func _refused() -> bool:
	var from := _cart.global_position
	_key(true)
	await _ticks(150)
	var a := _cart.global_position
	await _ticks(30)
	var b := _cart.global_position
	_key(false)
	await _ticks(10)
	return a.distance_to(b) < 0.001 and from.distance_to(b) < 1.0

# The physics frames of 5 s, with W held or not: mean and longest.
func _frames(drive: bool) -> String:
	if drive:
		_key(true)
	var worst := 0.0
	var sum := 0.0
	await physics_frame
	var last := Time.get_ticks_usec()
	for i in TICKS:
		await physics_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		sum += (now - last) / 1000.0
		last = now
	if drive:
		_key(false)
	return "physics frame mean %.2f ms, longest %.2f ms" % [sum / TICKS, worst]

func _measure(kind: String, spot: Array) -> void:
	if not await _takes(spot[0], spot[1]):
		print("%s: could not take the handle again" % kind)
		return
	var from := _cart.global_position
	var frames := await _frames(true)
	var went := from.distance_to(_cart.global_position)
	# Again, and in every tick the call that W makes is timed: as it is (with the answers kept from the ticks before),
	# and cold (nothing kept).
	await _takes(spot[0], spot[1])
	var delta := 1.0 / Engine.physics_ticks_per_second
	var warm: Array[float] = []
	var cold: Array[float] = []
	_key(true)
	for i in TICKS:
		await physics_frame
		var step := (float(_cart.get("_speed")) + float((_cart.get("cfg") as Dictionary)["accel"]) * delta) * delta
		var yaw := _cart.rotation.y
		var to := _cart.global_position - Basis(Vector3.UP, yaw).z * step
		var t0 := Time.get_ticks_usec()
		Descent.ground(_cart, _player, to, yaw, step)
		warm.append((Time.get_ticks_usec() - t0) / 1000.0)
		if i % 10 == 0:
			Descent._memo = {}
			Descent._known = {}
			t0 = Time.get_ticks_usec()
			Descent.ground(_cart, _player, to, yaw, step)
			cold.append((Time.get_ticks_usec() - t0) / 1000.0)
	_key(false)
	await _ticks(10)
	var t1 := Time.get_ticks_usec()
	var can: bool = await _cart.tug.can_leave(_player, _cart.global_position, _cart.rotation.y)
	var asked := (Time.get_ticks_usec() - t1) / 1000.0
	t1 = Time.get_ticks_usec()
	var found: Array = await _cart.tug.find(_player)
	var searched := (Time.get_ticks_usec() - t1) / 1000.0
	print("%s at (%.1f, %.2f, %.1f), heading %d deg: W went %.2f m in 5 s; %s" % [kind, spot[0].x, spot[0].y, spot[0].z, roundi(rad_to_deg(spot[1])), went, frames])
	print("    Descent.ground per call: mean %.3f ms, max %.3f ms (%d calls); cold: mean %.3f ms, max %.3f ms" % [_mean(warm), warm.max(), warm.size(), _mean(cold), cold.max()])
	print("    the tug's dry try there: %.1f ms, %s; a search for a place: %.1f ms, %s" % [asked, "can leave" if can else "wedged", searched, "none" if found.is_empty() else "found"])

# Random places round the cart's spot where it stands free of things, but the try says no key gets it away: what the
# try and the search for a place cost there.
func _wedged() -> void:
	var home := _cart.global_position
	var space := _cart.get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var tries: Array[float] = []
	var searches: Array[float] = []
	var none := 0
	var frames: Array[float] = []   # the longest frame of each search done as in the game, sliced over ticks
	var looked := 0
	while looked < 20000 and tries.size() < WEDGED:
		looked += 1
		var x := home.x + rng.randf_range(-AROUND, AROUND)
		var z := home.z + rng.randf_range(-AROUND, AROUND)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, home.y + 2.0, z), Vector3(x, home.y - 2.0, z), 1, [_cart.get_rid(), _player.get_rid()]))
		if hit.is_empty():
			continue
		var at: Vector3 = hit["position"]
		var yaw := rng.randf() * TAU
		_cart.global_position = at
		_cart.rotation.y = yaw
		if _cart.call("_heights", _player, at, yaw) == null or not _cart.call("_clear", _player, at, yaw) or not _player_fits(at, yaw):
			continue
		_player.global_position = _cart.call("handle_spot")
		var t0 := Time.get_ticks_usec()
		var can: bool = await _cart.tug.can_leave(_player, at, yaw)
		var asked := (Time.get_ticks_usec() - t0) / 1000.0
		if can:
			continue
		tries.append(asked)
		t0 = Time.get_ticks_usec()
		var found: Array = await _cart.tug.find(_player)
		searches.append((Time.get_ticks_usec() - t0) / 1000.0)
		none += 1 if found.is_empty() else 0
		frames.append(await _search_frame())
	_cart.global_position = home
	if tries.is_empty():
		print("no wedged place found in %d looks" % looked)
		return
	print("tug at %d wedged places: dry try mean %.1f ms, max %.1f ms; search mean %.1f ms, max %.1f ms; %d with no place" % [tries.size(), _mean(tries), tries.max(), _mean(searches), searches.max(), none])
	print("    the search sliced over ticks: longest frame mean %.1f ms, worst %.1f ms" % [_mean(frames), frames.max()])


# The longest physics frame while a search runs the way the game runs it (cart_tug.gd sliced).
func _search_frame() -> float:
	var done := [false]
	var run := func() -> void:
		await _cart.tug.find(_player, true)
		done[0] = true
	await physics_frame
	var last := Time.get_ticks_usec()
	var worst := 0.0
	run.call()
	while not done[0]:
		await physics_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
	return worst

# Room for the one at the handle of a cart at `at`, `yaw`.
func _player_fits(at: Vector3, yaw: float) -> bool:
	var spot := at + Basis(Vector3.UP, yaw).z * 1.1
	var y: float = _cart.call("_stand_y", _player, spot)
	return absf(y - at.y) <= 0.13 and _cart.call("_stand_free", _player, Vector3(spot.x, y + 0.06, spot.z))

func _mean(v: Array[float]) -> float:
	var sum := 0.0
	for x in v:
		sum += x
	return sum / maxi(v.size(), 1)
