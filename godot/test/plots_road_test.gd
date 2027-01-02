# The open gate and the old road (#1189, sample): the bike stands facing the gate, so W alone takes it from its spot out
# through the gate on to the road at cruise speed; it rides to the end of the clearing, turns round (once to the right,
# once to the left) and comes back inside the fence, alone and with the cart on the hook (pushed over from where it is
# repaired, hooked on and mounted with E). The walk from the main path to the watchman's hut door stays free. The wood
# round the site lets nothing through, on foot or in the saddle. The pilot here only presses the game's own keys.
#   godot --headless --path godot -s res://test/plots_road_test.gd --fixed-fps 60        prints "PLOTS ROAD OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Cart := preload("res://scripts/scrap_cart.gd")
const WoodWall := preload("res://scripts/plots/plots_wood_wall.gd")

const HZ := 60
const PACE := 3.0       # m/s the pilot holds on the road
const SLOW := 1.4       # ... and while turning round
const REACHED := 1.6    # metres from a road point that counts as passed

var _cfg: Dictionary
var _scene: Node3D
var _player: CharacterBody3D
var _bike: Node3D
var _cart: CharacterBody3D = null
var _loop: PackedVector2Array
var _bad := 0
# the last ride
var _near := INF      # closest any of them came to the wall line
var _still := 0       # ticks in a row without moving
var _worst := 0
var _where := Vector3.ZERO
var _turn_near := INF  # closest to the wall line while turning round
var _swept := Rect2()   # the ground the rider covered in the last turn

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("PLOTS ROAD FAIL: " + what)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _keys_up() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "sprint"]:
		Input.action_release(a)

# A fresh visit: the real allotments, the bike where the game puts it (or moved to `at`, heading
# `yaw` radians, 0 = north), you on it. With `repaired` the cart stands where it was repaired and you are left on foot.
func _visit(at: Variant = null, yaw := 0.0, repaired := false) -> void:
	_keys_up()
	var gs := root.get_node("GameState")
	gs.reset_state()
	gs.state["cart_repaired"] = repaired
	if _scene != null:
		root.remove_child(_scene)
		_scene.free()
	_cart = null
	_scene = (load("res://scenes/places/plots.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_scene)
	current_scene = _scene
	await _ticks(40)
	_player = _scene.get_node("Player") as CharacterBody3D
	_bike = _scene.get_node("BikeRide") as Node3D
	if repaired:
		_cart = get_first_node_in_group("scrap_cart") as CharacterBody3D
		return
	if at != null:
		_stand(at, yaw)
	var ahead: Vector3 = _bike.call("ahead")
	_player.global_position = _bike.call("middle") + ahead.cross(Vector3.UP) * -1.0
	await _ticks(20)
	_check(_bike.call("mount", _player), "could not get on the bike at %s" % _bike.global_position)
	await _ticks(5)

# Moves the standing bike, the way getting off leaves it.
func _stand(at: Vector3, yaw: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw + PI / 2.0), at)
	(_bike.get("look") as Node3D).global_transform = t
	_bike.global_transform = t
	var solid := _bike.get("solid") as Node3D
	solid.global_transform = t * Transform3D(Basis.IDENTITY, Vector3.UP * (solid.global_position.y))

func _speed() -> float:
	return float(_bike.get("speed"))

func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)

# How far inside the wall line a point is (negative: beyond it).
func _inside(p: Vector3) -> float:
	var q := _flat(p)
	var d := INF
	for i in _loop.size():
		d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, _loop[i], _loop[(i + 1) % _loop.size()])))
	# asked twice: Godot's point-in-polygon can be wrong when its ray passes exactly through a corner of the loop
	return d if Geometry2D.is_point_in_polygon(q, _loop) or Geometry2D.is_point_in_polygon(q + Vector2(0.0013, 0.0007), _loop) else -d

