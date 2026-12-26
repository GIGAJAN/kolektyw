# Headless test of the things that fall in depot 6's empty halls (#1137, depot6_hall_clanks.gd and its sound): how many in a
# 30 min raid, distance, silence while a guard hunts and after, no repeat, no noise, spots free, the sounds themselves.
#   godot --headless --path godot -s res://test/hall_clanks_test.gd
# Prints "HALL CLANKS OK" (exit 0) or "HALL CLANKS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Clanks := preload("res://scripts/depot6/depot6_hall_clanks.gd")
const Clank := preload("res://scripts/depot6/depot6_hall_clanks_sound.gd")
const RAID := 1800.0
const SEEDS := 500
const DT := 1.0

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok and _fails.size() < 30:
		_fails.append(why)

func _run() -> void:
	_test_sounds()
	_test_counts()
	_test_blocked()
	_test_machine()
	_test_dry()
	await _test_place()
	if _fails.is_empty():
		print("HALL CLANKS OK")
		quit(0)
	else:
		for f in _fails:
			print("HALL CLANKS FAIL: %s" % f)
		quit(1)

func _make(seed_: int) -> Node3D:
	var c: Node3D = Clanks.new()
	c.rng.seed = seed_
	c.wait = c._gap()
	root.add_child(c)
	c.machine.state = "none"
	return c

# A player in the middle of the wagon hall or walking, near a hall for `share` of the raid, away (at the gate) for the rest.
func _test_counts() -> void:
	var spots := [Vector3(-61, 0, 42), Vector3(-61, 0, 65), Vector3(-65, 0, 85), Vector3(-34, 0, 124), Vector3(-30, 0, 42)]
	for share: float in [1.0, 0.6, 0.4]:
		var hist := [0, 0, 0, 0]
		for s in SEEDS:
			var c := _make(s)
			var r := RandomNumberGenerator.new()
			r.seed = s * 7 + 1
			var at := Vector3.ZERO
			var last := ""
			var t := 0.0
			var near := true
			while t < RAID:
				if fmod(t, 60.0) == 0.0:  # moves on once a minute
					near = r.randf() < share
					at = spots[r.randi() % spots.size()] if near else Vector3(31.5, 0, 33)
				var what: Dictionary = c.step(DT, at, [])
				if not what.is_empty():
					var d := at.distance_to(what["pos"])
					_check(near, "a clank with the player away")
					_check(d >= 15.0 and d <= 45.0, "clank %.1f m from the player" % d)
					_check(what["kind"] != last, "%s twice running" % last)
					last = what["kind"]
				t += DT
			_check(c.count <= 3, "%d clanks in one raid" % c.count)
			hist[mini(c.count, 3)] += 1
			c.free()
		print("per 30 min raid, near a hall %d%% of it, %d raids: none %d, one %d, two %d, three %d" % [int(share * 100), SEEDS, hist[0], hist[1], hist[2], hist[3]])
		if share == 0.6:
			_check(hist[1] + hist[2] > SEEDS / 2, "not usually one or two: %s" % str(hist))

func _test_blocked() -> void:
	var at := Vector3(-61, 0, 42)
	var c := _make(1)
	c.wait = 0.0
	var hunting := [{"pos": Vector3(200, 0, 0), "alert": true}]
	for i in 100:
		_check(c.step(DT, at, hunting).is_empty(), "clank while a guard is alert")
	var since := 0.0
	var what := {}
	while what.is_empty() and since < 60.0:
		since += DT
		what = c.step(DT, at, [])
	_check(since >= 12.0 and since <= 13.0, "clank %.0f s after the alert, waited for it or lost it" % since)
	c.free()
	# a calm guard standing by every spot: waits; gone: comes
	c = _make(2)
	c.wait = 0.0
	var by: Array = []
	for s: Array in c.cfg["halls"]["halaWag"]["spots"]:
		by.append({"pos": Vector3(s[0] + 14.0, 0, s[2]), "alert": false})
	for i in 100:
		_check(c.step(DT, at, by).is_empty(), "clank within 15 m of a guard")
	var got := false
	for i in 25:
		got = got or not c.step(DT, at, []).is_empty()
	_check(got, "nothing after the guards left")
	c.free()
	# every spot nearer than 15 m or farther than 45 m: nothing, tried again
	c = _make(3)
	c.wait = 0.0
	_check(c.step(DT, Vector3(31.5, 0, 33), []).is_empty() and c.wait == 0.0, "the timer ran far from every hall")
	_check(c.hall_near(Vector3(-61, 0, 20)) == "halaWag" and c.hall_near(Vector3(-61, 0, 0)) == "", "25 m rule")
	c.free()

