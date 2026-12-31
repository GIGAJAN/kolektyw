# Headless test of riding the folding bike (#1178, scripts/ride_bike.gd), on its own flat floor with one wall:
# speeds, the circle and the lean at cruise, the tight circle at walking pace, braking, the wall, getting off and on, the head and where its gaze rests;
# and how it meets things (#1183, scripts/bike_ground.gd): squarely and at a glance, while leaning, low things and a kerb;
# ramps it rides and one too steep, and a slanted thing it must not come to rest on (#1185).
#   godot --headless --path godot -s res://test/bike_ride_test.gd --fixed-fps 60
# Prints the measured numbers and "BIKE RIDE OK" (exit 0) or "BIKE RIDE FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const RideBike := preload("res://scripts/ride_bike.gd")
const GameData := preload("res://scripts/game_data.gd")
const InteractableScript := preload("res://scripts/interactable.gd")

const WALL_Z := -30.0   # the wall's face
const FAR_Z := -2.5     # the far edge of the lying thing of check 19

var _world: Node3D
var _player: CharacterBody3D
var _head: Node3D
var _bike: Node3D
var _cfg: Dictionary
var _failed := false

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	_run.call_deferred()

func _fail(why: String) -> void:
	_failed = true
	print("BIKE RIDE FAIL: ", why)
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

func _box(at: Vector3, size: Vector3, yaw := 0.0, tip := 0.0) -> void:
	var b := StaticBody3D.new()
	b.rotation.y = yaw
	b.rotation.x = tip   # about x: a ramp for a bike riding along z
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	_world.add_child(b)

# A fresh world: floor, the bike at the origin pointing to -z, the player beside it; `wall`: one across the way, 30 m ahead.
func _make(mounted := true, wall := false) -> void:
	_keys_up()
	if is_instance_valid(_world):
		root.remove_child(_world)
		_world.free()
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	_box(Vector3(0, -0.5, 0), Vector3(400, 1, 400))
	if wall:
		_box(Vector3(0, 1.5, WALL_Z - 0.5), Vector3(60, 3, 1))
	_player = PlayerScene.instantiate() as CharacterBody3D
	_player.position = Vector3(-1.6, 0.02, 0.6)
	_world.add_child(_player)
	_head = _player.get_node("Head") as Node3D
	_bike = RideBike.stand(_world, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO))
	_bike.set("cfg", (_cfg as Dictionary).duplicate(true))   # a check may change a number for itself
	await _ticks(20)
	if mounted and not _bike.call("mount", _player):
		_fail("could not get on")

# The view's pitch in degrees, drawn frame by drawn frame, across getting on and off with the mouse left alone.
func _gaze_rests() -> String:
	var down := float(_cfg["restPitchDeg"])
	for own: float in [0.0, 25.0, -85.0]:
		await _make(false)
		_head.rotation.x = deg_to_rad(own)
		await _ticks(2)
		var cam := _head.get_node("Camera3D") as Node3D
		var seen := func() -> float: return rad_to_deg(asin(-cam.global_basis.z.y))
		var was: float = seen.call()
		var jump := 0.0
		var steps := {}
		for step: String in ["on foot", "on", "off"]:
			if step == "on" and not _bike.call("mount", _player):
				return "could not get on"
			if step == "off":   # as the player does it
				_key(KEY_E, true)
			for i in 45:
				await process_frame
				var now: float = seen.call()
				if i == 0 and step == "on" and absf(now - was) > 0.6:
					return "the first frame in the saddle looks %.2f deg off the last one on foot" % (now - was)
				jump = maxf(jump, absf(now - was))
				was = now
			steps[step] = was
		_key(KEY_E, false)
		if _bike.get("rider") != null:
			return "E did not get me off"
		print("7b. own pitch %+.0f: on foot %+.2f, riding %+.2f (resting %.0f lower, never past 89), off again %+.2f; at most %.2f deg from one frame to the next" % [
				own, steps["on foot"], steps["on"], down, steps["off"], jump])
		if absf(float(steps["on"]) - maxf(own - down, -89.0)) > 0.05 or absf(float(steps["off"]) - own) > 0.05 or absf(rad_to_deg(_head.rotation.x) - own) > 0.05:
			return "own pitch %.1f: riding the view looks at %.2f, off the bike at %.2f" % [own, steps["on"], steps["off"]]
		if jump > 1.5:
			return "the view jumps %.2f degrees in one frame getting on or off" % jump
	return ""

func _speed() -> float:
	return float(_bike.get("speed"))

func _ground() -> RefCounted:
	return _bike.get("ground") as RefCounted

# A long wall whose face goes through `at` and lies `off_deg` off the way the bike rides (-z): 90 = square across it,
# 30 = a glancing one that turns the bike to the left.
func _slanted_wall(at: Vector3, off_deg: float) -> Vector3:
	var a := deg_to_rad(off_deg)
	var along := Vector3(-sin(a), 0.0, -cos(a))        # the wall's line, the way the bike will run along it
	var into := Vector3(cos(a), 0.0, -sin(a))          # into the wall
	_box(at + into * 0.5 + along * 10.0 + Vector3.UP * 1.5, Vector3(40, 3, 1), atan2(-along.z, along.x))
	return along

# Rides on with the keys as they are for `ticks`; what the body and the eyes did, tick by tick.
func _watch(ticks: int) -> Dictionary:
	var out := {"dy": 0.0, "top": -9.0, "air": 0, "air_run": 0, "air_now": 0, "side": 0.0, "side_after_hit": 0.0, "lean_step": 0.0, "eye_step": 0.0, "view_dy": 0.0, "fastest": 0.0, "slowest": 99.0, "hit_at": -1}
	var cam := _head.get_node("Camera3D") as Node3D
	var body := _player.global_position
	var eye := cam.global_position
	var lean := float(_bike.get("lean"))
	for i in ticks:
		await physics_frame
		var p := _player.global_position
		var e := cam.global_position
		out["dy"] = maxf(out["dy"], absf(p.y - body.y))
		out["top"] = maxf(out["top"], p.y)
		out["air"] += int(not _player.is_on_floor())
		out["air_now"] = 0 if _player.is_on_floor() else int(out["air_now"]) + 1
		out["air_run"] = maxi(out["air_run"], out["air_now"])
		var side := absf(Vector3(p.x - body.x, 0.0, p.z - body.z).dot(_player.global_basis.x)) * 60.0
		out["side"] = maxf(out["side"], side)
		if int(out["hit_at"]) >= 0 and i > int(out["hit_at"]):
			out["side_after_hit"] = maxf(out["side_after_hit"], side)
		if int(out["hit_at"]) < 0 and int(_ground().get("wall_ticks")) > 0:
			out["hit_at"] = i
		out["lean_step"] = maxf(out["lean_step"], rad_to_deg(absf(float(_bike.get("lean")) - lean)))
		out["eye_step"] = maxf(out["eye_step"], ((e - eye) - (p - body)).length())
		out["view_dy"] = maxf(out["view_dy"], absf(e.y - eye.y))
		out["fastest"] = maxf(out["fastest"], _speed())
		out["slowest"] = minf(out["slowest"], _speed())
		body = p
		eye = e
		lean = float(_bike.get("lean"))
	return out

# Metres a second over the ground, measured over `n` ticks.
func _real_speed(n := 30) -> float:
	var from := _player.global_position
	await _ticks(n)
	return from.distance_to(_player.global_position) * 60.0 / n