func _tick() -> void:
	var from := _player.global_position
	await physics_frame
	var all: Array[Vector3] = [_player.global_position, (_bike.call("middle") as Vector3) + (_bike.call("ahead") as Vector3) * 0.65]
	if _cart != null:
		all.append(_cart.global_position)
	for p in all:
		var d := _inside(p)
		_turn_near = minf(_turn_near, d)
		if d < _near:
			_near = d
			_where = p
	_still = _still + 1 if _flat(from).distance_to(_flat(_player.global_position)) < 0.004 else 0
	_worst = maxi(_worst, _still)

# The keys for one tick: `turn` -1..1 (plus = left), `pace` m/s (minus = pushed back with the feet).
func _drive(turn: float, pace: float) -> void:
	_keys_up()
	if pace < 0.0:
		Input.action_press("move_back")
	elif _speed() < pace:
		Input.action_press("move_forward")
	Input.action_press("move_left" if turn > 0.0 else "move_right", minf(absf(turn), 1.0))
	await _tick()

# The turn still needed to face `to` (to show it the tail, when `back`), radians, plus = left.
func _off(to: Vector2, back := false) -> float:
	var d := to - _flat(_player.global_position)
	return angle_difference(_player.rotation.y, atan2(d.x, d.y) if back else atan2(-d.x, -d.y))

# Road points one after another. False: not there after `limit` seconds, or stuck for over 3 s (no use waiting).
func _follow(pts: Array, back := false, limit := 40.0) -> bool:
	for i in pts.size():
		var to: Vector2 = pts[i]
		var t := int(limit * HZ)
		while _flat(_player.global_position).distance_to(to) > (REACHED if i < pts.size() - 1 else 0.8):
			if i < pts.size() - 1 and _flat(_player.global_position).distance_to(pts[i + 1]) < to.distance_to(pts[i + 1]):
				break  # gone by beside it: nobody rides back for a point of the road
			var e := _off(to, back)
			# Pushed back, the bar works the other way round.
			await _drive(-e * 2.0 if back else e * 2.0, -1.0 if back else (PACE if absf(e) < 0.6 else SLOW))
			t -= 1
			if t <= 0 or _still > 3 * HZ:
				_keys_up()
				return false
	return true

# Full lock at walking pace until `to` is about ahead. side: +1 = round to the left.
func _turn_round(side: float, to: Vector2) -> bool:
	var t := 30 * HZ
	_swept = Rect2(_flat(_player.global_position), Vector2.ZERO)
	_turn_near = INF
	while absf(_off(to)) > 0.7:
		await _drive(side, SLOW)
		_swept = _swept.expand(_flat(_player.global_position))
		t -= 1
		if t <= 0 or _still > 3 * HZ:
			return false
	return true

func _road() -> Array:
	return (_cfg["paths"][1]["pts"] as Array).map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))

func _reset_ride() -> void:
	_near = INF
	_still = 0
	_worst = 0

# Straight out from the spot: W and nothing else, through the gate until past the first stretch of the road.
func _straight_out(who: String) -> void:
	var half_z := float(_cfg["fence"]["half"][1])
	var top := 0.0
	var at_gate := 0.0
	var t := 15 * HZ
	while _player.global_position.z < _road()[1].y and t > 0 and _still < 3 * HZ:
		_keys_up()
		Input.action_press("move_forward")
		await _tick()
		top = maxf(top, _speed())
		if _player.global_position.z < half_z:
			at_gate = _speed()
		t -= 1
	_keys_up()
	_check(_player.global_position.z >= _road()[1].y, "%s: W alone did not take you out of the gate, at %s" % [who, _player.global_position])
	_check(_worst < HZ, "%s: stuck for %.1f s on the way out" % [who, float(_worst) / HZ])
	_check(_near > 0.0, "%s: beyond the wall at %s" % [who, _where])
	# the hooked cart holds the pair below the bike's own cruise
	_check(top > (5.4 if _cart == null else 4.5), "%s: only %.2f m/s on the straight" % [who, top])
	print("PLOTS ROAD: %s: straight out with W alone to (%.1f, %.1f): %.2f m/s in the gate, top %.2f, longest stand %.2f s, nearest the wall %.2f m" % [who,
			_player.global_position.x, _player.global_position.z, at_gate, top, float(_worst) / HZ, _near])

