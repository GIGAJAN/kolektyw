extends SceneTree
# Walking and sprinting on stairs (#878): no jams, speed kept going up, feet kept down going down, a smooth camera.
#   godot --headless --fixed-fps 60 --path godot -s res://test/stairs_test.gd   -> STAIRS OK
# Synthetic box stairs (rise x going, 8 steps), 20 start distances each, walking and sprinting, up and down; then the
# real stairs of the cellar and of depot 6, then the flights with pipe railings again, rubbing along the railing.
# `-- synthetic`, `-- real` or `-- rails` runs one part. A table of the numbers is printed.

const GameData := preload("res://scripts/game_data.gd")

const SIZES := [[0.15, 0.25], [0.17, 0.29], [0.18, 0.28], [0.20, 0.30]]
const STEPS := 8
const STARTS := 20
const FIRST_Z := -2.0          # the first riser of a synthetic flight; it climbs towards -z
const JAM_SPEED := 0.5         # m/s; slower than this for longer than JAM_TICKS while a move key is held = a jam
const JAM_TICKS := 15          # 0.25 s at 60 ticks
const ACCEL_TICKS := 12        # the first ticks after pressing W do not count
const MAX_LAG := 0.10          # m, the camera behind the body's height
const MAX_CAM_STEP := 0.06     # m, camera height change in one tick
const MIN_UP := 0.80           # of the flat speed of that gait
const MIN_GROUNDED := 0.95     # share of the ticks on the way down

var _world: Node3D
var _player: CharacterBody3D
var _cfg: Dictionary
var _fails: Array[String] = []

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _box(pos: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = pos
	_world.add_child(b)

func _grounded() -> bool:
	return bool(_player.call("is_grounded")) if _player.has_method("is_grounded") else _player.is_on_floor()

func _new_world() -> void:
	if _world != null:
		_world.free()
	_world = Node3D.new()
	root.add_child(_world)
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))

func _spawn() -> void:
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_world.add_child(_player)

func _release() -> void:
	Input.action_release("move_forward")
	Input.action_release("sprint")

# Put the player at `at` facing `yaw`, let it settle, then hold W (and Shift) until `done` says so. Returns the numbers.
func _walk(at: Vector3, yaw: float, sprint: bool, done: Callable, max_ticks: int) -> Dictionary:
	_release()
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.rotation.y = yaw
	_player.set("_stamina", 1.0)
	_player.set("_winded", false)
	await _ticks(25)
	if sprint:
		Input.action_press("sprint")
	Input.action_press("move_forward")
	var cam: Camera3D = _player.get("_camera")
	var eye: float = float(_cfg["eyeHeight"])
	var res := {"jam": false, "lag": 0.0, "cam": 0.0, "ticks": 0, "grounded": 0, "trace": [], "done": false}
	var slow := 0
	var last := _player.global_position
	var last_cam := cam.global_position.y
	for n in max_ticks:
		await physics_frame
		var p := _player.global_position
		var speed := Vector2(p.x - last.x, p.z - last.z).length() * Engine.physics_ticks_per_second
		slow = slow + 1 if n >= ACCEL_TICKS and speed < JAM_SPEED else 0
		if slow > JAM_TICKS:
			res["jam"] = true
			break
		var cy := cam.global_position.y
		res["lag"] = maxf(res["lag"], absf(cy - p.y - eye))
		res["cam"] = maxf(res["cam"], absf(cy - last_cam))
		res["trace"].append([p, _grounded(), n])
		last = p
		last_cam = cy
		if done.call(p):
			res["done"] = true
			break
	_release()
	return res

# One flight of box stairs of rise r and going t: flat floor, STEPS steps towards -z, a long landing.
func _stairs(r: float, t: float) -> void:
	_new_world()
	for i in STEPS:
		_box(Vector3(0, r * 0.5 * (i + 1), FIRST_Z - t * i - t * 0.5), Vector3(3, r * (i + 1), t))
	_box(Vector3(0, r * STEPS * 0.5, FIRST_Z - t * STEPS - 5.0), Vector3(3, r * STEPS, 10))
	_spawn()

