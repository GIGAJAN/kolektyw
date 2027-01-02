# At the foot of steps, rubbing steeply along a side wall, the player keeps sliding and gets onto the step (#1301).
# The step was felt along the looking line, which ends in the wall, so the body jammed on the first step and stood still.
#   godot --headless --path godot -s res://test/stairs_foot_wall_test.gd --fixed-fps 60
# Nor does the camera shake when the body is wedged there.
# Box steps beside a wall, a high kerb beside a waist-high rail, and the real stairs of the cellar.
# Prints "STAIRS FOOT WALL OK" (exit 0) or "STAIRS FOOT WALL FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")

const ANGLES := [80.0, 85.0]   # degrees between the walking line and the wall (90 = straight at it)
const STANDS := 0.1            # m/s along the wall: slower than this is standing still
const MAX_STAND := 15          # ticks (0.25 s)
const ACCEL_TICKS := 12        # the first ticks after pressing W do not count
const MIN_SHARE := 0.8         # of the speed along the wall that the angle gives (4 m/s * cos)
const MAX_BOUNCES := 4         # times the camera turns between up and down by more than BOUNCE in 2.5 s
const BOUNCE := 0.004          # m in one tick
const FOOT_Z := -2.0           # the first riser; the steps climb towards -z
const WALL_X := 1.5            # the wall's face