# From the road on to about [8, 48], round (side: +1 left, -1 right), and back through the gate into the yard.
func _there_and_back(who: String, side: float) -> void:
	var road := _road()
	var at := "%s: "  % who
	var ok := await _follow([road[2], Vector2(8.0, 48.0)])
	_check(ok, at + "never reached the end of the road, at %s" % _player.global_position)
	var turn_at := _player.global_position
	ok = await _turn_round(side, road[2])
	_check(_turn_near > 0.2, at + "%.2f m from the wall while turning round" % _turn_near)
	print("PLOTS ROAD: %s: nearest the wall while turning round at the road's end %.2f m" % [who, _turn_near])
	_check(ok, at + "could not turn round, at %s heading %.0f deg" % [_player.global_position, rad_to_deg(_player.rotation.y)])
	var swept := _swept
	ok = await _follow([road[2], road[1], road[0], Vector2(2.0, 19.0)])
	_check(ok, at + "never got back into the yard, at %s" % _player.global_position)
	_keys_up()
	_check(_player.global_position.z < float(_cfg["fence"]["half"][1]), at + "not inside the fence at the end: %s" % _player.global_position)
	_check(_cart == null or _cart.global_position.distance_to(_player.global_position) < 4.0, at + "the cart did not come along")
	_check(_worst < HZ, at + "stuck for %.1f s" % (float(_worst) / HZ))
	_check(_near > 0.0, at + "beyond the wall at %s" % _where)
	print("PLOTS ROAD: %s: turned at (%.1f, %.1f), back at (%.1f, %.1f), longest stand %.2f s, nearest the wall %.2f m at (%.1f, %.1f)" % [who,
			turn_at.x, turn_at.z, _player.global_position.x, _player.global_position.z, float(_worst) / HZ, _near, _where.x, _where.z])
	print("PLOTS ROAD: %s: turning round took %.1f x %.1f m of ground (rider), the widest free circle at the road's end is %.1f m across" % [who, swept.size.x, swept.size.y, _room(turn_at)])

func _way() -> Array:
	return (_cfg["edge"]["more"]["path"] as Array).map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))

# The road that runs on into the wood (edge.more), the whole of it once: from the yard with the cart down to the fork, round, and home again.
# Turning round in its wide places and the ways on from the fork: test/plots_fork_test.gd.
func _to_the_fork() -> void:
	if not await _hitched():
		return
	_reset_ride()
	var way := _way()
	var ticks := Engine.get_physics_frames()
	var ok := await _follow([_road()[0], _road()[1], _road()[2]] + way, false, 60.0)
	var took := float(Engine.get_physics_frames() - ticks) / HZ
	_check(ok, "never reached the fork, at %s" % _player.global_position)
	_check(_near > 1.5, "only %.2f m from the trees' wall while riding down the middle, at %s" % [_near, _where])
	var mid := _near
	ok = await _turn_round(1.0, way[-4])
	_check(ok, "could not turn round at the fork, at %s" % _player.global_position)
	way.reverse()
	ok = await _follow(way.slice(3) + [_road()[2], _road()[1], _road()[0], Vector2(2.0, 19.0)], false, 60.0)
	_check(ok and _worst < HZ, "did not get home from the fork, at %s, stood %.1f s" % [_player.global_position, float(_worst) / HZ])
	_check(_near > 0.0, "beyond the wall at %s" % _where)
	_check(_player.global_position.z < float(_cfg["fence"]["half"][1]), "not inside the fence at the end: %s" % _player.global_position)
	_check(_cart.global_position.distance_to(_player.global_position) < 4.0, "the cart did not come home from the fork")
	print("PLOTS ROAD: to the fork with the cart in %.1f s at %.0f m/s, %.2f m from the wall on the way, longest stand %.2f s, and home" % [took, PACE, mid, float(_worst) / HZ])

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	_cfg = GameData.load_data("plots/site")
	_loop = WoodWall.loop(_cfg["edge"], float(_cfg["woodWall"]["inside"]))
	_gate()

	for side: float in [-1.0, 1.0]:
		var way := "right" if side < 0.0 else "left"
		# (a) the bike alone
		await _visit()
		_reset_ride()
		await _straight_out("bike alone, turning " + way)
		await _there_and_back("bike alone, turning " + way, side)
		# (b) with the cart, the way a player gets there
		if await _hitched():
			_reset_ride()
			await _straight_out("with the cart, turning " + way)
			await _there_and_back("with the cart, turning " + way, side)
	await _to_the_fork()
	await _hut_door()

	_wood_off_road()
	_wood_off_new_road()
	_birches()
	await _walls()
	_keys_up()
	DirAccess.remove_absolute("user://save.json")
	if _bad == 0:
		print("PLOTS ROAD OK")
	quit(0 if _bad == 0 else 1)

