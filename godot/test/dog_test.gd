# Headless test of the guard's dog (#542, scripts/npc/dog_brain.gd, dog_model.gd, dog_sound.gd, depot6_guards.gd).
#   godot --headless --path godot -s res://test/dog_test.gd
# A small world (a floor, a wall, a flat walkable mesh), a guard with a brain and a dog, and a fake player (a Node3D with the stealth_*
# numbers the real player feeds). Guard, brain and dog are stepped BY HAND at a fixed step (no waiting).
# Cases: (0) the dice (dogChance 0 / 1 / seeded), the model, the voice; (1) the dog walks at his heel, also when he runs;
# (2) a standing, dark player 6.5 m away BEHIND A WALL: the dog smells him (a wall only thins scent), whines, barks, and the guard (who
# sees and hears nothing) is sent to the spot; the nose's reach by posture (crouched still 6 m, crouched moving 9 m, standing 14 m,
# running 18 m), 0.6x per wall, two walls at most; 30 m away it smells nothing, but a RUNNING player 33 m away is heard, and a wall in
# between dulls that (3); (2b) its body: a player's body stops against the dog, a guard's does not; (2c) the noise bar's feed;
# (4) reachUp: a player up on a roof is smelled but out of reach: the dog does not strain, the guard is sent to the DOG; (5) the fit of
# barking ends: tired -> calm -> heel; a player who leaves -> heel; (6) the host gate; (7) depot 6 itself: dogChance 1 gives every guard
# a dog that follows him over the real mesh, dogChance 0 gives none.
# Prints "DOG OK" (exit 0) or "DOG FAIL: <reason>" (exit 1). Barks and the model cannot be heard or seen here.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Sound := preload("res://scripts/npc/dog_sound.gd")
const NoiseBarScript := preload("res://scripts/noise_bar.gd")
const TIMEOUT_MS := 120000  # only a guard against hanging; tests run four at a time (#737)

class FakePlayer extends Node3D:
	var stealth_visibility := 0.0
	var stealth_noise := 0.0
	var stealth_light := 0.0
	var stealth_move := "still"
	var stealth_stance := "stand"

# What the noise bar reads from the player's stealth node.
class FakeSrc extends Node:
	var stance := "crouch"
	var noise := 0.1

class Rig extends RefCounted:
	var guard: GuardPatrol
	var brain: GuardBrain
	var dog: DogBrain
	var seen: Array[String] = []   # the dog's states in order
	var dog_was_driven := false    # the dog drove itself when it was made (true on the host, false on a client)

var _fails: Array[String] = []
var _root: Node3D
var _wall: StaticBody3D
var _wall2: StaticBody3D
var _dt := 1.0 / 60.0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _finish() -> void:
	if _fails.is_empty():
		print("DOG OK")
		quit(0)
	else:
		for f in _fails:
			printerr("DOG FAIL: " + f)
		quit(1)

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _run() -> void:
	_case_dice()
	await _build_world()
	_case_model_and_voice()
	await _case_heel()
	await _case_gait()
	await _case_smell_through_wall()
	await _case_smell_by_posture()
	await _case_body()
	await _case_noise_bar()
	await _case_noise_bar_age()
	await _case_hearing()
	await _case_reach()
	await _case_fit_and_lose()
	await _case_host_gate()
	await _case_depot6()
	_finish()

# ---- 0. the dice, the model, the voice -------------------------------------------------------------------------

func _case_dice() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 542
	var zero := 0
	var one := 0
	var half := 0
	for i in 1000:
		zero += 1 if DogBrain.roll(0.0, rng) else 0
		one += 1 if DogBrain.roll(1.0, rng) else 0
		half += 1 if DogBrain.roll(0.5, rng) else 0
	_check(zero == 0, "dogChance 0 gave %d dogs in 1000 rolls" % zero)
	_check(one == 1000, "dogChance 1 gave only %d dogs in 1000 rolls" % one)
	_check(half > 420 and half < 580, "dogChance 0.5 gave %d dogs in 1000 rolls" % half)
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 7
	b.seed = 7
	var same := true
	for i in 20:
		same = same and DogBrain.roll(0.5, a) == DogBrain.roll(0.5, b)
	_check(same, "the same seed should give the same dice")
	_check(float(GameData.load_data("dog")["DOG"]["chance"]) == float(GameData.load_data("guards")["GUARD_TUNING"]["dogChance"]), "dog.json chance differs from guards.json dogChance")
	var d: Dictionary = GameData.load_data("dog")["DOG"]
	var g: Dictionary = GameData.load_data("guards")["DOG_TUNING"]
	_check(not d.has("smellRadius") and float(d["smell"]["standing"]) < float(g["smellRadius"]) and float(d["leashMax"]) == float(g["leashMax"]) and float(d["followDistance"]) == float(g["followDistance"]), "dog.json numbers differ from DOG_TUNING (the smell is balanced on purpose: no flat smellRadius, standing radius under the old 22)")

