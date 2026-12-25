# Headless test of the traces and sounds at the scrap collector's hideout (#1120, scripts/depot6/depot6_heat_traces.gd and
# depot6_heat_sounds.gd): same seed and day give the same, sets never repeat, only allowed steps, the strokes on the wall, what
# goes with what, a guest's host seed and day, the built place with and without the cart, no sound carries out of the thicket,
# the radio falls silent on the stairs and comes back.
#   godot --headless --path godot -s res://test/depot6_heat_traces_test.gd
# Prints "DEPOT6 HEAT TRACES OK" (exit 0) or "DEPOT6 HEAT TRACES FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Traces := preload("res://scripts/depot6/depot6_heat_traces.gd")
const Sounds := preload("res://scripts/depot6/depot6_heat_sounds.gd")
const DAYS := 200
const SEEDS := [1, 2, 3, 12345, 987654321]

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok and _fails.size() < 30:
		_fails.append(why)

func _run() -> void:
	var data := GameData.load_data("depot6/heat_traces")
	_test_walk(data)
	_test_guest()
	await _test_place(data, true)
	await _test_place(data, false)
	if _fails.is_empty():
		print("DEPOT6 HEAT TRACES OK")
		quit(0)
	else:
		for f in _fails:
			print("DEPOT6 HEAT TRACES FAIL: %s" % f)
		quit(1)

func _test_walk(data: Dictionary) -> void:
	var share := {}
	var radios := {}
	var wipes := 0
	for s: int in SEEDS:
		var last := {}
		var homes := 0
		for day in range(1, DAYS + 1):
			var t := Traces.of(data, s, day)
			var set_name := String(t["set"])
			var def: Dictionary = data["sets"][set_name]
			share[set_name] = int(share.get(set_name, 0)) + 1
			radios[set_name] = int(radios.get(set_name, 0)) + int(t["radio"])
			var pieces: Array = (t["pieces"] as Array).map(func(p: Dictionary) -> String: return p["piece"])
			if not last.is_empty():
				_check(set_name != last["set"], "seed %d day %d: %s twice running" % [s, day, set_name])
				_check((data["sets"][last["set"]]["next"] as Dictionary).has(set_name), "seed %d day %d: %s after %s" % [s, day, set_name, last["set"]])
			if def["home"]:
				homes += 1
			var want := 0 if homes == 0 else (homes - 1) % 35 + 1
			_check(int(t["marks"]) == want, "seed %d day %d: %d strokes, not %d" % [s, day, t["marks"], want])
			if not last.is_empty() and int(t["marks"]) < int(last["marks"]):
				wipes += 1
				_check(int(last["marks"]) == 35 and int(t["marks"]) == 1, "seed %d day %d: strokes fell %d -> %d" % [s, day, last["marks"], t["marks"]])
			var strokes := 0
			for p: String in pieces:
				if p.begins_with("tally_"):
					strokes += int(p.substr(6))
			_check(strokes == want, "seed %d day %d: tally pieces show %d of %d" % [s, day, strokes, want])
			_check(t["smoke"] == pieces.has("fire_fresh") and t["smoke"] != pieces.has("fire"), "%s: smoke %s with %s" % [set_name, t["smoke"], pieces])
			_check(pieces.has("cart") == (set_name == "back_loaded"), "%s: loaded cart in %s" % [set_name, pieces])
			_check(not t["radio"] or pieces.has("fire_fresh"), "%s: radio without fresh ash" % set_name)
			_check(set_name != "long_gone" or not pieces.has("boots"), "long_gone with boots")
			_check((t["solids"] as Array).size() == int(pieces.has("cart") or pieces.has("cart_empty")), "%s: solids %s" % [set_name, t["solids"]])
			last = t
		# the order of the calls changes nothing
		for day: int in [150, 3, 77, 1, 150]:
			var a := Traces.of(data, s, day)
			Traces.of(data, s + 1, 40)
			_check(a == Traces.of(data, s, day), "seed %d day %d differs on a second call" % [s, day])
	var total := float(SEEDS.size() * DAYS)
	for set_name: String in data["sets"]:
		_check(share.has(set_name), "the set %s never happens" % set_name)
		print("set %-14s %4.1f %% of days, radio on %d of %d" % [set_name, 100.0 * int(share.get(set_name, 0)) / total, radios.get(set_name, 0), share.get(set_name, 0)])
	_check(wipes > 0, "the wall was never full in %d days" % DAYS)