# The bike stands where the game puts it, the repaired cart where it was repaired: push it over behind the bike, hook it on
# and get on with E. False: did not come to sitting on the bike with the cart behind.
func _hitched() -> bool:
	await _visit(null, 0.0, true)
	var stands := _bike.call("middle") as Vector3
	var behind := _flat(stands - (_bike.call("ahead") as Vector3) * 2.4)
	_player.global_position = _cart.call("handle_spot")
	_check(_cart.call("grab", _player), "real spot: could not take the cart: %s" % _cart.get("last_note"))
	for to: Vector2 in [Vector2(15.6, 6.6), Vector2(11.4, 6.6), Vector2(6.6, 8.8), Vector2(2.8, 10.4), Vector2(2.3, 12.4), behind]:
		if not await _push(to, 0.0):
			_check(false, "real spot: the cart is stuck on the way to %s, at %s (player %s, yaw %.0f)" % [to, _cart.global_position, _player.global_position, _cart.rotation_degrees.y])
			return false
	var seat := _bike.get("seat") as Node3D
	await _use(seat)
	_check(_bike.get("tow") != null, "real spot: E did not hook the cart on: %s" % _bike.get("last_note"))
	await _use(seat)
	_check(_bike.get("rider") == _player, "real spot: E did not sit you on the bike: %s" % _bike.get("last_note"))
	print("PLOTS ROAD: cart pushed over from where it is repaired to %.1f m behind the bike at (%.1f, %.1f), hooked on and mounted with E" % [_flat(stands).distance_to(behind), stands.x, stands.z])
	return _bike.get("rider") == _player

# On foot from the main path to the watchman's doorway, past the bike as it stands (the cart hooks on 2.5 m further north, far from this walk).
func _hut_door() -> void:
	await _visit()
	_bike.call("dismount")
	await _ticks(60)
	_player.global_position = Vector3(1.5, 0.05, 19.6)
	var door := Vector2(5.6, 19.6)
	var t := 6 * HZ
	while _flat(_player.global_position).distance_to(door) > 0.3 and t > 0:
		_player.rotation.y = atan2(-(door.x - _player.global_position.x), -(door.y - _player.global_position.z))
		Input.action_press("move_forward")
		await physics_frame
		t -= 1
	_keys_up()
	_check(t > 0, "the walk to the watchman's door is shut, at %s" % _player.global_position)
	print("PLOTS ROAD: on foot from the main path to the watchman's door in %.1f s" % (6.0 - float(t) / HZ))

