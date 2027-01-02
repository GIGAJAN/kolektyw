# The steep stairs of the old signal box in depot 6 (#1310): 32 cm up, 31 cm deep. The body leaned on the second step before its middle
# was over the first one, and a walking player stood still there, also straight on.
#   godot --headless --path godot -s res://test/signal_box_stairs_test.gd --fixed-fps 60
# The real colliders of the signal box: up (straight, and slanted into the wall) and down, walking and sprinting, eight starts each. All the
# players walk at once, passing through each other. Then box steps that must stay walls. Prints "SIGNAL BOX STAIRS OK" (exit 0) or "... FAIL".
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const GameData := preload("res://scripts/game_data.gd")
const TOP := 3.2             # m: the upper floor
const STARTS := 8
const UP_TICKS := 130        # the slowest climb (45 degrees, walking) takes about 90
const MAX_CAM_STEP := 0.06   # m, camera height change in one tick while climbing (as in stairs_test.gd)

var _world: Node3D
var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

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
	_box(Vector3(0, -0.5, 0), Vector3(400, 1, 400))

# One player per start [position, yaw], all holding W (and Shift) for `ticks`. Per player: [highest feet, last position, biggest camera step].
func _walk(starts: Array, sprint: bool, ticks: int) -> Array:
	var players: Array[CharacterBody3D] = []
	for s: Array in starts:
		var p := PlayerScene.instantiate() as CharacterBody3D
		p.collision_layer = 0
		_world.add_child(p)
		p.global_position = s[0]
		p.rotation.y = s[1]
		players.append(p)
	for i in 20:
		await physics_frame
	var out := []
	var cam: Array[float] = []
	for p in players:
		out.append([p.global_position.y, Vector3.ZERO, 0.0])
		cam.append((p.get("_camera") as Camera3D).global_position.y)
	if sprint:
		Input.action_press("sprint")
	Input.action_press("move_forward")
	for t in ticks:
		await physics_frame
		for i in players.size():
			var y := (players[i].get("_camera") as Camera3D).global_position.y
			out[i][0] = maxf(out[i][0], players[i].global_position.y)
			out[i][2] = maxf(out[i][2], absf(y - cam[i]))
			cam[i] = y
	Input.action_release("move_forward")
	Input.action_release("sprint")
	for i in players.size():
		out[i][1] = players[i].global_position
		players[i].free()
	return out

func _signal_box() -> void:
	_new_world()
	var cfg: Dictionary = GameData.load_data("depot6/shells").duplicate()
	cfg["oldModels"] = {"nastawnia": cfg["oldModels"]["nastawnia"]}
	Depot6OldModels.build(_world, GameData.load_data("depot6/buildings")["ITEMS"], cfg)
	var at: Array = cfg["oldModels"]["nastawnia"]["at"]
	var mid := Vector3(at[0], 0, at[1])  # the stairs climb to -z from mid.z + 1.6, between the wall (x - 2.6) and the open side (x - 1.5)
	for sprint in [false, true]:
		var gait := "sprint" if sprint else "walk"
		for deg: float in [0.0, 30.0, 45.0]:
			var starts := []
			for k in STARTS:  # further right the head meets the upper floor: the opening in it ends above the edge of the stairs
				var x := -2.24 + 0.045 * k if deg == 0.0 else -2.2 + 0.07 * k
				starts.append([mid + Vector3(x, 0.01, 2.02 + 0.013 * k), deg_to_rad(deg)])
			var up := 0
			var cam := 0.0
			for r: Array in await _walk(starts, sprint, UP_TICKS):
				up += 1 if r[0] > TOP - 0.05 else 0
				cam = maxf(cam, r[2])
			print("signal box, %s, %d degrees into the wall: %d/%d on the upper floor, camera step %.1f cm" % [gait, deg, up, STARTS, cam * 100])
			_check(up == STARTS, "%s, %d degrees: only %d of %d got up" % [gait, deg, up, STARTS])
			_check(cam <= MAX_CAM_STEP, "%s, %d degrees: the camera jumps %.1f cm in one tick" % [gait, deg, cam * 100])
		var tops := []
		for k in STARTS:
			tops.append([mid + Vector3(-2.24 + 0.045 * k, TOP + 0.01, -1.9 - 0.02 * k), PI])
		var down := 0
		for r: Array in await _walk(tops, sprint, UP_TICKS):
			down += 1 if absf((r[1] as Vector3).y) < 0.05 else 0
		print("signal box, %s, down: %d/%d" % [gait, down, STARTS])
		_check(down == STARTS, "%s: only %d of %d got down" % [gait, down, STARTS])

# Steps along x, one pair per case: a second step that is too high, or that leaves no room for the foot on the first, is still a wall.
func _still_walls() -> void:
	var cases := [["0.32 m, then 0.45 m more", 0.32, 0.77, 0.31, 0.32], ["0.32 m, 0.8 m deep, then 0.45 m more", 0.32, 0.77, 0.8, 0.32], ["0.32 m, then 0.32 m more only 10 cm behind", 0.32, 0.64, 0.1, 0.0],
		["0.45 m", 0.45, 0.45, 0.31, 0.0]]
	_new_world()
	for i in cases.size():
		var c: Array = cases[i]
		_box(Vector3(i * 20.0, float(c[1]) * 0.5, -3.0 - float(c[3]) * 0.5), Vector3(10, c[1], c[3]))
		_box(Vector3(i * 20.0, float(c[2]) * 0.5, -5.0 - float(c[3])), Vector3(10, c[2], 4))
	for sprint in [false, true]:
		for deg: float in [0.0, 45.0]:
			var starts := []
			for i in cases.size():
				for k in STARTS:
					starts.append([Vector3(i * 20.0 - 1.0 + 0.1 * k, 0.01, -2.4 + 0.013 * k), -deg_to_rad(deg)])
			var got := await _walk(starts, sprint, 60)
			for i in cases.size():
				var top := 0.0
				for k in STARTS:
					top = maxf(top, got[i * STARTS + k][0])
				print("%s, %s, %d degrees: feet up to %.2f m" % [cases[i][0], "sprint" if sprint else "walk", deg, top])
				_check(top < float(cases[i][4]) + 0.05, "%s was climbed: feet at %.2f m" % [cases[i][0], top])

func _run() -> void:
	await process_frame
	Engine.set_meta("bob_scale", 0.0)  # only the camera's motion on the stairs counts
	await _signal_box()
	await _still_walls()
	if _fails.is_empty():
		print("SIGNAL BOX STAIRS OK")
		quit(0)
	else:
		print("SIGNAL BOX STAIRS FAIL: %s" % "; ".join(_fails))
		quit(1)
