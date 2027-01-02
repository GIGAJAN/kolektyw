# Headless test of the guard's brain (#539, scripts/npc/guard_brain.gd + scripts/npc/guard_sense.gd).
#   godot --headless --path godot -s res://test/guard_brain_test.gd
# A small world (a floor, a wall, a flat walkable mesh) and a fake player (a Node3D with the stealth_* numbers the real player
# feeds). Guard and brain are stepped BY HAND at a fixed step (no waiting): the guard stands on a one-point beat looking toward -Z.
# Cases: (0) the pure maths; (1) a lit player 8 m in front -> suspicious -> chase; (2) a dark crouching still player 4 m behind
# him: nothing; (3) running 10 m behind him -> suspicious -> check, he walks there; (4) a wall between him and a lit player: no
# chase, with the wall gone: chase; (5) chase, then the player vanishes: search -> return -> patrol, jumpy for a while;
# (6) he catches you: RaidRun.cuffed() once, then he goes back to his beat and leaves you alone; (7) two players: he picks the one he notices; the eye tick is fed; the host gate;
# (8) two guards, one eye: the nearer one keeps the tick through a stalled frame and a pause, because his 0.4 s are game time (#994).
# Prints "GUARD BRAIN OK" (exit 0) or "GUARD BRAIN FAIL: <reason>" (exit 1) and the measured cost of a tick.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Sense := preload("res://scripts/npc/guard_sense.gd")

class FakePlayer extends Node3D:
	var stealth_visibility := 0.0
	var stealth_noise := 0.0
	var stealth_light := 0.0
	var stealth_move := "still"

class FakeRaid extends Node:
	var calls := 0
	func cuffed(_player: Node) -> void:
		calls += 1

class FakeEye extends Node:
	var last := {}
	var sets := 0
	func set_tick(t: Dictionary) -> void:
		last = t
		sets += 1

var _fails: Array[String] = []
var _root: Node3D
var _wall: StaticBody3D
var _raid: FakeRaid
var _guard: GuardPatrol
var _brain: GuardBrain
var _seen: Array[String] = []
var _dt := 1.0 / 60.0
var _usec := 0
var _ticks := 0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _finish() -> void:
	if _fails.is_empty():
		print("GUARD BRAIN OK")
		quit(0)
	else:
		for f in _fails:
			printerr("GUARD BRAIN FAIL: " + f)
		quit(1)

func _run() -> void:
	_pure_maths()
	await _build_world()
	await _case_front()
	await _case_behind_dark()
	await _case_noise_behind()
	await _case_wall()
	await _case_lose_him()
	await _case_catch()
	await _case_beam()
	await _case_two_players()
	await _case_ticks_game_time()
	print("GUARD BRAIN cost: %d ticks, %.1f us per tick (looks every 0.1 s, so 6 of 60 ticks cast rays)" % [_ticks, float(_usec) / maxf(1.0, float(_ticks))])
	_finish()

# ---- 0. the pure maths ----------------------------------------------------------------------------------------

func _pure_maths() -> void:
	var thr := Sense.hear_threshold(30.0)
	_check(is_equal_approx(Sense.hearing_margin(100.0, 30.0, thr), 1.0), "running (100) is not heard exactly at hearRunning (30 m)")
	_check(Sense.hearing_margin(50.0, 15.0, thr) >= 0.999, "a walking step (50) should carry 15 m")
	_check(Sense.hearing_margin(50.0, 20.0, thr) < 1.0, "a walking step should not carry 20 m")
	_check(Sense.hearing_margin(12.0, 3.5, thr) >= 0.999 and Sense.hearing_margin(12.0, 4.0, thr) < 1.0, "a crouch step (12) should carry about 3.6 m")
	_check(Sense.hearing_margin(100.0, 20.0, thr, Sense.wall_muffle(1)) < 1.0, "a wall should muffle a run at 20 m below the threshold")
	_check(Sense.eye_sensitivity(0.0) == 1.0 and Sense.eye_sensitivity(180.0) == 0.0, "eye: sharp ahead, blind behind")
	_check(Sense.eye_sensitivity(40.0) < Sense.eye_sensitivity(10.0), "eye: weaker at 40 degrees than at 10")
	_check(Sense.eye_sensitivity(40.0, 1.0, 2) > Sense.eye_sensitivity(40.0, 1.0, 0), "eye: running in the periphery is noticed more")
	_check(is_inf(Sense.sight_needed(25.0, 0.0, 20.0)), "a person 25 m away is invisible to a 20 m view")
	_check(Sense.sight_needed(25.0, 0.0, 20.0, 1.0, 0, 34.0) < 100.0, "in his torch beam he can pick you out at 25 m")
	_check(Sense.fill_factor(0.9) == 0.0 and Sense.fill_factor(3.0) == 1.0 and Sense.fill_factor(1.0) > 0.0, "fill factor edges")
	var lit := Sense.perceive({"dist": 8.0, "angle_off": 0.0, "vis": 0.6, "view_distance": 20.0, "hear_running": 30.0})
	var dark := Sense.perceive({"dist": 8.0, "angle_off": 0.0, "vis": 0.04, "view_distance": 20.0, "hear_running": 30.0})
	_check(lit["sight"] > 3.0 and dark["sight"] < 0.5, "lit at 8 m should be seen clearly (%.2f), dark crouch not (%.2f)" % [lit["sight"], dark["sight"]])
	var th := Sense.thresholds_for({"dist": 8.0, "angle_off": 0.0, "vis": 0.6, "view_distance": 20.0, "hear_running": 30.0})
	_check(absf(float(th["vis"]) - 16.0) < 0.01, "eye tick at 8 m ahead should be 16 (is %s)" % str(th["vis"]))
	_check(Sense.thresholds_for({"dist": 50.0, "angle_off": 0.0, "vis": 0.6, "view_distance": 20.0, "hear_running": 30.0})["vis"] == null, "no vis tick when he cannot see that far")