# Pushes the cart towards `to` with W and the mouse, until it is within 0.9 m of it (or you within `reach` m). False: stuck.
func _push(to: Vector2, reach: float) -> bool:
	var t := 20 * HZ
	var still := 0
	while _flat(_cart.global_position).distance_to(to) > 0.9 and _flat(_player.global_position).distance_to(to) >= reach:
		var d := to - _flat(_cart.global_position)
		var want := atan2(-d.x, -d.y)
		_cart.call("turn", angle_difference(float(_cart.get("_want_yaw")), want))
		# turn on the spot first: pushed while turning, it circles round a near point
		if absf(angle_difference(_cart.rotation.y, want)) < 0.35:
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
		var from := _cart.global_position
		await physics_frame
		still = still + 1 if _cart.global_position.distance_to(from) < 0.003 and Input.is_action_pressed("move_forward") else 0
		t -= 1
		if t <= 0 or still > 2 * HZ:
			break
	_keys_up()
	return t > 0 and still <= 2 * HZ

# Looks at the thing and presses E, as a player does.
func _use(it: Node3D) -> void:
	var head := _player.get_node("Head") as Node3D
	for i in 5:
		var to := it.global_position + Vector3(0, 0.6, 0) - head.global_position
		if _player.get("cart") == null:
			_player.rotation.y = atan2(-to.x, -to.z)
		head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
		await physics_frame
	Input.action_press("interact")
	await _ticks(3)
	Input.action_release("interact")
	await _ticks(40)

# No card of the wood, by night or by day, comes nearer the middle of the old road than 2.6 m.
func _wood_off_road() -> void:
	var road := _road()
	var wood := _scene.get_node("DarkEdge/Wood") as MeshInstance3D
	for kind: String in ["night_mesh", "day_mesh"]:
		var faces := (wood.get_meta(kind) as Mesh).get_faces()
		var near := INF
		for i in range(0, faces.size(), 3):
			for k in 3:
				var a := _flat(wood.global_transform * faces[i + k])
				var b := _flat(wood.global_transform * faces[i + (k + 1) % 3])
				for r in road.size() - 1:
					var c := Geometry2D.get_closest_points_between_segments(a, b, road[r], road[r + 1])
					near = minf(near, c[0].distance_to(c[1]))
		_check(faces.size() > 3000 and near >= 2.6, "a card of the wood (%s) %.2f m from the road line" % [kind, near])
		print("PLOTS ROAD: wood, %s: %d triangles, the nearest card %.2f m from the road line" % [kind, faces.size() / 3, near])

# The same for the road inside the wood: no card of either wood comes nearer its middle than 2.8 m or hangs more than 0.35 m over the line where you
# stop, and by night and by day trees stand on both sides of it all the way.
func _wood_off_new_road() -> void:
	var more: Dictionary = _cfg["edge"]["more"]
	var way := (more["path"] as Array).map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
	for title: String in ["Wood", "WoodMore"]:
		for kind: String in ["night_mesh", "day_mesh"]:
			var faces := PackedVector3Array()
			for part in _scene.get_node("DarkEdge").get_children():  # WoodMore, WoodMore2...: one wood in pieces along the road
				if String(part.name).rstrip("0123456789") == title:
					faces.append_array((part.get_meta(kind) as Mesh).get_faces())
			var near := INF
			var over := 0.0
			var sides := {}
			for i in range(0, faces.size(), 3):
				for k in 3:
					var a := _flat(faces[i + k])
					var b := _flat(faces[i + (k + 1) % 3])
					for r in way.size() - 1:
						var c := Geometry2D.get_closest_points_between_segments(a, b, way[r], way[r + 1])
						var d := c[0].distance_to(c[1])
						near = minf(near, d)
						if d < 7.0:
							sides[Vector2i(r, int(signf((way[r + 1] - way[r]).cross(c[0] - c[1]))))] = true
					var mid := (a + b) * 0.5
					# asked twice: Godot's point-in-polygon can be wrong when its ray passes exactly through a corner of the loop
					if k < 2 and Geometry2D.is_point_in_polygon(mid, _loop) and Geometry2D.is_point_in_polygon(mid + Vector2(0.0013, 0.0007), _loop):
						over = maxf(over, _inside(Vector3(mid.x, 0, mid.y)))
			_check(near >= 2.8 and over <= 0.35, "a card of %s (%s) %.2f m from the middle of the new road, %.2f m over the wall" % [title, kind, near, over])
			print("PLOTS ROAD: new road, %s %s: %d triangles, the nearest card %.2f m from its middle, furthest over the wall %.2f m" % [title, kind, faces.size() / 3, near, over])
			if title == "WoodMore":
				for r in range(4, way.size() - 3):  # before that it is the clearing, after it the lay-by
					_check(sides.has(Vector2i(r, 1)) and sides.has(Vector2i(r, -1)), "%s: nothing grows beside the new road at %s" % [kind, way[r]])

