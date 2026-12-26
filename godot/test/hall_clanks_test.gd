# Headless test of the things that fall in depot 6's empty halls (#1137, depot6_hall_clanks.gd and its sound): how many in a
# 30 min raid, distance, silence while a guard hunts and after, no repeat, no noise, spots free, the sounds themselves.
#   godot --headless --path godot -s res://test/hall_clanks_test.gd [-- export=/some/dir]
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

func _data(kind: String) -> PackedFloat32Array:
	var raw := Clank.stream(kind).data
	var out := PackedFloat32Array()
	out.resize(raw.size() / 2)
	for i in out.size():
		out[i] = raw.decode_s16(i * 2) / 32768.0
	return out

# Where the energy sits, Hz (spectral centroid of a plain DFT of the first 0.37 s from the loudest part).
func _centroid(s: PackedFloat32Array, rate: int) -> float:
	var n := 2048
	var top := 0.0
	var sum := 0.0
	var from := 0
	while from + n <= mini(s.size(), rate):
		for k in range(2, 600):
			var re := 0.0
			var im := 0.0
			var w := TAU * k / n
			for i in range(0, n):
				re += s[from + i] * cos(w * i)
				im += s[from + i] * sin(w * i)
			var p := re * re + im * im
			top += p * k * rate / float(n)
			sum += p
		from += n * 4
	return top / maxf(sum, 0.000001)

func _test_sounds() -> void:
	var cfg := GameData.load_data("depot6/hall_clanks")
	var export_to := ""
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("export="):
			export_to = String(a).substr(7)
	var t0 := Time.get_ticks_usec()
	for kind: String in Clank.KINDS:
		Clank.stream(kind)
	print("render of all four: %.0f ms (at load, once)" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var thrown := {"can": preload("res://scripts/can_sound.gd").stream(), "stone": preload("res://scripts/stone_sound.gd").stream("metal"),
			"glass": preload("res://scripts/bottle_sound.gd").stream()}
	var limit := 99999.0
	var shortest := 0.0
	for name_: String in thrown:
		var w: AudioStreamWAV = thrown[name_]
		var s := PackedFloat32Array()
		s.resize(w.data.size() / 2)
		for i in s.size():
			s[i] = w.data.decode_s16(i * 2) / 32768.0
		var c := _centroid(s, w.mix_rate)
		limit = minf(limit, c)
		shortest = maxf(shortest, w.get_length())
		print("thrown %s: %.2f s, centroid %.0f Hz" % [name_, w.get_length(), c])
	for kind: String in Clank.KINDS:
		var s := _data(kind)
		var peak := 0.0
		var sum := 0.0
		for v in s:
			peak = maxf(peak, absf(v))
			sum += v * v
		var rms := sqrt(sum / s.size())
		var last := 0.0
		for i in range(s.size() - Clank.RATE / 10, s.size()):
			last = maxf(last, absf(s[i]))
		var c := _centroid(s, Clank.RATE)
		var seconds := float(s.size()) / Clank.RATE
		print("%s: %.2f s, peak %.3f, rms %.3f, peak of last 0.1 s %.3f, centroid %.0f Hz" % [kind, seconds, peak, rms, last, c])
		_check(peak > 0.5 and peak < 0.99 and rms > 0.02, "%s silent or clipped" % kind)
		_check(last < 0.1, "%s is cut off" % kind)
		_check(seconds > shortest, "%s no longer than a thrown thing" % kind)
		_check(c < limit, "%s no lower than a thrown thing" % kind)
		if export_to != "":
			Clank.stream(kind).save_to_wav("%s/%s.wav" % [export_to, kind])
	# the landing: stepConcrete at landVolume, as a 3D source with the game's usual unit (audio.json refDistance)
	var bytes := FileAccess.get_file_as_bytes("res://places/common/sounds/stepConcrete0.wav")
	var step_peak := 0.0
	for i in range(44, bytes.size() - 1, 2):
		step_peak = maxf(step_peak, absf(bytes.decode_s16(i) / 32768.0))
	var master := float(GameData.load_data("audio")["AUDIO"]["masterVolume"])
	var land := step_peak * float(GameData.load_data("raidSounds")["RAID_SOUNDS"]["player"]["landVolume"]) * master
	var ref := float(GameData.load_data("audio")["AUDIO"]["refDistance"])
	var mine := Clank.PEAK * float(cfg["volume"]) * master
	for d: float in [15.0, 20.0, 45.0]:
		var a := mine * float(cfg["unit"]) / d
		var b := land * ref / d
		print("at %d m: clank peak %.3f (%.1f dB), landing %.3f (%.1f dB), before wall / distance filters" % [int(d), a, linear_to_db(a), b, linear_to_db(b)])
		_check(a <= b, "louder than a landing at %d m" % int(d))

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
	place.free()
	await process_frame
