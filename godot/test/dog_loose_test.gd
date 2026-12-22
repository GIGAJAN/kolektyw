# Headless test of the loose dog (#769: scripts/npc/dog_brain.gd let_go, guard_brain.gd release).
#   godot --headless --path godot -s res://test/dog_loose_test.gd --fixed-fps 60
# A floor, a flat walkable mesh, a guard with brain and dog, a fake player; everything is stepped by hand at 1/60 s.
# (1) the release: a chase shorter than releaseDogAfter, or with breaks, or a staggered man, keeps the dog on the lead; 3 s of
#     chase with the player in sight let it go; (2) speed: from 15 m, a still, walking and running player at the old (3.0 / 5.5)
#     and new (4.0 / 6.5) speeds; it stops a lunge away and sends reached_player once; (3) lost: along the trail round a wall's end, then
#     back to the guard; (4) called back by a catch or a guard giving up; (5) a sausage; (6) a shut door and a roof;
#     (7) its barks bring a second guard; (8) no path query before the walkable mesh answers.
# Prints the numbers and "DOG LOOSE OK" (exit 0) or "DOG LOOSE FAIL: <reason>" (exit 1). Barks and poses cannot be heard or seen here.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

class FakePlayer extends Node3D:
	var stealth_visibility := 0.0
	var stealth_noise := 0.0
	var stealth_light := 0.0
	var stealth_move := "still"
	var stealth_stance := "stand"

class Rig extends RefCounted:
	var guard: GuardPatrol
	var brain: GuardBrain
	var dog: DogBrain
	var hooks := 0

var _fails: Array[String] = []
var _root: Node3D
var _dt := 1.0 / 60.0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _finish() -> void:
	if _fails.is_empty():
		print("DOG LOOSE OK")
		quit(0)
	else:
		for f in _fails:
			printerr("DOG LOOSE FAIL: " + f)
		quit(1)

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _run() -> void:
	await _build_world()
	await _case_release()
	await _case_speeds()
	await _case_lost()
	await _case_called_back()
	await _case_sausage()
	await _case_door()
	await _case_roof()
	await _case_second_guard()
	await _case_no_query_before_nav()
	_finish()

# ---- the world -------------------------------------------------------------------------------------------------------

func _build_world() -> void:
	_root = Node3D.new()
	root.add_child(_root)
	await physics_frame
	_box(Vector3(0, -0.5, 0), Vector3(400, 1, 400))
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-190, 0, -190), Vector3(190, 0, -190), Vector3(190, 0, 190), Vector3(-190, 0, 190)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	_root.add_child(region)
	var map := _root.get_world_3d().navigation_map
	var n := 0
	while (NavigationServer3D.map_get_iteration_id(map) == 0 or NavigationServer3D.map_get_closest_point(map, Vector3(20, 0, 20)).distance_to(Vector3(20, 0, 20)) > 1.0) and n < 600:
		await physics_frame
		n += 1

func _box(pos: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	b.position = pos
	_root.add_child(b)
	return b

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _guard_at(pos: Vector3, parent: Node3D) -> GuardPatrol:
	var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0,
		"route": [{"x": pos.x, "z": pos.z, "pause_s": 1000.0, "look_yaw": 0}]}
	var g := GuardPatrol.create(def, GameData.load_data("depot6/guards")["tuning"], true)
	parent.add_child(g)
	g.drive_enabled = false
	return g

func _rig(pos := Vector3.ZERO) -> Rig:
	var r := Rig.new()
	r.guard = _guard_at(pos, _root)
	r.brain = GuardBrain.attach(r.guard)
	r.brain.set_physics_process(false)
	r.brain.cfg["arrivalGrace"] = 0.0
	r.dog = DogBrain.attach(r.guard)
	r.dog.set_physics_process(false)
	r.dog.cfg["arrivalGrace"] = 0.0
	r.dog.reached_player.connect(func(_p): r.hooks += 1)
	await _frames(3)
	return r