func _case_model_and_voice() -> void:
	var m := DogModel.new()
	root.add_child(m)
	var meshes := m.find_children("*", "MeshInstance3D", true, false)
	_check(meshes.size() >= 8, "the dog model has only %d meshes" % meshes.size())
	var poses := {}
	for mode in DogModel.MODES:
		m.play(mode)
		for i in 30:
			m.advance(0.05)
		poses[mode] = [(m._parts.head as Node3D).rotation, (m._parts.body as Node3D).position, ((m._parts.legs as Array)[0] as Node3D).rotation]
	_check(poses["lie"][1].y < -0.2, "a lying dog should sit low, body y %.2f" % poses["lie"][1].y)
	_check(poses["sniff"][0] != poses["idle"][0], "sniffing should lower the head")
	_check(poses["bark"][0] != poses["idle"][0], "barking should raise the head")
	m.play("walk")
	m.play("nonsense")
	m.advance(0.05)
	_check(m.mode == "walk", "an unknown mode should be ignored (is %s)" % m.mode)
	_check(m.collar_position().y > 0.3 and m.collar_position().y < 0.8, "the collar is at an odd height %.2f" % m.collar_position().y)
	m.queue_free()
	var b0 := Sound.bark(0)
	var b1 := Sound.bark(1)
	var w := Sound.whine()
	_check(b0 != null and w != null, "the voice did not build")
	if b0 != null and w != null:
		_check(b0.data.size() == int(0.4 * 22050) * 2, "a bark should be 0.4 s, is %d bytes" % b0.data.size())
		_check(w.data.size() == int(0.9 * 22050) * 2, "the whine should be 0.9 s, is %d bytes" % w.data.size())
		var peak := 0
		for i in range(0, b0.data.size(), 2):
			peak = maxi(peak, absi(b0.data.decode_s16(i)))
		_check(peak > 8000, "the bark is silent (peak %d)" % peak)
		_check(b0.data != b1.data, "two barks should differ")
		_check(Sound.bark(0) == b0, "a bark should be built once")

# ---- the world ----------------------------------------------------------------------------------------------------

func _build_world() -> void:
	_root = Node3D.new()
	_root.name = "TestWorld"
	root.add_child(_root)
	var floor_body := StaticBody3D.new()
	var fs := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(200, 1, 200)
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
	_wall.position = Vector3(300, 2, 0)   # parked away; moved between the dog and the player when a case wants it
	_root.add_child(_wall)
	_wall2 = StaticBody3D.new()
	var ws2 := CollisionShape3D.new()
	ws2.shape = wb
	_wall2.add_child(ws2)
	_wall2.position = Vector3(300, 2, 10)
	_root.add_child(_wall2)
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-90, 0, -90), Vector3(90, 0, -90), Vector3(90, 0, 90), Vector3(-90, 0, 90)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	_root.add_child(region)
	for i in 3:
		await physics_frame
	var map := _root.get_world_3d().navigation_map
	var n := 0
	while NavigationServer3D.map_get_iteration_id(map) == 0 and n < 120:
		await physics_frame
		n += 1

# A guard with a brain and a dog at `route` (list of [x, z, pause]); first point = where he stands. Everything stepped by hand.
func _rig(route: Array, variant := "suchar") -> Rig:
	var cfg := GameData.load_data("depot6/guards")
	var pts := []
	for p in route:
		pts.append({"x": p[0], "z": p[1], "pause_s": p[2], "look_yaw": 0})
	var def := {"id": "T", "variant": variant, "speed": 1.6, "runSpeed": 3.05, "start": 0, "route": pts}
	var r := Rig.new()
	r.guard = GuardPatrol.create(def, cfg["tuning"], true)
	_root.add_child(r.guard)
	r.guard.drive_enabled = false
	r.brain = GuardBrain.attach(r.guard)
	r.brain.set_physics_process(false)
	r.brain.cfg["arrivalGrace"] = 0.0
	r.dog = DogBrain.attach(r.guard)
	r.dog_was_driven = r.dog.is_physics_processing()
	r.dog.set_physics_process(false)
	r.dog.cfg["arrivalGrace"] = 0.0
	r.dog.state_changed.connect(func(_a, b): r.seen.append(b))
	for i in 3:
		await physics_frame
	return r

func _step(r: Rig, players: Array) -> void:
	r.guard.step(_dt)
	r.guard.model.advance(_dt)
	r.brain.tick(_dt, players)
	if is_instance_valid(r.dog):
		r.dog.tick(_dt, players)
		r.dog.model.advance(_dt)

func _steps(r: Rig, players: Array, secs: float, done := Callable()) -> float:
	var t := 0.0
	while t < secs:
		_step(r, players)
		t += _dt
		if done.is_valid() and done.call():
			return t
	return -1.0

func _free(r: Rig) -> void:
	r.guard.queue_free()
	await physics_frame

func _player(pos: Vector3, noise := 0.0) -> FakePlayer:
	var p := FakePlayer.new()
	p.name = "FakePlayer"
	_root.add_child(p)
	p.global_position = pos
	p.stealth_noise = noise
	return p