# A guest holds the host's seed and pinned day (net_loot_roll_test.gd checks that they arrive): his traces are the host's.
func _test_guest() -> void:
	var data := GameData.load_data("depot6/heat_traces")
	var gs := root.get_node("GameState")
	var keep: Dictionary = gs.state.duplicate()
	var host := Traces.of(data, 111, 3)
	gs.net_guest = true
	gs.state["worldSeed"] = 111
	gs.state["day"] = 4   # midnight passed since the host pinned day 3
	gs.state["lootDay"] = 3
	var day: int = preload("res://scripts/loot_roll.gd").build_day(gs)
	_check(day == 3 and Traces.of(data, int(gs.state["worldSeed"]), day) == host, "a guest builds day %d, not the host's 3" % day)
	gs.net_guest = false
	gs.state.merge(keep, true)

# The place built for a day with a cart (and the radio on) and for a day without either.
func _test_place(data: Dictionary, cart: bool) -> void:
	var gs := root.get_node("GameState")
	var world_seed := 1
	var day := 0
	for d in range(1, DAYS):
		var t := Traces.of(data, world_seed, d)
		if (t["solids"] as Array).is_empty() != cart and t["radio"] == cart:
			day = d
			break
	gs.state["worldSeed"] = world_seed
	gs.state["day"] = day
	gs.state["lootDay"] = 0
	var builder := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(builder)
	for i in 3:
		await physics_frame
	var q := PhysicsPointQueryParameters3D.new()
	q.position = Vector3(89.45, 0.3, 80.55)
	var solid := not root.get_world_3d().direct_space_state.intersect_point(q, 1).is_empty()
	_check(solid == cart, "day %d: cart solid %s, expected %s" % [day, solid, cart])
	var zone: Depot6Zone = builder.zones["heatNode"]
	_check(zone.shapes.any(func(m: Dictionary) -> bool: return String(m["piece"]).begins_with("cart")) == cart, "day %d: cart shape" % day)
	var smoke: bool = Traces.of(data, world_seed, day)["smoke"]
	_check((builder.zone_nodes["heatNode"].get_node_or_null("HeatNodeSmoke") != null) == smoke, "day %d: smoke node" % day)
	var s := builder.zone_nodes["heatNode"].get_node("HeatNodeSounds") as Node3D
	_check((s.radio != null) == cart, "day %d: radio %s, expected %s" % [day, s.radio != null, cart])
	if cart:
		_test_distances(s)
		_test_radio(s, builder.get_node("Player") as Node3D)
		_test_streams()
		for i in 600:
			s._process(0.5)
		_check(s.plays > 40, "only %d sounds in 300 s" % s.plays)
		print("sounds in 300 s: %d" % s.plays)
	builder.queue_free()
	await process_frame
	await process_frame

func _test_distances(s: Node3D) -> void:
	var cfg := GameData.load_data("depot6/heat_sounds")
	var ear := float(cfg["ear"])
	var th: Array = cfg["thicket"]
	var count := 0
	for p in s.get_children():
		if not p is AudioStreamPlayer3D:
			continue
		count += 1
		var at: Vector3 = (p as Node3D).global_position
		# the shortest way out: over the west, south or north edge of the thicket, to an ear at 1.6 m
		var flat := maxf(0.0, minf(minf(at.x - th[0], at.z - th[2]), th[3] - at.z))
		var out := Vector2(flat, ear - at.y).length()
		_check(p.max_distance > 0.0 and p.max_distance < out, "%s carries %.2f m, the outside is %.2f m away" % [p.name, p.max_distance, out])
		print("sound %-11s max %.1f m, outside the thicket %.2f m" % [p.name, p.max_distance, out])
	_check(count == 8, "%d sound players, not 8" % count)

