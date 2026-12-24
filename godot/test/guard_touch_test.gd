# Headless test of the touch rule (#1085, scripts/npc/guard_brain.gd): a man within arm's reach of a guard is found out.
#   godot --headless --path godot -s res://test/guard_touch_test.gd
# The same small world as guard_brain_test.gd, stepped by hand. The fake player is a real body (the guard cannot walk
# through him) with visibility 0 unless said, so only touch can give him away. Cases: (1) still, behind him, inside the
# reach: caught after touchTime, the eye tick at 1 meanwhile, no state change before; (2) a brush-past shorter than
# touchTime: nothing; (3) following 1.2 m behind a walking guard for 10 s: nothing; (4) walking past 0.75 m to the side:
# nothing; (5) he walks into you, on patrol and on his way to a noise: found out, not stuck pushing; (6) a thin wall
# between, a floor above, cuffs on: nothing; (7) a friend's stand-in is found out the same way.
# Prints "GUARD TOUCH OK" (exit 0) or "GUARD TOUCH FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

class FakePlayer extends CharacterBody3D:
	var stealth_visibility := 0.0
	var stealth_noise := 0.0
	var stealth_light := 0.0
	var stealth_move := "still"
	var cuffs: RefCounted
	var caught := 0
	func caught_by(_g: Node3D) -> void:
		caught += 1
	func is_sensed() -> bool:
		return true

class Shackles extends RefCounted:
	var cuffed := true

class FakeEye extends Node:
	var last := {}
	func set_tick(t: Dictionary) -> void:
		last = t

const AWAY := Vector3(30.0, 0.0, 30.0)

var _fails: Array[String] = []
var _root: Node3D
var _guard: GuardPatrol
var _brain: GuardBrain
var _seen: Array[String] = []
var _dt := 1.0 / 60.0
var _reach := 0.0
var _time := 0.0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	var b: Dictionary = GameData.load_data("guard_brain")["BRAIN"]
	_reach = float(b["touchDistance"])
	_time = float(b["touchTime"])
	_check(_reach > 0.65 and _reach < 1.2, "touchDistance %.2f: must be more than the two bodies (0.65) and less than the follow distance 1.2" % _reach)
	await _build_world()
	await _case_behind()
	await _case_brush()
	await _case_follow()
	await _case_walk_past()
	await _case_walks_into(false)
	await _case_walks_into(true)
	await _case_no_touch()
	await _case_stand_in()
	if _fails.is_empty():
		print("GUARD TOUCH OK")
		quit(0)
	else:
		for f in _fails:
			printerr("GUARD TOUCH FAIL: " + f)
		quit(1)

# ---- the world ------------------------------------------------------------------------------------------------

func _box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	s.shape = b
	body.add_child(s)
	body.position = at
	_root.add_child(body)
	return body

func _build_world() -> void:
	_root = Node3D.new()
	root.add_child(_root)
	_box(Vector3(100, 1, 100), Vector3(0, -0.5, 0))
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-45, 0, -45), Vector3(45, 0, -45), Vector3(45, 0, 45), Vector3(-45, 0, 45)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	_root.add_child(region)
	for i in 3:
		await physics_frame
	var map := _root.get_world_3d().navigation_map
	var n := 0
	while NavigationServer3D.map_get_iteration_id(map) == 0 and n < 120:
		await physics_frame
		n += 1