func _player(pos: Vector3) -> FakePlayer:
	var p := FakePlayer.new()
	_root.add_child(p)
	p.add_to_group("player")
	p.global_position = pos
	return p

func _free(nodes: Array) -> void:
	for n in nodes:
		(n as Node).queue_free()
	await _frames(2)

# The dog alone for `secs`, `move` (per step) moving the player first. Stops early when `done`; returns the time or -1.
func _run_dog(r: Rig, p: FakePlayer, secs: float, move := Callable(), done := Callable()) -> float:
	var t := 0.0
	while t < secs:
		if move.is_valid():
			move.call()
		r.dog.tick(_dt, [p])
		t += _dt
		if done.is_valid() and done.call():
			return t
	return -1.0

# ---- 1. when the man lets it go --------------------------------------------------------------------------------------

# A lit player 6 m in front of a guard who does not move (brain and dog ticked, not the body), until he is chasing.
func _chasing(r: Rig) -> FakePlayer:
	var p := _player(r.guard.global_position + r.guard.forward() * 6.0)
	p.stealth_visibility = 1.0
	p.stealth_light = 1.0
	var t := 0.0
	while r.brain.state != "chase" and t < 10.0:
		r.brain.tick(_dt, [p])
		t += _dt
	_check(r.brain.state == "chase", "(1) the guard never started to chase (%s)" % r.brain.state)
	return p

func _brain_for(r: Rig, p: FakePlayer, secs: float) -> void:
	for i in roundi(secs / _dt):
		r.brain.tick(_dt, [p])
		r.dog.tick(_dt, [p])

func _case_release() -> void:
	var delay := float(GameData.load_data("guard_brain")["BRAIN"]["releaseDogAfter"])
	# 1a: how long it takes
	var r := await _rig()
	var p := _chasing(r)
	var t := 0.0
	while r.dog.state != "loose" and t < 8.0:
		r.brain.tick(_dt, [p])
		r.dog.tick(_dt, [p])
		t += _dt
	print("release: chase -> dog %s after %.2f s (data %.1f)" % [r.dog.state, t, delay])
	_check(r.dog.state == "loose" and absf(t - delay) < 0.25, "(1a) the dog should be loose %.1f s into the chase: %s after %.2f s" % [delay, r.dog.state, t])
	_check(r.dog.quarry == p, "(1a) it should chase the one the guard chases")
	await _free([r.guard, p])
	# 1b: out of sight after 2 s; 1c: 2 s seen, a moment hidden, 2 s seen
	for c in [["1b", 2.0, 8.0, 0.0], ["1c", 2.0, 0.6, 2.0]]:
		r = await _rig()
		p = _chasing(r)
		_brain_for(r, p, c[1])
		var wall := _box(r.guard.global_position + r.guard.forward() * 3.0 + Vector3(0, 2, 0), Vector3(12, 4, 0.4))
		await _frames(3)
		_brain_for(r, p, c[2])
		wall.queue_free()
		await _frames(3)
		if float(c[3]) > 0.0:
			_brain_for(r, p, c[3])
		_check(r.dog.state != "loose" and r.dog.quarry == null, "(%s) a chase without %.0f s of unbroken sight should not let the dog go (%s, guard %s)" % [c[0], delay, r.dog.state, r.brain.state])
		await _free([r.guard, p])
	# 1d: a bottle on the head in the second second
	r = await _rig()
	p = _chasing(r)
	_brain_for(r, p, 2.0)
	_check(r.brain.stagger(p.global_position), "(1d) the bottle did not stagger him")
	_brain_for(r, p, 2.4)
	_check(r.brain.state == "stagger" and r.dog.state != "loose", "(1d) a staggered man should not let the dog go (%s / %s)" % [r.brain.state, r.dog.state])
	await _free([r.guard, p])

# ---- 2. how fast it is ----------------------------------------------------------------------------------------------