# The recording as the game mixes it (left channel).
func _decode(kind: String) -> PackedFloat32Array:
	var stream := Clank.stream(kind)
	var playback := stream.instantiate_playback()
	playback.start(0.0)
	var frames := playback.mix_audio(1.0, int(stream.get_length() * AudioServer.get_mix_rate()) - 64)
	var out := PackedFloat32Array()
	for f in frames:
		out.append(f.x)
	return out

func _test_sounds() -> void:
	var cfg := GameData.load_data("depot6/hall_clanks")
	var master := float(GameData.load_data("audio")["AUDIO"]["masterVolume"])
	var at20 := master * float(cfg["unit"]) / 20.0
	var drop_peak := 0.0
	for kind: String in Clank.KINDS + Clank.MACHINES:
		var stream := Clank.stream(kind)
		_check(stream is AudioStreamOggVorbis, "%s does not load" % kind)
		if stream == null:
			continue
		var machine := Clank.MACHINES.has(kind)
		_check((stream as AudioStreamOggVorbis).loop == machine, "%s: loop is %s" % [kind, not machine])
		_check(not machine or (stream as AudioStreamOggVorbis).loop_offset == 0.0, "%s: loop offset" % kind)
		var s := _decode(kind)
		var peak := 0.0
		var sum := 0.0
		for v in s:
			peak = maxf(peak, absf(v))
			sum += v * v
		var rms := sqrt(sum / s.size())
		var vol := float(cfg["machine"]["kinds"][kind]["volume"] if machine else cfg["volume"])
		print("%s: %.2f s, peak %.3f, at 20 m peak %.1f dB, rms %.1f dB" % [kind, stream.get_length(), peak, linear_to_db(peak * vol * at20), linear_to_db(rms * vol * at20)])
		_check(peak > 0.5 and peak < 0.99 and rms > 0.02, "%s silent or clipped" % kind)
		if machine:
			_check(absf(linear_to_db(rms * vol * at20) + 34.5) <= 1.0, "%s: not about -34 dB rms at 20 m" % kind)
		else:
			drop_peak = maxf(drop_peak, peak * vol * at20)
			# a second drop uses the same player: it must never come while one still rings
			_check(stream.get_length() < float(cfg["gap"][0]), "%s can be cut off by the next" % kind)
	_check(absf(linear_to_db(drop_peak) + 21.8) <= 0.5, "drops peak %.1f dB at 20 m, not about -21.8" % linear_to_db(drop_peak))

# The recordings skip the room's reverb and keep the wall muffling.
func _test_dry() -> void:
	var acoustics: Node = preload("res://scripts/acoustics.gd").new()
	acoustics.place_id = "depot6"
	root.add_child(acoustics)
	_check(Clank.dry(&"Room") == &"Master", "a clear way still rings")
	for bus: StringName in [&"Wall1", &"Wall2", &"Corner"]:
		var copy := Clank.dry(bus)
		var a := AudioServer.get_bus_index(bus)
		var b := AudioServer.get_bus_index(copy)
		_check(a >= 0 and b >= 0 and copy != bus and AudioServer.get_bus_send(b) == &"Master" and Clank.dry(copy) == copy, "no dry copy of %s" % bus)
		if a >= 0 and b >= 0:
			_check(AudioServer.get_bus_volume_db(a) == AudioServer.get_bus_volume_db(b) and (AudioServer.get_bus_effect(a, 0) as AudioEffectLowPassFilter).cutoff_hz == (AudioServer.get_bus_effect(b, 0) as AudioEffectLowPassFilter).cutoff_hz, "%s muffles differently" % copy)
	# the muffle puts the machine's loop back on a room bus: it is taken off again
	var c := _make(1)
	c.machine.state = "running"
	c.machine.motor.bus = &"Wall1"
	c.machine._physics_process(0.016)
	_check(c.machine.motor.bus == &"DryWall1", "the machine stays on the ringing bus")
	c.free()
	acoustics.free()

