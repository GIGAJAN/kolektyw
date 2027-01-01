# Headless test of the voices in the empty halls (#1136, scripts/depot6/depot6_hall_voices*.gd): the chance, once a raid and
# fresh the next, where it starts, how guards silence it, how it breaks off when you come to look, no noise for anybody,
# the spots clear of every collider in the built depot, and the sound itself (loudness, soft onset).
#   godot --headless --path godot -s res://test/hall_voices_test.gd [-- out.wav]
# Prints "HALL VOICES OK" (exit 0) or "HALL VOICES FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Voices := preload("res://scripts/depot6/depot6_hall_voices.gd")
const Sound := preload("res://scripts/depot6/depot6_hall_voices_sound.gd")

var _fails: Array[String] = []
var _cfg: Dictionary

# A guard as the voices see him, with ears that count what reaches them.
class Brain extends Node:
	var state := "patrol"
	var heard := 0
	func hear_point(_a: Vector3, _b: float, _c := Vector3.ZERO) -> bool:
		heard += 1
		return false

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok and _fails.size() < 30:
		_fails.append(why)

func _run() -> void:
	_cfg = GameData.load_data("depot6/hall_voices")
	_test_roll()
	_test_sound()
	await _test_behaviour()
	await _test_place()
	if _fails.is_empty():
		print("HALL VOICES OK")
		quit(0)
	else:
		for f in _fails:
			print("HALL VOICES FAIL: %s" % f)
		quit(1)

func _test_roll() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1136
	var raids := 8000
	var yes := 0
	var spots := {}
	for i in raids:
		var p := Voices.roll(_cfg, rng)
		if p.is_empty():
			continue
		yes += 1
		spots[p["spot"]] = p["hall"]
		_check(p["start"] >= 90.0 and p["start"] <= 900.0, "start %s" % p["start"])
		_check(p["length"] >= 40.0 and p["length"] <= 70.0, "length %s" % p["length"])
	var share := float(yes) / raids
	print("heard in %.1f %% of %d raids, %d different spots" % [share * 100.0, raids, spots.size()])
	_check(absf(share - 0.25) < 0.015, "chance %.3f" % share)
	_check(spots.size() == 6, "%d spots used" % spots.size())

func _test_sound() -> void:
	for seed_: int in [1, 2, 3, 77]:
		var log := {}
		var t0 := Time.get_ticks_usec()
		var w := Sound.render(seed_, 55.0, {}, log)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var n := w.data.size() / 2
		var peak := 0.0
		var sum := 0.0
		var clipped := 0
		var early := 0.0
		var jump := 0.0
		var last := 0.0
		for i in n:
			var v := w.data.decode_s16(i * 2) / 32767.0
			peak = maxf(peak, absf(v))
			sum += v * v
			clipped += int(absf(v) > 0.99)
			if i < w.mix_rate:
				early = maxf(early, absf(v))
			jump = maxf(jump, absf(v - last))
			last = v
		var rms := sqrt(sum / n)
		var said := 0
		var spoken := 0.0
		var used := {}
		for turn: Array in log["turns"]:
			said += int(turn[3])
			spoken += float(turn[1]) - float(turn[0])
			used[turn[2]] = true
		print("seed %d: %.1f s, rendered in %.0f ms, peak %.2f, RMS %.3f, first second %.2f, biggest step %.2f, %d turns of %d men, %.1f syllables/s, laughs %d, wrench %.1f s"
				% [seed_, float(n) / w.mix_rate, ms, peak, rms, early, jump, (log["turns"] as Array).size(), used.size(), said / spoken, (log["laughs"] as Array).size(), log["wrench"]])
		_check(w.format == AudioStreamWAV.FORMAT_16_BITS and not w.stereo and w.mix_rate == 11025, "format")
		_check(is_equal_approx(float(n) / w.mix_rate, 55.0), "length %d samples" % n)
		_check(rms > 0.02 and peak < 0.85 and clipped == 0, "loudness: peak %.2f rms %.3f clipped %d" % [peak, rms, clipped])
		_check(early < 0.3 and jump < 0.45, "a loud onset: first second %.2f, step %.2f" % [early, jump])
		_check(used.size() >= 2 and said / spoken > 3.0 and said / spoken < 5.0, "speech: %d men, %.1f syllables/s" % [used.size(), said / spoken])
		_check((log["laughs"] as Array).size() in [1, 2] and float(log["wrench"]) > 0.0, "laugh or wrench missing")
		for man: Dictionary in log["voices"]:
			_check(man["pitch"] > 90.0 and man["pitch"] < 140.0, "pitch %.0f" % man["pitch"])
		var args := OS.get_cmdline_user_args()
		if seed_ == 1 and not args.is_empty():
			w.save_to_wav(args[0])
	_check(Sound.render(5, 3.0).data == Sound.render(5, 3.0).data, "the same seed sounds different")
	_check(Sound.render(5, 40.0, {"cancel": true}) == null, "a cancelled render goes on")