func _synthetic() -> void:
	print("rise x going | gait | way  | jams | up speed %% | on floor %% | camera lag cm | camera step cm")
	for shape: Array in SIZES:
		var r: float = shape[0]
		var t: float = shape[1]
		_stairs(r, t)
		await _ticks(5)
		var run := t * STEPS
		var top := r * STEPS
		for gait: Array in [["walk", false], ["sprint", true]]:
			var flat: float = float(_cfg["runSpeed" if gait[1] else "walkSpeed"])
			for way in ["up", "down"]:
				var jams := 0
				var lag := 0.0
				var cam := 0.0
				var up_sum := 0.0
				var up_n := 0
				var ground := 0
				var total := 0
				for k in STARTS:
					var res: Dictionary
					if way == "up":
						res = await _walk(Vector3(0, 0.01, -0.5 + k * 0.0131), 0.0, gait[1],
							func(p: Vector3) -> bool: return p.z < FIRST_Z - run - 0.6, 600)
					else:
						res = await _walk(Vector3(0, top + 0.01, FIRST_Z - run - 1.5 + k * 0.0131), PI, gait[1],
							func(p: Vector3) -> bool: return p.z > FIRST_Z + 0.9, 600)
					jams += 1 if res["jam"] or not res["done"] else 0
					lag = maxf(lag, res["lag"])
					cam = maxf(cam, res["cam"])
					var first := -1
					var lastn := -1
					var z0 := 0.0
					var z1 := 0.0
					for row: Array in res["trace"]:
						var p: Vector3 = row[0]
						if p.z <= FIRST_Z + 0.3 and p.z >= FIRST_Z - run:  # on the flight
							total += 1
							ground += 1 if row[1] else 0
						if p.z < FIRST_Z and p.z > FIRST_Z - run:
							if first < 0:
								first = row[2]
								z0 = p.z
							lastn = row[2]
							z1 = p.z
					if first >= 0 and lastn > first:
						up_sum += absf(z0 - z1) / ((lastn - first) / float(Engine.physics_ticks_per_second))
						up_n += 1
				var up := up_sum / maxi(up_n, 1) / flat
				var on := ground / float(maxi(total, 1))
				print("%2.0fx%2.0f cm | %-6s | %-4s | %d/%d | %s | %s | %.1f | %.1f" % [r * 100, t * 100, gait[0], way, jams, STARTS,
					"%.0f" % (up * 100) if way == "up" else "-", "%.1f" % (on * 100) if way == "down" else "-", lag * 100, cam * 100])
				var tag := "%2.0fx%2.0f %s %s" % [r * 100, t * 100, gait[0], way]
				_check(jams == 0, "%s: %d jams" % [tag, jams])
				if way == "up":
					_check(up >= MIN_UP, "%s: %.0f%% of the flat speed" % [tag, up * 100])
				else:
					_check(on >= MIN_GROUNDED, "%s: on the floor %.1f%% of the ticks" % [tag, on * 100])
				_check(lag <= MAX_LAG, "%s: the camera lags %.1f cm" % [tag, lag * 100])
				_check(cam <= MAX_CAM_STEP, "%s: the camera jumps %.1f cm in one tick" % [tag, cam * 100])

# A step higher than stepHeight is a wall: walking and sprinting at it never climbs.
func _too_high() -> void:
	_new_world()
	_box(Vector3(0, 0.225, -4.0), Vector3(4, 0.45, 2))
	_spawn()
	await _ticks(5)
	for sprint in [false, true]:
		var res: Dictionary = await _walk(Vector3(0, 0.01, -0.5), 0.0, sprint, func(_p: Vector3) -> bool: return false, 120)
		var y := _player.global_position.y
		print("0.45 m box, %s: feet at %.3f, z %.2f" % ["sprint" if sprint else "walk", y, _player.global_position.z])
		_check(y < 0.05, "a 0.45 m box was climbed (%s): feet %.2f" % ["sprint" if sprint else "walk", y])

