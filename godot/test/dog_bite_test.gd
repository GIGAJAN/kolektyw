# Headless test of the biting dog (#770: scripts/npc/dog_brain.gd "the bite", player_health.gd bitten/held, thrown_stone.gd).
#   godot --headless --path godot -s res://test/dog_bite_test.gd --fixed-fps 60
# A floor, a walkable mesh, a guard with brain and dog (stepped by hand) and the REAL player (it runs its own physics).
# Prints the numbers and "DOG BITE OK" (exit 0) or "DOG BITE FAIL: <reason>" (exit 1). The growl and the lunge are not heard or seen here.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const PlayerScene := preload("res://scenes/player.tscn")

class FakeRun extends Node:
	var outs := 0
	func knocked_out(player: Node3D) -> void:
		outs += 1
		player.process_mode = Node.PROCESS_MODE_DISABLED   # as knockout.gd does

class Rig extends RefCounted:
	var guard: GuardPatrol
	var brain: GuardBrain
	var dog: DogBrain
	var times: Array[float] = []   # seconds after let_go of each bite
	var t := 0.0

var _fails: Array[String] = []
var _root: Node3D
var _gs: Node
var _player: CharacterBody3D
var _health: Node
var _bite: Dictionary
var _dt := 1.0 / 60.0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	_bite = GameData.load_data("dog")["DOG"]["bite"]
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	await _build_world()
	_gs = root.get_node("GameState")
	await _case_standing()
	await _case_tires()
	await _case_overflow()
	await _case_knockout()
	await _case_running()
	await _case_sausage()
	await _case_climbing()
	await _case_hit()
	await _case_cuffed()
	await _case_frozen_and_never_reached()
	if _fails.is_empty():
		print("DOG BITE OK")
		quit(0)
	else:
		for f in _fails:
			printerr("DOG BITE FAIL: " + f)
		quit(1)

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

func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _guard_at(pos: Vector3) -> GuardPatrol:
	var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0,
		"route": [{"x": pos.x, "z": pos.z, "pause_s": 1000.0, "look_yaw": 0}]}
	var g := GuardPatrol.create(def, GameData.load_data("depot6/guards")["tuning"], true)
	_root.add_child(g)
	g.drive_enabled = false
	return g

# A fresh player at `at` (facing -Z) with full health, and a guard with his dog 7 m behind him.
func _setup(at := Vector3.ZERO, health := {}) -> Rig:
	_gs.state["health"] = health
	_gs.state["bag"] = []
	_player = PlayerScene.instantiate() as CharacterBody3D
	_root.add_child(_player)
	_player.global_position = at
	_health = _player.get_node("Health")
	var r := Rig.new()
	r.guard = _guard_at(at + Vector3(0, 0, 7))
	r.brain = GuardBrain.attach(r.guard)
	r.brain.set_physics_process(false)
	r.brain.cfg["arrivalGrace"] = 0.0
	r.dog = DogBrain.attach(r.guard)
	r.dog.set_physics_process(false)
	r.dog.cfg["arrivalGrace"] = 0.0
	r.dog.bit.connect(func(_p): r.times.append(r.t))
	await _frames(30)
	return r

func _done(r: Rig) -> void:
	for k in [KEY_W, KEY_S, KEY_SHIFT]:
		_key(k, false)
	r.guard.queue_free()
	_player.queue_free()
	await _frames(3)

# Steps the dog with the world for `secs`; stops early when `until` says so (returns true then).
func _run_for(r: Rig, secs: float, until := Callable()) -> bool:
	for i in roundi(secs / _dt):
		r.dog.tick(_dt, [_player])
		r.t += _dt
		await physics_frame
		if until.is_valid() and until.call():
			return true
	return false

func _first_bite(r: Rig) -> void:
	_check(r.dog.let_go(_player), "let_go refused")
	_check(await _run_for(r, 6.0, func(): return r.dog.bites >= 1), "the dog never bit (%s)" % r.dog.state)

func _flat_dist(a: Node3D, b: Node3D) -> float:
	return Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()

func _ground_speed() -> float:
	return Vector2(_player.get_real_velocity().x, _player.get_real_velocity().z).length()

# ---- the bite and the hold ---------------------------------------------------------------------------------------------