# ---- the world --------------------------------------------------------------------------------------------------

func _build_world() -> void:
	_root = Node3D.new()
	_root.name = "TestWorld"
	root.add_child(_root)
	var floor_body := StaticBody3D.new()
	var fs := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(100, 1, 100)
	fs.shape = fb
	floor_body.position = Vector3(0, -0.5, 0)
	floor_body.add_child(fs)
	_root.add_child(floor_body)
	_wall = StaticBody3D.new()
	var ws := CollisionShape3D.new()
	var wb := BoxShape3D.new()
	wb.size = Vector3(14, 4, 0.4)
	ws.shape = wb
	_wall.add_child(ws)
	_wall.position = Vector3(100, 2, -4)   # parked away; case 4 moves it between guard and player
	_root.add_child(_wall)
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-45, 0, -45), Vector3(45, 0, -45), Vector3(45, 0, 45), Vector3(-45, 0, 45)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	_root.add_child(region)
	_raid = FakeRaid.new()
	_raid.name = "RaidRun"
	_root.add_child(_raid)
	for i in 3:
		await physics_frame
	var map := _root.get_world_3d().navigation_map
	var n := 0
	while NavigationServer3D.map_get_iteration_id(map) == 0 and n < 120:
		await physics_frame
		n += 1

# A guard with a one-point beat at the origin, facing -Z, standing there (long pause). Stepped by hand.
func _new_guard(variant := "suchar") -> void:
	if _guard != null:
		_guard.queue_free()
		await physics_frame
	var cfg := GameData.load_data("depot6/guards")
	var def := {"id": "T", "variant": variant, "speed": 1.6 if variant == "suchar" else 1.05, "runSpeed": 5.4 if variant == "suchar" else 4.6, "start": 0,
		"route": [{"x": 0, "z": 0, "pause_s": 1000.0, "look_yaw": 0}]}
	_guard = GuardPatrol.create(def, cfg["tuning"], true)
	_root.add_child(_guard)
	_guard.drive_enabled = false
	_brain = GuardBrain.attach(_guard)
	_brain.set_physics_process(false)    # stepped by hand
	_brain.cfg["arrivalGrace"] = 0.0
	_seen.clear()
	_brain.state_changed.connect(func(_a, b): _seen.append(b))
	_raid.calls = 0
	for i in 3:
		await physics_frame
	for i in 30:
		_step([])      # settle: he reaches his point and stands there
	_check(_guard.global_position.length() < 0.6, "the test guard did not stand at the origin: %s" % _guard.global_position)

func _step(players: Array) -> void:
	_guard.step(_dt)
	_guard.model.advance(_dt)
	var t0 := Time.get_ticks_usec()
	_brain.tick(_dt, players)
	_usec += Time.get_ticks_usec() - t0
	_ticks += 1

# Steps until `done` (a Callable) is true or `secs` run out; returns the seconds it took, or -1.
func _until(players: Array, done: Callable, secs: float) -> float:
	var t := 0.0
	while t < secs:
		_step(players)
		t += _dt
		if done.call():
			return t
	return -1.0