# One full turn with the keys as they are. The body is over the rear axle, the point the circle is counted for.
func _circle() -> Dictionary:
	var pts: Array[Vector2] = []
	var turned := 0.0
	var last := _player.rotation.y
	var pull := 0.0
	while absf(turned) < TAU and pts.size() < 6000:
		await physics_frame
		turned += angle_difference(last, _player.rotation.y)
		last = _player.rotation.y
		pts.append(Vector2(_player.global_position.x, _player.global_position.z))
		pull = maxf(pull, absf(_speed() * float(_bike.get("yaw_rate"))))
	var mid := Vector2.ZERO
	for p in pts:
		mid += p / pts.size()
	var radius := 0.0
	for p in pts:
		radius += p.distance_to(mid) / pts.size()
	return {"radius": radius, "pull": pull, "seconds": pts.size() / 60.0, "whole": absf(turned) >= TAU}

# A thing lying across the way, its top `high` over the floor, `deep` along the ride, its far edge at `far`.
func _lying(high: float, far: float, deep := 0.5) -> void:
	_box(Vector3(0, high * 0.5, far + deep * 0.5), Vector3(6, high, deep))

# Stops the rider's body `past` metres beyond the far edge of a thing `high`: ridden there over it at 1 m/s (braking or
# coasting to a stand), or set down there by hand, lowered until it touches. Returns where it really stands.
func _stop_past(high: float, past: float, how: String) -> float:
	await _make()
	_lying(high, FAR_Z)
	await _ticks(2)
	if how == "hand":
		_player.global_position = Vector3(0, high + 0.05, FAR_Z - past)
		var down := KinematicCollision3D.new()
		if _player.test_move(_player.global_transform, Vector3.DOWN * (high + 0.1), down):
			_player.global_position += down.get_travel()
	else:
		var cfg: Dictionary = _bike.get("cfg")
		cfg["cruiseSpeed"] = 1.0
		cfg["coastDecel"] = 1.5
		var slowing := float(cfg["brakeDecel"] if how == "brake" else cfg["coastDecel"])
		var aim := 0.03 + (past - 0.03) * 0.33   # (off the thing the bike drops further on than it was braked for)
		_key(KEY_W, true)
		for i in 600:
			await physics_frame
			if _player.global_position.z <= FAR_Z - aim + _speed() * _speed() / (2.0 * slowing):
				break
		_key(KEY_W, false)
		_key(KEY_S, how == "brake")
		for i in 180:
			await physics_frame
			if _speed() <= 0.0:
				break
		_key(KEY_S, false)
		cfg.merge(_cfg, true)   # the real speeds again for what follows
	await _ticks(30)
	return FAR_Z - _player.global_position.z

# The rider's body `before` metres short of a thing's near edge, at rest, the front wheel over or past it. So close
# that the body would be in the thing, it is lowered onto its edge (and rolls back off it by itself).
func _rest_before(high: float, deep: float, before: float) -> void:
	await _make()
	_player.global_position = Vector3(0, high + 0.05, FAR_Z + deep + before)
	_lying(high, FAR_Z, deep)
	await _ticks(1)
	var down := KinematicCollision3D.new()
	if _player.test_move(_player.global_transform, Vector3.DOWN * (high + 0.05), down):
		_player.global_position += down.get_travel()
	else:
		_player.global_position.y = 0.001
	await _ticks(30)

# Rides at `v` (held by W) at a lying thing whose near edge is `ahead` metres from the body. Did the body get past it?
func _ride_at(high: float, deep: float, v: float, ahead: float) -> bool:
	await _make()
	var cfg: Dictionary = _bike.get("cfg")
	cfg["cruiseSpeed"] = v
	cfg["coastDecel"] = 0.0
	var far := _player.global_position.z - ahead - deep
	_lying(high, far, deep)
	_bike.set("speed", v)
	_key(KEY_W, true)
	for i in int((ahead + deep + 1.0) / v * 60.0) + 60:
		await physics_frame
		if _player.global_position.z < far:
			break
	_key(KEY_W, false)
	return _player.global_position.z < far

# Rides at `v` at a lying thing `high` too tall for the bike, W held on for 3 s after it should have stopped there.
# What the body and the front tyre did.
func _ride_into(high: float, deep: float, v: float, ahead: float, key := KEY_W) -> Dictionary:
	await _make()
	var cfg: Dictionary = _bike.get("cfg")
	var back := key == KEY_S
	cfg["cruiseSpeed"] = v
	cfg["coastDecel"] = 0.0
	if back:
		cfg["reverseSpeed"] = v
	var near := _player.global_position.z + (ahead if back else -ahead)
	_lying(high, near if back else near - deep, deep)
	await _ticks(1)
	_bike.set("speed", -v if back else v)
	_key(key, true)
	var top := 0.0
	for i in int(ahead / v * 60.0) + 180:
		await physics_frame
		top = maxf(top, _player.global_position.y)
	var tyre := (_bike.get("look") as Node3D).to_global(Vector3(0.755, 0.255, 0)).z - near
	var out := {"top": top, "speed": _speed(), "tyre": tyre, "body": _player.global_position.z - near}
	_keys_up()
	return out

# Holds the keys for 2 s; how far the body went forward (the way of -z) in them.
func _go(keys: Array) -> float:
	var from := _player.global_position.z
	for k: Key in keys:
		_key(k, true)
	await _ticks(120)
	_keys_up()
	return from - _player.global_position.z

# 22. A thing's height is judged against the ground under the FRONT wheel: a low thing (8 or 12 cm, 0.5 m long) just
# behind a high one (14 to 20 cm) must not let the bike over the high one (the drum hung on the body rose with it).
# `rest`: "" = ridden at `v`; else at rest on the low thing ("wheel" = the front wheel on it, "body" = the rider's end).
const LOW_DEEP := 0.5

func _after_low(low: float, high: float, gap: float, v: float, rest := "") -> Dictionary:
	await _make()
	var cfg: Dictionary = _bike.get("cfg")
	var low_far := -3.0
	var near := low_far - gap
	_lying(low, low_far, LOW_DEEP)
	_lying(high, near - 0.5)
	if rest.is_empty():
		await _ticks(1)
		cfg["cruiseSpeed"] = v
		cfg["coastDecel"] = 0.0
		_bike.set("speed", v)
	else:
		# The front tyre reaches 1.455 m ahead of the body, its axle 1.2 m.
		var z := low_far + LOW_DEEP * 0.5 + 1.2 if rest == "wheel" else maxf(near + 1.455 + 0.03, low_far + 0.25)
		_player.global_position = Vector3(0, low + 0.06, z)
		var down := KinematicCollision3D.new()
		if _player.test_move(_player.global_transform, Vector3.DOWN * (low + 0.08), down):
			_player.global_position += down.get_travel()
		await _ticks(30)
	var top := 0.0
	var nearest := 99.0
	_key(KEY_W, true)
	var ticks := int(4.5 / maxf(v, 1.0) * 60.0) + 120
	var held := 0.0   # where the body was a second before the end
	for i in ticks:
		await physics_frame
		top = maxf(top, _player.global_position.y)
		nearest = minf(nearest, _player.global_position.z - near)
		if i == ticks - 60:
			held = _player.global_position.z
	var tyre := (_bike.get("look") as Node3D).to_global(Vector3(0.755, 0.255, 0)).z - near
	# (Standing with W held, the speed is what the feet have just added again: a few cm/s that move nothing.)
	var out := {"top": top, "speed": _speed(), "moved": absf(_player.global_position.z - held), "tyre": tyre, "body": nearest}
	_keys_up()
	return out