func _case_standing() -> void:
	var r := await _setup()
	var guard2 := _guard_at(Vector3(14, 0, -4))
	var brain2 := GuardBrain.attach(guard2)
	brain2.set_physics_process(false)
	brain2.cfg["arrivalGrace"] = 0.0
	await _frames(3)
	_check(_health.hp("legs") == 60.0 and _health.speed_factor() == 1.0, "a fresh player")
	await _first_bite(r)
	var cap: Node = _health.get("_caption")
	print("first bite %.2f s after let go: legs 60 -> %.0f, speed x%.2f, dog %.2f m, pose %s, caption shown %s" % [r.times[0], _health.hp("legs"), _health.speed_factor(), _flat_dist(r.dog, _player), r.dog.model.mode, cap != null and cap.visible])
	_check(_health.hp("legs") == 50.0, "legs should be 50 after one bite, are %.0f" % _health.hp("legs"))
	_check(is_equal_approx(_health.speed_factor(), float(_bite["slow"])), "held should leave x%.2f, is x%.2f" % [_bite["slow"], _health.speed_factor()])
	_check(cap != null and cap.visible and _health._caption_left > 0.0, "the first bite should say so")
	_check(r.dog.model.mode == "bite", "the lunge pose (%s)" % r.dog.model.mode)
	_health._caption_left = 0.0
	cap.visible = false
	_check(await _run_for(r, 4.0, func(): return r.dog.bites >= 2), "no second bite")
	var gap := r.times[1] - r.times[0]
	print("second bite after %.2f s (data %.2f): legs %.0f, caption again %s" % [gap, _bite["every"], _health.hp("legs"), cap.visible])
	_check(absf(gap - float(_bite["every"])) < 0.04 and _health.hp("legs") == 40.0, "second bite after the interval (%.2f s, legs %.0f)" % [gap, _health.hp("legs")])
	_check(not cap.visible and _health._caption_left <= 0.0, "the caption only once")
	print("another guard 14 m off heard it: %s" % brain2.state)
	_check(brain2.state == "check", "a second guard should hear the bite or the barking (%s)" % brain2.state)
	guard2.queue_free()
	await _done(r)

# Standing still the whole time: how much one release of the dog can cost, and the hold ending when it tires.
func _case_tires() -> void:
	var r := await _setup()
	await _first_bite(r)
	_check(await _run_for(r, 20.0, func(): return r.dog.state != "loose"), "it should tire")
	print("standing still till it tires (%.1f s off the lead): %d bites, legs %.0f, arms %.0f, then speed x%.2f (hurt legs alone)" % [r.t, r.dog.bites, _health.hp("legs"), _health.hp("arms"), _health.speed_factor()])
	_check(r.dog.bites >= 4 and r.dog.bites <= 7, "bites per release: %d" % r.dog.bites)
	_check(_health.hold_factor() == 1.0, "a tired dog lets go")
	var at: int = r.dog.bites
	await _run_for(r, 5.0)
	_check(r.dog.bites == at, "no bites once it has turned back")
	await _done(r)

func _case_overflow() -> void:
	var r := await _setup(Vector3.ZERO, {"legs": 5.0})
	await _first_bite(r)
	print("legs 5 + bite %.0f: legs %.0f, arms %.0f" % [_bite["legHp"], _health.hp("legs"), _health.hp("arms")])
	_check(_health.hp("legs") == 0.0 and _health.hp("arms") == 35.0, "overflow to the arms")
	await _done(r)

func _case_knockout() -> void:
	var run := FakeRun.new()
	run.name = "RaidRun"
	_root.add_child(run)
	var r := await _setup(Vector3.ZERO, {"legs": 5.0, "arms": 5.0})
	await _first_bite(r)
	await _run_for(r, 8.0)
	print("legs 5 / arms 5 + bite: knock-outs %d, dog bites %d, dog %s, held x%.2f" % [run.outs, r.dog.bites, r.dog.state, _health.hold_factor()])
	_check(run.outs == 1 and r.dog.bites == 1 and r.dog.state != "loose" and _health.hold_factor() == 1.0, "one knock-out, then the dog is done (%d, %d, %s)" % [run.outs, r.dog.bites, r.dog.state])
	run.free()
	await _done(r)

# ---- getting away --------------------------------------------------------------------------------------------------------