func _player(pos: Vector3, vis: float, noise: float, move := "still") -> FakePlayer:
	var p := FakePlayer.new()
	p.add_to_group("player")
	_root.add_child(p)
	p.global_position = pos
	p.stealth_visibility = vis
	p.stealth_noise = noise
	p.stealth_light = vis
	p.stealth_move = move
	return p

# ---- 1. lit, in front ---------------------------------------------------------------------------------------------

func _case_front() -> void:
	await _new_guard()
	var p := _player(Vector3(0, 0, -8), 0.6, 0.0)
	var eye := FakeEye.new()
	eye.name = "StealthEye"
	p.add_child(eye)
	var t := _until([p], func(): return _brain.state == "chase", 8.0)
	_check(t > 0.0, "(1) a lit player 8 m in front never started a chase in 8 s (states %s, spot %.2f)" % [str(_seen), _brain.spot])
	_check(_seen.size() >= 2 and _seen[0] == "suspicious" and _seen[1] == "chase", "(1) expected suspicious then chase, saw %s" % str(_seen))
	_check(t < 4.0, "(1) a lit player at 8 m should be chased within about 3 s, took %.1f" % t)
	_check(_guard.get_state() == "goto" and _guard.model.get_state() == "run", "(1) in a chase he should run (%s / %s)" % [_guard.get_state(), _guard.model.get_state()])
	_check(eye.sets > 0 and eye.last.has("vis") and float(eye.last["vis"]) > 5.0 and float(eye.last["vis"]) < 100.0, "(1) the eye tick was not fed sensibly: %s" % str(eye.last))
	print("GUARD BRAIN case 1: lit player 8 m ahead -> chase after %.2f s, states %s, eye tick %s" % [t, str(_seen), str(eye.last)])
	p.queue_free()

# ---- 2. dark, crouched, still, behind ---------------------------------------------------------------------------------

func _case_behind_dark() -> void:
	await _new_guard()
	var p := _player(Vector3(0, 0, 4), 0.04, 0.0)
	var worst := 0.0
	for i in int(10.0 / _dt):
		_step([p])
		worst = maxf(worst, maxf(_brain.spot, _brain.hear))
	_check(_brain.state == "patrol" and _seen.is_empty(), "(2) a dark, still, crouching player 4 m behind him changed his mind: %s" % str(_seen))
	_check(worst == 0.0, "(2) awareness rose to %.2f" % worst)
	p.queue_free()

# ---- 3. a loud step behind him ----------------------------------------------------------------------------------------

func _case_noise_behind() -> void:
	await _new_guard()
	var p := _player(Vector3(0, 0, 10), 0.05, 1.0, "run")   # running in the dark, 10 m behind him
	var t := _until([p], func(): return _brain.state == "check", 8.0)
	_check(t > 0.0, "(3) a run 10 m behind him did not make him check (states %s, hear %.2f)" % [str(_seen), _brain.hear])
	_check(_seen.size() >= 2 and _seen[0] == "suspicious" and _seen[1] == "check", "(3) expected suspicious then check, saw %s" % str(_seen))
	var z0 := _guard.global_position.z
	_until([p], func(): return false, 6.0)
	_check(_guard.global_position.z > z0 + 3.0, "(3) he did not walk toward the noise: z %.1f -> %.1f" % [z0, _guard.global_position.z])
	_check(_brain.state != "chase", "(3) a dark runner he cannot see became a chase")
	print("GUARD BRAIN case 3: noise 10 m behind -> check after %.2f s, then walked %.1f m toward it, states %s" % [t, _guard.global_position.z - z0, str(_seen)])
	p.queue_free()

# ---- 4. a wall in between ---------------------------------------------------------------------------------------------

func _case_wall() -> void:
	await _new_guard()
	_wall.position = Vector3(0, 2, -4)
	await physics_frame
	await physics_frame
	var p := _player(Vector3(0, 0, -8), 0.6, 0.0)
	_until([p], func(): return false, 6.0)
	_check(_brain.state == "patrol" and _seen.is_empty(), "(4) a wall between them and he still noticed a lit player: %s" % str(_seen))
	_wall.position = Vector3(100, 2, -4)    # the wall is gone: the same player is now in plain sight
	await physics_frame
	await physics_frame
	var t := _until([p], func(): return _brain.state == "chase", 8.0)
	_check(t > 0.0, "(4) with the wall gone he did not chase (states %s)" % str(_seen))
	_wall.position = Vector3(100, 2, -4)
	await physics_frame
	p.queue_free()

# ---- 5. he loses you ---------------------------------------------------------------------------------------------------