# Two low things, both ridden over.
func _two_low(high: float, gap: float, v: float) -> Dictionary:
	await _make()
	var cfg: Dictionary = _bike.get("cfg")
	var far := -3.0
	_lying(high, far, LOW_DEEP)
	_lying(high, far - gap - LOW_DEEP, LOW_DEEP)
	await _ticks(1)
	cfg["cruiseSpeed"] = v
	cfg["coastDecel"] = 0.0
	_bike.set("speed", v)
	_key(KEY_W, true)
	var top := 0.0
	var end := far - gap - LOW_DEEP - 0.2
	for i in int(9.0 / v * 60.0) + 120:
		await physics_frame
		top = maxf(top, _player.global_position.y)
		if _player.global_position.z < end:
			break
	_keys_up()
	return {"top": top, "past": _player.global_position.z < end}

func _check_after_low() -> void:
	var wrong: Array[String] = []
	var tried := 0
	for low: float in [0.08, 0.12]:
		for high: float in [0.14, 0.16, 0.20]:
			for gap: float in [0.3, 0.5, 0.8, 1.0, 1.5]:
				var ways := [[1.0, ""], [3.8, ""], [5.5, ""], [0.0, "wheel"]]
				if gap >= 0.8:
					ways.append([0.0, "body"])   # nearer, the front wheel would stand inside the high one
				for way: Array in ways:
					var r := await _after_low(low, high, gap, way[0], way[1])
					tried += 1
					if float(r["speed"]) > 0.11 or float(r["moved"]) > 0.005 or float(r["top"]) > low + 0.02 or float(r["body"]) < 0.0 or absf(float(r["tyre"])) > 0.05:
						wrong.append("%.0f then %.0f cm, gap %.1f, %s: speed %.2f, moved %.3f in the last second, rose %.3f, tyre %.2f, body %.2f" % [low * 100.0, high * 100.0, gap,
								("%.1f m/s" % way[0]) if (way[1] as String).is_empty() else "rest, " + str(way[1]) + " on the low one", r["speed"], r["moved"], r["top"], r["tyre"], r["body"]])
	var over := 0
	var pairs := 0
	for gap: float in [0.3, 0.5, 0.8, 1.0, 1.5]:
		for v: float in [1.0, 3.8]:
			var r := await _two_low(0.12, gap, v)
			pairs += 1
			over += int(bool(r["past"]) and float(r["top"]) <= 0.14)
	print("22. a high thing behind a low one: stopped at it %d of %d; two 12 cm things ridden over %d of %d" % [tried - wrong.size(), tried, over, pairs])
	if wrong.size() > 0 or over < pairs:
		return _fail("22. %d of %d wrong: %s" % [wrong.size(), tried, "; ".join(wrong.slice(0, 8))])
	print("22. OK: behind an 8 or 12 cm thing, a 14, 16 or 20 cm one still stops the front wheel; two 12 cm things are both ridden over")

# 23. Ridden over two palings, braked just past: S backs away from every place (the nose dipped on a paling's rounded
# edge and the drum caught the other one). And the same after a low thing in front of a wall.
func _back_out(high: float, gap: float, past: float) -> float:
	await _make()
	var cfg: Dictionary = _bike.get("cfg")
	var deep := 0.3
	var far := -3.0 - deep
	_lying(high, far, deep)
	_lying(high, far - gap - deep, deep)
	cfg["cruiseSpeed"] = 1.0
	cfg["coastDecel"] = 1.5
	var aim := 0.03 + (past - 0.03) * 0.33
	_key(KEY_W, true)
	for i in 900:
		await physics_frame
		if _player.global_position.z <= far - aim + _speed() * _speed() / (2.0 * float(cfg["brakeDecel"])):
			break
	_key(KEY_W, false)
	_key(KEY_S, true)
	for i in 180:
		await physics_frame
		if _speed() <= 0.0:
			break
	_key(KEY_S, false)
	cfg.merge(_cfg, true)
	await _ticks(30)
	var from := _player.global_position.z
	_key(KEY_S, true)
	await _ticks(180)
	_keys_up()
	return _player.global_position.z - from

func _check_between_palings() -> void:
	var stuck: Array[String] = []
	var tried := 0
	for high: float in [0.12, 0.13]:
		for gap: float in [0.5, 0.8, 1.2]:
			for past: float in [0.03, 0.06, 0.09, 0.12, 0.16, 0.2, 0.25, 0.32, 0.4, 0.5]:
				var back := await _back_out(high, gap, past)
				tried += 1
				if back < 0.5:
					stuck.append("%.0f cm, gap %.1f, %.2f past: %.2f m" % [high * 100.0, gap, past, back])
	# (The auditor's find: a 13 cm thing 1.45 m before a wall, met at 0.5 m/s.)
	var walls := 0
	for gap: float in [1.35, 1.45, 1.6]:
		for v: float in [0.5, 2.0]:
			await _make()
			var cfg: Dictionary = _bike.get("cfg")
			_lying(0.13, -4.5, 0.5)
			_box(Vector3(0, 1.0, -4.5 - gap - 0.5), Vector3(12, 2, 1))
			cfg["cruiseSpeed"] = v
			cfg["coastDecel"] = 0.0
			_bike.set("speed", v)
			_key(KEY_W, true)
			await _ticks(int((6.0 / v + 2.0) * 60))
			_keys_up()
			cfg.merge(_cfg, true)
			await _ticks(30)
			var from := _player.global_position.z
			_key(KEY_S, true)
			await _ticks(240)
			_keys_up()
			walls += 1
			if _player.global_position.z - from < 1.0:
				stuck.append("wall %.2f behind a 13 cm thing, %.1f m/s: %.2f m" % [gap, v, _player.global_position.z - from])
	print("23. between two palings and before a wall: S backs away %d of %d" % [tried + walls - stuck.size(), tried + walls])
	if stuck.size() > 0:
		return _fail("23. S held, stuck %d times: %s" % [stuck.size(), "; ".join(stuck.slice(0, 8))])
	print("23. OK: stopped past two 12 or 13 cm palings, or at a wall behind one, S backs away from every place")