# Walking and sprinting away while held: the real body, the real speeds.
func _case_running() -> void:
	for sprint in [false, true]:
		var r := await _setup()
		await _first_bite(r)
		_key(KEY_W, true)
		if sprint:
			_key(KEY_SHIFT, true)
		var far := [0.0]
		var speed := [0.0]
		await _run_for(r, 3.0, func():
			far[0] = maxf(far[0], _flat_dist(r.dog, _player))
			speed[0] = maxf(speed[0], _ground_speed())
			return false)
		print("%s away while held: %.2f m/s, dog never more than %.2f m behind, still held %s, %d bites" % ["sprinting" if sprint else "walking", speed[0], far[0], _health.hold_factor() < 1.0, r.dog.bites])
		var want := (6.5 if sprint else 4.0) * float(_bite["slow"])
		_check(absf(speed[0] - want) < 0.2, "held speed should be %.2f m/s, is %.2f" % [want, speed[0]])
		_check(far[0] < 1.7 and _health.hold_factor() < 1.0, "at x0.5 the dog (6.6 m/s) keeps up (%.2f m)" % far[0])
		await _done(r)
	# A gap opening the hold (here: put there by hand) ends it; a dog far behind does not slow you.
	var r := await _setup()
	await _first_bite(r)
	_player.global_position.z -= 8.0
	r.dog.tick(_dt, [_player])
	print("8 m of daylight: speed x%.2f (legs alone)" % _health.speed_factor())
	_check(_health.hold_factor() == 1.0, "out of reach should end the hold")
	await _done(r)

func _case_sausage() -> void:
	var r := await _setup()
	await _first_bite(r)
	var legs: float = _health.hp("legs")
	_check(r.dog.lure(_player.global_position + Vector3(6, 0, 0)), "it should take the sausage mid-bite")
	_check(_health.hold_factor() == 1.0, "the sausage ends the hold at once")
	await _run_for(r, float(r.dog.cfg["sausageDistract"]) - 0.5)
	print("sausage during the hold: released, legs %.0f -> %.0f while it eats (%s)" % [legs, _health.hp("legs"), r.dog.state])
	_check(_health.hp("legs") == legs and r.dog.bites == 1, "no bite while it eats")
	await _done(r)

# A ladder, a ledge being climbed (the flags, the body held still), and standing on a 1.5 m crate.
func _case_climbing() -> void:
	for how in ["ladder", "ledge"]:
		var r := await _setup()
		await _first_bite(r)
		var legs: float = _health.hp("legs")
		_player.set_physics_process(false)
		var part: Object = _player.get("_ladder" if how == "ladder" else "_ledge")
		part.set("active", true)
		await _run_for(r, 6.0)
		print("on the %s: held x%.2f, legs %.0f, dog %s %.2f m, waiting %s" % [how, _health.hold_factor(), _health.hp("legs"), r.dog.state, _flat_dist(r.dog, _player), not r.dog.at_player])
		_check(_health.hold_factor() == 1.0 and _health.hp("legs") == legs and not r.dog.at_player and r.dog.state == "loose", "%s: let go and wait below" % how)
		part.set("active", false)
		await _done(r)
	var crate := _box(Vector3(0, 0.75, 0), Vector3(2, 1.5, 2))
	var r := await _setup(Vector3(0, 1.5, 0))
	r.dog.let_go(_player)
	await _run_for(r, 10.0)
	_check(r.dog.bites == 0 and _health.hp("legs") == 60.0, "up on a crate: no bite (%d)" % r.dog.bites)
	crate.queue_free()
	await _done(r)

# ---- something thrown at it -----------------------------------------------------------------------------------------------