# Every thin birch along the new road stands on the ground and free of the thick trunks; grown out of a trunk, its foot hung in the air.
func _birches() -> void:
	var wood := _scene.get_node("DarkEdge/WoodMore") as MeshInstance3D
	for kind: String in ["night_mesh", "day_mesh"]:
		var mesh := wood.get_meta(kind) as Mesh
		var low := {}  # where the wood touches the ground, by half metre
		for part in _scene.get_node("DarkEdge").get_children():
			if String(part.name).begins_with("WoodMore"):
				for v in (part.get_meta(kind) as Mesh).get_faces():
					if v.y < 0.0:
						low[Vector2i(roundi(v.x * 4.0), roundi(v.z * 4.0))] = true
		var close := INF
		var birches: Array = mesh.get_meta("birches")
		for at: Vector2 in birches:
			var c := Vector2i(roundi(at.x * 4.0), roundi(at.y * 4.0))
			_check([0, 1, -1].any(func(x: int) -> bool: return [0, 1, -1].any(func(y: int) -> bool: return low.has(c + Vector2i(x, y)))), "the birch at %s (%s) does not reach the ground" % [at, kind])
			for t: Vector3 in mesh.get_meta("trunks"):
				close = minf(close, at.distance_to(Vector2(t.x, t.y)) - t.z)
		_check(birches.size() > 20 and close > 0.1, "%d birches along the new road (%s), one %.2f m from the bark of a thick trunk" % [birches.size(), kind, close])
		print("PLOTS ROAD: %d birches along the new road (%s), the nearest to a thick trunk %.2f m from its bark" % [birches.size(), kind, close])

# Both leaves swung out to the south, room enough between them.
func _gate() -> void:
	var half_z := float(_cfg["fence"]["half"][1])
	var leaf := float(_cfg["gate"]["leaf"])
	var ends: Array[Vector2] = []
	for i in 2:
		var ry := deg_to_rad(float(_cfg["gate"]["ry"][i]))
		var hinge := float(_cfg["fence"]["gate"][0]) + (i - 0.5) * float(_cfg["fence"]["gate"][1])
		ends.append(Vector2(hinge + cos(ry) * leaf, half_z - sin(ry) * leaf))
	_check(ends[0].y > half_z and ends[1].y > half_z and ends[1].x - ends[0].x >= 2.8, "the leaves' ends stand at %s and %s" % [ends[0], ends[1]])
	print("PLOTS ROAD: gate leaves end at (%.2f, %.2f) and (%.2f, %.2f), %.2f m apart" % [ends[0].x, ends[0].y, ends[1].x, ends[1].y, ends[1].x - ends[0].x])

# The widest circle inside the wall line round about `at`, metres across.
func _room(at: Vector3) -> float:
	var best := 0.0
	for x in range(-12, 13):
		for z in range(-16, 9):
			best = maxf(best, _inside(at + Vector3(x * 0.5, 0.0, z * 0.5)))
	return best * 2.0

