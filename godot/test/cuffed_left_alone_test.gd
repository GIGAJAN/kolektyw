# A cuffed player is left alone (#957): npc/guard_brain.gd "CUFFED", npc/dog_brain.gd. The REAL player, a RaidRun, a guard at
# his post with his brain and a dog, all running by themselves.
#   godot --headless --path godot -s res://test/cuffed_left_alone_test.gd --fixed-fps 60
# (1) caught for real; (2) stands lit and loud 5 m in front of the guard for 90 s: never chased or cuffed again, the guard only
# looks, says his line and goes back; (3) 60 s within the dog's reach: not let go, no bite; (4) his own noise only turns a head;
# (5) he takes the cuffs off in view: chased only after the grace; a man never cuffed, same spot, for comparison.
# Prints the times and "CUFFED LEFT ALONE OK" (exit 0) or "CUFFED LEFT ALONE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const RaidRunScript := preload("res://scripts/raid_run.gd")
const FPS := 60
const SPOT := Vector3(0.0, 0.0, -5.0)    # 5 m in front of the guard at his post (he faces -Z)
const CLOSE := Vector3(0.0, 0.0, -1.5)   # within the dog's reach
const FAR := Vector3(150.0, 0.0, 150.0)

var _fails: Array[String] = []
var _player: CharacterBody3D
var _cuffs: Node
var _guard: GuardPatrol
var _brain: GuardBrain
var _dog: DogBrain
var _t := 0.0               # seconds since the current case began
var _log: Array[String] = []
var _seen: Array[String] = []   # guard states of the current case

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _frame() -> void:
	await physics_frame
	_t += 1.0 / FPS

# Frames till cond holds, as seconds (-1: not within `secs`).
func _wait(cond: Callable, secs: float) -> float:
	for i in int(secs * FPS) + 1:
		if cond.call():
			return i / float(FPS)
		await _frame()
	return -1.0

func _begin() -> void:
	_t = 0.0
	_log.clear()
	_seen.clear()

func _show(at: Vector3, seen := true) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	var st := _player.get_node("Stealth")
	st.set("visibility", 0.8 if seen else 0.0)
	st.set("light", 0.8 if seen else 0.0)
	st.set("noise", 0.3 if seen else 0.0)

# The guard back on his post, calm, nobody's peace running: only the cuffs (or nothing) protect the player now.
func _calm() -> void:
	_show(FAR, false)
	_brain.peace.clear()
	_dog.peace.clear()
	_brain._go_back(false)
	_guard.global_position = Vector3.ZERO
	_guard.rotation.y = 0.0
	_brain._looked.clear()
	_brain.alert_left = 0.0
	_dog.noticed = 0.0
	_dog.best = {}
	_dog._set_state("heel")
	await _wait(func(): return _brain.state == "patrol", 5.0)
	await _wait(func(): return false, 0.5)

func _build_world() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(400, 1, 400)
	cs.shape = bs
	floor_body.add_child(cs)
	floor_body.position = Vector3(0, -0.5, 0)
	world.add_child(floor_body)
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-190, 0, -190), Vector3(190, 0, -190), Vector3(190, 0, 190), Vector3(-190, 0, 190)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	world.add_child(region)
	var raid := RaidRunScript.new()
	raid.set("place_id", "depot")
	raid.set("vehicle_position", Vector3(30, 0, 30))
	world.add_child(raid)
	raid.set("running", false)   # no dawn in the middle of the test
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	world.add_child(_player)
	_player.global_position = FAR   # not where the guard is about to stand
	_player.get_node("Stealth").set_physics_process(false)   # the test sets the levels itself
	_cuffs = _player.get_node("Cuffs")
	var map := world.get_world_3d().navigation_map
	for i in 600:
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			break
		await physics_frame
	var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0,
		"route": [{"x": 0, "z": 0, "pause_s": 1000.0, "look_yaw": 0}]}
	_guard = GuardPatrol.create(def, GameData.load_data("depot6/guards")["tuning"], true)
	world.add_child(_guard)
	_brain = GuardBrain.attach(_guard)
	_brain.cfg["arrivalGrace"] = 0.0
	_brain.cfg["coneSway"] = 0.0
	_dog = DogBrain.attach(_guard)
	_dog.cfg["arrivalGrace"] = 0.0
	_brain.state_changed.connect(func(_o, n: String):
		_seen.append(n)
		_log.append("%5.1f guard %s" % [_t, n]))
	_dog.state_changed.connect(func(_o, n: String): _log.append("%5.1f dog %s" % [_t, n]))

