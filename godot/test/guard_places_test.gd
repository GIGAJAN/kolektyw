# Depot 6 random places (#1117, scripts/depot6/depot6_guard_places.gd, "pois" in data/depot6/guards.json).
#   godot --headless --path godot -s res://test/guard_places_test.gd
# Checks: (1) 200 seeded draws: never two units on one place, every place used, the pair together, nobody starts near where you
# come in, the data cache untouched; (2) a real depot 6 draws the same places again for the same seed; (3) every place on the
# real walkable mesh: every point on it, every leg with a path, and one whole lap by the pair (Kapiszon in front, Musor behind)
# with nobody stuck. Prints "GUARD PLACES OK" (exit 0) or "GUARD PLACES FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Places := preload("res://scripts/depot6/depot6_guard_places.gd")
const TIMEOUT_MS := 40000
const ROLLS := 200
const DT := 1.0 / 30.0

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _finish() -> void:
	if _fails.is_empty():
		print("GUARD PLACES OK")
		quit(0)
	else:
		for f in _fails:
			printerr("GUARD PLACES FAIL: " + f)
		quit(1)

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _run() -> void:
	var cfg := GameData.load_data("depot6/guards")
	_draws(cfg)
	var b := await _depot(cfg)
	await _laps(cfg, b)
	_finish()