# (c) Straight at the wall: every half metre of it on foot (a body's sweep), and at six places round it in the saddle, pedalling hard.
func _walls() -> void:
	await _visit()
	_keys_up()
	_bike.call("dismount", true)
	await _ticks(10)
	# The fence: open at the gate, closed beside it.
	for x: float in [0.0, 2.0, 4.0]:
		var through := not _player.test_move(Transform3D(Basis.IDENTITY, Vector3(x, 0.05, 20.5)), Vector3(0, 0, 4.0))
		_check(through == (x == 2.0), "on foot at the gate, x = %.0f: %s" % [x, "through" if through else "blocked"])
	var length := 0.0
	for i in _loop.size():
		length += _loop[i].distance_to(_loop[(i + 1) % _loop.size()])
	var tried := 0
	var s := 0.0
	var six: Array = []
	var next := length / 12.0
	for i in _loop.size():
		var a := _loop[i]
		var b := _loop[(i + 1) % _loop.size()]
		var out := (b - a).normalized().orthogonal()
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.1, _loop):
			out = -out
		var t := 0.25
		while t < a.distance_to(b):
			var p := a.move_toward(b, t)
			var from := p - out * 1.5
			if Geometry2D.is_point_in_polygon(from, _loop) and _inside(Vector3(from.x, 0, from.y)) > 0.6:
				var hit := KinematicCollision3D.new()
				var blocked := _player.test_move(Transform3D(Basis.IDENTITY, Vector3(from.x, 0.05, from.y)), Vector3(out.x, 0, out.y) * 4.0, hit)
				var end := Vector3(from.x, 0, from.y) + (hit.get_travel() if blocked else Vector3(out.x, 0, out.y) * 4.0)
				_check(blocked and _inside(end) > 0.0, "on foot through the wall at (%.1f, %.1f)" % [p.x, p.y])
				tried += 1
			t += 0.5
		while s + a.distance_to(b) > next and six.size() < 6:
			# not into a corner: a metre or two clear of the ends of this piece
			var along := clampf(next - s, minf(2.0, a.distance_to(b) * 0.5), maxf(a.distance_to(b) - 2.0, a.distance_to(b) * 0.5))
			six.append([a.move_toward(b, along), out])
			next += length / 6.0
		s += a.distance_to(b)
	_check(tried > 300 and six.size() == 6, "only %d places tried on foot, %d in the saddle" % [tried, six.size()])
	var nearest: Array[String] = []
	for one: Array in six:
		var p: Vector2 = one[0]
		var out: Vector2 = one[1]
		await _ride_at(p, out, 4.0, 1.0)
		nearest.append("(%.0f, %.0f) %.2f" % [p.x, p.y, _near])
	# Into four corners of the loop, where two pieces of the wall meet: north-west, north-east, south-west and the clearing's end.
	var corners: Array[String] = []
	for by: Vector2 in [Vector2(-33, -30), Vector2(35.5, -28.5), Vector2(-37, 27), Vector2(14, 50)]:
		var at := 0
		for i in _loop.size():
			if _loop[i].distance_to(by) < _loop[at].distance_to(by):
				at = i
		var c := _loop[at]
		var out := ((c - _loop[at - 1]).normalized() + (c - _loop[(at + 1) % _loop.size()]).normalized()).normalized()
		if Geometry2D.is_point_in_polygon(c + out * 0.2, _loop):
			out = -out
		await _ride_at(c, out, 5.0, 2.0)
		corners.append("(%.0f, %.0f) %.2f" % [c.x, c.y, _near])
	print("PLOTS ROAD: wall: ridden into corners, nearest the line (m): %s" % ", ".join(corners))
	print("PLOTS ROAD: wall: %d pushes on foot, none through; ridden at it, nearest the line (m): %s" % [tried, ", ".join(nearest)])

# Full pedal at the wall from `back` metres before `p`, along `out`; must stay inside, and get at least `close` to it.
func _ride_at(p: Vector2, out: Vector2, back: float, close: float) -> void:
	var from := p - out * back
	await _visit(Vector3(from.x, 0.0, from.y), atan2(-out.x, -out.y))
	_reset_ride()
	_check(_inside(_player.global_position) > 0.0, "the ride at (%.1f, %.1f) starts beyond the wall" % [p.x, p.y])
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 4 * HZ:
		await _tick()
	_keys_up()
	_check(_near > 0.0 and _near < close, "riding at (%.1f, %.1f): nearest %.2f m to the wall line at %s" % [p.x, p.y, _near, _where])