func _case_speeds() -> void:
	var c: Dictionary = GameData.load_data("dog")["DOG"]["loose"]
	var stop := float(c["stopDistance"])
	print("dog %.1f m/s; from 15 m, straight line (tires at %.0f s):" % [c["runSpeed"], c["tireSeconds"]])
	for v in [0.0, 3.0, 4.0, 5.5, 6.5]:
		var r := await _rig(Vector3(-100, 0, 0))
		var p := _player(Vector3(-85, 0, 0))
		var move := func(): p.global_position.x += v * _dt
		_check(r.dog.let_go(p), "(2) let_go refused")
		_run_dog(r, p, 1.0, move)
		var d1 := _flat(r.dog.global_position, p.global_position)
		_run_dog(r, p, 1.0, move)
		var closing := d1 - _flat(r.dog.global_position, p.global_position)
		var t := _run_dog(r, p, 18.0, move, func(): return r.dog.at_player or r.dog.state != "loose")
		var got: bool = r.dog.at_player
		var at := t + 2.0
		print("  player %.1f m/s: closing %.2f m/s, %s" % [v, closing, "reached after %.1f s" % at if got else "never reached, %.1f m behind when it gave up (%.1f s)" % [_flat(r.dog.global_position, p.global_position), at]])
		_check(absf(closing - (float(c["runSpeed"]) - v)) < 0.15, "(2) closing speed on %.1f m/s is %.2f" % [v, closing])
		if v <= 4.0:
			_check(got and at < 7.5, "(2) a player at %.1f m/s should be caught quickly (%.1f s)" % [v, at])
		if v >= 6.5:
			_check(not got and r.dog.state != "loose", "(2) a sprinter at %.1f m/s should get away" % v)
		if v == 0.0:
			_run_dog(r, p, 0.5)
			var d := _flat(r.dog.global_position, p.global_position)
			_run_dog(r, p, 3.0)
			print("  stops %.2f m from him; reached_player sent %d time(s); pose %s" % [d, r.hooks, r.dog.model.mode])
			_check(absf(d - stop) < 0.05 and absf(_flat(r.dog.global_position, p.global_position) - d) < 0.02, "(2) it should hold at %.1f m, is at %.2f" % [stop, d])
			_check(r.hooks == 1 and r.dog.model.mode == "snarl", "(2) one hook and a snarl: %d, %s" % [r.hooks, r.dog.model.mode])
			p.global_position.x += 3.0   # he steps away: it follows, and does not send the hook again
			_run_dog(r, p, 1.5)
			_check(r.dog.at_player and r.hooks == 1, "(2) it should follow and not send the hook twice (%d)" % r.hooks)
		await _free([r.guard, p])

# ---- 3. losing him ------------------------------------------------------------------------------------------------------

func _case_lost() -> void:
	var c: Dictionary = GameData.load_data("dog")["DOG"]["loose"]
	# round the end of a wall: the trail takes it after him
	var wall := _box(Vector3(0, 2, -8), Vector3(14, 4, 0.4))
	var r := await _rig()
	var p := _player(Vector3(5, 0, -5))
	r.dog.let_go(p)
	var path := [Vector3(10, 0, -6), Vector3(10, 0, -11), Vector3(3, 0, -11)]
	var move := func():
		if not path.is_empty():
			p.global_position = p.global_position.move_toward(path[0], 5.5 * _dt)
			if p.global_position.distance_to(path[0]) < 0.01:
				path.pop_front()
	var t := _run_dog(r, p, 8.0, move, func(): return r.dog.at_player and path.is_empty())
	print("trail round a wall: at him after %.1f s, dog at %s" % [t, r.dog.global_position])
	_check(t > 0.0 and r.dog.global_position.z < -8.0, "(3) it should follow him round the wall (%s, %s)" % [r.dog.global_position, r.dog.state])
	await _free([r.guard, p, wall])
	# gone for good: behind a wall, far off
	wall = _box(Vector3(0, 2, -8), Vector3(60, 4, 0.4))
	await _frames(2)
	r = await _rig()
	p = _player(Vector3(0, 0, -5))
	r.dog.let_go(p)
	_run_dog(r, p, 0.3)
	p.global_position = Vector3(0, 0, -60)
	t = _run_dog(r, p, 20.0, Callable(), func(): return r.dog.state != "loose")
	var back := _run_dog(r, p, 20.0, Callable(), func(): return r.dog.state == "heel")
	print("lost: turns back after %.1f s (data %.0f), at his heel %.1f s later" % [t, c["giveUpSeconds"], back])
	_check(absf(t - float(c["giveUpSeconds"])) < 0.3, "(3) it should give up after %.0f s, took %.2f" % [c["giveUpSeconds"], t])
	_check(back > 0.0 and _flat(r.dog.global_position, r.guard.global_position) < 1.2, "(3) it should be back at heel (%s)" % r.dog.state)
	await _free([r.guard, p, wall])

