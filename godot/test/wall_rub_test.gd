# Rubbing along a wall keeps the feet on the floor and the camera level (#1248): Godot's floor snap sometimes dropped the
# body up to 0.2 m under the floor for one tick, and the camera blinked. 30 s along one long wall at each angle.
#   godot --headless --path godot -s res://test/wall_rub_test.gd --fixed-fps 60
# Prints "WALL RUB OK" (exit 0) or "WALL RUB FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")

const ANGLES := [45.0, 60.0, 80.0, 90.0]  # degrees between the walking line and the wall (90 = straight at it)
const TICKS := 1800        # 30 s at 60 ticks
const MAX_OFF := 0.02      # m: feet under the floor, and the camera away from its height
const FACE_Z := -10.0      # the wall's face

var _player: CharacterBody3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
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

func _run() -> void:
	await process_frame
	Engine.set_meta("bob_scale", 0.0)  # after Menu has applied the settings: the head bob is its own effect
	var world := Node3D.new()
	root.add_child(world)
	_box(world, Vector3(0, -0.5, 0), Vector3(400, 1, 400))             # floor, top at y = 0
	_box(world, Vector3(0, 1.5, FACE_Z - 0.5), Vector3(300, 3, 1))
	_player = PlayerScene.instantiate() as CharacterBody3D
	world.add_child(_player)
	var cam: Camera3D = _player.get("_camera")
	var fails: Array[String] = []
	for deg: float in ANGLES:
		_player.global_position = Vector3(0, 0, FACE_Z + 0.9)
		_player.velocity = Vector3.ZERO
		_player.rotation.y = -deg_to_rad(90.0 - deg)
		await _ticks(40)
		var cam_y := cam.global_position.y
		var deep := 0.0
		var cam_off := 0.0
		var under := 0
		Input.action_press("move_forward")
		for i in TICKS:
			await physics_frame
			var y := _player.global_position.y
			deep = maxf(deep, -y)
			under += 1 if y < -MAX_OFF else 0
			cam_off = maxf(cam_off, absf(cam.global_position.y - cam_y))
		Input.action_release("move_forward")
		var gap := _player.global_position.z - FACE_Z
		print("%d deg: feet at most %.3f m under the floor (%d ticks too deep), camera off by %.3f m" % [deg, deep, under, cam_off])
		if gap > 0.5:   # never reached the wall: the numbers would mean nothing
			fails.append("%d deg: %.2f m from the wall" % [deg, gap])
		if deep > MAX_OFF:
			fails.append("%d deg: feet %.3f m under the floor" % [deg, deep])
		if cam_off > MAX_OFF:
			fails.append("%d deg: camera off by %.3f m" % [deg, cam_off])
	if fails.is_empty():
		print("WALL RUB OK")
		quit(0)
	else:
		print("WALL RUB FAIL: %s" % "; ".join(fails))
		quit(1)
