# The open gate and the old road (#1189, sample): the bike rides from its spot through the gate along the road to the end
# of the clearing, turns round and comes back inside the fence, alone and with the cart on the hook; the wood round the
# site lets nothing through, on foot or in the saddle. The pilot here only presses the game's own keys.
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

# A fresh visit: the real allotments, you on the bike (and the cart behind), the bike standing at `at` heading `yaw` (radians, 0 = north).
func _visit(at: Variant = null, yaw := 0.0, with_cart := false) -> void:
	_keys_up()
	root.get_node("GameState").reset_state()
	if _scene != null:
		root.remove_child(_scene)
		_scene.free()
	_cart = null
	_scene = (load("res://scenes/places/plots.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_scene)
	current_scene = _scene
	await _ticks(30)
	_player = _scene.get_node("Player") as CharacterBody3D
	_bike = _scene.get_node("BikeRide") as Node3D
	if at != null:
		_stand(at, yaw)
	var ahead: Vector3 = _bike.call("ahead")
	_player.global_position = _bike.call("middle") + ahead.cross(Vector3.UP) * -1.0
	if with_cart:
		_cart = Cart.placed("plots")
		_cart.position = (_bike.call("middle") as Vector3) - ahead * 2.6
		_cart.rotation.y = atan2(-ahead.x, -ahead.z)
		_scene.add_child(_cart)
		await _ticks(20)
		_check(_cart.grab(_player) and _bike.call("hitch", _cart, _player), "could not hitch the cart: %s" % _bike.get("last_note"))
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
	return d if Geometry2D.is_point_in_polygon(q, _loop) else -d

func _tick() -> void:
	var from := _player.global_position
	await physics_frame
	var all: Array[Vector3] = [_player.global_position, (_bike.call("middle") as Vector3) + (_bike.call("ahead") as Vector3) * 0.65]
	if _cart != null:
		all.append(_cart.global_position)
	for p in all:
		var d := _inside(p)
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

# Out along the road to about [8, 48], round, and back through the gate into the yard.
func _there_and_back(who: String) -> void:
	var road := _road()
	var far := Vector2(8.0, 48.0)
	var at := "%s: "  % who
	var out := [road[0], road[1], road[2], far]
	var z := _player.global_position.z
	var ok := await _follow(out.filter(func(p: Vector2) -> bool: return p.y > z))  # only what lies ahead
	_check(ok, at + "never reached the end of the road, at %s" % _player.global_position)
	var turn_at := _player.global_position
	ok = await _turn_round(-1.0, road[2])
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

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	_cfg = GameData.load_data("plots/site")
	_loop = WoodWall.loop(_cfg["edge"]["line"], float(_cfg["woodWall"]["inside"]))
	_gate()

	# (a) The bike alone, from its spot: it stands pointing up the yard, so it is pushed back out through the gate,
	# turned round on the road and ridden from there.
	await _visit()
	_reset_ride()
	var road := _road()
	var ok := await _follow([Vector2(2.0, 22.5), road[1]], true)
	_check(ok, "from the spot: could not push back out through the gate, at %s" % _player.global_position)
	ok = await _turn_round(1.0, road[2])
	_check(ok, "from the spot: could not turn round outside the gate, at %s" % _player.global_position)
	_check(_worst < HZ, "from the spot: stuck for %.1f s" % (float(_worst) / HZ))
	print("PLOTS ROAD: from the spot, out backwards and round at (%.1f, %.1f), longest stand %.2f s" % [_player.global_position.x, _player.global_position.z, float(_worst) / HZ])
	await _there_and_back("bike alone")

	# Forwards out through the gate as well, from up the main path.
	await _visit(Vector3(2.0, 0.0, 16.0), PI)
	_reset_ride()
	ok = await _follow([Vector2(2.0, 22.5), road[1]])
	_check(ok and _worst < HZ, "forwards out through the gate: at %s, stood %.1f s" % [_player.global_position, float(_worst) / HZ])

	# (b) The cart on the hook. The pair cannot be pushed back far, so it starts facing the gate.
	await _visit(Vector3(2.0, 0.0, 16.0), PI, true)
	_reset_ride()
	await _there_and_back("with the cart")

	await _walls()
	_keys_up()
	DirAccess.remove_absolute("user://save.json")
	if _bad == 0:
		print("PLOTS ROAD OK")
	quit(0 if _bad == 0 else 1)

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
		var from := p - out * 4.0
		await _visit(Vector3(from.x, 0.0, from.y), atan2(-out.x, -out.y))
		_reset_ride()
		_check(_inside(_player.global_position) > 0.0, "the ride at (%.1f, %.1f) starts beyond the wall" % [p.x, p.y])
		Input.action_press("move_forward")
		Input.action_press("sprint")
		for i in 4 * HZ:
			await _tick()
		_keys_up()
		_check(_near > 0.0 and _near < 1.0, "riding at (%.1f, %.1f): nearest %.2f m to the wall line at %s" % [p.x, p.y, _near, _where])
		nearest.append("(%.0f, %.0f) %.2f" % [p.x, p.y, _near])
	print("PLOTS ROAD: wall: %d pushes on foot, none through; ridden at it, nearest the line (m): %s" % [tried, ", ".join(nearest)])
