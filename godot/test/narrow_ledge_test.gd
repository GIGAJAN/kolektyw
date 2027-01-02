# A ledge too narrow to stand on is not a step (#1302): the foundation sticking out under a wall lifted the player up to 0.25 m and
# dropped them again, over and over when rubbing along it. A ledge with room to stand on is still a step.
#   godot --headless --path godot -s res://test/narrow_ledge_test.gd --fixed-fps 60
# Box walls on a foundation, a pole on its footing, a kerb of 0.45 m, steps beside a side wall, and the unfinished hut of depot 6.
# Prints "NARROW LEDGE OK" (exit 0) or "NARROW LEDGE FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const GameData := preload("res://scripts/game_data.gd")

const LEDGE_H := 0.25
const TOO_NARROW := [0.03, 0.06, 0.09, 0.14, 0.2, 0.3]  # m in front of the wall: no room for the body (radius 0.35)
const ROOMY := [0.45, 0.8]
const ANGLES := [90.0, 75.0, 45.0, 20.0]  # degrees between the walking line and the wall (90 = straight at it)
const TICKS := 120
const MAX_LIFT := 0.02     # m: the feet above the floor
const WALL_Z := -5.0       # the wall's face; the ledge sticks out towards +z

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

func _new_world() -> void:
	if _world != null:
		_world.free()
	_world = Node3D.new()
	root.add_child(_world)
	_box(Vector3(0, -0.5, 0), Vector3(200, 1, 200))

func _spawn() -> void:
	_player = PlayerScene.instantiate() as CharacterBody3D
	_world.add_child(_player)

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

# Hold W (and Shift) from `from` along `dir`. Returns the highest feet (counted only inside `spot`, x and z, when given).
func _push(from: Vector3, dir: Vector3, sprint: bool, spot := Rect2()) -> float:
	_player.global_position = from
	_player.velocity = Vector3.ZERO
	_player.rotation.y = atan2(-dir.x, -dir.z)
	_player.set("_stamina", 1.0)
	_player.set("_winded", false)
	for i in 8:
		await physics_frame
	if sprint:
		Input.action_press("sprint")
	Input.action_press("move_forward")
	var top := 0.0
	for i in TICKS:
		await physics_frame
		var p := _player.global_position
		if not spot.has_area() or spot.has_point(Vector2(p.x, p.z)):
			top = maxf(top, p.y)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	return top

func _ledges() -> void:
	for deep: float in TOO_NARROW + ROOMY:
		_new_world()
		_box(Vector3(0, 1.25, WALL_Z - 0.5), Vector3(80, 2.5, 1))
		_box(Vector3(0, LEDGE_H * 0.5, WALL_Z + deep * 0.5), Vector3(80, LEDGE_H, deep))
		_spawn()
		var worst := 0.0
		for sprint in [false, true]:
			for deg: float in ANGLES:
				var a := deg_to_rad(deg)
				var got := await _push(Vector3(-15, 0.01, WALL_Z + deep + 0.6), Vector3(cos(a), 0, -sin(a)), sprint)
				var what := "ledge %.2f m deep, %d degrees, %s" % [deep, deg, "sprint" if sprint else "walk"]
				worst = maxf(worst, got)
				if deep in TOO_NARROW:
					_check(got <= MAX_LIFT, "%s: the feet rose %.3f m" % [what, got])
				else:
					_check(got > LEDGE_H - 0.01, "%s: not climbed, feet at most at %.3f m" % [what, got])
		print("ledge %.2f m deep: feet at most %.3f m up" % [deep, worst])

# The footing of an overhead-wire pole, from all sides and past its corners.
func _footing() -> void:
	_new_world()
	_box(Vector3(0, 0.11, 0), Vector3(0.72, 0.22, 0.72))
	_box(Vector3(0, 3, 0), Vector3(0.44, 6, 0.44))
	_spawn()
	var worst := 0.0
	for k in 12:
		var d := Vector3(sin(TAU * k / 12.0), 0, cos(TAU * k / 12.0))
		for off: float in [-0.4, 0.0, 0.4]:
			var got := await _push(-d * 1.6 + Vector3(d.z, 0, -d.x) * off + Vector3.UP * 0.01, d, false)
			worst = maxf(worst, got)
	print("pole footing: feet at most %.3f m up" % worst)
	_check(worst <= MAX_LIFT, "pole footing: the feet rose %.3f m" % worst)