# ---- 1. at his heel -------------------------------------------------------------------------------------------------

func _case_heel() -> void:
	var r := await _rig([[-20.0, 0.0, 0.0], [20.0, 0.0, 0.0]])
	_check(r.dog.get_parent() == r.guard and r.dog.is_in_group("dog"), "(1) the dog should be a child of the guard, in the group dog")
	_check(r.dog.top_level, "(1) the dog should walk by itself (top_level)")
	var lead := float(r.dog.cfg["leashMax"])
	var far := 0.0
	var near := INF
	var behind := 0.0
	var n := 0
	var x0 := r.guard.global_position.x
	for i in 900:   # 15 s of walking
		_step(r, [])
		var d := _flat(r.dog.global_position, r.guard.global_position)
		far = maxf(far, d)
		if i > 120:
			near = minf(near, d)
			behind += (r.dog.global_position - r.guard.global_position).dot(r.guard.forward())
			n += 1
	_check(r.guard.global_position.x - x0 > 15.0, "(1) the guard only walked %.1f m in 15 s" % (r.guard.global_position.x - x0))
	_check(far <= lead + 0.2, "(1) the dog got %.2f m from him (the lead is %.1f m)" % [far, lead])
	_check(near > 0.25, "(1) the dog walked into the man (%.2f m)" % near)
	_check(behind / n < -0.3, "(1) the dog should walk behind him, mean %.2f m along his heading" % (behind / n))
	_check(absf(r.dog.global_position.y - r.guard.global_position.y) < 0.15, "(1) the dog is off the ground: %.2f vs %.2f" % [r.dog.global_position.y, r.guard.global_position.y])
	_check(r.dog.state == "heel", "(1) with nobody about the dog should stay at heel (is %s)" % r.dog.state)
	_check(r.dog.model.mode == "walk" or r.dog.model.mode == "run", "(1) a walking dog should play the walk (is %s)" % r.dog.model.mode)
	# he runs: the dog keeps up
	r.guard.go_to(Vector3(0, 0, 40), true)
	var far_run := 0.0
	for i in 480:
		_step(r, [])
		far_run = maxf(far_run, _flat(r.dog.global_position, r.guard.global_position))
	_check(far_run <= lead + 0.35, "(1) running, the dog fell %.2f m behind (lead %.1f m)" % [far_run, lead])
	_check(r.dog.model.mode == "run" or r.dog.model.mode == "walk", "(1) a dog trotting after a running man should play the run or walk (is %s)" % r.dog.model.mode)
	# the lead is drawn from his belt to the collar
	r.dog._draw_leash()
	_check(r.dog._leash.visible, "(1) the lead should be drawn")
	await _free(r)

# ---- 1b. dragged by a running guard the legs keep up with the ground (no sliding) ------------------------------------

func _case_gait() -> void:
	for want in [1.4, 4.6, 5.4]:
		var r := await _rig([[0.0, -60.0, 1000.0]])
		r.guard.walk_speed = minf(want, 1.4)
		r.guard.run_speed = want
		r.guard.go_to(Vector3(0, 0, 60), want > 2.0)
		var real := 0.0
		var fed := 0.0
		var legs := 0.0   # the ground speed the step cycle stands for: speed_scale x the speed that gait is drawn for
		var n := 0
		var guard_from := Vector3.ZERO
		for i in 300:   # 5 s; the first 2 s are the start
			var before := r.dog.global_position
			_step(r, [])
			if i == 120:
				guard_from = r.guard.global_position
			if i >= 120:
				real += _flat(r.dog.global_position, before) / _dt
				fed += r.dog.speed_now
				var ref := float(r.dog.cfg["catchUpSpeed" if r.dog.model.mode == "run" else "walkSpeed"])
				legs += r.dog.model.speed_scale * ref
				n += 1
		var guard_speed := _flat(r.guard.global_position, guard_from) / (n * _dt)
		real /= n
		fed /= n
		legs /= n
		print("gait: guard %.2f m/s, dog real %.2f, fed %.2f, legs %.2f (%s)" % [guard_speed, real, fed, legs, r.dog.model.mode])
		_check(absf(guard_speed - want) < 0.2, "(1b) the guard walked at %.2f m/s, not %.1f" % [guard_speed, want])
		_check(absf(fed - real) < 0.1 * real, "(1b) at %.1f m/s the dog moves %.2f but its animation is fed %.2f" % [want, real, fed])
		_check(absf(legs - real) < 0.1 * real, "(1b) at %.1f m/s the dog moves %.2f but its legs step for %.2f" % [want, real, legs])
		await _free(r)

# ---- 2. the nose does not care about walls ------------------------------------------------------------------------------

