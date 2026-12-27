# Hills and scarps of depot 6 (#1147), numbers in data/depot6/relief.json.
#   godot --headless --fixed-fps 60 --path godot -s res://test/depot6_relief_test.gd   -> DEPOT6 RELIEF OK
# The collider is exactly as high as Depot6Relief.at() says; no slope too steep to walk; hills keep off roads, tracks, houses and the
# guards' routes; trees stand on the ground; the player walks up and over; a guard finds a way over a hill; a hill hides you.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

var _fails: Array[String] = []
var _builder: Node3D
var _player: CharacterBody3D
var _space: PhysicsDirectSpaceState3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	_check(Depot6Relief.at(-68, -29) == 0.0, "hills outside depot 6")
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)
	_builder = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_builder)
	for i in 3:
		await physics_frame
	_player = _builder.get_node("Player") as CharacterBody3D
	_space = root.get_world_3d().direct_space_state
	var d := GameData.load_data("depot6/relief")
	print("relief: %s" % _builder.relief)
	_check(float(_builder.relief["top"]) > 2.0 and int(_builder.relief["tris"]) < 20000, "relief: %s" % _builder.relief)
	_test_ground(d)
	_test_clear()
	_test_trees(d)
	_check((_builder.get_node("Surface") as Depot6Surface).surface_at(Vector3(-68, Depot6Relief.at(-68, -31), -31)) != "concrete", "a hill sounds like an upstairs floor")
	await _walk(Vector2(-70, -21), [Vector2(-70, -30), Vector2(-66, -38)], "over the scarp")
	await _walk(Vector2(68.8, 116.9), [Vector2(68.4, 114.2), Vector2(70.2, 110.6)], "over the hill between the wagons")
	await _walk(Vector2(81.8, 88.8), [Vector2(81.8, 91.0), Vector2(76.5, 94.4)], "over the bank by the wagons")
	await _test_guard_way()
	_builder.queue_free()
	await process_frame
	await process_frame
	_check(not Depot6Relief.on and Depot6Relief.at(-68, -29) == 0.0, "the hills stay when depot 6 is left")
	for f in _fails:
		print("DEPOT6 RELIEF FAIL: %s" % f)
	if _fails.is_empty():
		print("DEPOT6 RELIEF OK")
	quit(0 if _fails.is_empty() else 1)

func _hit(x: float, z: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 6.0, z), Vector3(x, -1.5, z))
	q.exclude = [_player.get_rid()]
	return _space.intersect_ray(q)