# The voices alone, with a stand-in player and guard; the wagon hall's middle spot.
func _test_behaviour() -> void:
	var spot := Vector3(-70.0, 1.5, 42.0)
	var player := Node3D.new()
	player.add_to_group("player")
	root.add_child(player)
	var guard := Node3D.new()
	guard.add_to_group("guard")
	var brain := Brain.new()
	brain.name = "Brain"
	guard.add_child(brain)
	root.add_child(guard)
	var far := Vector3(50.0, 0.0, 0.0)
	var near := Vector3(-40.0, 0.0, 42.0)  # 30 m off, inside the hall
	guard.global_position = far

	# not this raid: no player, no sound, nothing runs
	var none := await _voices({})
	_check(none.state == "off" and none.player == null and none._task < 0, "a no-raid renders or plays")
	none.free()

	var v := await _voices(_plan(spot))
	player.global_position = near
	v.step(50.0)
	_check(v.state == "waiting", "starts before its time")
	v.age = 100.0
	for at: Vector3 in [Vector3(20.0, 0.0, 42.0), spot + Vector3(17.0, -1.5, 0.0), spot + Vector3(5.0, -1.5, 0.0)]:  # over 45 m from the hall, under 18 m from the spot
		player.global_position = at
		v.step(0.1)
		_check(v.state == "waiting", "starts with the player at %s" % at)
	player.global_position = near
	for doing: String in ["suspicious", "check", "chase", "search", "join", "shakedown", "caught", "stagger"]:
		brain.state = doing
		v.step(0.1)
		_check(v.state == "waiting", "starts while a guard is in %s" % doing)
	brain.state = "patrol"
	guard.global_position = spot + Vector3(19.0, 0.0, 0.0)
	v.step(0.1)
	_check(v.state == "waiting", "starts with a guard 19 m from the spot")
	guard.global_position = far
	v.step(0.1)
	_check(v.state == "talking" and v.player.stream != null, "does not start: %s" % v.state)
	_check(v.player.global_position.is_equal_approx(spot), "plays at %s" % v.player.global_position)

	# a searching guard far away fades it out within a second, for good
	brain.state = "search"
	_fade_out(v, 1.0, "searching guard")
	brain.state = "patrol"
	v.step(30.0)
	_check(v.state == "done" and v.player.stream == null, "comes back after a fade, or holds its stream")
	v.free()

	# a guard walking up; and a guest's copy, which has no brain, only the host's state
	v = await _voices(_plan(spot))
	v.age = 100.0
	v.step(0.1)
	guard.global_position = spot + Vector3(0.0, 0.0, 19.0)
	_fade_out(v, 1.0, "guard 19 m off")
	v.free()
	guard.global_position = far
	brain.free()
	v = await _voices(_plan(spot))
	v.age = 100.0
	guard.set_meta("brain_state", "chase")
	v.step(0.1)
	_check(v.state == "waiting", "a guest's copy in a chase does not hold it back")
	guard.set_meta("brain_state", "patrol")
	v.step(0.1)
	_check(v.state == "talking", "guest: does not start")
	guard.set_meta("brain_state", "search")
	_fade_out(v, 1.0, "guest's searching guard")
	v.free()
	brain = Brain.new()
	brain.name = "Brain"
	guard.add_child(brain)
	guard.remove_meta("brain_state")

	# come to look: cut within a tick or two, silent for the rest of the raid
	v = await _voices(_plan(spot))
	v.age = 100.0
	v.step(0.1)
	player.global_position = spot + Vector3(12.5, -1.5, 0.0)
	v.step(0.1)
	_check(v.state == "talking", "breaks off at 12.6 m")
	player.global_position = spot + Vector3(11.5, -1.5, 0.0)
	_fade_out(v, 0.09, "player 11.6 m off")
	player.global_position = near
	for i in 100:
		v.step(10.0)
	_check(v.state == "done", "talks again after the player left: %s" % v.state)
	v.free()

	# fresh next raid; runs its length and no more
	v = await _voices(_plan(spot))
	v.age = 100.0
	v.step(0.1)
	_check(v.state == "talking", "not fresh the next raid")
	v.step(39.0)
	_check(v.state == "talking", "ends early")
	v.step(2.0)
	_check(v.state == "done" and v.player.stream == null, "does not end after its length")
	_check(brain.heard == 0, "a guard heard it %d times" % brain.heard)
	v.free()

	# leaving in the middle: the render is stopped and nothing is held
	v = Voices.new()
	v.plan = _plan(spot)
	v.plan["length"] = 70.0
	root.add_child(v)
	var t0 := Time.get_ticks_msec()
	v.free()
	print("leaving mid-render took %d ms" % (Time.get_ticks_msec() - t0))
	player.free()
	guard.free()