func _case_lose_him() -> void:
	await _new_guard()
	var p := _player(Vector3(0, 0, -8), 0.6, 0.0)
	var t := _until([p], func(): return _brain.state == "chase", 8.0)
	_check(t > 0.0, "(5) no chase to lose")
	_until([p], func(): return false, 0.5)
	p.global_position = Vector3(35, 0, 35)   # gone
	var t_search := _until([p], func(): return _brain.state == "search", 12.0)
	_check(t_search > 0.0, "(5) he never gave up the chase (states %s)" % str(_seen))
	_check(t_search >= 4.0 and t_search <= 9.0, "(5) giveUpTime is 5 s, he gave up after %.1f s" % t_search)
	var t_return := _until([p], func(): return _brain.state == "return", 40.0)
	_check(t_return > 0.0, "(5) the search never ended (states %s)" % str(_seen))
	_check(_brain.alert_left > 0.0, "(5) he should be jumpy after a search")
	var t_patrol := _until([p], func(): return _brain.state == "patrol", 40.0)
	_check(t_patrol > 0.0, "(5) he never got back to his beat (states %s)" % str(_seen))
	_check(_seen == ["suspicious", "chase", "search", "return", "patrol"], "(5) state order was %s" % str(_seen))
	_check(_raid.calls == 0, "(5) the raid ended though nobody was caught")
	print("GUARD BRAIN case 5: gave up after %.1f s, searched %.1f s, walked back %.1f s, states %s" % [t_search, t_return, t_patrol, str(_seen)])
	p.queue_free()

# ---- 6. caught ----------------------------------------------------------------------------------------------------------

func _case_catch() -> void:
	await _new_guard()
	var p := _player(Vector3(0, 0, -3), 0.6, 0.0)
	var got := [0]
	_brain.caught.connect(func(_who): got[0] += 1)
	var t := _until([p], func(): return _brain.state == "caught", 12.0)
	_check(t > 0.0, "(6) he never caught a lit player 3 m away (states %s)" % str(_seen))
	_until([p], func(): return false, 2.5)
	_check(_brain.state == "caught" and _guard.model.get_state() == "cuff", "(6) he should hold you in the cuff pose (%s / %s)" % [_brain.state, _guard.model.get_state()])
	_until([p], func(): return false, 2.5)
	_check(_raid.calls == 1, "(6) RaidRun.cuffed() was called %d times, expected 1" % _raid.calls)
	_check(got[0] == 1 and _brain.caught_count == 1, "(6) the caught signal fired %d times" % got[0])
	_check(_brain.state in ["return", "patrol"] and _brain.peace.has(p.get_instance_id()), "(6) after the cuffs he should walk back and leave you alone (%s)" % _brain.state)
	print("GUARD BRAIN case 6: caught after %.1f s, RaidRun.cuffed() calls %d, states %s" % [t, _raid.calls, str(_seen)])
	p.queue_free()

# ---- 6b. his torch beam on you ----------------------------------------------------------------------------------------

# A dark, still person is seen only up close; in the torch beam from much farther. The beam is the real light on his hand.
func _case_beam() -> void:
	await _new_guard()
	_guard.model.look_at_point(Vector3(0, 1.0, -10))   # torch aimed 10 m ahead at chest height
	for i in 90:
		_step([])
	var p := _player(Vector3(0, 0, -10), 0.06, 0.0)
	_brain._looking = true
	_brain._look_point = Vector3(0, 1.0, -10)
	for i in 30:
		_step([p])
	var in_beam: float = _brain.best["inputs"]["beam"]
	var with_beam: float = _brain.best["sight"]
	_guard.model.set_torch(false)
	_step([p])
	for i in 30:
		_step([p])
	var no_beam: float = _brain.best["sight"]
	_check(in_beam > 0.3, "(6b) a person in the middle of his torch beam at 10 m should be lit (beam %.2f)" % in_beam)
	_check(with_beam > 1.0 and no_beam < 0.5, "(6b) dark and still at 10 m: seen in the beam (%.2f), not without (%.2f)" % [with_beam, no_beam])
	print("GUARD BRAIN case 6b: dark still person 10 m ahead: sight margin %.2f in his beam (beam light %.2f), %.2f with the torch off" % [with_beam, in_beam, no_beam])
	p.queue_free()

# ---- 7. two players, the eye, the host gate -----------------------------------------------------------------------------