func _case_smell_through_wall() -> void:
	var r := await _rig([[0.0, 0.0, 1000.0]])
	for i in 60:
		_step(r, [])
	_check(r.guard.global_position.length() < 0.6, "(2) the guard did not stand at the origin: %s" % r.guard.global_position)
	await _move_wall(Vector3(0, 2, -3))
	var p := _player(Vector3(0, 0, -6.5))   # standing still, dark, 6.5 m ahead, a wall between: the man sees and hears nothing
	var t := _steps(r, [p], 6.0, func(): return r.dog.barks >= 1)
	_check(t > 0.0, "(2) the dog never barked at a player 6.5 m away behind a wall (state %s, noticed %.2f)" % [r.dog.state, r.dog.noticed])
	_check(r.seen.size() >= 2 and r.seen[0] == "alert" and r.seen[1] == "bark", "(2) the dog should go alert, then bark (saw %s)" % str(r.seen))
	_check(t > 1.5, "(2) the dog barked after only %.2f s: it should whine and strain first (alertFor)" % t)
	_check(r.dog.model.mode == "bark" or r.dog.model.mode == "walk", "(2) a barking dog should play the bark (is %s)" % r.dog.model.mode)
	# the guard was told at the first bark and walks to the player's place
	_steps(r, [p], 0.2)
	_check(r.dog.reports >= 1, "(2) the dog never told his guard")
	_check(r.brain.state == "check", "(2) the guard should go and check what the dog barks at (is %s)" % r.brain.state)
	_check(_flat(r.brain._check_pos, p.global_position) < 0.5, "(2) the guard should be sent to the player's spot, was sent to %s" % r.brain._check_pos)
	_check(_flat(r.dog.last_report_pos, p.global_position) < 0.5, "(2) the dog's report should be where the player is, not %s" % r.dog.last_report_pos)
	# on the way he strains toward what it smells: ahead of the guard, not behind
	var ahead := -INF
	for i in 120:
		_step(r, [p])
		ahead = maxf(ahead, (r.dog.global_position - r.guard.global_position).dot(Vector3(0, 0, -1)))
	_check(ahead > 0.4, "(2) the dog should strain toward the player: at most %.2f m ahead of the man" % ahead)
	print("DOG smell through a wall: first bark after %.2f s, strains %.2f m ahead of the man, guard sent to %s (player at %s)" % [t, ahead, r.brain._check_pos, p.global_position])
	# the guard never saw or heard the player himself, so it was the dog that did it: a guard WITHOUT a dog stays on his beat
	var plain := await _rig([[0.0, 0.0, 1000.0]])
	plain.dog.queue_free()
	await physics_frame

	_steps(plain, [p], 8.0)
	_check(plain.brain.state == "patrol", "(2) a guard with no dog should not notice a still dark player behind a wall (is %s)" % plain.brain.state)
	await _free(plain)
	# outside the nose's reach (even a runner is smelled only to 18 m): nothing
	var r2 := await _rig([[40.0, 0.0, 1000.0]])
	var p3 := _player(Vector3(40, 0, -30))
	_steps(r2, [p3], 5.0)
	_check(r2.dog.state == "heel" and r2.dog.barks == 0, "(2) a standing player 30 m away should not be smelled (state %s)" % r2.dog.state)
	_check(not bool(r2.dog.perceive(p3)["smell"]), "(2) 30 m is outside the smell radius (standing 14 m)")
	await _move_wall(Vector3(300, 2, 0))
	await _free(r2)
	p3.queue_free()
	p.queue_free()
	await _free(r)

# ---- 2a. how far the nose reaches, by posture and walls ---------------------------------------------------------------

func _smells(r: Rig, p: FakePlayer, z: float) -> bool:
	p.global_position = Vector3(0, 0, z)
	return bool(r.dog.perceive(p)["smell"])