# What must stay as it was: 0.45 m is a wall, and steps right beside a side wall are climbed also when rubbing along it.
func _still_steps() -> void:
	_new_world()
	_box(Vector3(0, 0.225, -6), Vector3(20, 0.45, 2))
	_spawn()
	for sprint in [false, true]:
		var got := await _push(Vector3(0, 0.01, -4), Vector3.FORWARD, sprint)
		_check(got < 0.05, "a 0.45 m kerb was climbed: %.3f m" % got)
	_new_world()
	for i in 6:
		_box(Vector3(0, 0.17 * (i + 1) * 0.5, -2.0 - 0.29 * i - 2.5), Vector3(3, 0.17 * (i + 1), 5))
	_box(Vector3(2, 2, -4), Vector3(1, 4, 20))
	_spawn()
	for deg: float in [0.0, 20.0, 45.0]:
		var got := await _push(Vector3(1.1, 0.01, -1.2), Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(deg)), false)
		print("steps beside a wall, %d degrees into it: feet up to %.2f m" % [deg, got])
		_check(got > 1.0, "steps beside a wall, %d degrees into it: feet only up to %.2f m" % [deg, got])

# A roof valley of the halls: a slope running down to a kerb too narrow to stand on, with a wall behind it. The body is wedged between
# the slope and the kerb; the kerb must go on holding it, or the camera trembles by several millimetres a tick.
func _valley() -> void:
	_new_world()
	var slope := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(80, 1, 8)
	c.shape = s
	slope.add_child(c)
	slope.rotation.x = -deg_to_rad(22.0)  # it climbs away from the wall, towards +z
	slope.position = Vector3(0, 1, 0) + slope.basis * Vector3(0, -0.5, 4)
	_world.add_child(slope)
	_box(Vector3(0, 0.64, -0.2), Vector3(80, 1.28, 0.4))      # the kerb, 0.28 m above the foot of the slope, 0.1 m in front of the wall
	_box(Vector3(0, 1.5, -0.6), Vector3(80, 3, 1))
	_spawn()
	_player.global_position = Vector3(-20, 1.9, 2)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = -deg_to_rad(45.0)
	Input.action_press("move_forward")
	var moved := 0.0
	var last := 0.0
	for i in 260:
		await physics_frame
		var y := _player.global_position.y
		if i >= 100:
			moved += absf(y - last)
		last = y
	Input.action_release("move_forward")
	print("roof valley: the feet moved %.3f m up and down in %d ticks, ended at x %.1f" % [moved, 160, _player.global_position.x])
	_check(moved < 0.03, "roof valley: the feet tremble, %.3f m in all" % moved)
	_check(_player.global_position.x > -14.0, "roof valley: stuck at x %.1f" % _player.global_position.x)

# The place it was seen in: the brick hut on its 0.25 m foundation, built from its own numbers. Along its front wall and its low
# back wall; where the foundation is bare, it really can be stepped on.
func _hut() -> void:
	_new_world()
	var d: Dictionary = GameData.load_data("depot6/infra")
	for s: Array in Depot6Infra.hut_solids(d):
		_box(Vector3(s[0] + s[1], s[2] + s[3], s[4] + s[5]) * 0.5, Vector3(s[1] - s[0], s[3] - s[2], s[5] - s[4]))
	_spawn()
	var mid := Vector3(float(d["hut"]["at"][0]), 0.01, float(d["hut"]["at"][1]))
	var worst := 0.0
	for sprint in [false, true]:
		for side: float in [3.7, 1.9]:  # outside and inside the front wall
			for part: Vector2 in [Vector2(-3.0, -1.2), Vector2(0.95, 3.1)]:  # left and right of the doorway
				for deg: float in [0.0, 30.0, -30.0, 60.0, -60.0]:
					var into := Vector3(0, 0, -1 if side > 2.7 else 1).rotated(Vector3.UP, deg_to_rad(deg))
					var got := await _push(mid + Vector3((part.x + part.y) * 0.5, 0, side), into, sprint,
						Rect2(mid.x + part.x, mid.z + 1.5, part.y - part.x, 3.0))
					worst = maxf(worst, got)
		# The low back wall (0.6-1 m) from outside: the ledge in front of it is 3 cm deep, the wall itself less than a step above the ledge.
		for x: float in [-3.8, -3.3, -2.8, -2.0, -0.4, 1.2, 3.0]:
			for deg: float in [0.0, 30.0, -30.0, 60.0, -60.0]:
				var into := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(deg))
				worst = maxf(worst, await _push(mid + Vector3(x, 0, -4.1), into, sprint, Rect2(mid.x - 4.2, mid.z - 5.0, 8.4, 3.0)))
	print("the hut in depot 6: feet at most %.3f m up" % worst)
	_check(worst <= MAX_LIFT, "the hut in depot 6: the feet rose %.3f m" % worst)

func _run() -> void:
	await process_frame
	await _ledges()
	await _footing()
	await _still_steps()
	await _valley()
	await _hut()
	if _fails.is_empty():
		print("NARROW LEDGE OK")
		quit(0)
	else:
		print("NARROW LEDGE FAIL: %s" % "; ".join(_fails))
		quit(1)