# A machine ready to start at once, for the tests of its rules.
func _armed(seed_: int, kind: String) -> Node3D:
	var c := _make(seed_)
	var m: Node3D = c.machine
	m.state = "waiting"
	m.kind = kind
	m.volume = float(c.cfg["machine"]["kinds"][kind]["volume"])
	m.time = 200.0
	m.start_after = 120.0
	m.run_left = 40.0
	c.wait = 1000.0
	return c

func _run_machine(c: Node3D, seconds: float, at: Vector3, watch: Array) -> void:
	for i in int(seconds / 0.25):
		c.step(0.25, at, watch)
		c.machine.ramp(0.25)

func _test_machine() -> void:
	var planned := 0
	var kinds := {}
	for s in 3000:
		var c := _make(s)
		c.machine.roll(c.rng)
		if c.machine.state == "waiting":
			planned += 1
			kinds[c.machine.kind] = int(kinds.get(c.machine.kind, 0)) + 1
			_check(c.machine.start_after >= 120.0 and c.machine.start_after <= 1200.0, "starts at %.0f s" % c.machine.start_after)
		c.free()
	print("machine planned in %d of 3000 raids, %s" % [planned, kinds])
	_check(planned > 880 and planned < 1120, "not about one raid in three: %d" % planned)
	var far := Vector3(-30, 0, 80)
	for kind: String in ["lathe", "press"]:
		var c := _armed(5, kind)
		var m: Node3D = c.machine
		_run_machine(c, 1.0, Vector3(-95, 0, 0), [])
		_check(m.state == "waiting", "%s started with nobody 20-50 m off" % kind)
		_run_machine(c, 0.25, far, [])
		var d := far.distance_to(m.at)
		_check(m.state == "running" and d >= 20.0 and d <= 50.0, "%s did not start (%s, %.1f m)" % [kind, m.state, d])
		_check((m.spots[kind] as Array).has(m.at) and m.motor.global_position.is_equal_approx(m.at), "%s not at a machine" % kind)
		_check(m.motor.pitch_scale < 0.5, "%s: no soft start" % kind)
		c.wait = 0.0
		_run_machine(c, 5.0, far, [])
		_check(c.count == 0 and m.speed == 1.0, "%s: a drop while it runs" % kind)
		_run_machine(c, 3.0, m.at + Vector3(11.0, -m.at.y, 0), [])
		_check(m.state == "done", "%s not stopped at 11 m: %s" % [kind, m.state])
		_run_machine(c, 19.0, far, [])
		_check(c.count == 0, "%s: a drop %.0f s after it" % [kind, 19.0])
		var fell := false
		for i in 60:
			fell = fell or not c.step(0.25, Vector3(-61, 0, 42), []).is_empty()
		_check(fell and m.state == "done", "%s came back, or the drops never did" % kind)
		c.free()
		# runs down by itself
		c = _armed(6, kind)
		_run_machine(c, 39.0, far, [])
		_check(c.machine.state == "running", "%s stopped early" % kind)
		_run_machine(c, 5.0, far, [])
		_check(c.machine.state == "done", "%s runs for ever" % kind)
		c.free()
		# guards: no start; a hunt while it runs stops it in a second
		c = _armed(7, kind)
		_run_machine(c, 5.0, far, [{"pos": Vector3(500, 0, 0), "alert": true}])
		_check(c.machine.state == "waiting", "%s started during a hunt" % kind)
		_run_machine(c, 11.0, far, [])
		_check(c.machine.state == "waiting", "%s started within 12 s of a hunt" % kind)
		var by: Array = (c.machine.spots[kind] as Array).map(func(p: Vector3) -> Dictionary: return {"pos": p + Vector3(3, 0, 0), "alert": false})
		_run_machine(c, 5.0, far, by)
		_check(c.machine.state == "waiting", "%s started beside a guard" % kind)
		_run_machine(c, 3.0, far, [])
		_run_machine(c, 1.25, far, [{"pos": Vector3(500, 0, 0), "alert": true}])
		_check(c.machine.state == "done", "%s still %s a second into a hunt" % [kind, c.machine.state])
		c.free()
		# not within 20 s of a drop
		c = _armed(8, kind)
		c.quiet = 0.0
		_run_machine(c, 19.0, far, [])
		_check(c.machine.state == "waiting", "%s started right after a drop" % kind)
		_run_machine(c, 2.0, far, [])
		_check(c.machine.state == "running", "%s never started after a drop" % kind)
		c.free()