func _rng(seed_: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	return r

func _draws(cfg: Dictionary) -> void:
	var list: Array = cfg["guards"]
	var pois: Array = cfg["pois"]
	var entry := Vector2(float(cfg["places"]["entry"]["x"]), float(cfg["places"]["entry"]["z"]))
	var far := float(cfg["places"]["minStartDistance"])
	var behind := float(cfg["places"]["followerBehind"])
	var before := var_to_str(cfg)
	var used := {}   # "guard id" -> {place: count}
	var nearest := INF
	var farthest_behind := 0.0
	for n in ROLLS:
		var out := Places.draw(list, cfg, _rng(n))
		var taken := {}
		for i in out.size():
			var d: Dictionary = out[i]
			var p: Dictionary = d["route"][int(d["start"])]
			nearest = minf(nearest, Vector2(float(p["x"]), float(p["z"])).distance_to(entry))
			if d.has("follows"):
				var lead: Dictionary = out.filter(func(o: Dictionary) -> bool: return o["id"] == d["follows"])[0]
				_check(d["poi"] == lead["poi"], "roll %d: %s is not with %s" % [n, d["id"], lead["id"]])
				var lp: Dictionary = lead["route"][int(lead["start"])]
				farthest_behind = maxf(farthest_behind, Vector2(float(p["x"]), float(p["z"])).distance_to(Vector2(float(lp["x"]), float(lp["z"]))))
			else:
				_check(not taken.has(d["poi"]), "roll %d: two units on %s" % [n, d["poi"]])
				taken[d["poi"]] = true
			if not used.has(d["id"]):
				used[d["id"]] = {}
			used[d["id"]][d["poi"]] = int(used[d["id"]].get(d["poi"], 0)) + 1
	_check(var_to_str(cfg) == before, "drawing changed the data cache")
	_check(var_to_str(Places.draw(list, cfg, _rng(5))) == var_to_str(Places.draw(list, cfg, _rng(5))), "the same seed drew differently")
	for d in list:
		for poi in pois:
			_check(int(used.get(d["id"], {}).get(poi["id"], 0)) > 0, "guard %s never drew %s" % [d["id"], poi["id"]])
	for poi in pois:
		print("GUARD PLACES %-15s A %3d  B %3d  C+D %3d of %d" % [poi["id"], used["A"].get(poi["id"], 0), used["B"].get(poi["id"], 0), used["C"].get(poi["id"], 0), ROLLS])
	_check(nearest >= far, "a guard started %.2f m from where you come in" % nearest)
	_check(farthest_behind <= behind + 0.01, "the follower started %.2f m from his leader" % farthest_behind)
	print("GUARD PLACES %d draws: nearest start %.2f m from (%.1f, %.1f) (limit %.0f), follower at most %.2f m behind" % [
			ROLLS, nearest, entry.x, entry.y, far, farthest_behind])

# The real scene with a seed: what Depot6Guards spawns is what draw() says, twice over.
func _depot(cfg: Dictionary) -> Node3D:
	Depot6Guards.dog_chance_override = 0.0
	Depot6Guards.place_seed = 1117
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	var t0 := Time.get_ticks_msec()
	while not b.guards.done and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await physics_frame
	Depot6Guards.place_seed = -1
	Depot6Guards.dog_chance_override = -1.0
	var want := Places.draw(cfg["guards"], cfg, _rng(1117))
	for i in b.guards.guards.size():
		var g: GuardPatrol = b.guards.guards[i]
		var p: Dictionary = want[i]["route"][int(want[i]["start"])]
		_check(b.guards.places.get(g.guard_id, "") == want[i]["poi"], "%s: drew %s, the scene has %s" % [g.guard_id, want[i]["poi"], b.guards.places.get(g.guard_id, "")])
		_check(g.route.size() == (want[i]["route"] as Array).size(), "%s: route of %d points" % [g.guard_id, g.route.size()])
		_check(_flat(g.global_position, Vector3(float(p["x"]), 0.0, float(p["z"]))) < 1.5, "%s stands at %s, not at his start %s" % [g.guard_id, g.global_position, p])
	# The bribes are wired in (#1117): one node, asked by every brain of the place.
	_check(b.guards.bribe != null and b.guards.brains.all(func(br: GuardBrain) -> bool: return br.bribe == b.guards.bribe), "depot 6 has no bribe node on its brains")
	print("GUARD PLACES scene, seed 1117: %s" % str(b.guards.places))
	for g in b.guards.guards:   # they would only be in the way of the laps' prints
		g.queue_free()
	for d in b.guards.duos:
		d.queue_free()
	await physics_frame
	return b

# Every place at once: a pair on each (they do not collide with each other), stepped by hand.
func _laps(cfg: Dictionary, b: Node3D) -> void:
	var nav: Depot6Nav = b.nav
	var map := nav.region.get_navigation_map()
	var list: Array = cfg["guards"]
	var young_def: Dictionary = list.filter(func(d: Dictionary) -> bool: return d["id"] == "C")[0]
	var old_def: Dictionary = list.filter(func(d: Dictionary) -> bool: return d["id"] == "D")[0]
	var pairs: Array = []
	var longest := 0.0
	for poi: Dictionary in cfg["pois"]:
		var route: Array = poi["route"]
		var pauses := 0
		var off := 0.0
		var secs := 0.0
		for i in route.size():
			var a := Vector3(float(route[i]["x"]), 0.0, float(route[i]["z"]))
			var j := (i + 1) % route.size()
			var c := Vector3(float(route[j]["x"]), 0.0, float(route[j]["z"]))
			off = maxf(off, _flat(NavigationServer3D.map_get_closest_point(map, a), a))
			var path := nav.path(a, c)
			_check(path.size() > 1 and _flat(path[path.size() - 1], c) < 1.0, "%s: no path from point %d to %d" % [poi["id"], i, j])
			for k in range(1, path.size()):
				secs += path[k - 1].distance_to(path[k]) / float(young_def["speed"])
			var pause := float(route[i].get("pause_s", 0.0))
			secs += pause + 1.5
			pauses += 1 if pause > 0.0 else 0
		_check(off < 1.0, "%s: a point is %.2f m off the mesh" % [poi["id"], off])
		_check(pauses >= 2 and route.size() >= 4, "%s: %d points, %d pauses" % [poi["id"], route.size(), pauses])
		var lead := young_def.duplicate(true)
		lead["route"] = route
		lead["start"] = 0
		var trail := old_def.duplicate(true)
		var at := Places.point_behind(route, 0, float(cfg["places"]["followerBehind"]))
		trail["route"] = [{"x": at.x, "z": at.y}]
		var pair: Array = []
		for def: Dictionary in [lead, trail]:
			var g := GuardPatrol.create(def, cfg["tuning"], true)
			g.name = "%s_%s" % [poi["id"], def["id"]]
			g.drive_enabled = false
			b.add_child(g)
			var brain := GuardBrain.attach(g)
			brain.set_physics_process(false)
			pair.append(g)
		var duo := GuardDuo.create(pair[0].get_node("Brain"), pair[1].get_node("Brain"))
		b.add_child(duo)
		duo.set_physics_process(false)
		duo.rng.seed = 1117
		pairs.append({"id": poi["id"], "young": pair[0], "old": pair[1], "duo": duo, "off": off, "secs": secs, "done": -1.0, "gap": 0.0})
		longest = maxf(longest, secs * 3.0 + 60.0)   # the young one also waits for the old one
	var t := 0.0
	var left := pairs.size()
	while t < longest and left > 0:
		t += DT
		for p: Dictionary in pairs:
			if float(p.done) >= 0.0:
				continue
			p.duo.tick(DT)
			for g: GuardPatrol in [p.young, p.old]:
				g.step(DT)
			p.gap = maxf(p.gap, _flat(p.young.global_position, p.old.global_position))
			var all := true
			for i in p.young.route.size():
				all = all and int(p.young.visits.get(i, 0)) >= 1
			if all:
				p.done = t
				left -= 1
	for p: Dictionary in pairs:
		_check(float(p.done) >= 0.0, "%s: the lap was not finished in %.0f s (points %s)" % [p.id, longest, p.young.visits])
		_check(p.young.stuck_count == 0 and p.old.stuck_count == 0, "%s: stuck, young %d, old %d" % [p.id, p.young.stuck_count, p.old.stuck_count])
		_check(float(p.gap) < 15.0, "%s: the old one fell %.1f m behind" % [p.id, p.gap])
		print("GUARD PLACES %-15s %2d points, max %.2f m off the mesh, lap %.0f s, stuck %d + %d, widest gap %.1f m" % [
				p.id, p.young.route.size(), p.off, p.done, p.young.stuck_count, p.old.stuck_count, p.gap])
