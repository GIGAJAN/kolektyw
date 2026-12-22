# Headless test of hurt arms (#766): player_health.gd ARMS and their hooks in throwing.gd, player_ledge.gd, player_ladder.gd,
# wire_pick.gd and fp_arms.gd, per arm level; hurt legs alone must change none of them.
#   godot --headless --path godot --fixed-fps 60 -s res://test/hurt_arms_test.gd
# Prints a table of numbers, then "HURT ARMS OK" (exit 0) or "HURT ARMS FAIL: <reason>" (exit 1). How the shake feels is not tested.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const PlayerScene := preload("res://scenes/player.tscn")
# [name, legs HP, arms HP]; the last one: legs bad, arms fine.
const CASES := [["healthy", 60.0, 40.0], ["hurt", 60.0, 24.0], ["bad", 60.0, 8.0], ["legs", 10.0, 40.0]]

var _root: Node3D
var _player: CharacterBody3D
var _ladder: Node3D
var _health: Node
var _gs: Node
var _throwing: Node

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	_root = Node3D.new()
	root.add_child(_root)
	current_scene = _root
	_box(Vector3(0, -0.5, 0), Vector3(300, 1, 300))          # floor, top at y = 0
	_box(Vector3(10, 0.75, -3.5), Vector3(4, 1.5, 4))        # 1.5 m crate, front face at z = -1.5
	_box(Vector3(40, 1.5, -6), Vector3(10, 3, 6))            # platform for the ladder, top at y = 3
	_player = PlayerScene.instantiate() as CharacterBody3D
	_root.add_child(_player)
	_ladder = Ladder.make(_root, Vector3(40, 0, -2.65), 3.0, Vector3(0, 0, -1), Vector3(40, 3, -4.0))
	_run()

