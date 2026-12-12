# Headless test of railing and fence colliders in the depot (#452): a railing blocks only where it physically is, so a gap
# in it (the footbridge's west side where the stairs join, a hole in a fence) can be walked through, and the colliders are
# no taller than the rail (the stair handrails used to be one slab up to the deck, 8 m tall).
#   godot --headless --path godot -s res://test/railing_test.gd
# Prints "RAILING OK" (exit 0) or "RAILING FAIL: <reason>" (exit 1).
extends SceneTree

const TIMEOUT_MS := 60000

var _player: CharacterBody3D
var _started_ms := 0

func _initialize() -> void:
	_started_ms = Time.get_ticks_msec()
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false  # key presses count at once
	root.get_node("Places").autostart = false
	var scene := (load("res://scenes/places/depot.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	_player = scene.get_node("Player") as CharacterBody3D
	_run()

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _started_ms > TIMEOUT_MS:
		_fail("timed out")
	return false

func _fail(reason: String) -> void:
	print("RAILING FAIL: %s" % reason)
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

# Stand the player at `at` (feet), facing along `dir` (a unit vector on the ground), and let it settle.
func _place(at: Vector3, dir: Vector3) -> void:
	_key(KEY_W, false)
	_key(KEY_SPACE, false)
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.rotation.y = atan2(-dir.x, -dir.z)  # yaw 0 looks along -Z
	await _ticks(25)

# Walk (W held) for `n` ticks, optionally jumping the whole time; returns the highest feet y seen.
func _walk(n: int, jump: bool = false) -> float:
	var top := _player.global_position.y
	_key(KEY_W, true)
	if jump:
		_key(KEY_SPACE, true)
	for i in n:
		await physics_frame
		top = maxf(top, _player.global_position.y)
	_key(KEY_W, false)
	_key(KEY_SPACE, false)
	return top

# Where does a vertical ray from high above hit the world at x, z? (the top of whatever stands there)
func _top_at(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 30, z), Vector3(x, -5, z))
	q.exclude = [_player.get_rid()]
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(q)
	return -99.0 if hit.is_empty() else (hit["position"] as Vector3).y

func _run() -> void:
	await _ticks(10)
	# The footbridge: deck y 7.2, x -27.9 .. -26.1, rails 1.1 m, the west side open where the stairs join (z < -2.6, z > 28.2).
	var east := Vector3(1, 0, 0)
	var west := Vector3(-1, 0, 0)

	# 1. The east rail is solid, even with a jump held (no climbing over it).
	await _place(Vector3(-27, 7.2, 10), east)
	var top := await _walk(90, true)
	var p := _player.global_position
	if p.x > -26.1 or top > 8.0:
		return _fail("walked/jumped over the footbridge's east rail: x=%.2f (want < -26.1), highest feet y=%.2f" % [p.x, top])
	print("east rail blocks (x=%.2f, highest feet y=%.2f)" % [p.x, top])

	# 2. The west rail is solid where it exists (z 10) ...
	await _place(Vector3(-27, 7.2, 10), west)
	await _walk(90)
	p = _player.global_position
	if p.x < -27.9 or p.y < 7.0:
		return _fail("walked through the footbridge's west rail: x=%.2f y=%.2f (want x > -27.9, y >= 7)" % [p.x, p.y])
	print("west rail blocks (x=%.2f)" % p.x)

	# 3. ... and open where the stairs join (z -3.5): the player walks off onto the steps.
	await _place(Vector3(-27, 7.2, -3.5), west)
	await _walk(60)
	p = _player.global_position
	if p.x > -28.5 or p.y > 7.0:
		return _fail("could not leave the footbridge through the gap at the stairs: x=%.2f y=%.2f (want x < -28.5, y < 7)" % [p.x, p.y])
	print("gap at the stairs is open (x=%.2f y=%.2f)" % [p.x, p.y])

	# 4. The stair handrail follows the stairs: at the foot of the stairs the collider is a rail high, not a slab up to the deck.
	var foot := _top_at(-33.3, -4.37)
	var near_deck := _top_at(-28.1, -4.37)
	if foot > 3.0 or foot < 1.0 or near_deck < 7.8 or near_deck > 8.6:
		return _fail("stair handrail heights: foot %.2f (want 1..3), near the deck %.2f (want 7.8..8.6)" % [foot, near_deck])
	print("stair handrail follows the steps (foot %.2f, near the deck %.2f)" % [foot, near_deck])

	# 5. A fence panel blocks, a hole in the fence does not (the warehouse yard's west fence, x 22, hole at z 29.6 .. 34.4).
	await _place(Vector3(19, 0.3, 25), east)
	await _walk(90)
	p = _player.global_position
	if p.x > 22.0:
		return _fail("walked through a fence panel: x=%.2f (want < 22)" % p.x)
	print("fence panel blocks (x=%.2f)" % p.x)
	await _place(Vector3(19, 0.3, 32), east)
	await _walk(150)
	p = _player.global_position
	if p.x < 24.0:
		return _fail("could not walk through the hole in the fence: x=%.2f (want > 24)" % p.x)
	print("hole in the fence is open (x=%.2f)" % p.x)

	print("RAILING OK")
	quit(0)
