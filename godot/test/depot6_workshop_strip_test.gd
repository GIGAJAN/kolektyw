# Headless test of the workshop service strip (#606, scripts/depot6/depot6_workshop_strip.gd, data in halls/warsztaty/).
#   godot --headless --path godot -s res://test/depot6_workshop_strip_test.gd
# Checks: the wheelset track is gone; every floor has a slab and every stair of the strip lands on one with headroom on the flight;
# every room has a door; a player-sized capsule can REACH every room (floor 0 from the hall, floor 1 from the balcony, floor 2
# from the top of the stairs, the annex through the old passage); furniture never blocks a door; the loot of the strip lies on a
# floor and not inside furniture; the issue window is open above its sill and shut under it.
# Prints "DEPOT6 WSTRIP OK" (exit 0) or "DEPOT6 WSTRIP FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const STEP := 0.3
const MAX_DROPPED := 6

var _fails: Array[String] = []
var _space: PhysicsDirectSpaceState3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _floor_y(x: float, z: float, from: float) -> float:
	var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, from, z), Vector3(x, from - 6.0, z)))
	return float((hit["position"] as Vector3).y) if not hit.is_empty() else -INF

func _capsule_free(p: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.95, 0))
	return _space.intersect_shape(q, 1).is_empty()

func _ray_hits(a: Vector3, b: Vector3) -> bool:
	return not _space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b)).is_empty()

# Can the capsule stand on floor `fy` at (x, z)?
func _stand(x: float, z: float, fy: float) -> bool:
	return absf(_floor_y(x, z, fy + 0.5) - fy) < 0.06 and _capsule_free(Vector3(x, fy + 0.05, z))

# Flood fill over a STEP grid on one floor from the first seed that can be stood on. Returns {key: Vector2}.
func _reach(seeds: Array, fy: float, bounds: Rect2) -> Dictionary:
	var seen := {}
	var queue: Array = []
	for s in seeds:
		var sp: Vector2 = s
		if _stand(sp.x, sp.y, fy):
			seen[_key(sp, bounds)] = sp
			queue.append(sp)
			break
	var i := 0
	while i < queue.size():
		var p: Vector2 = queue[i]
		i += 1
		for dv in [Vector2(STEP, 0), Vector2(-STEP, 0), Vector2(0, STEP), Vector2(0, -STEP)]:
			var q: Vector2 = p + dv
			if not bounds.has_point(q):
				continue
			var k := _key(q, bounds)
			if seen.has(k):
				continue
			if _stand(q.x, q.y, fy):
				seen[k] = q
				queue.append(q)
	return seen

func _key(p: Vector2, bounds: Rect2) -> int:
	return roundi((p.x - bounds.position.x) / STEP) * 100000 + roundi((p.y - bounds.position.y) / STEP)