func _case_smell_by_posture() -> void:
	var r := await _rig([[0.0, 0.0, 1000.0]])
	for i in 60:
		_step(r, [])
	var sm: Dictionary = r.dog.cfg["smell"]
	_check(float(sm["stillCrouched"]) < float(sm["crouchMoving"]) and float(sm["crouchMoving"]) < float(sm["standing"]) and float(sm["standing"]) < float(sm["running"]), "(2a) smell radii should grow: still crouched < crouched moving < standing < running")
	var p := _player(Vector3(0, 0, -50))
	# the dog stands about 0.7 m behind the guard (z +0.7): distances below are to the dog
	p.stealth_stance = "crouch"   # crouched and still: 6 m
	_check(_smells(r, p, -4.0), "(2a) a crouched, still player 4.7 m away should be smelled (radius %.0f)" % float(sm["stillCrouched"]))
	_check(not _smells(r, p, -7.0), "(2a) a crouched, still player 7.7 m away should NOT be smelled")
	p.stealth_move = "walk"       # creeping crouched: 9 m
	p.stealth_noise = 0.1
	_check(_smells(r, p, -7.0), "(2a) a creeping player 7.7 m away should be smelled (radius %.0f)" % float(sm["crouchMoving"]))
	_check(not _smells(r, p, -10.0), "(2a) a creeping player 10.7 m away should NOT be smelled")
	p.stealth_stance = "stand"    # walking upright: 14 m
	p.stealth_noise = 0.5
	_check(_smells(r, p, -12.0), "(2a) a walking player 12.7 m away in the open should be found (radius %.0f)" % float(sm["standing"]))
	_check(not _smells(r, p, -15.0), "(2a) a walking player 15.7 m away should NOT be smelled")
	p.stealth_move = "run"        # running: 18 m
	p.stealth_noise = 1.0
	_check(_smells(r, p, -17.0), "(2a) a runner 17.7 m away should be smelled (radius %.0f)" % float(sm["running"]))
	_check(not _smells(r, p, -19.0), "(2a) a runner 19.7 m away should NOT be smelled by nose (he is heard instead)")
	_check(bool(r.dog.perceive(p)["hear"]), "(2a) ...a runner 19.7 m away is heard")
	# a crouched still player 8 m behind a wall: nothing (6 m x 0.6 = 3.6 m, and 8 m is beyond 6 m even in the open)
	p.stealth_stance = "crouch"
	p.stealth_move = "still"
	p.stealth_noise = 0.0
	await _move_wall(Vector3(0, 2, -3))
	_check(not _smells(r, p, -7.3), "(2a) a crouched, still player 8 m behind a wall should not be found")
	# a wall thins the nose: standing 6.4 m ahead, 14 m x 0.6 = 8.4 m
	p.stealth_stance = "stand"
	_check(_smells(r, p, -6.4), "(2a) one wall: a standing player 7.1 m away should still be smelled (radius x0.6 = 8.4)")
	_check(not _smells(r, p, -9.5), "(2a) one wall: a standing player 10.2 m away should NOT be smelled (radius 8.4)")
	var one: Dictionary = r.dog.perceive(p)
	_check(int(one["walls"]) == 1 and absf(float(one["smell_radius"]) - 8.4) < 0.01, "(2a) one wall should leave 8.4 m, got %d walls and %.2f m" % [int(one["walls"]), float(one["smell_radius"])])
	await _move_wall2(Vector3(0, 2, -4.5))
	_check(not _smells(r, p, -6.4), "(2a) two walls: a standing player 7.1 m away should NOT be smelled (radius x0.36 = 5.0)")
	var two: Dictionary = r.dog.perceive(p)
	_check(int(two["walls"]) == 2 and absf(float(two["smell_radius"]) - 14.0 * 0.36) < 0.01, "(2a) two walls should leave 5.04 m, got %d walls and %.2f m" % [int(two["walls"]), float(two["smell_radius"])])
	print("DOG smell radii: crouched still %.0f, creeping %.0f, standing %.0f, running %.0f m; one wall x%.1f -> %.1f m, two walls -> %.2f m" % [float(sm["stillCrouched"]), float(sm["crouchMoving"]), float(sm["standing"]), float(sm["running"]), float(sm["wallFactor"]), float(one["smell_radius"]), float(two["smell_radius"])])
	await _move_wall(Vector3(300, 2, 0))
	await _move_wall2(Vector3(300, 2, 10))
	p.queue_free()
	await _free(r)

# ---- 2b. the body -------------------------------------------------------------------------------------------------------------

func _walker(mask: int, from: Vector3) -> CharacterBody3D:
	var b := CharacterBody3D.new()
	b.collision_layer = 0
	b.collision_mask = mask
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	cs.shape = cap
	cs.position = Vector3(0, 0.85, 0)
	b.add_child(cs)
	_root.add_child(b)
	b.global_position = from
	return b

func _case_body() -> void:
	var r := await _rig([[0.0, 0.0, 1000.0]])
	for i in 60:
		_step(r, [])
	await physics_frame
	var body: AnimatableBody3D = r.dog.body
	_check(body != null and body.collision_layer == 4 and body.collision_mask == 0, "(2b) the dog's body should be on layer 3 and look at nothing")
	_check((r.guard.collision_mask & 4) == 0 and (r.guard.collision_layer & 4) == 0, "(2b) the guard must not collide with the dog (mask %d)" % r.guard.collision_mask)
	var size: Vector3 = (body.get_child(0) as CollisionShape3D).shape.size
	_check(absf(size.x - 0.3) < 0.01 and absf(size.y - 0.6) < 0.01 and absf(size.z - 0.8) < 0.01, "(2b) the body should be 0.3 x 0.6 x 0.8 m, is %s" % str(size))
	var dpos: Vector3 = r.dog.global_position
	# a body that looks at layer 3 (the player) walks into the dog from the side and stops
	var player := _walker(1 | 4, Vector3(dpos.x, 0.02, dpos.z - 3.0))
	var nearest := INF
	for i in 240:
		player.move_and_collide(Vector3(0, 0, 0.02))   # 1.2 m/s at 60 Hz
		await physics_frame
		nearest = minf(nearest, _flat(player.global_position, dpos))
	_check(nearest >= 0.40, "(2b) the player should stop against the dog: came to %.2f m of its middle" % nearest)
	_check(_flat(player.global_position, dpos) < 1.2, "(2b) the walker should have come right up to the dog, stopped %.2f m away" % _flat(player.global_position, dpos))
	# a body that does not (a guard, the rays) goes straight through
	var ghost := _walker(1, Vector3(dpos.x, 0.02, dpos.z - 3.0))
	var through := INF
	for i in 240:
		ghost.move_and_collide(Vector3(0, 0, 0.02))
		through = minf(through, _flat(ghost.global_position, dpos))
	_check(through < 0.2, "(2b) a body that does not look at layer 3 should pass through the dog (came to %.2f m)" % through)
	print("DOG body: a player's body stopped %.2f m from the dog's middle, a guard's walked through (%.2f m)" % [nearest, through])
	player.queue_free()
	ghost.queue_free()
	await _free(r)