func _test_ground(d: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var steepest := 0.0
	var hills := 0
	for p in Depot6Relief._patches:
		for i in 1500:
			var x := r.randf_range(p.rect.position.x, p.rect.end.x)
			var z := r.randf_range(p.rect.position.y, p.rect.end.y)
			var y := Depot6Relief.at(x, z)
			_check(y >= 0.0 or not p.pond.is_empty(), "a hole at %.1f, %.1f" % [x, z])
			steepest = maxf(steepest, Depot6Relief.slope(x, z))
			var h := _hit(x, z)
			if (y > 0.05 or not p.pond.is_empty()) and not h.is_empty() and (h["collider"] as Node).name == "Relief":
				hills += 1
				_check(absf((h["position"] as Vector3).y - y) < 0.01, "ground at %.2f, %.2f is %.3f high, at() says %.3f" % [x, z, (h["position"] as Vector3).y, y])
		for k in 200:  # nothing ends in a step at the edge of a patch
			var t := k / 199.0
			_check(p.at(lerpf(p.rect.position.x, p.rect.end.x, t), p.rect.position.y) == 0.0 and p.at(p.rect.position.x, lerpf(p.rect.position.y, p.rect.end.y, t)) == 0.0, "a step at the edge of a patch")
	print("%d points on hills, steepest %.1f degrees" % [hills, steepest])
	_check(hills > 500, "only %d points on hills" % hills)
	_check(steepest <= float(d["maxSlope"]), "a slope of %.1f degrees" % steepest)

# Hills off everything that is laid out flat, and 1.2 m off every beat.
func _test_clear() -> void:
	var trk := GameData.load_data("depot6/tracks")
	var areas := GameData.load_data("depot6/areas")
	var flat := func(q: Vector2, by: float, what: String) -> void:
		for a in 8:
			var s := q + Vector2.from_angle(TAU * a / 8.0) * by
			_check(Depot6Relief.at(s.x, s.y) < 0.02, "a hill on %s at %.1f, %.1f" % [what, s.x, s.y])
	for t: Dictionary in trk["TRACKS"]:
		for i in range(0, (t["pts"] as Array).size(), 2):
			flat.call(Vector2(t["pts"][i]["x"], t["pts"][i]["z"]), 2.0, "track %s" % t["id"])
	for rd: Dictionary in areas["ROADS"]:
		if rd.has("pts"):
			for i in range(1, (rd["pts"] as Array).size()):
				for k in 60:
					flat.call(Vector2(rd["pts"][i - 1][0], rd["pts"][i - 1][1]).lerp(Vector2(rd["pts"][i][0], rd["pts"][i][1]), k / 59.0), float(rd["w"]) * 0.5, "road")
	for g: Dictionary in GameData.load_data("depot6/guards")["pois"]:
		var ro: Array = g["route"]
		for i in ro.size():
			var a := Vector2(ro[i]["x"], ro[i]["z"])
			var b := Vector2(ro[(i + 1) % ro.size()]["x"], ro[(i + 1) % ro.size()]["z"])
			for k in 40:
				flat.call(a.lerp(b, k / 39.0), 1.2, "the beat %s" % g["id"])
	for it: Dictionary in GameData.load_data("depot6/buildings")["ITEMS"]:
		var q: Dictionary = it["rect"]
		for k in 21:
			var x := lerpf(q["x0"], q["x1"], k / 20.0)
			var z := lerpf(q["z0"], q["z1"], k / 20.0)
			for s: Vector2 in [Vector2(x, q["z0"]), Vector2(x, q["z1"]), Vector2(q["x0"], z), Vector2(q["x1"], z)]:
				_check(Depot6Relief.at(s.x, s.y) < 0.02, "a hill at the wall of %s" % it["id"])
	var wrecks := Depot6Relief.footprints(Depot6Wrecks.solids())  # nor under a wreck, the engine or a stack (#1154)
	for p in Depot6Relief._patches:
		for j in range(0, p.nz):
			for i in range(0, p.nx):
				var q: Vector2 = p.rect.position + Vector2(i, j) * p.cell
				if p.h[j * p.nx + i] > 0.02:
					_check(Depot6Relief.off_boxes(wrecks, q) > 0.2, "a hill under a wreck or a stack at %s" % q)
		for o in Depot6Relief._patches:
			_check(o == p or not o.rect.intersects(p.rect), "two patches overlap: %s, %s" % [o.rect, p.rect])
	for s: Array in GameData.load_data("depot6/wild_plots")["solids"]:
		_check(Depot6Relief.at(s[0], s[4]) + Depot6Relief.at(s[1], s[5]) < 0.02, "a hill under the shed or the heap")

func _test_trees(d: Dictionary) -> void:
	var more: Array = _builder.tree_info["more"]
	var want := 0
	for g: Dictionary in d["groves"]:
		want += int(g["trees"])
	print("%d more trees of %d tried" % [more.size(), want])
	_check(more.size() >= want * 0.85, "only %d of %d trees found a place" % [more.size(), want])
	var curves := Depot6GroundBlend.curves(GameData.load_data("depot6/areas"), GameData.load_data("depot6/ground")["blend"])
	var beats := Depot6Relief.beats()
	var wrecks := Depot6Relief.footprints(Depot6Wrecks.solids())
	var paths := Depot6Infra.curves()
	for t: Array in more:
		var q := Vector2(t[0], t[1])
		_check(Depot6Relief.off_beats(beats, q) >= 1.2 and Depot6Relief.off_boxes(wrecks, q) >= 1.0 and Depot6GroundBlend.off_paths(paths, q) >= 0.8, "a tree on a beat, a path or a wreck at %s" % q)
		_check(Depot6GroundBlend.off_paths(curves, Vector2(t[0], t[1])) > 0.7, "a tree on a path at %s" % [t])
		_check(t[1] < 94.0 or t[1] >= 99.8, "a tree by the first track at %s" % [t])
		_check(not _solid_free(t), "no trunk to touch at %s" % [t])

# Is there nothing to bump into a metre above the ground at the foot of this tree?
func _solid_free(t: Array) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = Vector3(t[0], Depot6Relief.at(t[0], t[1]) + 1.0, t[1])
	return _space.intersect_point(q, 1).is_empty()

func _walk(from: Vector2, points: Array[Vector2], what: String) -> void:
	_player.global_position = Vector3(from.x, Depot6Relief.at(from.x, from.y) + 0.1, from.y)
	_player.velocity = Vector3.ZERO
	for i in 10:
		await physics_frame
	for to: Vector2 in points:
		var ok := false
		for i in 400:
			var p := _player.global_position
			var v := to - Vector2(p.x, p.z)
			if v.length() < 0.3:
				ok = true
				break
			_check(absf(p.y - Depot6Relief.at(p.x, p.z)) < 0.45, "%s: feet at %.2f, ground at %.2f" % [what, p.y, Depot6Relief.at(p.x, p.z)])
			_player.rotation.y = atan2(-v.x, -v.y)
			Input.action_press("move_forward")
			await physics_frame
		Input.action_release("move_forward")
		if not ok:
			_check(false, "%s: stuck at %s on the way to %s" % [what, _player.global_position, to])
			return

func _test_guard_way() -> void:
	var nav: Depot6Nav = _builder.nav
	for i in 3000:
		if nav.ready_ok:
			break
		await physics_frame
	_check(nav.ready_ok, "the walkable mesh is not ready")
	var top := Vector3(-70, Depot6Relief.at(-70, -31.5), -31.5)
	var way := nav.path(Vector3(-70, 0, -10), top)
	_check(not way.is_empty() and way[way.size() - 1].distance_to(top) < 0.8, "a guard cannot follow you up the scarp: %s" % ("no way" if way.is_empty() else str(way[way.size() - 1])))
	# from the station's road nobody sees who crouches behind the crest
	var q := PhysicsRayQueryParameters3D.create(Vector3(-70, 1.6, -15), Vector3(-70, Depot6Relief.at(-70, -37) + 1.0, -37))
	_check(not _space.intersect_ray(q).is_empty(), "the scarp hides nobody")
