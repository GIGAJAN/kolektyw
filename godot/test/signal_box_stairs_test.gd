# The stairs of the old signal box in depot 6 (#1310): 11 steps, 29 cm up, 34 cm deep. They were 32 cm up and 31 cm deep: the body leaned
# on the second step before its middle was over the first one, and a walking player stood still there, also straight on.
#   godot --headless --path godot -s res://test/signal_box_stairs_test.gd --fixed-fps 60
# The real colliders of the signal box: up (straight, and slanted into the wall), up with stops, and down, walking and sprinting, eight starts
# each over the whole width of the steps. All the players walk at once, passing through each other. Then box steps that must stay walls. Prints "SIGNAL BOX STAIRS OK" (exit 0) or "... FAIL".
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const GameData := preload("res://scripts/game_data.gd")
const TOP := 3.2             # m: the upper floor
const STARTS := 8
const UP_TICKS := 150        # the slowest climb (50 degrees, walking) takes about 110
const SINK := 0.08           # m: the camera may settle this much after W is let go (2 cm on the steps, up to 7 at the foot; it was 18)
const MAX_DROP := 0.25       # m in one tick: the last step of a sprint down (20 cm; walking down has none)
const MAX_CAM_STEP := 0.06   # m, camera height change in one tick while climbing (as in stairs_test.gd)
const TREMBLE := 0.004       # m in one tick: smaller moves of the camera do not show
const MAX_TURNS := 4         # times the camera may turn between going up and going down during one climb
const MAX_TURNS_STEEP := 14  # the same while pushing almost along the wall for 4 s (an endless tremble gave 40 and more)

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

# One player per start [position, yaw], all holding W (and Shift) for `ticks`. Per player: [highest feet, last position, biggest
# camera step, times the camera turned between up and down].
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
	var way: Array[float] = []
	for p in players:
		out.append([p.global_position.y, Vector3.ZERO, 0.0, 0])
		way.append(0.0)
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
			if absf(y - cam[i]) > TREMBLE:
				out[i][3] += 1 if way[i] * (y - cam[i]) < 0.0 else 0
				way[i] = y - cam[i]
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
		for deg: float in [0.0, 15.0, 30.0, 45.0, 50.0]:
			var starts := []
			for k in STARTS:  # on the right the head passes the edge of the upper floor: the opening there is 40 cm wider than the steps, more than half a body
				starts.append([mid + Vector3(-2.24 + 0.105 * k, 0.01, 2.02 + 0.013 * k), deg_to_rad(deg)])
			var up := 0
			var cam := 0.0
			var turns := 0
			for r: Array in await _walk(starts, sprint, UP_TICKS):
				up += 1 if r[0] > TOP - 0.05 else 0
				cam = maxf(cam, r[2])
				turns = maxi(turns, r[3])
			print("signal box, %s, %d degrees into the wall: %d/%d on the upper floor, camera step %.1f cm, %d turns" % [gait, deg, up, STARTS, cam * 100, turns])
			_check(up == STARTS, "%s, %d degrees: only %d of %d got up" % [gait, deg, up, STARTS])
			_check(cam <= MAX_CAM_STEP, "%s, %d degrees: the camera jumps %.1f cm in one tick" % [gait, deg, cam * 100])
			_check(turns <= MAX_TURNS, "%s, %d degrees: the camera trembles, %d turns" % [gait, deg, turns])
		# Almost along the wall nobody has to get up, but the camera must not tremble on and on halfway.
		var steep := []
		for deg: float in [60.0, 65.0, 70.0]:
			for k in STARTS:
				steep.append([mid + Vector3(-2.2 + 0.13 * k, 0.01, 1.97 + 0.011 * k), deg_to_rad(deg)])
		var worst := 0
		for r: Array in await _walk(steep, sprint, 240):
			worst = maxi(worst, r[3])
		print("signal box, %s, 60-70 degrees into the wall: the camera turned at most %d times" % [gait, worst])
		_check(worst <= MAX_TURNS_STEEP, "%s, 60-70 degrees: the camera trembles, %d turns" % [gait, worst])
		var tops := []
		for k in STARTS:
			tops.append([mid + Vector3(-2.24 + 0.105 * k, TOP + 0.01, -2.1 - 0.015 * k), PI])
		var down := 0
		var drop := 0.0
		for r: Array in await _walk(tops, sprint, UP_TICKS):
			down += 1 if absf((r[1] as Vector3).y) < 0.05 else 0
			drop = maxf(drop, r[2])
		print("signal box, %s, down: %d/%d, camera step %.1f cm" % [gait, down, STARTS, drop * 100])
		_check(drop <= (MAX_DROP if sprint else MAX_CAM_STEP), "%s, down: the camera drops %.1f cm in one tick" % [gait, drop * 100])
		_check(down == STARTS, "%s: only %d of %d got down" % [gait, down, STARTS])

	# Up with stops: W for a quarter of a second, then hands off. The feet must stay where they stopped.
	var halts := []
	for deg: float in [0.0, 15.0, 30.0, 45.0, 50.0]:
		for k in STARTS:
			halts.append([mid + Vector3(-2.24 + 0.105 * k, 0.01, 2.0 + 0.017 * k), deg_to_rad(deg)])
	var sink := await _stop_and_go(halts, 11)
	print("signal box, walk, stopping 11 times on the way up: the camera sank at most %.1f cm after a stop" % (sink * 100))
	_check(sink <= SINK, "stopping on the stairs: the camera sank %.1f cm" % (sink * 100))

# All players walk for 15 ticks and stand for 35, `times` over. Returns how far the camera sank at most after one stop.
func _stop_and_go(starts: Array, times: int) -> float:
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
	var worst := 0.0
	for n in times:
		Input.action_press("move_forward")
		for t in 15:
			await physics_frame
		Input.action_release("move_forward")
		var high: Array[float] = []
		for p in players:
			high.append((p.get("_camera") as Camera3D).global_position.y)
		for t in 35:
			await physics_frame
			for i in players.size():
				var y := (players[i].get("_camera") as Camera3D).global_position.y
				high[i] = maxf(high[i], y)
				worst = maxf(worst, high[i] - y)
	for p in players:
		_check(p.global_position.y > TOP - 0.05, "walking with stops: feet only at %.2f m" % p.global_position.y)
		p.free()
	return worst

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