# ---- 2c. the noise bar's feed -----------------------------------------------------------------------------------------------

func _case_noise_bar() -> void:
	var r := await _rig([[0.0, 0.0, 1000.0]])
	for i in 60:
		_step(r, [])
	var p := _player(Vector3(0, 0, -10.0))
	p.stealth_stance = "crouch"
	var src := FakeSrc.new()
	p.add_child(src)
	var bar: NoiseBarScript = NoiseBarScript.new()
	bar.name = "NoiseBar"
	p.add_child(bar)
	bar.setup(src)
	await process_frame
	# standing or not sneaking: the dog does not even ask
	src.stance = "stand"
	_steps(r, [p], 0.5)
	_check(bar.dog_state() == "none", "(2c) a player who is not sneaking gets no dog on the bar (is %s)" % bar.dog_state())
	src.stance = "crouch"
	_steps(r, [p], 0.5)
	_check(bar.dog_state() == "idle", "(2c) a crouched player 10 m from a dog that finds nothing: idle dog on the bar (is %s)" % bar.dog_state())
	var thr := 100.0 / float(r.dog.cfg["hearRunning"])
	var want := thr * float(r.dog.perceive(p)["dist"])
	_check(bar.dog_tick > 0.0 and absf(bar.dog_tick - want) < 3.0, "(2c) the dog's tick should sit where its ears need you to be loud: %.1f (about %.1f)" % [bar.dog_tick, want])
	# creeping crouched 7 m: the nose has it
	p.global_position = Vector3(0, 0, -7.0)
	p.stealth_move = "walk"
	p.stealth_noise = 0.1
	_steps(r, [p], 0.4)
	_check(bar.dog_state() == "smell" or bar.dog_state() == "both", "(2c) a creeping player 7.7 m away is smelled: bar says %s" % bar.dog_state())
	# a loud one (noise 1.0) 5 m away, crouched (a fall, a clang): heard as well
	p.global_position = Vector3(0, 0, -5.0)
	p.stealth_noise = 1.0
	_steps(r, [p], 0.4)
	_check(bar.dog_state() == "both", "(2c) a loud noise 5.7 m away is smelled and heard: bar says %s" % bar.dog_state())
	# out of its range: the dog takes itself off the bar
	p.global_position = Vector3(0, 0, -80.0)
	_steps(r, [p], 0.4)
	_check(bar.dog_state() == "none", "(2c) 80 m away the dog leaves the bar (is %s)" % bar.dog_state())
	print("DOG noise bar: dog tick %.1f at 10.7 m, states idle / smell / both fed by the dog's sniff" % want)
	p.queue_free()
	await _free(r)

# (2d) A silent dog's mark is forgotten after `dogStale` seconds of GAME time (#991): a stalled machine or a pause must not
# age it. Needs --fixed-fps 60.
func _case_noise_bar_age() -> void:
	var p := _player(Vector3(0, 0, -10.0))
	var src := FakeSrc.new()
	p.add_child(src)
	var bar: NoiseBarScript = NoiseBarScript.new()
	p.add_child(bar)
	bar.setup(src)
	await process_frame
	await process_frame
	var stale := float(GameData.load_data("stealth")["NOISE_BAR"]["dogStale"])
	var frames := roundi(stale * 60.0)   # the last frame on which the mark is still there
	_check(absf(root.get_process_delta_time() - _dt) < 0.0001, "(2d) run with --fixed-fps 60 (frame %.4f s)" % root.get_process_delta_time())
	var data := {"noise": 40.0, "smell": false, "hear": false}
	bar.set_dog(21, 9.0, data)
	var held := 0
	for i in frames:
		if i == 5:
			OS.delay_msec(700)   # one stall longer than dogStale
		await process_frame
		if bar.dog_state() == "idle":
			held += 1
	_check(held == frames, "(2d) the mark should stay for %d frames through a 700 ms stall, stayed %d" % [frames, held])
	await process_frame
	_check(bar.dog_state() == "none", "(2d) the mark should be gone the frame after %.2f s of game time (is %s)" % [stale, bar.dog_state()])
	# a paused game does not age it
	bar.set_dog(21, 9.0, data)
	for i in frames - 1:
		await process_frame
	paused = true
	for i in 3 * frames:
		await process_frame
	paused = false
	await process_frame
	_check(bar.dog_state() == "idle", "(2d) %d paused frames must not age the mark (is %s)" % [3 * frames, bar.dog_state()])
	await process_frame
	_check(bar.dog_state() == "none", "(2d) after the pause the age goes on where it stopped (is %s)" % bar.dog_state())
	print("DOG noise bar age: mark held %d frames (%.2f s of game time, 700 ms stall inside), gone on the next; %d paused frames did not count" % [held, held * _dt, 3 * frames])
	p.queue_free()
	await process_frame