var _world: Node3D
var _player: CharacterBody3D
var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _box(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	_world.add_child(b)

# `steps` steps of `rise` x 0.29 m climbing towards -z beside something on the side `side`: a "wall", a "low" one, a "rail" 1 m up, or a
# wall of "two" boxes that meet at the height of the top step (the engine then reports the contact low down, at the seam).
func _build(rise: float, steps: int, side: float, beside: String) -> void:
	if _world != null:
		_world.free()
	_world = Node3D.new()
	root.add_child(_world)
	_box(Vector3(0, -0.5, 0), Vector3(40, 1, 40))
	for i in steps:
		_box(Vector3(0, rise * 0.5 * (i + 1), FOOT_Z - 0.29 * i - 2.0), Vector3(3, rise * (i + 1), 4))
	if beside == "rail":
		_box(Vector3((WALL_X + 0.05) * side, 1.0, -4), Vector3(0.1, 0.1, 20))
	elif beside == "low":
		_box(Vector3((WALL_X + 0.5) * side, 0.225, -4), Vector3(1, 0.45, 20))
	else:
		var seam := rise * steps if beside == "two" else 0.0
		if seam > 0.0:
			_box(Vector3((WALL_X + 0.5) * side, seam * 0.5, -4), Vector3(1, seam, 20))
		_box(Vector3((WALL_X + 0.5) * side, seam + 2.0, -4), Vector3(1, 4, 20))
	_player = PlayerScene.instantiate() as CharacterBody3D
	_world.add_child(_player)

# Holds W from `at` at `deg` to the wall for `goal` metres along it. `along`: the way up, `out`: into the wall.
func _rub(tag: String, at: Vector3, along: Vector3, out: Vector3, deg: float, goal: float, rise: float) -> void:
	var d := along * cos(deg_to_rad(deg)) + out * sin(deg_to_rad(deg))
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.rotation.y = atan2(-d.x, -d.z)
	for i in 20:
		await physics_frame
	var from := _player.global_position
	var last := from
	var stands := 0
	var longest := 0
	var ticks := 0
	var want := 4.0 * cos(deg_to_rad(deg))
	Input.action_press("move_forward")
	while (last - from).dot(along) < goal and ticks < 2.0 * 60.0 * goal / want and longest < 60:
		await physics_frame
		ticks += 1
		var p := _player.global_position
		stands = stands + 1 if ticks > ACCEL_TICKS and (p - last).dot(along) * 60.0 < STANDS else 0
		longest = maxi(longest, stands)
		last = p
	Input.action_release("move_forward")
	var speed := (last - from).dot(along) * 60.0 / ticks
	var up := last.y - from.y
	print("%s, %d deg: %.2f m/s along the wall (want about %.2f), longest stop %d ticks, %.2f m up" % [tag, deg, speed, want, longest, up])
	if longest > MAX_STAND:
		_fails.append("%s, %d deg: stands still %.2f m along the wall" % [tag, deg, (last - from).dot(along)])
	elif speed < want * MIN_SHARE:
		_fails.append("%s, %d deg: %.2f m/s along the wall" % [tag, deg, speed])
	elif up < rise * 0.9:
		_fails.append("%s, %d deg: only %.2f m up, not on the step" % [tag, deg, up])

# Pushing into `deg` for 2.5 s beside the steps of the last _build: the camera may rise, but it does not shake up and down.
func _calm(tag: String, deg: float) -> void:
	_player.global_position = Vector3(WALL_X - 0.4, 0.01, FOOT_Z + 0.5)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = -deg_to_rad(deg)
	for i in 30:
		await physics_frame
	var cam: Camera3D = _player.get("_camera")
	var last := cam.global_position.y
	var way := 0
	var bounces := 0
	Input.action_press("move_forward")
	for i in 150:
		await physics_frame
		var dy := cam.global_position.y - last
		last = cam.global_position.y
		if absf(dy) > BOUNCE:
			if way != 0 and way != int(signf(dy)):
				bounces += 1
			way = int(signf(dy))
	Input.action_release("move_forward")
	print("%s, %d deg: the camera turned up/down %d times" % [tag, deg, bounces])
	if bounces > MAX_BOUNCES:
		_fails.append("%s, %d deg: the camera shakes (%d turns)" % [tag, deg, bounces])

# Straight at the wall: still standing, neither drifting nor climbing.
func _head_on(side: float) -> void:
	_player.global_position = Vector3((WALL_X - 0.4) * side, 0.01, FOOT_Z + 0.36)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = atan2(-side, 0.0)
	for i in 20:
		await physics_frame
	var from := _player.global_position
	Input.action_press("move_forward")
	for i in 120:
		await physics_frame
	Input.action_release("move_forward")
	var drift := absf(_player.global_position.z - from.z)
	print("straight at the wall: drift %.3f m" % drift)
	if drift > 0.05:
		_fails.append("straight at the wall: drift %.3f m" % drift)

func _run() -> void:
	await process_frame
	Engine.set_meta("bob_scale", 0.0)  # after Menu has applied the settings: the head bob is its own effect
	for side: float in [1.0, -1.0]:
		for what: Array in [["steps 17 cm", 0.17, 4, "wall"], ["kerb 38 cm", 0.38, 1, "wall"],
				["kerb 30 cm by a rail", 0.30, 1, "rail"], ["steps 27 cm, wall in two parts", 0.27, 2, "two"]]:
			_build(what[1], what[2], side, what[3])
			for deg: float in ANGLES:
				await _rub("%s, %s" % [what[0], "right" if side > 0.0 else "left"], Vector3((WALL_X - 0.4) * side, 0.01, FOOT_Z + 0.5),
					Vector3.FORWARD, Vector3.RIGHT * side, deg, 0.9, what[1])
		await _head_on(side)
	# A post standing in the corner of the steps and the wall, and a wall just higher than a step.
	_build(0.17, 4, 1.0, "wall")
	_box(Vector3(1.42, 1, -2.6), Vector3(0.16, 2, 0.16))
	for deg: float in [60.0, 75.0, 80.0, 85.0]:
		await _calm("post in the corner", deg)
	_build(0.17, 3, 1.0, "low")
	for deg: float in [80.0, 88.0]:
		await _calm("wall 45 cm high", deg)
	_world.free()
	_world = null
	var places := root.get_node("Places")
	places.autostart = false
	places.current = "cellar"
	var cellar := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(cellar)
	current_scene = cellar
	for i in 6:
		await physics_frame
	_player = cellar.get_node("Player") as CharacterBody3D
	for deg: float in ANGLES:
		await _rub("cellar stairs", Vector3(4.95, 0.02, 5.63), Vector3.RIGHT, Vector3.BACK, deg, 0.9, 0.17)
	if _fails.is_empty():
		print("STAIRS FOOT WALL OK")
		quit(0)
	else:
		print("STAIRS FOOT WALL FAIL: %s" % "; ".join(_fails))
		quit(1)