# The real place: spots inside their hall and in no collider or hole, the guards read as they are, no noise, a fresh raid.
func _test_place() -> void:
	var place: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(place)
	for i in 30:
		await physics_frame
	var c: Node3D = place.get_node("HallClanks")
	_check(c.count == 0 and c.wait >= 239.0, "a new raid does not start fresh")
	var boxes: Array = []
	for z in place.zones.values() + place.cells.cells.map(func(x: Dictionary) -> Object: return x["zone"]):
		boxes.append_array(z.boxes)
	for id: String in c.cfg["halls"]:
		var r: Array = c.cfg["halls"][id]["rect"]
		for s: Array in c.cfg["halls"][id]["spots"]:
			var at := Vector3(s[0], float(s[1]) + float(c.cfg["lift"]), s[2])
			_check(at.x > r[0] and at.x < r[1] and at.z > r[2] and at.z < r[3], "%s spot %s outside the hall" % [id, at])
			_check(not place.holes.any(func(h: Rect2) -> bool: return h.has_point(Vector2(at.x, at.z))), "%s spot %s over a pit" % [id, at])
			for b: Array in boxes:
				var local := Basis.from_euler(Vector3(b[3], b[2], 0)).inverse() * (at - (b[0] as Vector3))
				var half: Vector3 = (b[1] as Vector3) / 2.0
				_check(not (absf(local.x) < half.x and absf(local.y) < half.y and absf(local.z) < half.z), "%s spot %s inside a collider at %s size %s" % [id, at, b[0], b[1]])
	var m: Node3D = c.machine
	for kind: String in ["lathe", "press"]:
		_check((m.spots[kind] as Array).size() >= 3, "only %d real %s" % [(m.spots[kind] as Array).size(), kind])
		for p: Vector3 in m.spots[kind]:
			var there := boxes.any(func(b: Array) -> bool:
				var o: Vector3 = b[0]
				var half: Vector3 = (b[1] as Vector3) / 2.0
				return (b[1] as Vector3).x < 8.0 and (b[1] as Vector3).z < 8.0 and absf(o.x - p.x) <= half.x + 0.5 and absf(o.z - p.z) <= half.z + 0.5 and o.y > 0.0 and o.y < 3.0)
			_check(there, "no %s stands at %s" % [kind, p])
		print("%s spots: %s" % [kind, m.spots[kind]])
	m.state = "none"
	var guards: Array = place.guards.guards
	_check(not guards.is_empty(), "no guards to read")
	var g: Node3D = guards[0]
	var brain := g.get_node_or_null("Brain")
	_check(brain != null, "no brain")
	for state: String in ["chase", "search", "suspicious", "check", "join", "caught"]:
		brain.state = state
		_check(c.watchers()[0]["alert"], "%s not seen as alert" % state)
	brain.state = "patrol"
	brain.alert_left = 0.0
	_check(not c.watchers()[0]["alert"], "a patrol seen as alert")
	brain.alert_left = 5.0
	_check(c.watchers()[0]["alert"], "a jumpy guard seen as calm")
	brain.name = "Gone"  # a guest's copy: no brain, the host's state as a meta
	g.set_meta("brain_state", "search")
	_check(c.watchers()[0]["alert"], "a guest does not see the search")
	g.set_meta("brain_state", "patrol")
	_check(not c.watchers()[0]["alert"], "a guest sees a patrol as alert")
	brain.name = "Brain"
	var worker := RailwayWorker.create(7)
	place.add_child(worker)
	_check(c.watchers().size() == guards.size() + 1, "the worker is not seen")
	var player: Node = place.get_node("Player")
	var noise: float = player.stealth.stealth_noise if "stealth" in player and "stealth_noise" in player.stealth else 0.0
	var before := place.get_child_count()
	c.wait = 0.0
	c.calm = 0.0
	var what: Dictionary = c.step(0.25, Vector3(-61, 0, 42), [])
	_check(not what.is_empty() and c.player_node.stream != null and c.player_node.global_position.is_equal_approx(what["pos"]), "nothing played in the place")
	_check(place.get_child_count() == before, "something was left behind")
	var src := FileAccess.get_file_as_string("res://scripts/depot6/depot6_hall_clanks.gd")
	for word: String in ["stealth", "report_", "heat", "rpc", "GameState", "noise("]:
		_check(not src.contains(word), "the clanks touch '%s'" % word)
	var gone: Node = guards[guards.size() - 1]
	gone.free()
	_check(c.watchers().size() == guards.size(), "a removed guard breaks the look round")
	place.free()
	await process_frame