# ---- 3. the ears ----------------------------------------------------------------------------------------------------------

func _case_hearing() -> void:
	var r := await _rig([[0.0, 0.0, 1000.0]])
	for i in 60:
		_step(r, [])
	var runner := _player(Vector3(0, 0, -33), 1.0)   # sprinting, 33 m away: the man hears 30 m, the dog 35 m
	var res := r.dog.perceive(runner)
	_check(bool(res["hear"]) and not bool(res["smell"]), "(3) a running player 33 m away should be heard, not smelled (hear %s smell %s margin %.2f)" % [res["hear"], res["smell"], res["margin"]])
	var t := _steps(r, [runner], 4.0, func(): return r.dog.state != "heel")
	_check(t > 0.0, "(3) the dog should react to a runner 33 m away (state %s)" % r.dog.state)
	runner.stealth_noise = 0.5   # a walking step carries half as far
	_check(not bool(r.dog.perceive(runner)["hear"]), "(3) a walking step should not be heard 33 m away")
	runner.stealth_noise = 1.0
	await _move_wall(Vector3(0, 2, -16))
	_check(not bool(r.dog.perceive(runner)["hear"]), "(3) a wall should dull a runner 33 m away below what the dog hears")
	await _move_wall(Vector3(300, 2, 0))
	runner.queue_free()
	await _free(r)

# ---- 4. reachUp -------------------------------------------------------------------------------------------------------------

func _case_reach() -> void:
	var r := await _rig([[0.0, 0.0, 1000.0]])
	for i in 60:
		_step(r, [])
	var up := float(r.dog.cfg["reachUp"])
	var eye := float(r.dog.cfg["eyeHeight"])
	var base := r.dog.global_position.y
	var low := _player(Vector3(0, base + up - eye - 0.1, -12))
	var high := _player(Vector3(0, base + up - eye + 0.1, -12))
	_check(r.dog.can_reach(low), "(4) eyes %.1f m above its feet are within reach (reachUp %.1f)" % [up - 0.1, up])
	_check(not r.dog.can_reach(high), "(4) eyes %.1f m above its feet are out of reach (reachUp %.1f)" % [up + 0.1, up])
	_check(bool(r.dog.perceive(high)["smell"]), "(4) a player on a roof is still smelled")
	var t := _steps(r, [high], 6.0, func(): return r.dog.reports >= 1)
	_check(t > 0.0 and r.dog.barks >= 1, "(4) the dog should bark at a player it cannot reach (state %s)" % r.dog.state)
	_check(r.dog.last_report_pos.distance_to(r.dog.global_position) < 0.5, "(4) it can only lead the guard to ITSELF: report %s, dog %s" % [r.dog.last_report_pos, r.dog.global_position])
	_check(_flat(r.dog.last_report_pos, high.global_position) > 8.0, "(4) it should not give away where the roof player is")
	var ahead := -INF
	for i in 60:
		_step(r, [high])
		ahead = maxf(ahead, (r.dog.global_position - r.guard.global_position).dot(Vector3(0, 0, -1)))
	_check(ahead < 0.35, "(4) the dog cannot get at him, so it should not strain on the lead (%.2f m ahead)" % ahead)
	print("DOG roof player: strains %.2f m ahead (out of reach), guard sent to the dog at %s" % [ahead, r.dog.last_report_pos])
	high.queue_free()
	low.queue_free()
	await _free(r)
	# the same player down on the floor IS pointed out
	var r2 := await _rig([[0.0, 0.0, 1000.0]])
	var ground := _player(Vector3(0, 0, -12))
	_steps(r2, [ground], 6.0, func(): return r2.dog.reports >= 1)
	_check(_flat(r2.dog.last_report_pos, ground.global_position) < 0.5, "(4) a player on the floor should be pointed out (report %s)" % r2.dog.last_report_pos)
	ground.queue_free()
	await _free(r2)

# ---- 5. the fit ends -----------------------------------------------------------------------------------------------------------