func _case_hit() -> void:
	for what in ["stone", "tin_can", "bottle"]:
		var r := await _setup()
		await _first_bite(r)
		var legs: float = _health.hp("legs")
		_gs.state["bag"] = [what]
		# look down at the dog and throw, the real way
		var to: Vector3 = r.dog.global_position - _player.global_position
		_player.rotation.y = atan2(-to.x, -to.z)
		_player._head.rotation.x = deg_to_rad(-45.0)
		await _frames(2)
		var throwing: Node = _player.get_node("Throwing")
		_check(throwing.begin(what), "%s: begin" % what)
		var thing: Node3D = throwing.release()
		var back := [false]
		await _run_for(r, 1.0, func():
			back[0] = back[0] or (is_instance_valid(thing) and thing.get("struck_dog") != null)
			return false)
		_check(back[0], "%s: it did not hit the dog at your legs" % what)
		var t0: float = r.t - 1.0
		var away := _flat_dist(r.dog, _player)
		_check(_health.hold_factor() == 1.0, "%s: it lets go" % what)
		_check(await _run_for(r, 6.0, func(): return r.dog.bites >= 2), "%s: it should come back" % what)
		var off: float = r.times[1] - t0
		print("%s thrown at the dog at your legs: hit, backs off to %.2f m, legs stayed %.0f, next bite %.1f s later (data %.0f s + the run in)" % [what, away, legs, off, _bite["stoneBackOff"]])
		_check(absf(away - float(_bite["backOffDistance"])) < 0.3 and off >= float(_bite["stoneBackOff"]) - 0.05 and off < float(_bite["stoneBackOff"]) + 1.0, "%s: back off %.2f m for %.2f s" % [what, away, off])
		await _done(r)
	# looking level: the ordinary lob sails over its head
	var r := await _setup()
	await _first_bite(r)
	_gs.state["bag"] = ["stone"]
	var to: Vector3 = r.dog.global_position - _player.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	_player._head.rotation.x = 0.0
	await _frames(2)
	var throwing: Node = _player.get_node("Throwing")
	throwing.begin("stone")
	var thing: Node3D = throwing.release()
	await _run_for(r, 0.6)
	_check(thing.get("struck_dog") == null and _health.hold_factor() < 1.0, "a level throw should not hit a dog at your legs")
	await _done(r)
	# in flight: a stone thrown at a dog running in from far off (no help aiming)
	r = await _setup()
	_player.global_position.z = -15.0
	await _frames(3)
	r.dog.let_go(_player)
	await _run_for(r, 0.6)
	var stone: ThrownStone = ThrownStone.new()
	var from: Vector3 = r.dog.global_position + Vector3(0, 0.4, -1.5)
	stone.velocity = Vector3(0, 0.6, 9.0)
	_root.add_child(stone)
	stone.global_position = from
	await _run_for(r, 0.5)
	print("stone in flight at a running dog: hit %s, speed x%.2f" % [stone.struck_dog != null, _health.speed_factor()])
	_check(stone.struck_dog == r.dog, "a stone through the running dog should hit it")
	await _run_for(r, 2.5)
	_check(r.dog.bites == 0, "it keeps off")
	await _done(r)

# ---- when it may not bite ---------------------------------------------------------------------------------------------

func _case_cuffed() -> void:
	var r := await _setup()
	await _first_bite(r)
	var legs: float = _health.hp("legs")
	_player.cuffs.grab()
	await _run_for(r, 4.0)
	_check(_health.hp("legs") == legs and _health.hold_factor() == 1.0, "no bite while the guard is cuffing")
	_player.cuffs.put_on()
	await _run_for(r, 4.0)
	print("cuffing, then cuffed: legs stayed %.0f, dog %s, let go again %s" % [_health.hp("legs"), r.dog.state, r.dog.let_go(_player)])
	_check(_health.hp("legs") == legs and r.dog.state != "loose" and r.dog.bites == 1, "cuffed: the dog is done (%s)" % r.dog.state)
	_check(not r.dog.let_go(_player), "not sent after a cuffed man")
	await _done(r)

func _case_frozen_and_never_reached() -> void:
	var r := await _setup()
	await _first_bite(r)
	var legs: float = _health.hp("legs")
	paused = true   # a screen that stops the game; the dog is ticked by hand here to show its own check
	for i in 300:
		r.dog.tick(_dt, [_player])
	_check(_health.hp("legs") == legs, "no bite into a paused screen")
	paused = false
	await _done(r)
	var wall := _box(Vector3(0, 2, -4), Vector3(60, 4, 0.4))
	r = await _setup(Vector3(0, 0, -8))
	r.dog.let_go(_player)
	await _run_for(r, 12.0)
	print("behind a long wall: %d bites, legs %.0f, dog %s" % [r.dog.bites, _health.hp("legs"), r.dog.state])
	_check(r.dog.bites == 0 and _health.hp("legs") == 60.0, "never reached, never hurt")
	wall.queue_free()
	await _done(r)
