# Headless test of limping on hurt legs (#763): player_limp.gd, limp_sound.gd and their hooks in player.gd, per leg level.
#   godot --headless --path godot --fixed-fps 60 -s res://test/limp_test.gd
# Prints a table of numbers, then "LIMP OK" (exit 0) or "LIMP FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const GuardSense := preload("res://scripts/npc/guard_sense.gd")
const LimpSound := preload("res://scripts/limp_sound.gd")
const PlayerScene := preload("res://scenes/player.tscn")
const LEGS := [["healthy", 60.0], ["hurt", 40.0], ["bad", 10.0]]

var _root: Node3D
var _player: CharacterBody3D
var _ladder: Node3D
var _health: Node
var _gs: Node
var _cfg: Dictionary
var _hear_running: float

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	_root = Node3D.new()
	root.add_child(_root)
	_box(Vector3(0, -0.5, 0), Vector3(300, 1, 300))          # floor, top at y = 0 (untagged = concrete)
	_box(Vector3(10, 0.75, -3.5), Vector3(4, 1.5, 4))        # 1.5 m crate, front face at z = -1.5
	_box(Vector3(40, 2.0, -6), Vector3(10, 4, 6))            # platform for the ladder, top at y = 4
	_player = PlayerScene.instantiate() as CharacterBody3D
	_root.add_child(_player)
	_ladder = Ladder.make(_root, Vector3(40, 0, -2.65), 4.0, Vector3(0, 0, -1), Vector3(40, 4, -4.0))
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
	for k in [KEY_W, KEY_SHIFT, KEY_SPACE]:
		_key(k, false)
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	_player.set("_crouch_toggle", false)
	_player.set("_stamina", 1.0)
	await _ticks(40)

# Walk forward for 4 s: speed, noise, the view's largest dip and tip, and the metres between footfalls.
func _walk(run: bool, crouch: bool) -> Dictionary:
	await _place(Vector3(-40, 0, 60))
	_player.set("_crouch_toggle", crouch)
	_key(KEY_SHIFT, run)
	_key(KEY_W, true)
	await _ticks(30)
	var limp: RefCounted = _player.get("_limp")
	var head: Node3D = _player.get_node("Head")
	var out := {"noise": 0.0, "dip": 0.0, "roll": 0.0, "head_roll": 0.0, "steps": []}
	var from := _player.global_position
	var last_z := INF
	var last_walked: float = _player.get("_walked")
	var next_bad: bool = limp.bad_next
	for i in 240:
		await physics_frame
		out["noise"] = maxf(out["noise"], _player.stealth_noise)
		out["dip"] = maxf(out["dip"], absf(limp.cam_y))
		out["roll"] = maxf(out["roll"], absf(limp.cam_roll))
		out["head_roll"] = maxf(out["head_roll"], absf(head.rotation.z))
		var walked: float = _player.get("_walked")
		if walked < last_walked:   # a footfall: [metres since the one before, was it the bad foot]
			if last_z != INF:
				(out["steps"] as Array).append([last_z - _player.global_position.z, next_bad])
			last_z = _player.global_position.z
			next_bad = limp.bad_next
		last_walked = walked
	out["speed"] = _player.global_position.distance_to(from) / 4.0
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	return out

# A jump on the spot: [height, loudest noise of the landing].
func _jump() -> Array:
	await _place(Vector3(-20, 0, 0))
	_key(KEY_SPACE, true)
	var top := 0.0
	var noise := 0.0
	for i in 90:
		await physics_frame
		if i == 2:
			_key(KEY_SPACE, false)
		top = maxf(top, _player.global_position.y)
		noise = maxf(noise, _player.stealth_noise)
	return [top, noise]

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
	return n / 60.0 if _player.global_position.y > 3.9 else -1.0

