# Headless test of the player's movement (player.gd + player_stairs / player_ledge / player_lean / player_slide):
# a tiny world is built in code (floor, a 0.3 m step, a 1.5 m crate, a 2.5 m wall, a wall beside the player, a platform).
#   godot --headless --path godot -s res://test/movement_test.gd
# Prints "MOVEMENT OK" (exit 0) or "MOVEMENT FAIL: <reason>" (exit 1).
extends SceneTree

const TIMEOUT_MS := 60000
const PlayerScene := preload("res://scenes/player.tscn")

var _root: Node3D
var _player: CharacterBody3D
var _started_ms := 0

func _initialize() -> void:
	_started_ms = Time.get_ticks_msec()
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false  # key presses count at once
	_root = Node3D.new()
	root.add_child(_root)
	_box(Vector3(0, -0.5, 0), Vector3(300, 1, 300))            # floor, top at y = 0
	_box(Vector3(0, 0.15, -3.5), Vector3(4, 0.3, 4))           # 0.3 m step: front face at z = -1.5
	_box(Vector3(10, 0.75, -3.5), Vector3(4, 1.5, 4))          # 1.5 m crate
	_box(Vector3(20, 1.25, -3.5), Vector3(4, 2.5, 4))          # 2.5 m wall: too high
	_box(Vector3(31.5, 1.5, 0), Vector3(2, 3, 10))             # wall beside the player: face at x = 30.5
	_box(Vector3(50, 0.5, 0), Vector3(4, 1, 4))                # 1 m platform: its edge is at x = 52
	_box(Vector3(60, 0.75, -3.5), Vector3(4, 1.5, 4)).set_meta("no_climb", true)  # a crate that is never grabbed
	_box(Vector3(70, 0.6, -1.725), Vector3(4, 1.2, 0.25))       # 1.2 m low wall, 0.25 thick: climbed over (#451)
	_box(Vector3(80, 0.3, -3.5), Vector3(4, 0.6, 4))            # 0.6 m scrap pile...
	_box(Vector3(80, 0.8, -2.5), Vector3(0.08, 0.4, 2))         # ...with a rail lying along the view: never grabbed (#451)
	_player = PlayerScene.instantiate() as CharacterBody3D
	_root.add_child(_player)
	_run()

func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	_root.add_child(b)
	return b

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _release_all() -> void:
	for k in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT, KEY_ALT, KEY_CTRL, KEY_SPACE, KEY_C]:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		ev.keycode = k
		ev.pressed = false
		Input.parse_input_event(ev)

# Stand the player at `at` (feet), facing -Z (yaw 0) or +Z (yaw PI), and let it settle on the ground.
func _place(at: Vector3, yaw: float = 0.0) -> void:
	_release_all()
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.rotation.y = yaw
	_player.set("_crouch_toggle", false)
	await _ticks(25)

func _fail(reason: String) -> void:
	print("MOVEMENT FAIL: %s" % reason)
	quit(1)