func _case_fit_and_lose() -> void:
	var r := await _rig([[0.0, 0.0, 1000.0]])
	var p := _player(Vector3(0, 0, -10))
	r.brain.state = "caught"   # the guard is busy (cuffing): he will not walk off and change what the dog finds
	_steps(r, [p], float(r.dog.cfg["alertFor"]) + float(r.dog.cfg["barkFor"]) + 3.0, func(): return r.dog.state == "calm")
	_check(r.dog.state == "calm", "(5) after barkFor seconds of barking the old dog should go hoarse (calm), state %s seen %s" % [r.dog.state, str(r.seen)])
	var before := r.dog.barks
	_steps(r, [p], float(r.dog.cfg["calmFor"]) - 1.0)
	_check(r.dog.barks == before and r.dog.state == "calm", "(5) a calm dog should not bark")
	_steps(r, [p], float(r.dog.cfg["noticeTime"]) + 1.0)   # it must catch the scent for noticeTime again
	_check(r.dog.state != "calm", "(5) after calmFor the dog should be itself again (is %s)" % r.dog.state)
	_check(r.dog.state == "alert" or r.dog.state == "bark", "(5) the dog should be on you again (is %s)" % r.dog.state)
	# the player goes away: the dog gives up
	p.global_position = Vector3(0, 0, -80)
	var t := _steps(r, [p], 15.0, func(): return r.dog.state == "heel")
	_check(t > 0.0 and t < float(r.dog.cfg["loseAfter"]) + 2.0, "(5) it should stop barking within loseAfter of losing you (took %.1f s, state %s)" % [t, r.dog.state])
	p.queue_free()
	await _free(r)

# ---- 6. only the host ---------------------------------------------------------------------------------------------------------

func _case_host_gate() -> void:
	var r := await _rig([[0.0, 0.0, 1000.0]])
	_check(r.dog.is_authority(), "(6) single-player must count as the host")
	_check(r.dog_was_driven, "(6) the host's dog should drive itself")
	# a client: a multiplayer peer that is not the server
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client("127.0.0.1", 45542)
	if err == OK:
		var mp := root.multiplayer
		mp.multiplayer_peer = peer
		_check(not r.dog.is_authority(), "(6) a client must not run the dog's brain")
		_check(not r.dog.let_go(r.guard), "(6) a client must not let the dog go (#769)")
		var late := await _rig([[10.0, 0.0, 1000.0]])
		_check(not late.dog_was_driven, "(6) a client's dog should not be driven")
		mp.multiplayer_peer = null
		await _free(late)
	await _free(r)

# ---- 7. depot 6 -----------------------------------------------------------------------------------------------------------

func _case_depot6() -> void:
	_root.queue_free()
	await physics_frame
	for chance in [1.0, 0.0]:
		Depot6Guards.dog_chance_override = chance
		Depot6Guards.dog_seed = 542
		var b := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
		root.add_child(b)
		var t0 := Time.get_ticks_msec()
		while not b.guards.done and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
			await physics_frame
		var gs: Depot6Guards = b.guards
		_check(gs.done, "(7) the guards were not spawned after %d ms" % TIMEOUT_MS)
		var n: int = gs.guards.size()
		if n == 0:
			_check(false, "(7) depot 6 spawned no guards (switch them on in data/depot6/guards.json)")
		elif chance == 0.0:
			_check(gs.dogs.is_empty(), "(7) dogChance 0 should give no dog, got %d" % gs.dogs.size())
			for g in gs.guards:
				_check(g.get_node_or_null("Dog") == null, "(7) guard %s has a dog at dogChance 0" % g.guard_id)
		else:
			var may: int = (GameData.load_data("depot6/guards")["guards"] as Array).filter(func(d: Dictionary) -> bool: return d.get("dog", true)).size()   # #1105: the second pair has none
			_check(gs.dogs.size() == may, "(7) dogChance 1 should give every guard who keeps dogs one: %d dogs for %d" % [gs.dogs.size(), may])
			# real physics frames: guards walk by themselves, the dogs follow them over the real mesh
			var g0: GuardPatrol = gs.guards[0]
			var start := g0.global_position
			var worst := 0.0
			for i in 600:
				await physics_frame
				for d in gs.dogs:
					worst = maxf(worst, _flat(d.global_position, d.guard.global_position))
			_check(_flat(g0.global_position, start) > 2.0, "(7) the guard barely moved (%.1f m)" % _flat(g0.global_position, start))
			_check(worst <= float(gs.dogs[0].cfg["leashMax"]) + 0.3, "(7) a dog strayed %.2f m from its guard in depot 6" % worst)
			for d in gs.dogs:
				_check(absf(d.global_position.y - d.guard.global_position.y) < 0.4, "(7) a dog is off the floor: %.2f vs %.2f" % [d.global_position.y, d.guard.global_position.y])
			print("DOG depot 6: %d dogs for %d guards, farthest from his man %.2f m" % [gs.dogs.size(), n, worst])
		b.queue_free()
		await physics_frame
		await physics_frame
	Depot6Guards.dog_chance_override = -1.0
	Depot6Guards.dog_seed = -1

# A moved wall needs a physics frame or two before rays see it.
func _move_wall(pos: Vector3) -> void:
	_wall.position = pos
	await physics_frame
	await physics_frame

func _move_wall2(pos: Vector3) -> void:
	_wall2.position = pos
	await physics_frame
	await physics_frame