func _hunted() -> bool:
	return "chase" in _seen or "caught" in _seen or "check" in _seen or "search" in _seen

func _says() -> bool:
	var s := _guard.get_node_or_null("Says") as Label3D
	return s != null and s.visible

func _run() -> void:
	await process_frame
	root.get_node("Places").set("autostart", false)
	root.get_node("GameState").call("reset_state")
	await _build_world()
	await _case_caught()
	await _case_stands()
	await _case_dog()
	await _case_noise()
	await _case_frees_himself()
	if _fails.is_empty():
		print("CUFFED LEFT ALONE OK")
		quit(0)
	else:
		for f in _fails:
			printerr("CUFFED LEFT ALONE FAIL: " + f)
		quit(1)

func _case_caught() -> void:
	await _calm()
	_begin()
	_show(SPOT)
	_check(await _wait(func(): return _brain.state == "caught", 20.0) >= 0.0, "(1) never caught (%s)" % _brain.state)
	_check(await _wait(func(): return _brain.state != "caught", 8.0) >= 0.0, "(1) the cuffing never ended")
	_check(_cuffs.cuffed, "(1) not cuffed")
	print("CUFFED LEFT ALONE 1: caught for real after %.1f s, cuffed %s" % [_t, _cuffs.cuffed])

# Not moved by the test after the start: the 30 s of peace run out on their own, then only the cuffs are left.
func _case_stands() -> void:
	_show(SPOT)
	_begin()
	var looks := 0
	var lines := 0
	var was_says := false
	var was_state := _brain.state
	var calm := 0
	var barks := _dog.barks
	var reports := _dog.reports
	for i in 90 * FPS:
		await _frame()
		if _brain.state == "suspicious" and was_state != "suspicious":
			looks += 1
		was_state = _brain.state
		var says := _says()
		if says and not was_says and _t > 5.0:   # (the line of the catch itself is still up at the start)
			lines += 1
		was_says = says
		if _brain.state in ["patrol", "return"]:
			calm += 1
		_check_once(_brain.spot == 0.0 and _brain.hear == 0.0, "(2) awareness of a cuffed man filled: %.2f %.2f" % [_brain.spot, _brain.hear])
	print("CUFFED LEFT ALONE 2: 90 s lit 5 m in front, states over time:\n  " + "\n  ".join(_log))
	print("CUFFED LEFT ALONE 2: looks %d, lines %d, on the beat %.0f of 90 s, caught %d times, dog barks %d, reports %d" % [
			looks, lines, calm / float(FPS), _brain.caught_count, _dog.barks - barks, _dog.reports - reports])
	_check(not _hunted() and _brain.caught_count == 1, "(2) chased or cuffed again: %s" % str(_seen))
	_check(looks >= 1 and looks <= 3 and lines == looks, "(2) looks %d, lines %d" % [looks, lines])
	_check(calm >= 75 * FPS, "(2) on his beat only %.0f of 90 s" % (calm / float(FPS)))
	_check(_brain.state in ["patrol", "return"] and _guard.global_position.length() < 0.6, "(2) not back at his post: %s, %s" % [_brain.state, _guard.global_position])
	_check(_dog.reports == reports, "(2) the dog called the guard to a cuffed man")