func _case_two_players() -> void:
	await _new_guard()
	var far_dark := _player(Vector3(-25, 0, 20), 0.04, 0.0)
	var near_lit := _player(Vector3(0, 0, -7), 0.5, 0.0)
	_until([far_dark, near_lit], func(): return _brain.state == "chase", 8.0)
	_check(_brain.state == "chase" and _brain._target == near_lit, "(7) with two players he should chase the one he notices (target %s)" % str(_brain._target))
	_check(_brain.is_authority(), "(7) single-player must count as the host")
	far_dark.queue_free()
	near_lit.queue_free()
	_guard.queue_free()
	await physics_frame
	_guard = null

# ---- 8. two guards, one eye: each keeps his own entry, counted in game time (#994, #1284) ------------------------

var _near: GuardBrain
var _far: GuardBrain
var _eye_player: FakePlayer

# The noise tick on the eye: it hangs on the distance only (his gaze and torch move the visibility one), lowest for the near one.
func _noise_tick() -> float:
	return float((_eye_player.get_node("StealthEye") as FakeEye).last.get("noise", -1.0))

# One frame of 1/60 s for both, the near one first; returns the noise tick after it.
func _both(near_sees: Array, far_sees: Array) -> float:
	_near.tick(_dt, near_sees)
	_far.tick(_dt, far_sees)
	return _noise_tick()

func _entries() -> int:
	return (_eye_player.get_node("StealthEye").get_meta("hud_ticks", {}) as Dictionary).size()

func _case_ticks_game_time() -> void:
	await _new_guard()
	var near_body := _guard
	_near = _brain
	_guard = null   # or the next one would free him
	await _new_guard()
	_far = _brain
	_guard.global_position = Vector3(3, 0, 8)
	_eye_player = _player(Vector3(0, 0, -7), 0.5, 0.0)
	var eye := FakeEye.new()
	eye.name = "StealthEye"
	_eye_player.add_child(eye)
	await physics_frame
	var see := [_eye_player]
	_near._sense_acc = 0.05   # the near one looks first, the far one 3 frames later
	_far._sense_acc = 0.0
	for i in 30:
		_both(see, see)
	var near_noise := _noise_tick()
	_check(_far.best.has("sight") and float(_far.best["sight"]) >= 1.0, "(8) the far guard should see the player too")
	_check(_entries() == 2, "(8) both guards should have their own entry (%d)" % _entries())

	# A frame that takes 700 ms of real time, right after the near one has looked: the far one looks next.
	var n := 0
	while _near._sense_acc != 0.0 and n < 30:
		_both(see, see)
		n += 1
	OS.delay_msec(700)
	var moved: Array[int] = []
	for f in range(1, 31):
		if not is_equal_approx(_both(see, see), near_noise) or _entries() != 2:
			moved.append(f)
	_check(moved.is_empty(), "(8) after a 700 ms stall the tick changed on frames %s" % str(moved))

	# Paused: the engine drives both brains, then the tree stops for 700 ms; the far one looks first afterwards.
	_near.set_physics_process(true)
	_far.set_physics_process(true)
	for i in 30:
		await physics_frame
	paused = true
	var age_before := _near.age
	for i in 5:
		await physics_frame
	OS.delay_msec(700)
	for i in 5:
		await physics_frame
	_check(_near.age == age_before, "(8) a paused guard kept thinking")
	_near._sense_acc = 0.0
	_far._sense_acc = 0.09
	paused = false
	moved = []
	for f in range(1, 31):
		await physics_frame
		if not is_equal_approx(_noise_tick(), near_noise) or _entries() != 2:
			moved.append(f)
	_check(moved.is_empty(), "(8) after a pause the tick changed on frames %s" % str(moved))
	_near.set_physics_process(false)
	_far.set_physics_process(false)

	# The near one stops noticing him: at his next look only his entry goes. Then the far one: nothing is left.
	n = 0
	while _near._sense_acc != 0.0 and n < 30:
		_both(see, see)
		n += 1
	var took := -1
	for f in range(1, 31):
		if not is_equal_approx(_both([], see), near_noise):
			took = f
			break
	_check(took > 0 and took <= 7 and _entries() == 1 and _noise_tick() > near_noise,
		"(8) the near one letting go should leave the far one's tick at his next look (frame %d, %d entries, %s)" % [took, _entries(), str(eye.last)])
	for f in 8:
		_both([], [])
	_check(eye.last.is_empty() and _entries() == 0, "(8) nobody left, but the tick stays: %s" % str(eye.last))
	print("GUARD BRAIN case 8: stall and pause keep both entries; the near guard's goes on frame %d" % took)
	_eye_player.queue_free()
	near_body.queue_free()
	_guard.queue_free()
	await physics_frame
	_guard = null