func _test_radio(s: Node3D, player: Node3D) -> void:
	var levels: Dictionary = GameData.load_data("depot6/levels")
	var boxes: Array = GameData.load_data("depot6/heat_sounds")["radio"]["boxes"]
	var rects: Array = []
	for group: Variant in levels.values():
		if group is Dictionary:
			for list: Variant in (group as Dictionary).values():
				if list is Array:
					for e: Variant in list:
						if e is Dictionary and (e as Dictionary).get("id", "") in ["zejWez", "piwWezel"]:
							rects.append(e["rect"])
	_check(rects.size() == 2, "zejWez and piwWezel not found in levels.json: %d" % rects.size())
	for i in rects.size():
		var rc: Dictionary = rects[i]
		_check(is_equal_approx(boxes[i][0], rc["x0"]) and is_equal_approx(boxes[i][1], rc["x1"]) and is_equal_approx(boxes[i][4], rc["z0"]) and is_equal_approx(boxes[i][5], rc["z1"]), "radio box %d is not %s" % [i, rc])
	s.set_physics_process(false)
	_check(s.radio_on, "the radio is not on at the start")
	for spot: Vector3 in [Vector3(86.3, 0.1, 82.4), Vector3(96.0, 0.1, 82.0), Vector3(91.4, 0.1, 84.4)]:  # fire, the room above, the stair door
		player.global_position = spot
		s.step_radio(0.1, s.listeners())
		_check(s.radio_on, "the radio went silent for a man at %s" % spot)
	player.global_position = Vector3(92.4, -0.2, 84.4)  # the first step down
	s.step_radio(0.2, s.listeners())
	_check(not s.radio_on, "the radio plays on for a man on the stairs")
	s.step_radio(0.3, s.listeners())
	_check(s._level == 0.0, "the radio has not faded out: %.2f" % s._level)
	player.global_position = Vector3(91.0, 0.1, 82.5)  # 5 m off: still too near
	s.step_radio(100.0, s.listeners())
	_check(not s.radio_on, "the radio came back with somebody near")
	player.global_position = Vector3(60.0, 0.0, 60.0)
	s.step_radio(59.0, s.listeners())
	_check(not s.radio_on, "the radio came back before 60 s")
	# a friend in the cellar (net_avatars.gd) keeps it quiet like oneself
	var view := root.get_node("Net/NetView")
	var friend := NetAvatar.new()
	friend.setup(99, "Ola", 0)
	view.add_child(friend)
	view.avatars[99] = friend
	friend.apply_pose("depot6", Vector3(97.6, -2.5, 82.6), 0.0, false)
	friend.in_my_place = true
	s.step_radio(30.0, s.listeners())
	_check(not s.radio_on, "the radio came back with a friend in the cellar")
	view.avatars.erase(99)
	friend.free()
	s.step_radio(59.0, s.listeners())
	s.step_radio(1.5, s.listeners())
	_check(s.radio_on, "the radio did not come back after 60 s alone")

func _test_streams() -> void:
	for kind: String in ["hiss0", "hiss1", "hiss2", "tick", "creak0", "creak1", "click", "radio"]:
		Sounds._streams.erase(kind)  # the place already made it
		var t0 := Time.get_ticks_msec()
		var w := Sounds.stream(kind)
		_check(w.data.size() > 200, "no sound %s" % kind)
		if kind == "radio":
			_check(w.loop_mode == AudioStreamWAV.LOOP_FORWARD, "the radio does not loop")
			print("radio: %.0f s loop made in %d ms" % [w.get_length(), Time.get_ticks_msec() - t0])
