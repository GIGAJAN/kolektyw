# Walking almost straight into a wall slides along it (#1241): Godot by default does not slide within 15 degrees of
# head-on (wall_min_slide_angle), so at 80 degrees the player stood dead still. A flat floor and one long wall.
#   godot --headless --path godot -s res://test/wall_slide_test.gd --fixed-fps 60
# Prints "WALL SLIDE OK" (exit 0) or "WALL SLIDE FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")

const AT_80_MIN := 0.5     # m/s along the wall at 80 degrees (geometry: 4.0 * cos 80 = 0.69)
const AT_45 := 2.83        # m/s along it at 45 degrees before the fix: must stay within 10 %
const HEAD_ON_DRIFT := 0.05  # m sideways in 1 s walking straight at the wall

var _player: CharacterBody3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false  # key presses count at once
	var world := Node3D.new()
	root.add_child(world)
	_box(world, Vector3(0, -0.5, 0), Vector3(400, 1, 400))   # floor, top at y = 0
	_box(world, Vector3(0, 1.5, -10.5), Vector3(80, 3, 1))   # wall, face at z = -10
	_player = PlayerScene.instantiate() as CharacterBody3D
	world.add_child(_player)
	_run()

func _box(world: Node3D, at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	world.add_child(b)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _key_w(pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_W
	ev.keycode = KEY_W
	ev.pressed = pressed
	Input.parse_input_event(ev)

# Walks at `deg` to the wall (90 = straight at it); returns how far the player went along it in the second second.
func _walk(deg: float) -> float:
	_key_w(false)
	_player.global_position = Vector3(0, 0, -9.1)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = -deg_to_rad(90.0 - deg)
	await _ticks(30)
	_key_w(true)
	await _ticks(60)
	var from := _player.global_position
	await _ticks(60)
	var to := _player.global_position
	_key_w(false)
	if to.z > -9.5:   # never reached the wall: the numbers would mean nothing
		return -1.0
	return absf(to.x - from.x)

func _run() -> void:
	await _ticks(10)
	var at80: float = await _walk(80.0)
	var at45: float = await _walk(45.0)
	var head_on: float = await _walk(90.0)
	print("along the wall: 80 deg %.2f m/s, 45 deg %.2f m/s; head-on drift %.3f m" % [at80, at45, head_on])
	var fails: Array[String] = []
	if at80 < AT_80_MIN:
		fails.append("80 deg: %.2f m/s along the wall (want >= %.2f)" % [at80, AT_80_MIN])
	if absf(at45 - AT_45) > AT_45 * 0.1:
		fails.append("45 deg: %.2f m/s (was %.2f)" % [at45, AT_45])
	if head_on < 0.0 or head_on > HEAD_ON_DRIFT:
		fails.append("straight at the wall: drift %.3f m (want 0..%.2f)" % [head_on, HEAD_ON_DRIFT])
	if fails.is_empty():
		print("WALL SLIDE OK")
		quit(0)
	else:
		print("WALL SLIDE FAIL: %s" % "; ".join(fails))
		quit(1)