# ---- 4. called back ------------------------------------------------------------------------------------------------

func _case_called_back() -> void:
	var r := await _rig()
	var p := _player(Vector3(0, 0, -15))
	r.dog.let_go(p)
	_run_dog(r, p, 0.5)
	GuardBrain.grant_peace(self, p, 30.0)   # a catch
	_check(r.dog.state == "return", "(4) a catch should call the dog back (%s)" % r.dog.state)
	_check(not r.dog.let_go(p), "(4) it must not go after a man just cuffed")
	r.dog.peace.clear()
	r.brain.peace.clear()
	_check(r.dog.let_go(p), "(4) after the peace it may go again")
	r.brain._go_back(true)                  # the guard gives up
	_check(r.dog.state == "return", "(4) a guard giving up should call the dog back (%s)" % r.dog.state)
	await _free([r.guard, p])

# ---- 5. the sausage ----------------------------------------------------------------------------------------------------

func _case_sausage() -> void:
	var cfg: Dictionary = GameData.load_data("dog")["DOG"]
	var r := await _rig()
	var p := _player(Vector3(0, 0, -20))
	r.dog.let_go(p)
	_run_dog(r, p, 1.0)
	var sausage := r.dog.global_position + Vector3(6, 0, 0)
	_check(r.dog.lure(sausage), "(5) a loose dog should take the sausage")
	var near := INF
	var t := 0.0
	while r.dog.state == "sausage" and t < 20.0:
		r.dog.tick(_dt, [p])
		near = minf(near, _flat(r.dog.global_position, sausage))
		t += _dt
	print("sausage during the chase: got to %.2f m of it, busy %.1f s, then %s (does not resume)" % [near, t, r.dog.state])
	_check(near < 0.5 and absf(t - float(cfg["sausageDistract"])) < 0.2 and r.dog.state == "return", "(5) eat, then go back (%.2f m, %.1f s, %s)" % [near, t, r.dog.state])
	_check(not r.dog.let_go(p), "(5) a fed dog is not sent again at once")
	_run_dog(r, p, float(cfg["loose"]["restSeconds"]) - t + 0.1)
	_check(r.dog.let_go(p), "(5) after the rest it may go again")
	await _free([r.guard, p])

# ---- 6. what stops it -------------------------------------------------------------------------------------------------