# The stairs in the game: the cellar's concrete steps and every flight of depot 6, up and down, walking and sprinting.
func _real(tag: String, lo: Vector3, hi: Vector3, start_back: float, end_past: float) -> void:
	var u := Vector2(hi.x - lo.x, hi.z - lo.z).normalized()
	var from := Vector3(lo.x - u.x * start_back, lo.y + 0.05, lo.z - u.y * start_back)
	var to := Vector3(hi.x + u.x * end_past, hi.y + 0.05, hi.z + u.y * end_past)
	for sprint in [false, true]:
		for way in ["up", "down"]:
			var a := from if way == "up" else to
			var b := to if way == "up" else from
			var d := Vector2(b.x - a.x, b.z - a.z)
			var res: Dictionary = await _walk(a, atan2(-d.x, -d.y), sprint,
				func(p: Vector3) -> bool: return Vector2(p.x - a.x, p.z - a.z).dot(d) >= d.length_squared() - 0.3 * d.length(), 900)
			var p := _player.global_position
			var ok: bool = res["done"] and not res["jam"] and absf(p.y - b.y) < 0.35
			var ground := 0
			for row: Array in res["trace"]:
				ground += 1 if row[1] else 0
			print("%s %s %s: %s, on floor %.0f%%, camera lag %.1f cm, step %.1f cm" % [tag, "sprint" if sprint else "walk", way,
				"ok" if ok else "JAM / FAILED at %s" % p, 100.0 * ground / maxi(res["trace"].size(), 1), res["lag"] * 100, res["cam"] * 100])
			_check(ok, "%s %s %s: ended at %s" % [tag, "sprint" if sprint else "walk", way, p])

func _place(id: String) -> Node3D:
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = id
	var place := (load("res://scenes/places/%s.tscn" % id) as PackedScene).instantiate() as Node3D
	root.add_child(place)
	current_scene = place
	await _ticks(6)
	_player = place.get_node("Player") as CharacterBody3D
	return place

func _real_stairs() -> void:
	if _world != null:
		_world.free()
		_world = null
	var cellar := await _place("cellar")
	await _real("cellar stairs", Vector3(5.4, 0.0, 5.2), Vector3(7.36, 1.4, 5.2), 0.9, 0.6)
	cellar.free()
	var depot := await _place("depot6")
	for st: Dictionary in depot.levels["stairs"]:
		await _real("depot6 " + str(st["id"]), st["lo"], st["hi"], 0.6, 0.4)

# Rubbing along the pipe railings of depot 6, pushing into them at a slant: never stopped by them, not even at their ends.
func _along_rails() -> void:
	if _world != null:
		_world.free()
		_world = null
	var depot := await _place("depot6")
	for g in ["guard", "dog"]:  # nobody may stand in the way
		for n in get_nodes_in_group(g):
			n.process_mode = Node.PROCESS_MODE_DISABLED
	for st: Dictionary in depot.levels["stairs"]:
		var lo: Vector3 = st["lo"]
		var hi: Vector3 = st["hi"]
		var run := Vector2(hi.x - lo.x, hi.z - lo.z).length()
		var u := Vector3(hi.x - lo.x, 0, hi.z - lo.z) / run
		var sides := {}
		for r: Dictionary in st.get("rails", []):
			sides[float(r["side"])] = true
		for side: float in sides:
			var out := Vector3(-u.z, 0, u.x) * side
			var off := float(st["w"]) * 0.5 - float(_cfg["radius"]) - 0.08
			for sprint in [false, true]:
				for way in ["up", "down"]:
					for slant: float in [10.0, 20.0]:
						var fwd := u if way == "up" else -u
						var a := (lo - u * 0.5 if way == "up" else hi + u * 0.4) + out * off + Vector3.UP * 0.05
						var d := fwd.rotated(Vector3.UP, deg_to_rad(slant) * signf(fwd.cross(out).y))
						var res: Dictionary = await _walk(a, atan2(-d.x, -d.z), sprint,
							func(p: Vector3) -> bool: return (p - a).dot(fwd) > run + 0.6, 400)
						_check(res["done"] and not res["jam"], "%s, side %d, %s %s, %d degrees into the railing: stopped %.2f m along the flight" % [
							st["id"], side, "sprint" if sprint else "walk", way, slant, (_player.global_position - lo).dot(u)])
	print("along the railings: %d stops" % _fails.size())

func _run() -> void:
	await process_frame
	Engine.set_meta("bob_scale", 0.0)   # after Menu has applied the settings: the head bob is its own effect, only the stairs' camera motion counts
	_cfg = GameData.load_data("player")["PLAYER"]
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "synthetic" in args:
		await _synthetic()
		await _too_high()
	if args.is_empty() or "real" in args:
		await _real_stairs()
	if args.is_empty() or "rails" in args:
		if current_scene != null:
			current_scene.free()
		await _along_rails()
	if _fails.is_empty():
		print("STAIRS OK")
		quit(0)
	else:
		for f in _fails:
			printerr("STAIRS FAIL: " + f)
		quit(1)