func _plan(spot: Vector3) -> Dictionary:
	return {"hall": "halaWag", "spot": spot, "start": 90.0, "length": 40.0, "seed": 9}

func _voices(plan: Dictionary) -> Node3D:
	var v := Voices.new()
	v.plan = plan
	root.add_child(v)
	v.set_process(false)
	while v._task >= 0:
		await process_frame
		v._collect(false)
	return v

func _fade_out(v: Node3D, within: float, why: String) -> void:
	var t := 0.0
	while v.state != "done" and t < 3.0:
		v.step(1.0 / 60.0)
		t += 1.0 / 60.0
	_check(v.state == "done" and t <= within + 0.001, "%s: %s after %.3f s" % [why, v.state, t])

# The real depot: the node is there, and every spot stands in its hall with nothing solid round it.
func _test_place() -> void:
	var builder := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(builder)
	for i in 3:
		await physics_frame
	_check(builder.get_node_or_null("HallVoices") != null, "depot6 has no HallVoices")
	var space := root.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.4
	for hall: String in _cfg["halls"]:
		var r: Array = _cfg["halls"][hall]["rect"]
		for at: Array in _cfg["halls"][hall]["spots"]:
			var p := Vector3(at[0], at[1], at[2])
			_check(p.x > r[0] + 1.0 and p.x < r[1] - 1.0 and p.z > r[2] + 1.0 and p.z < r[3] - 1.0, "%s outside %s" % [p, hall])
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = ball
			q.transform = Transform3D(Basis.IDENTITY, p)
			var hits := space.intersect_shape(q, 4)
			_check(hits.is_empty(), "%s in %s is in %s" % [p, hall, hits.map(func(h: Dictionary) -> String: return str((h["collider"] as Node).get_path()))])
			var ray := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 4.0)
			var down := space.intersect_ray(ray)
			_check(not down.is_empty() and absf((down["position"] as Vector3).y) < 0.2, "%s: not over the hall floor (%s)" % [p, down.get("position", "nothing")])
	var unit := float(_cfg["unit"])
	for d: float in [12.0, 18.0, 25.0, 30.0, 40.0, 45.0]:  # Godot's inverse distance with a max_distance
		var gain := float(_cfg["volume"]) * minf(1.0, unit / d) * maxf(0.0, 1.0 - d / float(_cfg["max"]))
		print("at %2.0f m: %.1f dB under the file" % [d, -linear_to_db(maxf(gain, 0.00001))])
	builder.queue_free()
	await process_frame
	await process_frame