func _ledge_seconds() -> float:
	await _place(Vector3(10, 0, -0.9))
	_key(KEY_SPACE, true)
	var n := 0
	for i in 200:
		await physics_frame
		if i == 2:
			_key(KEY_SPACE, false)
		if _player.stealth_state()["ledge"]:
			n += 1
		elif n > 0:
			break
	await _ticks(30)
	return n / 60.0 if _player.global_position.y > 1.4 else -1.0

# Metres at which a guard standing in the open still hears this noise (his own ear maths).
func _heard_at(noise: float) -> float:
	var thr := GuardSense.hear_threshold(_hear_running)
	var d := 1.0
	while d < 200.0 and GuardSense.hearing_margin(noise * 100.0, d + 0.1, thr) >= 1.0:
		d += 0.1
	return d

# Grunts after dropping from `m` metres with these legs.
func _grunts_from(legs: float, m: float) -> int:
	await _place(Vector3(-20, 0, 20))
	_gs.state["health"] = {"legs": legs}
	var before: int = _health.grunts
	_player.global_position = Vector3(-20, m, 20)
	_player.velocity = Vector3.ZERO
	await _ticks(2)
	_player.set("_peak_y", m)    # moved by the test: say it is a fall from there
	await _ticks(90)
	return _health.grunts - before

func _fail(reason: String) -> void:
	print("LIMP FAIL: %s" % reason)
	quit(1)