func _run() -> void:
	await _ticks(10)

	# 1. Walking into a 0.3 m step climbs it (no jump): feet end on top, the player keeps going.
	await _place(Vector3(0, 0, 0))
	_key(KEY_W, true)
	await _ticks(60)
	_key(KEY_W, false)
	var y := _player.global_position.y
	var z := _player.global_position.z
	if absf(y - 0.3) > 0.03 or z > -1.8 or not _player.is_on_floor():
		return _fail("walking into a 0.3 m step: feet y=%.3f (want 0.3), z=%.2f (want < -1.8), on_floor=%s" % [y, z, _player.is_on_floor()])
	print("step up ok (feet y=%.3f z=%.2f)" % [y, z])

	# 1b. ...and walking off it again goes down without ever being in the air (no bouncing on stairs).
	_player.rotation.y = PI
	_key(KEY_W, true)
	var airborne := 0
	var fastest_fall := 0.0
	for i in 120:
		await physics_frame
		if not _player.is_grounded():  # standing, also while on a step edge (#878)
			airborne += 1
		fastest_fall = minf(fastest_fall, _player.velocity.y)
	_key(KEY_W, false)
	if absf(_player.global_position.y) > 0.03 or airborne > 2 or fastest_fall < -1.0:
		return _fail("walking down a 0.3 m step: y=%.3f, airborne ticks=%d (want <= 2), fastest fall %.2f m/s (want < 1)" % [_player.global_position.y, airborne, fastest_fall])
	print("step down ok (airborne ticks %d, fastest fall %.2f m/s)" % [airborne, fastest_fall])

	# 2. Space at a 1.5 m crate pulls you up onto it.
	await _place(Vector3(10, 0, -1.1))
	_key(KEY_SPACE, true)
	await _ticks(8)
	_key(KEY_SPACE, false)
	await _ticks(90)
	y = _player.global_position.y
	z = _player.global_position.z
	if absf(y - 1.5) > 0.03 or z > -1.7 or z < -2.15 or not _player.is_on_floor():
		return _fail("ledge climb onto 1.5 m crate: feet y=%.3f (want 1.5), z=%.2f (want -2.15..-1.7: on the crate, not carried past its face), on_floor=%s" % [y, z, _player.is_on_floor()])
	print("ledge climb ok (feet y=%.3f z=%.2f)" % [y, z])

	# 3. A 2.5 m wall is out of reach: no climb (a jump is ~0.7 m).
	await _place(Vector3(20, 0, -1.1))
	_key(KEY_SPACE, true)
	var top := 0.0
	for i in 120:
		await physics_frame
		top = maxf(top, _player.global_position.y)
	_key(KEY_SPACE, false)
	if top > 1.0:
		return _fail("climbed (or flew up) a 2.5 m wall: highest feet y=%.2f" % top)
	print("wall too high ok (highest feet y=%.2f)" % top)

	# 3b. A body marked "no_climb" is never grabbed, even at 1.5 m.
	await _place(Vector3(60, 0, -1.1))
	_key(KEY_SPACE, true)
	top = 0.0
	for i in 120:
		await physics_frame
		top = maxf(top, _player.global_position.y)
	_key(KEY_SPACE, false)
	if top > 1.0:
		return _fail("climbed a no_climb crate: highest feet y=%.2f" % top)
	print("no_climb ok (highest feet y=%.2f)" % top)

	# 3b. Space at a 1.2 m low wall (too thin to stand on): over it and down the far side (#451).
	await _place(Vector3(70, 0, -1.1))
	_key(KEY_SPACE, true)
	await _ticks(8)
	_key(KEY_SPACE, false)
	await _ticks(120)
	if _player.global_position.z > -2.0 or absf(_player.global_position.y) > 0.05:
		return _fail("low wall: feet at y=%.2f z=%.2f (want on the floor past z=-2)" % [_player.global_position.y, _player.global_position.z])
	print("low wall ok (feet y=%.2f z=%.2f)" % [_player.global_position.y, _player.global_position.z])

	# 3c. A rail lying along the view on a scrap pile is not a ledge (#451): standing on the pile, Space only jumps.
	await _place(Vector3(80, 0.6, -1.6))
	_key(KEY_SPACE, true)
	top = 0.0
	for i in 90:
		await physics_frame
		top = maxf(top, _player.global_position.y)
	_key(KEY_SPACE, false)
	if absf(_player.global_position.y - 1.0) < 0.05 and _player.is_on_floor():
		return _fail("climbed onto a rail (feet y=%.2f)" % _player.global_position.y)
	print("rail ok (highest feet y=%.2f)" % top)

	# 4. Leaning next to a wall: the head stops short of the wall; the other way it goes the full 0.7 m. The view rolls.
	await _place(Vector3(30, 0, 0))
	_key(KEY_ALT, true)
	_key(KEY_D, true)
	await _ticks(40)
	var dx: float = _player.call("head_world_position").x - 30.0
	var roll: float = _player.get_node("Head").rotation.z as float
	if dx < 0.1 or dx > 0.37 or roll > -0.05:
		return _fail("lean right beside a wall: head %.2f m sideways (want 0.1 .. 0.37, wall face at 0.5), roll %.3f" % [dx, roll])
	var head_right := dx
	var walked: float = absf(_player.global_position.x - 30.0)
	if walked > 0.01:
		return _fail("Alt+D walked the body %.3f m (it should only lean)" % walked)
	_key(KEY_D, false)
	_key(KEY_A, true)
	await _ticks(60)
	dx = _player.call("head_world_position").x - 30.0
	if dx > -0.6 or dx < -0.75:
		return _fail("lean left in the open: head %.2f m sideways (want about -0.7)" % dx)
	print("lean ok (right next to wall %.2f m, left in the open %.2f m)" % [head_right, dx])

	# 5. Slide: sprint, then C. Further in one second than crouch-walking.
	await _place(Vector3(40, 0, 0))
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	await _ticks(36)
	var z0 := _player.global_position.z
	_key(KEY_C, true)
	if not bool(_player.get("_slide").get("active")):
		return _fail("C while sprinting did not start a slide")
	await _ticks(60)
	var slide_dist := z0 - _player.global_position.z
	_key(KEY_C, false)
	_release_all()
	await _place(Vector3(45, 0, 0))
	_key(KEY_C, true)  # crouch (toggle)
	await _ticks(5)
	z0 = _player.global_position.z
	_key(KEY_W, true)
	await _ticks(60)
	var crouch_dist := z0 - _player.global_position.z
	_release_all()
	if slide_dist < crouch_dist * 1.4:
		return _fail("slide went %.2f m in 1 s, crouch-walk %.2f m (want slide >= 1.4 x)" % [slide_dist, crouch_dist])
	print("slide ok (%.2f m vs crouch-walk %.2f m in 1 s)" % [slide_dist, crouch_dist])

	# 6. Coyote time: a jump 0.08 s after walking off a platform works; 0.2 s after does not.
	await _place(Vector3(50, 1.0, 0))
	_player.global_position = Vector3(53, 1.0, 0)  # off the edge, as if walked off
	await _ticks(5)
	_key(KEY_SPACE, true)
	await _ticks(1)
	_key(KEY_SPACE, false)
	var vy := _player.velocity.y
	if vy < 3.0:
		return _fail("no coyote jump 0.08 s after leaving the edge: velocity.y=%.2f" % vy)
	await _place(Vector3(50, 1.0, 0))
	_player.global_position = Vector3(53, 1.0, 0)
	await _ticks(13)
	_key(KEY_SPACE, true)
	await _ticks(1)
	_key(KEY_SPACE, false)
	if _player.velocity.y > 0.0:
		return _fail("jumped in mid-air 0.2 s after leaving the edge: velocity.y=%.2f" % _player.velocity.y)
	print("coyote ok (jump at 0.08 s: vy=%.2f, at 0.2 s: vy=%.2f)" % [vy, _player.velocity.y])

	print("MOVEMENT OK")
	quit(0)

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _started_ms > TIMEOUT_MS:
		_fail("timed out")
	return false