# A guard at the origin facing -Z. `walking`: toward (0, -30) and back; else he stands on a one-point beat.
func _new_guard(walking: bool) -> void:
	if _guard != null:
		_guard.queue_free()
		await physics_frame
	var cfg := GameData.load_data("depot6/guards")
	var route: Array = [{"x": 0, "z": 0, "pause_s": 1000.0, "look_yaw": 0}]
	if walking:
		route = [{"x": 0, "z": -30}, {"x": 0, "z": 0}]
	_guard = GuardPatrol.create({"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 5.4, "start": 0, "route": route}, cfg["tuning"], false)
	_root.add_child(_guard)
	_guard.drive_enabled = false
	if walking:
		_guard.global_position = Vector3(0, 0.05, 0)
		_guard.reset_physics_interpolation()
	_brain = GuardBrain.attach(_guard)
	_brain.set_physics_process(false)
	_brain.cfg["arrivalGrace"] = 0.0
	_seen.clear()
	_brain.state_changed.connect(func(_a, to): _seen.append(to))
	for i in 3:
		await physics_frame
	for i in 30:
		_step([])

func _player(at: Vector3) -> FakePlayer:
	var p := FakePlayer.new()
	var s := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.35
	c.height = 1.2
	s.shape = c
	s.position.y = 0.6
	p.add_child(s)
	var eye := FakeEye.new()
	eye.name = "StealthEye"
	p.add_child(eye)
	_root.add_child(p)
	p.global_position = at
	p.add_to_group("player")
	return p

func _drop(p: Node) -> void:
	p.remove_from_group("player")
	p.queue_free()
	await physics_frame
	await physics_frame

func _step(players: Array) -> void:
	_guard.step(_dt)
	_guard.model.advance(_dt)
	_brain.tick(_dt, players)

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# A point `back` metres behind him and `side` metres to his right.
func _near(back: float, side := 0.0, up := 0.0) -> Vector3:
	var at := _guard.global_position + _guard.global_basis.z * back + _guard.global_basis.x * side
	return Vector3(at.x, up, at.z)

func _steps(players: Array, secs: float) -> void:
	for i in roundi(secs / _dt):
		_step(players)

# ---- the cases ------------------------------------------------------------------------------------------------

func _case_behind() -> void:
	await _new_guard(false)
	var p := _player(_near(0.7))
	await physics_frame
	var eye := p.get_node("StealthEye") as FakeEye
	var t := 0.0
	var tick_at := -1.0
	var tick_seen := {}
	var spot_half := 0.0
	while t < 3.0 and _seen.is_empty():
		_step([p])
		t += _dt
		if tick_at < 0.0 and float(eye.last.get("vis", 101.0)) <= 1.0:
			tick_at = t
			tick_seen = eye.last.duplicate()
		if absf(t - _time * 0.5) < _dt * 0.5:
			spot_half = _brain.spot
	_check(not _seen.is_empty() and _seen[0] == "chase", "(1) 0.7 m behind him, still, dark: no chase (%s)" % str(_seen))
	_check(t >= _time - _dt and t <= _time + 3.0 * _dt, "(1) noticed after %.2f s, not touchTime %.2f" % [t, _time])
	_check(spot_half > 0.3 and spot_half < 0.8, "(1) his sureness at half the time was %.2f" % spot_half)
	_check(tick_at >= 0.0 and tick_at <= 0.15 and float(tick_seen.get("noise", 101.0)) <= 1.0, "(1) the eye tick did not drop to 1 at arm's reach (%s at %.2f s)" % [str(tick_seen), tick_at])
	_steps([p], 0.5)
	_check(_seen.has("caught"), "(1) the chase at arm's reach did not end in the cuffing (%s)" % str(_seen))
	print("GUARD TOUCH behind: noticed after %.2f s, eye tick at %.2f s" % [t, tick_at])
	await _drop(p)

func _case_brush() -> void:
	await _new_guard(false)
	var p := _player(_near(0.75))
	await physics_frame
	_steps([p], _time - 0.1)
	p.global_position = _near(2.0)
	_steps([p], 3.0)
	_check(_seen.is_empty() and _brain.state == "patrol", "(2) a brush-past of %.1f s was noticed (%s)" % [_time - 0.1, str(_seen)])
	_check(_brain.spot < 0.01, "(2) he did not forget the brush-past (sureness %.2f)" % _brain.spot)
	# Twice in a row does not add up.
	for i in 3:
		p.global_position = _near(0.75)
		_steps([p], _time - 0.2)
		p.global_position = _near(2.0)
		_steps([p], 0.05)
	_check(_seen.is_empty(), "(2) short brushes added up to a catch (%s)" % str(_seen))
	await _drop(p)

func _case_follow() -> void:
	await _new_guard(true)
	var p := _player(_near(1.2))
	await physics_frame
	var from := _guard.global_position
	for i in 600:
		p.global_position = _near(1.2)
		_step([p])
	_check(_flat(from, _guard.global_position) > 10.0, "(3) the guard did not walk (%.1f m)" % _flat(from, _guard.global_position))
	_check(_seen.is_empty() and _brain.touch.is_empty(), "(3) following 1.2 m behind him for 10 s was noticed (%s)" % str(_seen))
	print("GUARD TOUCH follow: 10 s at 1.2 m behind, he walked %.1f m, states %s" % [_flat(from, _guard.global_position), str(_seen)])
	await _drop(p)

func _case_walk_past() -> void:
	await _new_guard(true)
	var p := _player(_near(-3.0, 0.75))
	await physics_frame
	var near := 99.0
	for i in 240:
		_step([p])
		near = minf(near, _flat(_guard.global_position, p.global_position))
	_check(near < _reach and _guard.global_position.z < -4.0, "(4) he did not pass close (nearest %.2f m, at z %.1f)" % [near, _guard.global_position.z])
	_check(_seen.is_empty(), "(4) walking past 0.75 m to the side was noticed (%s)" % str(_seen))
	await _drop(p)

# He cannot see you (visibility 0) and walks straight at you: on his beat, or to a noise made where you are.
func _case_walks_into(to_noise: bool) -> void:
	await _new_guard(true)
	var p := _player(_near(-3.0))
	await physics_frame
	if to_noise:
		_check(_brain.hear_point(_guard.global_position - _guard.global_basis.z * 3.0, 1.0), "(5) he did not hear the noise")
		_seen.clear()
	var pressed := 0.0
	var t := 0.0
	while t < 6.0 and not _seen.has("caught"):
		_step([p])
		t += _dt
		if _flat(_guard.global_position, p.global_position) < 0.72:
			pressed += _dt
	var how := "to a noise" if to_noise else "on his beat"
	_check(_seen.has("caught"), "(5) walking into you %s: never noticed (%s)" % [how, str(_seen)])
	_check(pressed < _time + 0.1 and _guard.stuck_count == 0, "(5) walking into you %s: pushed against you %.2f s, gave up %d points" % [how, pressed, _guard.stuck_count])
	print("GUARD TOUCH walks into you %s: noticed after %.2f s, bodies touching %.2f s" % [how, t, pressed])
	await _drop(p)

func _case_no_touch() -> void:
	# A thin partition between them.
	await _new_guard(false)
	var wall := _box(Vector3(3.0, 3.0, 0.08), _near(0.4, 0.0, 1.5))
	var p := _player(_near(0.78))
	await physics_frame
	_steps([p], 2.0)
	_check(_seen.is_empty(), "(6) felt through a thin wall (%s)" % str(_seen))
	wall.queue_free()
	# A floor above.
	p.global_position = _near(0.7, 0.0, 1.8)
	await physics_frame
	_steps([p], 2.0)
	_check(_seen.is_empty(), "(6) felt somebody 1.8 m above (%s)" % str(_seen))
	# In cuffs: left alone (#957).
	p.cuffs = Shackles.new()
	p.global_position = _near(0.7)
	_steps([p], 2.0)
	_check(_seen.is_empty(), "(6) a cuffed man at arm's reach was chased (%s)" % str(_seen))
	await _drop(p)

func _case_stand_in() -> void:
	await _new_guard(false)
	var p := _player(_near(0.7))
	p.remove_from_group("player")
	p.add_to_group(GuardBrain.STAND_IN_GROUP)
	await physics_frame
	_steps([p], _time + 0.2)
	_check(_seen.has("caught") and p.caught == 1, "(7) a friend's stand-in at arm's reach: states %s, caught_by %d" % [str(_seen), p.caught])
	p.remove_from_group(GuardBrain.STAND_IN_GROUP)
	await _drop(p)