func _case_door() -> void:
	var left := _box(Vector3(-4.0, 1.5, -5), Vector3(6.8, 3, 0.15))
	var right := _box(Vector3(4.0, 1.5, -5), Vector3(6.8, 3, 0.15))
	var door := SwingDoor.new()
	_root.add_child(door)
	door.setup("x", -0.6, 0.6, -5.0, 0.0, 2.2, "wood", false, 100.0)
	door.set_want(0, true, true)
	await _frames(3)
	var r := await _rig()
	var p := _player(Vector3(0, 0, -2))
	r.dog.let_go(p)
	_run_dog(r, p, 0.2)
	p.global_position = Vector3(0, 0, -7)   # he slipped through and shut it
	var lowest := 0.0
	var before := r.dog.barks
	for i in 720:   # 12 s
		r.dog.tick(_dt, [p])
		lowest = minf(lowest, r.dog.global_position.z)
	print("shut door: dog got to z %.2f (door at -5), %s, %d barks in 12 s, hook %d" % [lowest, r.dog.state, r.dog.barks - before, r.hooks])
	_check(lowest > -4.7 and lowest < -3.5 and r.hooks == 0, "(6) it should stop at the shut door (z %.2f)" % lowest)
	_check(r.dog.state == "loose" and r.dog.barks - before >= 12, "(6) it should wait there barking (%s, %d)" % [r.dog.state, r.dog.barks - before])
	door.set_want(1, true, true)
	await _frames(3)
	var t := _run_dog(r, p, 3.0, Callable(), func(): return r.dog.at_player)
	_check(t > 0.0, "(6) with the door open it should get to him (%s)" % r.dog.global_position)
	await _free([r.guard, p, door, left, right])

func _case_roof() -> void:
	var tire := float(GameData.load_data("dog")["DOG"]["loose"]["tireSeconds"])
	var roof := _box(Vector3(0, 2.9, -10), Vector3(6, 0.2, 6))
	await _frames(2)
	for h in [["roof 3.0 m", 3.0], ["ladder 1.5 m", 1.5]]:
		var r := await _rig()
		var p := _player(Vector3(0, h[1], -10))
		r.dog.let_go(p)
		var t := _run_dog(r, p, 25.0, Callable(), func(): return r.dog.state != "loose")
		print("%s: not reached (hook %d), waited under him barking %d times, tired after %.1f s" % [h[0], r.hooks, r.dog.barks, t])
		_check(r.hooks == 0 and absf(t - tire) < 0.3, "(6) %s: should wait till tired, not reach (%d, %.1f s)" % [h[0], r.hooks, t])
		_check(not r.dog.let_go(p), "(6) a tired dog is not sent again")
		await _free([r.guard, p])
	await _free([roof])

# ---- 7. the barks carry ----------------------------------------------------------------------------------------------

func _case_second_guard() -> void:
	var r := await _rig()
	var other := _guard_at(Vector3(12, 0, -10), _root)
	var brain := GuardBrain.attach(other)
	brain.set_physics_process(false)
	brain.cfg["arrivalGrace"] = 0.0
	await _frames(3)
	brain.tick(_dt, [])
	_check(brain.state == "patrol", "(7) the second guard should start on his beat")
	var p := _player(Vector3(0, 0, -15))
	r.dog.let_go(p)
	_run_dog(r, p, 0.2)
	print("a loose dog's bark: the second guard (%.0f m away) goes to %s" % [_flat(other.global_position, r.dog.global_position), brain.state])
	_check(brain.state == "check", "(7) a second guard should hear the barking and come (%s)" % brain.state)
	await _free([r.guard, other, p])

# ---- 8. no walkable mesh yet ------------------------------------------------------------------------------------------

func _case_no_query_before_nav() -> void:
	var view := SubViewport.new()
	view.own_world_3d = true   # its own navigation map, with nothing on it
	root.add_child(view)
	var world := Node3D.new()
	view.add_child(world)
	var g := _guard_at(Vector3.ZERO, world)
	var d := DogBrain.attach(g)
	d.set_physics_process(false)
	var p := FakePlayer.new()
	world.add_child(p)
	p.global_position = Vector3(0, 0, -10)
	var at := d.global_position
	d.let_go(p)
	for i in 120:
		d.tick(_dt, [p])
	_check(d.path_queries == 0 and d.global_position.distance_to(at) < 0.001, "(8) no mesh: %d path queries, moved %.2f m" % [d.path_queries, d.global_position.distance_to(at)])
	view.queue_free()
	await _frames(2)