func _box(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	_root.add_child(b)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _place(at: Vector3) -> void:
	_key(KEY_SPACE, false)
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	await _ticks(40)

func _ladder_seconds() -> float:
	await _place(Vector3(40, 0, -2.0))
	_player.call("start_climb", _ladder)
	Input.action_press("move_forward")
	var n := 0
	while bool(_player.get("ladder_active")) and n < 900:
		await physics_frame
		n += 1
	Input.action_release("move_forward")
	await _ticks(30)
	return n / 60.0 if _player.global_position.y > 2.9 else -1.0

func _ledge_seconds() -> float:
	await _place(Vector3(10, 0, -0.9))
	_key(KEY_SPACE, true)
	var n := 0
	for i in 300:
		await physics_frame
		if i == 2:
			_key(KEY_SPACE, false)
		if _player.stealth_state()["ledge"]:
			n += 1
		elif n > 0:
			break
	await _ticks(30)
	return n / 60.0 if _player.global_position.y > 1.4 else -1.0

# A full-power stone through the real release: metres it flies from the hand to where it lands.
func _throw_metres() -> float:
	await _place(Vector3(-60, 0, 60))
	_gs.state["bag"] = ["stone"]
	_throwing.begin("stone")
	_throwing.charge = 100.0
	var stone: Node3D = _throwing.release()
	var from: Vector3 = stone.get_meta("start")
	var i := 0
	while not stone.has_landed and i < 600:
		await physics_frame
		i += 1
	var to: Vector3 = stone.land_pos
	stone.queue_free()
	return Vector2(to.x - from.x, to.z - from.z).length()

# 20 seeded throws against the line a steady hand would give: [widest degrees, mean degrees].
func _cone() -> Array:
	await _place(Vector3(-60, 0, 60))
	_throwing.aim_rng.seed = 766
	var worst := 0.0
	var sum := 0.0
	for i in 20:
		_gs.state["bag"] = ["stone"]
		_throwing.begin("stone")
		var steady: Node3D = load("res://scripts/throwing.gd").launch(_throwing.camera, [] as Array[RID], 0.0, _player.global_position.y, "stone", _health.throw_range_factor())
		var stone: Node3D = _throwing.release()
		var a := rad_to_deg((stone.velocity as Vector3).angle_to(steady.velocity))
		worst = maxf(worst, a)
		sum += a
		steady.free()
		stone.queue_free()
	return [worst, sum / 20.0]

func _pick_width() -> float:
	var cuffs: Node = _player.get("cuffs")
	cuffs.put_on()
	cuffs.take_wire()
	var width := -1.0
	if cuffs.start_pick():
		width = cuffs.picking.sweet_width()
	cuffs.take_off()
	await _ticks(5)
	return width

# [largest angle of the torch beam off straight ahead, degrees; largest change between two frames; camera turn]
func _shake() -> Array:
	await _place(Vector3(-20, 0, 0))
	await _ticks(90)   # eased in
	var beam: Node3D = _player.get_node("Head/Camera3D/Flashlight")
	var cam: Node3D = _player.get_node("Head/Camera3D")
	var cam0 := cam.global_transform.basis
	var widest := 0.0
	var step := 0.0
	var turned := 0.0
	var last := -beam.transform.basis.z
	for i in 300:
		await process_frame
		var now := -beam.transform.basis.z
		widest = maxf(widest, rad_to_deg(now.angle_to(Vector3.FORWARD)))
		step = maxf(step, rad_to_deg(now.angle_to(last)))
		last = now
		turned = maxf(turned, rad_to_deg(cam.global_transform.basis.z.angle_to(cam0.z)))
	return [widest, step, turned]

func _fail(reason: String) -> void:
	print("HURT ARMS FAIL: %s" % reason)
	quit(1)

func _run() -> void:
	await _ticks(10)
	_gs = root.get_node("GameState")
	_health = _player.get_node("Health")
	_throwing = _player.find_children("*", "Throwing", true, false)[0]
	var cfg: Dictionary = GameData.load_data("health")["ARMS"]
	var spread: Array = cfg["throwSpreadDeg"]
	var res: Array = []
	for c: Array in CASES:
		_gs.state["health"] = {"legs": c[1], "arms": c[2]}
		cfg["throwSpreadDeg"] = [0.0, 0.0, 0.0]
		var metres: float = await _throw_metres()
		cfg["throwSpreadDeg"] = spread
		var cone: Array = await _cone()
		var again: Array = await _cone()
		if absf(cone[0] - again[0]) > 0.001 or absf(cone[1] - again[1]) > 0.001:
			return _fail("the same seed scatters differently")
		var r := {"metres": metres, "cone": cone, "ladder": await _ladder_seconds(), "ledge": await _ledge_seconds(),
			"pick": await _pick_width(), "shake": await _shake()}
		res.append(r)
		print("%-7s throw %.2f m, scatter widest %.2f mean %.2f deg, ladder 3 m %.2f s, ledge 1.5 m %.2f s, pick spot %.4f, shake %.2f deg (%.3f a frame), camera %.3f deg" % [
			c[0], r["metres"], cone[0], cone[1], r["ladder"], r["ledge"], r["pick"], r["shake"][0], r["shake"][1], r["shake"][2]])

	var h: Dictionary = res[0]
	var base := float(GameData.load_data("cuffing")["PICK"]["sweetWidth"])
	for i in 4:
		var lv: int = i if i < 3 else 0   # the legs case must read like healthy arms
		var r: Dictionary = res[i]
		var name: String = CASES[i][0]
		if absf(r["metres"] / h["metres"] - float(cfg["throwRange"][lv])) > 0.04:
			return _fail("%s throw %.2f m vs %.2f m" % [name, r["metres"], h["metres"]])
		var deg := float(spread[lv])
		if r["cone"][0] > deg + 0.05 or (deg > 0.0 and r["cone"][0] < deg * 0.6):
			return _fail("%s scatter %s" % [name, r["cone"]])
		var climb := float(cfg["climbSpeed"][lv])
		if i == 3:
			climb = 1.0 / float(GameData.load_data("health")["LIMP"]["climbTime"][2])  # the legs' own slowing, nothing more
		for k in ["ladder", "ledge"]:
			if r[k] < 0.0 or absf(h[k] / r[k] - climb) > 0.04:
				return _fail("%s %s %.2f s vs %.2f s" % [name, k, r[k], h[k]])
		if absf(r["pick"] - base * float(cfg["pickWidth"][lv])) > 0.0001:
			return _fail("%s pick spot %.4f" % [name, r["pick"]])
		var a := float(cfg["shakeDeg"][lv])
		if r["shake"][0] > a + 0.01 or (a > 0.0 and r["shake"][0] < a * 0.6) or r["shake"][1] > a * TAU * float(cfg["shakeHz"]) * 1.5 / 60.0 + 0.001 or r["shake"][2] > 0.01:
			return _fail("%s shake %s" % [name, r["shake"]])

	# Vodka mutes the shake for its time (and only the shake).
	_gs.state["health"] = {"arms": 8.0, "vodka": {"left": 60.0, "hangover": 0.0, "drinks": 1}}
	var drunk: Array = await _shake()
	print("bad arms after vodka: shake %.3f deg, throw x%.2f" % [drunk[0], _health.throw_range_factor()])
	if drunk[0] > 0.001 or _health.throw_range_factor() != float(cfg["throwRange"][2]):
		return _fail("vodka: shake %.3f" % drunk[0])

	DirAccess.remove_absolute("user://save.json")
	print("HURT ARMS OK")
	quit(0)