func _run() -> void:
	root.get_node("Places").autostart = false
	root.get_node("GameState").reset_state()
	_cfg = GameData.load_data("bike")["BIKE"]
	var cruise := float(_cfg["cruiseSpeed"])
	var sprint := float(_cfg["sprintSpeed"])
	var pull_max := float(_cfg["maxLateralAccel"])
	var share := float(_cfg["cameraLeanShare"])

	# 0 + 1. E on the bike sits you on it; W for 8 s = cruise; with Shift = the hard speed.
	await _make(false)
	var seat := _bike.get("seat") as InteractableScript
	var to := (_bike.global_position + Vector3.UP * 0.6) - (_player.global_position + Vector3.UP * 1.7)
	_player.rotation.y = atan2(-to.x, -to.z)
	_head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await _ticks(20)
	if _player.get("aimed") != seat or seat.prompt_text != "Wsiądź na rower":
		return _fail("the bike is not under the crosshair as '[E] Wsiądź na rower' (%s)" % [_player.get("aimed")])
	_key(KEY_E, true)
	await _ticks(5)
	_key(KEY_E, false)
	await _ticks(5)
	if _player.get("bike") != _bike or _player.hands_free or (_world.get_node("Vehicle").get_child(0) as CollisionShape3D).disabled == false:
		return _fail("E did not sit me on the bike")
	if _player.global_position.distance_to(Vector3(0, 0, float(_cfg["seatBackM"]))) > 0.05 or absf(wrapf(_player.rotation.y, -PI, PI)) > 0.01:
		return _fail("in the saddle at %s, turned %.1f deg" % [_player.global_position, rad_to_deg(_player.rotation.y)])
	_key(KEY_W, true)
	await _ticks(8 * 60 - 30)
	var v1 := await _real_speed()
	if absf(v1 - cruise) > cruise * 0.05 or absf(_speed() - v1) > 0.05:
		return _fail("1. after 8 s of W: %.2f m/s over the ground (the bike says %.2f), cruise is %.2f" % [v1, _speed(), cruise])
	_key(KEY_SHIFT, true)
	await _ticks(3 * 60 - 30)
	var v2 := await _real_speed()
	var breath := float(_player.get("_stamina"))
	if absf(v2 - sprint) > sprint * 0.05 or breath > 0.6:
		return _fail("1. after 3 s of W + Shift: %.2f m/s, hard is %.2f; breath left %.2f" % [v2, sprint, breath])
	var winded_at := -1.0   # seconds of hard pedalling until the breath is gone
	var slowest := sprint
	for i in 6 * 60:
		await physics_frame
		if winded_at < 0.0 and _player.get("_winded"):
			winded_at = 3.0 + i / 60.0
		if winded_at >= 0.0:
			slowest = minf(slowest, _speed())
	if winded_at < 0.0 or slowest > sprint - 0.1:
		return _fail("1. the breath never runs out, or it does not slow the bike: winded after %.1f s, slowest %.2f m/s" % [winded_at, slowest])
	print("1. OK: W 8 s -> %.2f m/s (cruise %.2f); + Shift 3 s -> %.2f m/s (hard %.2f), breath left %.2f; out of breath after %.1f s, the bike eases to %.2f m/s until it is back" % [v1, cruise, v2, sprint, breath, winded_at, slowest])

	# 2. Cruise, full left: the circle, the lean, the view's share of it.
	await _make()
	_key(KEY_W, true)
	await _ticks(6 * 60)
	_key(KEY_A, true)
	await _ticks(3 * 60)
	var yaw_before := _player.rotation.y
	var ring: Dictionary = await _circle()
	var want_r := _speed() * _speed() / pull_max
	var lean := rad_to_deg(float(_bike.get("lean")))
	var model_lean := rad_to_deg((_player.get_node("BikePivot") as Node3D).rotation.z)
	var want_lean := rad_to_deg(atan(pull_max / 9.81))
	var roll := rad_to_deg(_head.rotation.z)
	if not ring["whole"] or absf(float(ring["radius"]) - want_r) > want_r * 0.1 or _player.rotation.y < yaw_before:
		return _fail("2. circle at %.2f m/s: radius %.2f m, should be %.2f m" % [_speed(), ring["radius"], want_r])
	if absf(lean - want_lean) > 1.0 or absf(model_lean - lean) > 0.5 or absf(roll - lean * share) > 0.5 or float(ring["pull"]) > pull_max * 1.01:
		return _fail("2. lean %.2f deg (model %.2f), should be %.2f; view roll %.2f, should be %.2f; pull %.2f m/s2" % [lean, model_lean, want_lean, roll, lean * share, ring["pull"]])
	var wheels := (_player.get_node("BikePivot") as Node3D).global_position.y - _player.global_position.y
	print("2. OK: circle at %.2f m/s: radius %.2f m (v2/a = %.2f), %.1f s a turn; lean %.2f deg (should be %.2f), view roll %.2f deg (%.0f%% = %.2f); pull %.2f m/s2; wheels %.3f m off the ground line" % [
			_speed(), ring["radius"], want_r, ring["seconds"], lean, want_lean, roll, share * 100.0, lean * share, ring["pull"], wheels])
	_key(KEY_A, false)
	_key(KEY_D, true)
	await _ticks(4 * 60)
	if float(_bike.get("lean")) > -deg_to_rad(want_lean - 1.0) or float(_bike.get("yaw_rate")) >= 0.0:
		return _fail("2. D does not lean and turn right: lean %.2f deg" % rad_to_deg(float(_bike.get("lean"))))

	# 3. Walking pace, full bar: a tight circle.
	await _make()
	(_bike.get("cfg") as Dictionary)["cruiseSpeed"] = 1.5
	_key(KEY_W, true)
	_key(KEY_A, true)
	await _ticks(4 * 60)
	ring = await _circle()
	var tight := float(_cfg["wheelbase"]) / tan(deg_to_rad(float(_cfg["maxSteerDeg"])))
	if not ring["whole"] or float(ring["radius"]) > 2.0 or absf(float(ring["radius"]) - tight) > 0.15:
		return _fail("3. circle at %.2f m/s: radius %.2f m (the bar's limit gives %.2f, at most 2.0)" % [_speed(), ring["radius"], tight])
	print("3. OK: circle at %.2f m/s: radius %.2f m (wheelbase / tan(bar limit) = %.2f, at most 2.0)" % [_speed(), ring["radius"], tight])

	# 4. Brake from cruise; S held on does not roll back, S again does.
	await _make()
	_key(KEY_W, true)
	await _ticks(6 * 60)
	var v0 := _speed()
	var from := _player.global_position
	_key(KEY_W, false)
	_key(KEY_S, true)
	var ticks := 0
	while _speed() > 0.0 and ticks < 600:
		await physics_frame
		ticks += 1
	await _ticks(30)
	var stop := from.distance_to(_player.global_position)
	var want_stop := v0 * v0 / (2.0 * float(_cfg["brakeDecel"]))
	if absf(stop - want_stop) > want_stop * 0.1 or _speed() != 0.0:
		return _fail("4. braking from %.2f m/s took %.2f m, should be %.2f m; speed after %.2f" % [v0, stop, want_stop, _speed()])
	_key(KEY_S, false)
	await _ticks(3)
	_key(KEY_S, true)
	await _ticks(90)
	var back := await _real_speed()
	if absf(back - float(_cfg["reverseSpeed"])) > 0.05 or _speed() > 0.0 or _player.global_position.z < from.z - stop:
		return _fail("4. S from a stop: %.2f m/s (bike %.2f), should roll back at %.2f" % [back, _speed(), _cfg["reverseSpeed"]])
	print("4. OK: braking from %.2f m/s: %.2f m in %.2f s (v2 / 2a = %.2f m); S held stays put, S again rolls back at %.2f m/s" % [v0, stop, ticks / 60.0, want_stop, back])

	# 4b. At rest with a trace of speed left (a glance leaves 0.0001 m/s behind): S is not "braking" then, it backs up at
	# once. (It used to count as braking, and after braking S only backs up when let go and pressed again: S did nothing.)
	await _make()
	await _ticks(10)
	_bike.set("speed", 0.0001)
	var rest_at := _player.global_position
	_key(KEY_S, true)
	await _ticks(2)
	var at_once := _speed()
	await _ticks(58)
	var back_b := await _real_speed()
	var rolled_b := _player.global_position.z - rest_at.z
	_key(KEY_S, false)
	if at_once >= 0.0 or absf(back_b - float(_cfg["reverseSpeed"])) > 0.05 or rolled_b < 0.3:
		return _fail("4b. S held at rest with 0.0001 m/s left: bike speed %.4f after 2 ticks, %.2f m/s after 1 s (should roll back at %.2f), rolled back %.2f m" % [at_once, back_b, _cfg["reverseSpeed"], rolled_b])
	print("4b. OK: at rest with 0.0001 m/s left, S held: backing after 2 ticks (%.3f m/s), %.2f m/s after 1 s, %.2f m rolled back" % [at_once, back_b, rolled_b])

	# 5. Into the wall at cruise.
	await _make(true, true)
	_key(KEY_W, true)
	var radius := float(GameData.load_data("player")["PLAYER"]["radius"])
	var nearest := 1e9
	var fastest := 0.0
	for i in 9 * 60:
		await physics_frame
		nearest = minf(nearest, _player.global_position.z - radius - WALL_Z)
		fastest = maxf(fastest, _speed())
	var jitter := 0.0
	for i in 60:
		var was := _player.global_position
		await physics_frame
		jitter = maxf(jitter, was.distance_to(_player.global_position))
	var tyre := (_bike.get("look") as Node3D).to_global(Vector3(0.755, 0.255, 0)).z - WALL_Z
	if fastest < cruise * 0.95 or nearest < 0.0 or _speed() != 0.0 or jitter > 0.01 or tyre < -0.03 or tyre > 0.1:
		return _fail("5. wall: top speed %.2f, the body came within %.3f m of the wall, speed after %.3f, moves %.4f m a tick, front tyre %.3f m from the wall" % [fastest, nearest, _speed(), jitter, tyre])
	print("5. OK: into the wall at %.2f m/s: speed after %.2f, body never nearer than %.3f m, moves %.5f m a tick with W held, front tyre %.3f m from the wall" % [fastest, _speed(), nearest, jitter, tyre])
	# Nose to the wall: off sideways, on again, back out with S.
	_key(KEY_W, false)
	if not _bike.call("dismount") or not _bike.call("mount", _player):
		return _fail("5. cannot get off and on at the wall")
	_key(KEY_S, true)
	await _ticks(120)
	if _player.global_position.z - radius - WALL_Z < nearest + 0.5:
		return _fail("5. S does not back the bike away from the wall")

	# 6. E: nothing when fast; slow, you stand beside a solid bike; on again.
	await _make()
	_key(KEY_W, true)
	await _ticks(6 * 60)
	_key(KEY_E, true)
	await _ticks(5)
	_key(KEY_E, false)
	if _player.get("bike") != _bike or _speed() < cruise * 0.9:
		return _fail("6. E at %.2f m/s got me off" % _speed())
	_key(KEY_W, false)
	_key(KEY_S, true)
	while _speed() > float(_cfg["dismountMaxSpeed"]) - 0.5:
		await physics_frame
	_key(KEY_S, false)
	var off_speed := _speed()
	_player.call("look", Vector2(-300, 0))   # looking right while getting off
	var facing := _player.rotation.y + float(_bike.get("head_yaw"))
	var mid := _player.global_position - _player.global_basis.z * float(_cfg["seatBackM"])
	_key(KEY_E, true)
	await _ticks(2)
	_key(KEY_E, false)
	await _ticks(30)
	var solid := _world.get_node("Vehicle") as StaticBody3D
	var look := _world.get_node_or_null("VehicleLook") as Node3D
	if _player.get("bike") != null or not _player.hands_free or look == null or _player.has_node("BikePivot") or _player.has_node("BikeFrontWheel"):
		return _fail("6. E at %.2f m/s did not get me off" % off_speed)
	var moved := Vector2(look.global_position.x - mid.x, look.global_position.z - mid.z).length()
	var side := (_player.global_position - look.global_position).dot(look.global_basis.z)
	var inside := _player.test_move(_player.global_transform.translated(Vector3.UP * 0.05), Vector3.ZERO, null, 0.001, true)
	var tilt := rad_to_deg(look.global_basis.y.angle_to(Vector3.UP))
	var hit := _player.test_move(_player.global_transform.translated(Vector3.UP * 0.05), look.global_basis.z * -side)
	if moved > 0.3 or absf(absf(side) - float(_cfg["dismountSideM"])) > 0.05 or inside or tilt > 0.5 or not hit or (solid.get_child(0) as CollisionShape3D).disabled:
		return _fail("6. off: bike %.2f m from where it stopped, I am %.2f m to its side, inside something: %s, bike tilted %.1f deg, solid: %s" % [moved, side, inside, tilt, hit])
	if absf(angle_difference(_player.rotation.y, facing)) > 0.01 or absf(_head.rotation.y) > 0.001 or absf(_player.global_position.y) > 0.05:
		return _fail("6. off: facing %.1f deg, should be %.1f" % [rad_to_deg(_player.rotation.y), rad_to_deg(facing)])
	_key(KEY_W, true)   # walking again
	await _ticks(60)
	_key(KEY_W, false)
	if _player.velocity.length() < 2.0:
		return _fail("6. cannot walk after getting off")
	if not _bike.call("mount", _player):
		return _fail("6. cannot get on again")
	_key(KEY_W, true)
	await _ticks(120)
	if _speed() < 2.5:
		return _fail("6. on again but it does not go: %.2f m/s" % _speed())
	print("6. OK: E at %.2f m/s ignored; E at %.2f m/s: off, %.2f m to the side (left = minus), bike %.3f m from where it stopped, upright (%.1f deg), solid; on again -> %.2f m/s" % [cruise, off_speed, side, moved, tilt, _speed()])
	# A passage too narrow to step aside in: E is refused.
	await _make()
	_box(Vector3(-0.75, 1.0, 0), Vector3(0.3, 2, 6))
	_box(Vector3(0.75, 1.0, 0), Vector3(0.3, 2, 6))
	await _ticks(5)
	_key(KEY_E, false)
	await _ticks(2)
	_key(KEY_E, true)
	await _ticks(5)
	_key(KEY_E, false)
	if _player.get("bike") != _bike or String(_bike.get("last_note")) != String(_cfg["text"]["noRoom"]):
		return _fail("6. got off into a wall")
	# A guard's grip (player.on_hands_bound) takes you off all the same.
	_player.call("on_hands_bound")
	if _player.get("bike") != null or (_world.get_node("Vehicle").get_child(0) as CollisionShape3D).disabled:
		return _fail("6. grabbed by a guard, but still in the saddle")

	# 7. The mouse turns the head only, as far as the neck goes.
	await _make()
	var limit := float(_cfg["headYawLimitDeg"])
	_player.call("look", Vector2(-100000, 0))
	await _ticks(3)
	var left := rad_to_deg(float(_bike.get("head_yaw")))
	var cam := _player.get_node("Head/Camera3D") as Camera3D if _player.has_node("Head/Camera3D") else _player.get_viewport().get_camera_3d()
	var seen := rad_to_deg(Vector3.FORWARD.signed_angle_to(-cam.global_basis.z, Vector3.UP))
	_player.call("look", Vector2(200000, 0))
	await _ticks(3)
	var right := rad_to_deg(float(_bike.get("head_yaw")))
	_player.call("look", Vector2(0, 100000))
	var down := rad_to_deg(float(_bike.get("pitch")))
	if absf(left - limit) > 0.01 or absf(right + limit) > 0.01 or absf(seen - limit) > 0.5 or absf(_player.rotation.y) > 0.0001 or absf(down + 89.0) > 0.01:
		return _fail("7. head: left %.1f, right %.1f (limit %.0f), the camera looks %.1f deg left, the bike turned %.3f deg, down %.1f" % [left, right, limit, seen, rad_to_deg(_player.rotation.y), down])
	var other := InteractableScript.new()
	var may_other: bool = _player.call("may_use", other)
	other.free()
	if may_other or not _player.call("may_use", _bike.get("seat")):
		return _fail("7. hands on the bar, but other things can be used")
	print("7. OK: mouse far left -> head %.1f deg (camera %.1f), far right -> %.1f deg (limit %.0f); the bike turned %.3f deg; down stops at %.1f deg" % [left, seen, right, limit, rad_to_deg(_player.rotation.y), down])

	# 7b. In the saddle the gaze rests restPitchDeg lower (#1181): it sinks and rises without a jump, on E too, and leaves nothing.
	var why: String = await _gaze_rests()
	if why != "":
		return _fail("7b. " + why)

	# 8. Straight into a wall from many distances (the dip into the floor came and went with the last tick's length).
	var dip := 0.0
	for k in 14:
		await _make()
		_box(Vector3(0, 1.5, (-30.0 if k == 0 else -3.0 - k * 0.041) - 0.5), Vector3(60, 3, 1))
		_key(KEY_W, true)
		var w: Dictionary = await _watch(480 if k == 0 else 200)
		dip = maxf(dip, float(w["dy"]))
		if _speed() != 0.0 or int(w["hit_at"]) < 0 or float(w["side"]) > 0.05:
			return _fail("8. wall %d: speed after %.2f, sideways %.3f m/s" % [k, _speed(), w["side"]])
	if dip > 0.005:
		return _fail("8. head-on: the body's height changed by %.4f m in one tick" % dip)
	print("8. OK: head-on at 5.5 m/s and at 13 slower hits: stopped every time, the body's height never changed by more than %.4f m in a tick" % dip)

	# 9. A wall 30 degrees off my way: the bike turns to run along it.
	await _make()
	var along_wall := _slanted_wall(Vector3(0, 0, -15.0), 30.0)
	_key(KEY_W, true)
	var g: Dictionary = await _watch(240)   # just short of it
	if int(g["hit_at"]) >= 0:
		return _fail("9. met the slanted wall too early")
	g = await _watch(60)
	if int(g["hit_at"]) < 0:
		return _fail("9. never met the slanted wall")
	var more: Dictionary = await _watch(int(g["hit_at"]) + 30)   # to 1.5 s after the first touch
	g["side_after_hit"] = maxf(float(g["side_after_hit"]), float(more["side"]))
	g["slowest"] = minf(float(g["slowest"]), float(more["slowest"]))
	var off_now := rad_to_deg((-_player.global_basis.z).angle_to(along_wall))
	if off_now > 5.0 or float(g["side_after_hit"]) > 0.05 or float(g["slowest"]) < 3.5 or float(g["dy"]) > 0.005:
		return _fail("9. glancing: %.1f deg off the wall 1.5 s later, sideways up to %.3f m/s, slowest %.2f m/s (at least 3.5), dy %.4f" % [off_now, g["side_after_hit"], g["slowest"], g["dy"]])
	print("9. OK: a wall 30 deg off my way at 5.5 m/s: the bike turned along it (%.1f deg off), never moved sideways faster than %.3f m/s, slowest %.2f m/s, %.2f m/s after" % [off_now, g["side_after_hit"], g["slowest"], _speed()])

	# 10. 60 degrees off: too square, it stops; nothing sideways.
	await _make()
	_slanted_wall(Vector3(0, 0, -15.0), 60.0)
	_key(KEY_W, true)
	g = await _watch(8 * 60)
	if _speed() != 0.0 or absf(_player.global_position.x) > 0.03 or float(g["side"]) > 0.05 or absf(_player.rotation.y) > 0.001:
		return _fail("10. 60 deg wall: speed %.2f, moved %.3f m sideways, turned %.2f deg" % [_speed(), _player.global_position.x, rad_to_deg(_player.rotation.y)])
	print("10. OK: a wall 60 deg off my way: stopped, moved %.4f m sideways in all, did not turn" % absf(_player.global_position.x))

	# 11. Into a wall while leaning in a full turn: the lean and the view ease out.
	await _make()
	_key(KEY_W, true)
	_key(KEY_A, true)
	await _ticks(9 * 60)
	var leaning := rad_to_deg(float(_bike.get("lean")))
	var front := -_player.global_basis.z
	_box(_player.global_position + front * 4.0 + Vector3.UP * 1.5, Vector3(12, 3, 1), _player.rotation.y)
	g = await _watch(40)
	_key(KEY_W, false)   # (W and the bar held on, the bike would turn on the spot and ride off along the wall: check 18)
	_key(KEY_A, false)
	var after_hit: Dictionary = await _watch(140)
	g["lean_step"] = maxf(float(g["lean_step"]), float(after_hit["lean_step"]))
	g["eye_step"] = maxf(float(g["eye_step"]), float(after_hit["eye_step"]))
	if int(g["hit_at"]) < 0 or leaning < 19.0 or float(g["lean_step"]) > 2.1 or float(g["eye_step"]) > 0.04 or absf(float(_bike.get("lean"))) > 0.01:
		return _fail("11. hit leaning %.1f deg: lean changed %.2f deg in a tick, the eyes moved %.3f m against the body, lean after %.1f" % [leaning, g["lean_step"], g["eye_step"], rad_to_deg(float(_bike.get("lean")))])
	print("11. OK: a wall met leaning %.1f deg: the lean went upright by at most %.2f deg a tick, the eyes by at most %.3f m a tick against the body" % [leaning, g["lean_step"], g["eye_step"]])

	# 12-14. Low things at 4 m/s: an 8 cm block and a 12 cm board are ridden over, a 20 cm kerb stops the bike.
	for thing: Array in [["12", "8 cm block", 0.08, 0.5], ["13", "12 cm board", 0.12, 0.03], ["14", "20 cm kerb", 0.20, 2.0]]:
		await _make()
		(_bike.get("cfg") as Dictionary)["cruiseSpeed"] = 4.0
		(_bike.get("cfg") as Dictionary)["coastDecel"] = 0.0   # so that what is lost is what the obstacle took
		var high := float(thing[2])
		_box(Vector3(0, high * 0.5, -14.0 - float(thing[3]) * 0.5), Vector3(6, high, float(thing[3])))
		_key(KEY_W, true)
		await _ticks(272)   # at 4 m/s, about 1.5 m before it
		_key(KEY_W, false)
		var came := _speed()
		g = await _watch(60)
		var past := _player.global_position.z < -14.0 - float(thing[3]) - 0.3
		if high > float(_cfg["rollOverM"]):
			var tyre_at := (_bike.get("look") as Node3D).to_global(Vector3(0.755, 0.255, 0)).z + 14.0
			if _speed() != 0.0 or past or float(g["top"]) > 0.005 or int(g["air"]) > 0 or absf(tyre_at) > 0.05:
				return _fail("%s. %s: speed %.2f, rose to %.3f m, %d ticks in the air, tyre %.3f m from it" % [thing[0], thing[1], _speed(), g["top"], g["air"], tyre_at])
			print("%s. OK: a %s at %.2f m/s: stopped with the front tyre %.3f m from it, never rose (%.4f m), never in the air" % [thing[0], thing[1], came, tyre_at, g["top"]])
			continue
		var keep := float(_cfg["rollOverKeep"])
		if not past or float(g["top"]) > high + 0.02 or float(g["top"]) < 0.01 or int(g["air"]) > 2 or absf(_speed() - came * keep) > 0.15 or float(g["fastest"]) > came + 0.001 \
				or int(_ground().get("bumps")) != 1 or absf(_player.global_position.y) > 0.005 or float(g["view_dy"]) > 0.03 or float(g["side"]) > 0.05:
			return _fail("%s. %s at %.2f m/s: past it: %s, rose to %.3f m, %d ticks in the air, speed after %.2f (should be %.2f), bumps %d, view moved %.3f m in a tick" % [
					thing[0], thing[1], came, past, g["top"], g["air"], _speed(), came * keep, _ground().get("bumps"), g["view_dy"]])
		print("%s. OK: a %s at %.2f m/s: ridden over, the body rose to %.3f m (up to %.3f m in a tick, the view %.3f m), %d ticks off the floor, %.2f m/s after (%.0f%% = %.2f)" % [
				thing[0], thing[1], came, g["top"], g["dy"], g["view_dy"], g["air"], _speed(), keep * 100.0, came * keep])

	# 15. Ramps (#1185): 6 m up, 2 m level, 6 m down, at cruise. 10 and 18 degrees are ridden; 30 is a wall.
	for steep: float in [10.0, 18.0, 30.0]:
		await _make()
		var a := deg_to_rad(steep)
		var foot := -12.0
		var top_z := foot - 6.0 * cos(a)
		var high := 6.0 * sin(a)
		_box(Vector3(0, 3.0 * sin(a), foot - 3.0 * cos(a)) - Vector3(0, cos(a), sin(a)) * 0.5, Vector3(6, 1, 6), 0.0, a)
		_box(Vector3(0, high - 0.5, top_z - 1.0), Vector3(6, 1, 2))
		_box(Vector3(0, 3.0 * sin(a), top_z - 2.0 - 3.0 * cos(a)) - Vector3(0, cos(a), -sin(a)) * 0.5, Vector3(6, 1, 6), 0.0, -a)
		_key(KEY_W, true)
		await _ticks(222)   # at cruise, a metre before the ramp
		g = await _watch(6 * 60)
		if steep > float(_cfg["maxSlopeDeg"]):
			var tyre_z := (_bike.get("look") as Node3D).to_global(Vector3(0.755, 0.255, 0)).z - foot
			# (the drum that feels for walls hangs 0.14 m up, so it meets a 30 degree ramp 0.24 m past its foot)
			if _speed() != 0.0 or float(g["top"]) > 0.02 or tyre_z < -0.3 or tyre_z > 0.5:
				return _fail("16. a %.0f deg ramp: speed %.2f, rose to %.3f m, front tyre %.2f m from its foot" % [steep, _speed(), g["top"], tyre_z])
			print("16. OK: a %.0f deg ramp is a wall: stopped with the front tyre %.2f m from its foot, rose %.3f m" % [steep, tyre_z, g["top"]])
			continue
		var beyond := _player.global_position.z < top_z - 2.0 - 6.0 * cos(a) - 1.0
		if not beyond or float(g["slowest"]) < cruise * 0.95 or int(g["air_run"]) > 2 or absf(float(g["top"]) - high) > 0.05 or absf(_player.global_position.y) > 0.02 \
				or int(_ground().get("wall_ticks")) > 0 or float(g["view_dy"]) > 0.04:
			return _fail("15. a %.0f deg ramp: over it: %s, slowest %.2f m/s, %d ticks in a row off the floor, top %.3f m (ramp %.3f), ends at y %.3f, walls %d, view %.3f m a tick" % [
					steep, beyond, g["slowest"], g["air_run"], g["top"], high, _player.global_position.y, _ground().get("wall_ticks"), g["view_dy"]])
		print("15. OK: a %.0f deg ramp up, across and down at %.2f m/s: never slower than %.2f, at most %d ticks in a row off the floor (%d in all), top %.3f m (ramp %.3f), the view moved at most %.3f m a tick" % [
				steep, cruise, g["slowest"], g["air_run"], g["air"], g["top"], high, g["view_dy"]])

	# 17. A leaning board, too steep to be a slope (35 degrees, 0.6 m long): met fast and met at a crawl, the bike ends on the ground.
	for crawl: bool in [false, true]:
		await _make()
		if crawl:
			(_bike.get("cfg") as Dictionary)["cruiseSpeed"] = 0.5
		var lean_a := deg_to_rad(35.0)
		var at_z := -3.0 if crawl else -14.0
		_box(Vector3(0, 0.3 * sin(lean_a), at_z - 0.3 * cos(lean_a)) - Vector3(0, cos(lean_a), sin(lean_a)) * 0.05, Vector3(6, 0.1, 0.6), 0.0, lean_a)
		_key(KEY_W, true)
		g = await _watch(9 * 60)
		_key(KEY_W, false)
		var rest: Dictionary = await _watch(90)
		if _player.global_position.y > 0.012 or not _player.is_on_floor() or float(g["top"]) > float(_cfg["rollOverM"]) + 0.03 or _player.global_position.z < at_z:
			return _fail("17. leaning board, %s: rests at y %.3f, on the floor: %s, rose to %.3f m, at z %.2f (board from %.1f)" % ["crawling" if crawl else "fast", _player.global_position.y, _player.is_on_floor(), g["top"], _player.global_position.z, at_z])
		print("17. OK: a leaning board met %s: the bike rests on the ground (y %.4f), never higher than %.3f m, %.2f m short of it" % ["at a crawl" if crawl else "at cruise", _player.global_position.y, maxf(float(g["top"]), float(rest["top"])), _player.global_position.z - at_z])

	# 18. A pocket (#1178 audit; like the two on the allotments, by the barrow and by the log): nose against a wall, a stump
	# a hand's width behind the rider, a wall close on the right. S only gets as far as the stump. Then W with the bar
	# turned away: the bike turns on the spot against the wall until it can ride off along it.
	await _make()
	_box(Vector3(0, 1.5, -8.0 - 0.5), Vector3(12, 3, 1))
	_box(Vector3(0.7, 1.0, -6.0), Vector3(0.2, 2.0, 4.0))
	_key(KEY_W, true)
	await _ticks(5 * 60)
	_key(KEY_W, false)
	var nose_at := _player.global_position
	_box(nose_at + Vector3(0, 0.2, radius + 0.25 + 0.15), Vector3(0.3, 0.4, 0.3))   # 0.25 m behind the rider's back
	await _ticks(5)
	var solid_things: Array = []
	for b in _world.get_children():
		if b is StaticBody3D and (b as Node3D).position.y > 0.0:
			solid_things.append(b)
	var feeler := PhysicsShapeQueryParameters3D.new()
	var slim := CapsuleShape3D.new()
	var capsule := _player.get_node("CollisionShape3D") as CollisionShape3D
	slim.radius = (capsule.shape as CapsuleShape3D).radius - 0.03
	slim.height = (capsule.shape as CapsuleShape3D).height - 0.06
	feeler.shape = slim
	feeler.exclude = [_player.get_rid()]
	var in_thing := 0
	var plan := [[KEY_S, KEY_S, 90], [KEY_W, KEY_A, 300]]
	var went_back := 0.0
	for step: Array in plan:
		_keys_up()
		_key(step[0], true)
		_key(step[1], true)
		for i in int(step[2]):
			await physics_frame
			feeler.transform = capsule.global_transform.translated(Vector3.UP * 0.05)
			for touched: Dictionary in _world.get_world_3d().direct_space_state.intersect_shape(feeler, 8):
				if solid_things.has(touched["collider"]):
					in_thing += 1
		if step[0] == KEY_S:
			went_back = nose_at.distance_to(_player.global_position)
	_keys_up()
	var got_away := Vector2(_player.global_position.x - nose_at.x, _player.global_position.z - nose_at.z).length()
	var turned_on_spot := int(_ground().get("pivots"))
	if absf(nose_at.z + 8.0 - 1.455) > 0.05 or went_back > 0.3 or went_back < 0.1 or got_away < 2.0 or in_thing > 0 or turned_on_spot == 0:
		return _fail("18. pocket: stopped at z %.2f, S backed %.2f m (the stump is 0.25 m behind), W + bar away for 5 s: %.2f m away (at least 2), %d ticks turning on the spot, the rider inside something on %d ticks" % [
				nose_at.z, went_back, got_away, turned_on_spot, in_thing])
	print("18. OK: a pocket (wall ahead, a stump 0.25 m behind, a wall on the right): S backs %.2f m and no further; W with the bar turned away: the bike turns on the spot for %d ticks and rides off, %.2f m away after 5 s, the rider never inside anything" % [went_back, turned_on_spot, got_away])

	# 19. Stopped just past a lying thing (the body 3-25 cm beyond its far edge, resting on it or on the floor): W goes on,
	# with A or D too, and S goes back. (It froze there: only S moved it.)
	var all_stuck := 0
	var short_of := 0
	for high: float in [0.05, 0.08, 0.12]:
		var ways := [[KEY_W]] + ([[KEY_W, KEY_A], [KEY_W, KEY_D]] if high == 0.08 else []) + [[KEY_S]]
		var stuck: Array[int] = []
		var at_min := 9.0
		var at_max := -9.0
		for keys: Array in ways:
			var n := 0
			for i in 30:
				var how: String = ["brake", "coast", "hand"][i % 3]
				var at := await _stop_past(high, 0.03 + 0.22 * i / 29.0, how)
				short_of += int(at < 0.0)
				at_min = minf(at_min, at)
				at_max = maxf(at_max, at)
				var went := await _go(keys)
				n += int(went > -0.3 if keys == [KEY_S] else went < 0.5)
			stuck.append(n)
			all_stuck += n
		print("19. a %.0f cm thing, stopped %.3f..%.3f m past it, 30 places each: stuck with %s" % [
				high * 100.0, at_min, at_max, "W %d, W+A %d, W+D %d, S %d" % stuck if stuck.size() == 4 else "W %d, S %d" % stuck])
	if all_stuck > 0 or short_of > 0:
		return _fail("19. stuck past a lying thing %d times; %d places never got past it" % [all_stuck, short_of])
	print("19. OK: stopped past a 5, 8 or 12 cm thing: W (and W with a turn) goes on and S goes back from every place")

	# 20. Starting close to a lying paling (12 and 13 cm, 0.5 m), the front wheel already over or past it: W takes the
	# bike over from every place, and so does an approach at any speed from 0.15 m/s up.
	var short := 0
	for high: float in [0.12, 0.13]:
		var stayed: Array[String] = []
		for i in 30:
			var before := 0.05 + 0.9 * i / 29.0
			await _rest_before(high, 0.5, before)
			_key(KEY_W, true)
			await _ticks(180)
			_key(KEY_W, false)
			if _player.global_position.z > FAR_Z:
				stayed.append("%.2f" % before)
		var slow: Array[String] = []
		# (A crawl too: there the bike hangs on the paling's edge for many ticks, and only that shows a lost start.)
		for v: float in [0.15, 0.3]:
			for i in 2:
				if not await _ride_at(high, 0.5, v, 1.6 + 0.137 * i):
					slow.append("%.2f m/s from %.2f" % [v, 1.6 + 0.137 * i])
		for v: float in [0.5, 1.0, 2.0, 3.0, 4.0, 5.5]:
			for i in 5:
				if not await _ride_at(high, 0.5, v, 2.0 + 0.137 * i):
					slow.append("%.1f m/s from %.2f" % [v, 2.0 + 0.137 * i])
		# And with the body's round foot on the far edge, the thing just left behind: there the start is lost if the
		# tyre is pressed down harder than the speed allows.
		var hung: Array[String] = []
		for i in 11:
			var past := 0.2 + 0.01 * i
			await _stop_past(high, past, "hand")
			if await _go([KEY_W]) < 0.5:
				hung.append("%.2f" % past)
		if not hung.is_empty():
			print("20. a %.0f cm paling: W did not go on from %s m past it" % [high * 100.0, ", ".join(hung)])
		short += stayed.size() + slow.size() + hung.size()
		print("20. a %.0f cm paling: from rest 0.05..0.95 m before it, did not get over: %d/30 [%s]; approaches at 0.15..5.5 m/s that stopped: %d/34 [%s]" % [
				high * 100.0, stayed.size(), ", ".join(stayed), slow.size(), ", ".join(slow)])
	if short > 0:
		return _fail("20. stopped by a 12 or 13 cm paling %d times" % short)
	print("20. OK: a 12 or 13 cm paling is ridden over from rest close to it and at 0.15 m/s and up")

	# 21. The limit: a thing of rollOverM (13 cm) is ridden over, one a centimetre higher stops the front wheel at it,
	# with no hop and no climbing onto it bit by bit, W held on. Backing up, the same goes for the rider's end.
	var limit_h := float(_cfg["rollOverM"])
	var wrong: Array[String] = []
	for deep: float in [0.03, 0.5]:
		for v: float in [1.0, 3.8, 5.5]:
			for i in 3:
				var ahead := 2.0 + 0.137 * i
				if not await _ride_at(limit_h, deep, v, ahead):
					wrong.append("%.0f cm (%.2f deep) at %.1f m/s from %.2f: did not get over" % [limit_h * 100.0, deep, v, ahead])
				var r := await _ride_into(limit_h + 0.01, deep, v, ahead)
				if float(r["speed"]) != 0.0 or float(r["top"]) > 0.02 or absf(float(r["tyre"])) > 0.05:
					wrong.append("%.0f cm (%.2f deep) at %.1f m/s from %.2f: speed %.2f, rose %.3f m, tyre %.3f m from it" % [(limit_h + 0.01) * 100.0, deep, v, ahead, r["speed"], r["top"], r["tyre"]])
	var backed: Array[float] = []
	for v: float in [0.3, 0.8]:
		for i in 3:
			var r := await _ride_into(limit_h + 0.01, 0.5, v, 0.8 + 0.137 * i, KEY_S)
			backed.append(float(r["body"]))
			if float(r["top"]) > 0.02:
				wrong.append("backing at %.1f m/s into %.0f cm: rose %.3f m" % [v, (limit_h + 0.01) * 100.0, r["top"]])
	if wrong.size() > 0:
		return _fail("21. the %.0f cm limit: %d wrong: %s" % [limit_h * 100.0, wrong.size(), "; ".join(wrong)])
	print("21. OK: %.0f cm is ridden over at 1, 3.8 and 5.5 m/s, %.0f cm stops the front wheel there (rose at most 2 cm), and the rider backing into it stays on the ground" % [limit_h * 100.0, (limit_h + 0.01) * 100.0])
	await _check_after_low()
	if not _failed:
		await _check_between_palings()
	_keys_up()
	if not _failed:
		print("BIKE RIDE OK")
		quit(0)
