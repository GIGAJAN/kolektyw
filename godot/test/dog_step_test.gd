# Headless test: a guard's dog is no step up (scripts/player_dog_step.gd). The REAL player stands on the back of a real dog beside a wall
# just out of reach from the ground and holds Space; then the same on a crate as high as the dog, which does work.
#   godot --headless --path godot -s res://test/dog_step_test.gd --fixed-fps 60
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const PlayerScene := preload("res://scenes/player.tscn")
const BACK := 0.6        # the dog's height (data/dog.json "body")
const HIGH := 2.1        # a wall out of reach from the ground (1.8), within reach from 0.6 up
const LOW := 1.6         # a wall you can climb from the ground

var _fails: Array[String] = []
var _root: Node3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	var ground := await _try_up("ground", 0.0, false)
	var dog_jump := await _try_up("dog", 0.0, false)
	var crate_jump := await _try_up("crate", 0.0, false)
	_check(ground["peak"] > 0.5, "no jump from the ground: %s" % ground)
	_check(absf(dog_jump["stood"] - BACK) < 0.1, "not standing on the dog: %s" % dog_jump)
	_check(dog_jump["peak"] <= ground["peak"] + 0.03, "a jump off the dog goes higher than from the ground: %s, %s" % [dog_jump, ground])
	_check(crate_jump["peak"] > ground["peak"] + 0.4, "a crate does not help a jump: %s" % crate_jump)
	_check((await _try_up("ground", HIGH, true))["end"] < 0.1, "the high wall is in reach from the ground: the test proves nothing")
	var on_dog := await _try_up("dog", HIGH, true)
	_check(absf(on_dog["stood"] - BACK) < 0.1, "not standing on the dog by the wall: %s" % on_dog)
	_check(on_dog["peak"] < 1.0, "from the dog you get up the wall: %s" % on_dog)
	_check((await _try_up("crate", HIGH, true))["end"] > HIGH - 0.05, "a crate no longer helps you up the wall")
	_check((await _try_up("dog", LOW, true))["end"] > LOW - 0.05, "from the dog you cannot climb what you can from the ground")
	for f in _fails:
		printerr("DOG STEP FAIL: " + f)
	if _fails.is_empty():
		print("DOG STEP OK")
	quit(0 if _fails.is_empty() else 1)

# Puts the player on `what`, facing a wall `wall` m high (0 = none), and presses Space again and again for 3 s.
func _try_up(what: String, wall: float, forward: bool) -> Dictionary:
	_root = Node3D.new()
	root.add_child(_root)
	_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	if wall > 0.0:
		_box(Vector3(0, wall / 2.0, -2.0), Vector3(8, wall, 4))
	var z := 0.37   # right up against the wall's face (z = 0)
	if what == "crate":
		_box(Vector3(0, BACK / 2.0, z), Vector3(0.8, BACK, 0.3))
	elif what == "dog":
		var g := GuardPatrol.create({"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0,
				"route": [{"x": 0, "z": 20, "pause_s": 1000.0, "look_yaw": 0}]}, GameData.load_data("depot6/guards")["tuning"], true)
		_root.add_child(g)
		g.drive_enabled = false
		var d := DogBrain.attach(g)
		d.set_physics_process(false)   # it stays where it is put, side-on to the wall
		d.global_position = Vector3(0, 0, z)
		d.rotation.y = PI / 2.0
		d._sync_body()
	var p := PlayerScene.instantiate() as CharacterBody3D
	_root.add_child(p)
	await physics_frame
	p.global_position = Vector3(0, 0.0 if what == "ground" else BACK + 0.05, z)
	for i in 30:
		await physics_frame
	var out := {"stood": p.global_position.y, "peak": 0.0}
	if forward:
		_key(KEY_W, true)
	for i in 180:
		if i % 20 == 0 or i % 20 == 14:
			_key(KEY_SPACE, i % 20 == 0)
		await physics_frame
		out["peak"] = maxf(out["peak"], p.global_position.y)
		if wall > 0.0 and p.global_position.y > wall - 0.05 and p.is_on_floor():
			break
	_key(KEY_W, false)
	_key(KEY_SPACE, false)
	for i in 50:
		await physics_frame
	out["end"] = p.global_position.y
	print("%s, wall %.1f: %s" % [what, wall, out])
	_root.queue_free()
	await physics_frame
	return out

func _box(pos: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	b.position = pos
	_root.add_child(b)

func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)