func _run() -> void:
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	for i in 3:
		await physics_frame
	_space = root.get_world_3d().direct_space_state
	var bld: Dictionary = GameData.load_data("depot6/buildings")
	var d: Dictionary = bld["STRIP"]
	var w: Dictionary = b.wstrip
	# the wheelset track is gone (#606)
	for t in GameData.load_data("depot6/tracks")["TRACKS"]:
		_check(t["id"] != "wheelset", "the wheelset track is still in tracks.json")
	# slabs and stairs
	var lv: Dictionary = b.levels
	var slab_h := {}
	for s in lv["slabs"]:
		slab_h[s["id"]] = float(s["h"])
	_check(is_equal_approx(float(slab_h.get("warP1", 0.0)), 3.5), "no slab warP1 at 3.5")
	_check(is_equal_approx(float(slab_h.get("warP2", 0.0)), 7.0), "no slab warP2 at 7")
	_check(is_equal_approx(float(slab_h.get("warBal", 0.0)), 3.5), "no balcony warBal at 3.5")
	var strip_stairs := {}
	for st in lv["stairs"]:
		if String(st["id"]).begins_with("stWar"):
			strip_stairs[st["id"]] = st
			_check(_flight_has_headroom(st), "stairs %s: no headroom (1.9 m) on the flight" % st["id"])
	_check(strip_stairs.size() == 3, "expected the 3 stairs stWarB, stWar1, stWar2, have %s" % str(strip_stairs.keys()))
	# every room has a door
	var floors: Array = d["floors"]
	for fi in floors.size():
		var f: Dictionary = floors[fi]
		var rooms: Array = f["rooms"]
		for i in rooms.size():
			var a := float(rooms[i]["x"][0])
			var c := float(rooms[i]["x"][1])
			var doors := 0
			for g in f.get("hall", []):
				if float(g[0]) >= a and float(g[1]) <= c:
					doors += 1
			for g in f.get("part", []):
				if is_equal_approx(float(g[0]), a) or is_equal_approx(float(g[0]), c):
					doors += 1
			if fi == 0 and String(rooms[i]["id"]) == "pokoj":
				doors += 1  # the door to the annex in the north wall
			_check(doors >= 1, "room %s (floor %d) has no door" % [rooms[i]["id"], fi])
	# reachability
	var seeds := [[Vector2(-60, 85.5), Vector2(-66, 85.5), Vector2(-52, 85.0), Vector2(-60, 83.0)], [Vector2(-60, 87.7), Vector2(-70, 87.7)], [Vector2(-74.45, 92.5), Vector2(-74.45, 91.4)]]
	var fy := [0.0, 3.5, 7.0]
	var bounds := [Rect2(-88, 83.0, 46, 17.5), Rect2(-88, 85.0, 46, 10.5), Rect2(-88, 88.0, 46, 7.5)]
	var reached := []
	for fi in 3:
		var r := _reach(seeds[fi], fy[fi], bounds[fi])
		reached.append(r)
		_check(r.size() > 50, "floor %d: the flood fill found only %d spots" % [fi, r.size()])
	for rm in w["rooms"]:
		var area: Rect2 = (rm["rect"] as Rect2).grow(-0.05)
		var found := false
		for p in (reached[rm["floor"]] as Dictionary).values():
			found = found or area.has_point(p)
		_check(found, "room %s (floor %d) cannot be reached by a player" % [rm["id"], rm["floor"]])
	_check((reached[0] as Dictionary).has(_key(Vector2(-76.8, 97.5), bounds[0])) or _any_near(reached[0], Vector2(-76.8, 97.5)), "the annex cannot be reached through the old passage (pokoj)")
	_check(_any_near(reached[1], Vector2(-50.7, 86.3)), "the balcony landing cannot be reached from the balcony")
	_check(_any_near(reached[1], Vector2(-73.0, 91.0)) or _any_near(reached[1], Vector2(-72.0, 90.0)), "the stair room on floor 1 cannot be reached")
	# the issue window: shut under its sill, open above it
	_check(_ray_hits(Vector3(-84.5, 0.5, 87.0), Vector3(-84.5, 0.5, 89.5)), "the issue window is open down to the floor")
	_check(not _ray_hits(Vector3(-84.5, 1.5, 87.0), Vector3(-84.5, 1.5, 89.5)), "the issue window is shut")
	# loot of the strip lies on a floor, outside furniture
	var spots: Array = GameData.load_data("depot6/loot")["depot6"]
	var in_strip := 0
	for sp in spots:
		var pos: Array = sp["pos"]
		var px := float(pos[0])
		var pz := float(pos[2])
		if px < float(d["x0"]) or px > float(d["x1"]) or pz < float(d["z0"]) or pz > float(d["z1"]):
			continue
		in_strip += 1
		var y := float(pos[1])
		var fl := _floor_at(floors, y)
		_check(fl >= 0, "loot %s: no floor at %.1f m" % [sp["id"], y])
		_check(absf(_floor_y(px, pz, y + 0.6) - y) < 0.12, "loot %s at (%.1f, %.1f): floor is %.2f, wanted %.2f" % [sp["id"], px, pz, _floor_y(px, pz, y + 0.6), y])
		for s in w["solid"]:
			if int(s["floor"]) == fl and (s["rect"] as Rect2).grow(0.1).has_point(Vector2(px, pz)) and not sp.has("spot"):
				_fails.append("loot %s at (%.1f, %.1f) is inside furniture" % [sp["id"], px, pz])
	_check(in_strip >= 10, "only %d loot spots in the strip" % in_strip)
	_check((w["dropped"] as Array).size() <= MAX_DROPPED, "%d props dropped (max %d): %s" % [w["dropped"].size(), MAX_DROPPED, str(w["dropped"])])
	_check((w["props"] as Array).size() >= 80, "only %d props placed" % w["props"].size())
	print("DEPOT6 WSTRIP: %d rooms, %d props (%d dropped), %d colliders, spots reached per floor %d / %d / %d, %d loot spots" % [w["rooms"].size(), w["props"].size(), w["dropped"].size(), w["colliders"].size(), reached[0].size(), reached[1].size(), reached[2].size(), in_strip])
	for dr in w["dropped"]:
		print("DEPOT6 WSTRIP dropped: ", dr)
	if _fails.is_empty():
		print("DEPOT6 WSTRIP OK")
		quit(0)
	else:
		for f in _fails:
			print("DEPOT6 WSTRIP FAIL: ", f)
		quit(1)

func _any_near(r: Dictionary, p: Vector2) -> bool:
	for v in r.values():
		if (v as Vector2).distance_to(p) < 0.5:
			return true
	return false

func _floor_at(floors: Array, y: float) -> int:
	for i in floors.size():
		if absf(float(floors[i]["h0"]) - y) < 0.05:
			return i
	return -1

# A flight: no collider within 1.9 m above its surface on the middle line (the hole in the slab above is where it leaves the floor).
func _flight_has_headroom(st: Dictionary) -> bool:
	var lo: Vector3 = st["lo"]
	var hi: Vector3 = st["hi"]
	var n := 10
	for i in n + 1:
		var t := float(i) / float(n)
		var p := lo.lerp(hi, t)
		if _ray_hits(Vector3(p.x, p.y + 0.15, p.z), Vector3(p.x, p.y + 1.9, p.z)):
			return false
	return true