var _once := {}
func _check_once(ok: bool, why: String) -> void:
	var key := why.get_slice(":", 0)
	if not ok and not _once.has(key):
		_once[key] = true
		_fails.append(why)

func _case_dog() -> void:
	await _calm()
	_show(CLOSE)
	_begin()
	var legs: float = _player.get_node("Health").call("hp", "legs")
	var let := 0
	var loose := 0
	var nearest := INF
	for i in 60 * FPS:
		await _frame()
		if i % FPS == 0 and _dog.let_go(_player):
			let += 1
		if _dog.state == "loose":
			loose += 1
		nearest = minf(nearest, _dog.global_position.distance_to(_player.global_position))
	print("CUFFED LEFT ALONE 3: 60 s with the dog %.1f m away: let go %d times, loose %d frames, bites %d, legs %.0f -> %.0f, barks %d, guard %s" % [
			nearest, let, loose, _dog.bites, legs, _player.get_node("Health").call("hp", "legs"), _dog.barks, str(_seen)])
	_check(let == 0 and loose == 0 and _dog.bites == 0 and _player.get_node("Health").call("hp", "legs") == legs, "(3) the dog went for him")
	_check(not _hunted(), "(3) the guard went for him: %s" % str(_seen))

# The edge he rubs on, a door: a noise from where he stands. From a free man the same noise brings the guard over.
func _case_noise() -> void:
	await _calm()
	var back := Vector3(0.0, 0.0, 9.0)   # behind him: heard, not seen
	_show(back, false)
	_dog.set_physics_process(false)
	await _wait(func(): return false, 0.5)
	_begin()
	var edge := back + Vector3(1.0, 0.7, 0.0)   # beside him (his own body would muffle a noise inside it)
	var heard := _brain.hear_point(edge, 0.8)
	var again := _brain.hear_point(edge, 0.8)
	_check(heard and not again and _brain.state == "suspicious", "(4) heard %s, again %s, %s" % [heard, again, _brain.state])
	var farthest := 0.0
	for i in 12 * FPS:
		await _frame()
		farthest = maxf(farthest, _guard.global_position.length())
	print("CUFFED LEFT ALONE 4: a cuffed man's noise 9 m behind: states %s, guard moved %.2f m" % [str(_seen), farthest])
	_check(not _hunted() and farthest < 0.3 and _brain.state in ["patrol", "return"], "(4) he walked over: %s, %.2f m" % [str(_seen), farthest])
	_cuffs.call("take_off")
	await _wait(func(): return false, float(_brain.cfg["freeGrace"]) + 0.5)
	await _calm()
	_check(_brain.hear_point(edge, 0.8) and _brain.state == "check", "(4) a free man's noise should be checked, %s" % _brain.state)
	_dog.set_physics_process(true)

func _case_frees_himself() -> void:
	await _calm()
	_show(SPOT)
	var free := await _wait(func(): return _brain.state == "chase", 20.0)   # control: never cuffed
	_show(FAR, false)
	_cuffs.call("put_on")
	await _calm()
	_show(SPOT)
	_begin()
	await _wait(func(): return false, 10.0)   # he has had his look and is back on the beat
	_check(not _hunted() and _brain.state == "patrol", "(5) setup: %s %s" % [_brain.state, _seen])
	_cuffs.call("take_off")
	_begin()
	var t := await _wait(func(): return _brain.state == "chase", 20.0)
	var grace := float(_brain.cfg["freeGrace"])
	print("CUFFED LEFT ALONE 5: cuffs off 5 m in front of him: chased %.1f s later (grace %.0f s); a man never cuffed there: %.1f s" % [t, grace, free])
	_check(free >= 0.0 and free < grace, "(5) control: a free man chased after %.1f s" % free)
	_check(t >= grace and t <= grace + free + 1.5, "(5) chased %.1f s after getting free" % t)