func _run() -> void:
	await _ticks(10)
	_gs = root.get_node("GameState")
	_health = _player.get_node("Health")
	_cfg = GameData.load_data("health")["LIMP"]
	_hear_running = float(GameData.load_data("guard_brain")["BRAIN"]["hearRunning"])
	var res: Array = []
	for lv in 3:
		_gs.state["health"] = {"legs": LEGS[lv][1]}
		if _health.level("legs") != lv:
			return _fail("legs %.0f are not level %d" % [LEGS[lv][1], lv])
		var walk: Dictionary = await _walk(false, false)
		var creep: Dictionary = await _walk(false, true)
		var run: Dictionary = await _walk(true, false)
		var jump: Array = await _jump()
		var ladder: float = await _ladder_seconds()
		var ledge: float = await _ledge_seconds()
		res.append({"walk": walk, "creep": creep, "run": run, "jump": jump[0], "land": jump[1], "ladder": ladder, "ledge": ledge})
		print("%-7s noise/heard: crouch %.3f %.1f m, walk %.3f %.1f m, Shift %.3f %.1f m, landing %.3f %.1f m" % [
			LEGS[lv][0], creep["noise"], _heard_at(creep["noise"]), walk["noise"], _heard_at(walk["noise"]), run["noise"], _heard_at(run["noise"]), jump[1], _heard_at(jump[1])])
		print("        walk %.2f m/s, Shift %.2f m/s, jump %.2f m, ladder 4 m %.2f s, ledge 1.5 m %.2f s, view dip %.3f m, roll %.2f deg" % [
			walk["speed"], run["speed"], jump[0], ladder, ledge, walk["dip"], rad_to_deg(walk["roll"])])
		print("        steps (m): %s" % ", ".join((walk["steps"] as Array).map(func(s: Array) -> String: return "%.2f%s" % [s[0], " bad" if s[1] and lv > 0 else ""])))

	var h: Dictionary = res[0]
	for lv in 3:
		var r: Dictionary = res[lv]
		var f := float(_cfg["noise"][lv])
		for k in ["walk", "creep"]:
			if absf(r[k]["noise"] - minf(1.0, h[k]["noise"] * f)) > 0.002:
				return _fail("level %d %s noise %.3f" % [lv, k, r[k]["noise"]])
		if absf(r["land"] - minf(1.0, h["land"] * f)) > 0.002:
			return _fail("level %d landing noise %.3f" % [lv, r["land"]])
		var jh := float(_cfg["jumpHeight"][lv])
		if absf(r["jump"] / h["jump"] - jh) > 0.06:
			return _fail("level %d jump %.2f m vs %.2f m" % [lv, r["jump"], h["jump"]])
		var t := float(_cfg["climbTime"][lv])
		for k in ["ladder", "ledge"]:
			if r[k] < 0.0 or absf(r[k] / h[k] - t) > 0.08:
				return _fail("level %d %s %.2f s vs %.2f s" % [lv, k, r[k], h[k]])
		if r["walk"]["dip"] > float(_cfg["dipM"][lv]) + 0.0001 or rad_to_deg(r["walk"]["roll"]) > float(_cfg["rollDeg"][lv]) + 0.001 \
				or rad_to_deg(r["walk"]["head_roll"]) > 2.0:
			return _fail("level %d view dip %.3f roll %.2f" % [lv, r["walk"]["dip"], rad_to_deg(r["walk"]["roll"])])
		if lv > 0 and (r["walk"]["dip"] < float(_cfg["dipM"][lv]) * 0.6 or rad_to_deg(r["walk"]["head_roll"]) < float(_cfg["rollDeg"][lv]) * 0.6):
			return _fail("level %d the view does not limp" % lv)
	if h["walk"]["dip"] != 0.0 or h["walk"]["roll"] != 0.0:
		return _fail("a healthy view moves")

	# The gait: healthy steps are even, hurt ones long onto the bad foot, short off it.
	for lv in 3:
		var u := float(_cfg["unevenStride"])
		for s: Array in res[lv]["walk"]["steps"]:
			var want := 1.5 if lv == 0 else 1.5 * (1.0 + u if s[1] else 1.0 - u)
			if absf(s[0] - want) > 0.1:
				return _fail("level %d step %.2f m, wanted %.2f" % [lv, s[0], want])
	# Bad legs do not sprint.
	if res[2]["run"]["speed"] > res[2]["walk"]["speed"] * 1.02 or res[1]["run"]["speed"] < res[1]["walk"]["speed"] * 1.3:
		return _fail("sprint: hurt %.2f/%.2f, bad %.2f/%.2f" % [res[1]["walk"]["speed"], res[1]["run"]["speed"], res[2]["walk"]["speed"], res[2]["run"]["speed"]])

	# The switch (and the head bob comfort setting at 0) stills the view; the steps stay uneven.
	_gs.state["health"] = {"legs": 10.0}
	Engine.set_meta("bob_scale", 0.0)
	var still: Dictionary = await _walk(false, false)
	Engine.set_meta("bob_scale", 1.0)
	_cfg["camera"] = false
	var off: Dictionary = await _walk(false, false)
	_cfg["camera"] = true
	print("switch off: dip %.3f m, roll %.2f deg; head bob 0: dip %.3f m" % [off["dip"], rad_to_deg(off["roll"]), still["dip"]])
	if off["dip"] != 0.0 or off["roll"] != 0.0 or off["head_roll"] > 1e-5 or still["dip"] > 1e-5 or still["roll"] > 1e-5:
		return _fail("the view still limps")

	# Grunt: hurt legs on a hard landing only.
	var g := [await _grunts_from(60.0, 1.3), await _grunts_from(40.0, 1.3), await _grunts_from(40.0, 0.5)]
	print("grunts: healthy from 1.3 m %d, hurt from 1.3 m %d, hurt from 0.5 m %d" % g)
	if g != [0, 1, 0]:
		return _fail("grunts %s" % str(g))

	# Breath and heartbeat: only when nearly done for.
	_gs.state["health"] = {"legs": 10.0, "arms": 30.0}
	var not_yet: bool = _health.very_low()
	_gs.state["health"] = {"legs": 10.0, "arms": 20.0}
	if not_yet or not _health.very_low():
		return _fail("very low HP")
	for k in ["drag", "grunt", "breath"]:
		var w: AudioStreamWAV = LimpSound.stream(k)
		print("sound %s: %.2f s" % [k, w.get_length()])
		if w.get_length() < 0.2:
			return _fail("no sound %s" % k)

	DirAccess.remove_absolute("user://save.json")
	print("LIMP OK")
	quit(0)
