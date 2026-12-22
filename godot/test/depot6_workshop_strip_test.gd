# Headless test of the workshop service strip (#606, scripts/depot6/depot6_workshop_strip.gd, data in halls/warsztaty/).
#   godot --headless --path godot -s res://test/depot6_workshop_strip_test.gd
# Checks: the wheelset track is gone; every floor has a slab and every stair of the strip lands on one with headroom on the flight;
# every room has a door; a player-sized capsule can REACH every room (floor 0 from the hall, floor 1 from the balcony, floor 2
# from the top of the stairs, the annex through the old passage); furniture never blocks a door; the loot of the strip lies on a
# floor and not inside furniture; the issue window is open above its sill and shut under it; the roof route of #607: from the +7
# floor through the roof door, down the steps onto the annex roof, over it and down onto the compressed-air pipe bridge (flood
# fill on each level, then a real player WALKS it there and back, no jump).
# Prints "DEPOT6 WSTRIP OK" (exit 0) or "DEPOT6 WSTRIP FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const STEP := 0.3
const MAX_DROPPED := 6

var _fails: Array[String] = []
var _space: PhysicsDirectSpaceState3D

func _initialize() -> void:
	Depot6Doors.start_open = true  # this test walks through the doorways; the doors themselves: doors_test.gd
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
	_furniture_makes_sense(d, w)
	# reachability
	var seeds := [[Vector2(-60, 85.5), Vector2(-66, 85.5), Vector2(-52, 85.0), Vector2(-60, 83.0)], [Vector2(-60, 87.7), Vector2(-70, 87.7)], [Vector2(-74.45, 92.5), Vector2(-74.45, 91.4)]]
	var fy := [0.0, 3.5, 7.0]
	var bounds := [Rect2(-88, 83.0, 46, 17.5), Rect2(-88, 85.0, 46, 10.5), Rect2(-88, 88.0, 46, 8.5)]  # floor 2 goes on to the landing of the roof door (z 95.2..96.2)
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
	await _roof_route(b, reached[2], bounds[2])
	# the issue window: shut under its sill, open above it
	_check(_ray_hits(Vector3(-84.5, 0.5, 87.0), Vector3(-84.5, 0.5, 89.5)), "the issue window is open down to the floor")
	_check(not _ray_hits(Vector3(-84.5, 1.5, 87.0), Vector3(-84.5, 1.5, 89.5)), "the issue window is shut")
	# loot of the strip lies on a floor, outside furniture
	var spots: Array = GameData.load_data("depot6/loot")["depot"]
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

# Chairs on both sides of a table need room behind it (else they stick out through the wall), and lockers must open.
func _furniture_makes_sense(d: Dictionary, w: Dictionary) -> void:
	for f in d["floors"]:
		for rm in f["rooms"]:
			for p in rm.get("props", []):
				if int(p.get("chairsEach", 0)) > 0:
					_check(float(p.get("padB", 0.0)) + float(p.get("v", 0.0)) >= 0.65, "room %s: the chairs behind the table stand in the wall" % rm["id"])
	var lockers := 0
	for a in w["props"]:
		if a["kind"] != "locker":
			continue
		lockers += 1
		var r: Rect2 = a["rect"]  # every locker of the strip stands on the north wall and opens towards -z
		var front := Rect2(r.position.x, r.position.y - 0.9, r.size.x, 0.89)
		for s in w["solid"]:
			_check(int(s["floor"]) != int(a["floor"]) or not front.intersects(s["rect"]), "room %s: something stands in front of the lockers" % a["room"])
	_check(lockers == 2, "expected 2 lockers in the strip, have %d" % lockers)
	for kind in ["lbench", "table"]:
		var room := "przebieralnia" if kind == "lbench" else "kierownik"
		var n := (w["props"] as Array).filter(func(q): return q["room"] == room and q["kind"] == kind).size()
		_check(n == (2 if kind == "lbench" else 1), "room %s: %d of %s placed" % [room, n, kind])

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

# --- the roof route (#607) ------------------------------------------------------------------------------------------

func _walk(player: CharacterBody3D, from: Vector3, to: Vector3, seconds: float) -> Vector3:
	player.global_position = from
	player.velocity = Vector3.ZERO
	player.rotation.y = atan2(-(to.x - from.x), -(to.z - from.z))
	for i in 3:
		await physics_frame
	Input.action_press("move_forward")
	var d := Vector2(to.x - from.x, to.z - from.z)
	for i in int(seconds * 60.0):
		await physics_frame
		var p := player.global_position
		if Vector2(p.x - from.x, p.z - from.z).dot(d) >= d.length_squared():
			break
	Input.action_release("move_forward")
	for i in 10:
		await physics_frame
	return player.global_position

func _leg(player: CharacterBody3D, name: String, from: Vector3, to: Vector3) -> Vector3:
	var end := await _walk(player, from, to, 10.0)
	_check(absf(end.y - to.y) < 0.15 and Vector2(end.x - to.x, end.z - to.z).length() < 0.5, "roof route, %s: walked from %s, ended at %s, wanted %s" % [name, from, end, to])
	return end

func _roof_route(b: Node3D, floor2: Dictionary, bounds2: Rect2) -> void:
	# the strip floor +7 reaches the landing outside the door, and the door is open between 7.0 and 9.2 but shut above
	_check(_any_near(floor2, Vector2(-44.5, 94.2)), "the +7 floor cannot be reached in front of the roof door")
	_check(_any_near(floor2, Vector2(-44.5, 95.8)), "the landing outside the roof door cannot be reached from the +7 floor")
	_check(not _ray_hits(Vector3(-44.5, 8.0, 94.0), Vector3(-44.5, 8.0, 97.0)), "the roof door is shut")
	_check(_ray_hits(Vector3(-46.5, 8.0, 94.0), Vector3(-46.5, 8.0, 97.0)), "the wall beside the roof door is open")
	_check(_ray_hits(Vector3(-44.5, 9.6, 94.0), Vector3(-44.5, 9.6, 97.0)), "no wall above the roof door")
	_check(_ray_hits(Vector3(-44.5, 6.5, 94.0), Vector3(-44.5, 6.5, 97.0)), "no wall under the roof door sill (the strip is not shut from the annex below)")
	# the roof: a floor at 6.25 over its whole rect, the bridge at 5.5; flood fill from the steps
	var roof := _reach([Vector2(-44.5, 99.4), Vector2(-60.0, 98.0)], 6.25, Rect2(-88, 95.2, 46, 5.0))
	_check(roof.size() > 400, "the roof flood fill found only %d spots" % roof.size())
	for p in [Vector2(-44.5, 99.0), Vector2(-51.0, 99.8), Vector2(-80.0, 98.0), Vector2(-86.0, 99.5)]:
		_check(_any_near(roof, p), "the annex roof cannot be walked at %s" % p)
	# the kerb (#607): a low parapet round the roof except at the steps stPow; you cannot walk over it
	_check(not _any_near(roof, Vector2(-70.0, 100.1)), "the roof flood fill reaches the north edge: no kerb")
	_check(_any_near(roof, Vector2(-51.0, 100.1)), "the gap in the north kerb for stPow is closed")
	for p in [Vector2(-87.9, 98.0), Vector2(-42.1, 98.0)]:
		_check(not _any_near(roof, p), "the roof flood fill passes the kerb at %s" % p)
	_check(_ray_hits(Vector3(-70.0, 6.6, 99.0), Vector3(-70.0, 6.6, 100.1)), "no kerb across the north edge at 6.6 m")
	_check(not _ray_hits(Vector3(-70.0, 6.95, 99.0), Vector3(-70.0, 6.95, 100.1)), "the kerb is higher than 0.7 m")
	_check(not _ray_hits(Vector3(-51.0, 6.6, 99.0), Vector3(-51.0, 6.6, 100.1)), "the north kerb is not open at the steps stPow")
	var bridge := _reach([Vector2(-51.0, 108.0)], 5.5, Rect2(-53.0, 98.5, 4.0, 14.5))
	_check(_any_near(bridge, Vector2(-51.0, 102.9)) and _any_near(bridge, Vector2(-51.0, 111.0)), "the pipe bridge cannot be walked from the foot of its steps to its far end")
	# a real player walks the whole route there and back (stairs only: a jump here is worth 0.5 m, the steps are 0.75)
	var player := b.get_node("Player") as CharacterBody3D
	var e := await _leg(player, "door", Vector3(-44.5, 7.05, 93.4), Vector3(-44.5, 7.0, 95.7))
	e = await _leg(player, "steps down", Vector3(-44.5, 7.05, 95.7), Vector3(-44.5, 6.25, 99.3))
	e = await _leg(player, "across the roof", Vector3(-44.5, 6.3, 99.3), Vector3(-51.0, 6.25, 99.3))
	e = await _leg(player, "steps to the bridge", Vector3(-51.0, 6.3, 99.3), Vector3(-51.0, 5.5, 103.2))
	e = await _leg(player, "bridge to the roof", Vector3(-51.0, 5.55, 103.2), Vector3(-51.0, 6.25, 99.3))
	e = await _leg(player, "back across the roof", Vector3(-51.0, 6.3, 99.3), Vector3(-44.5, 6.25, 99.3))
	e = await _leg(player, "steps up", Vector3(-44.5, 6.3, 99.3), Vector3(-44.5, 7.0, 95.7))
	e = await _leg(player, "back through the door", Vector3(-44.5, 7.05, 95.7), Vector3(-44.5, 7.0, 93.4))
	await _kerb_and_ladder(b, player)

# --- kerb and the ladder to the top of the halls (#607) -------------------------------------------------------------

func _kerb_and_ladder(b: Node3D, player: CharacterBody3D) -> void:
	# walking at the north kerb: the player is stopped on the roof (the step-up must not lift him over it)
	var end := await _walk(player, Vector3(-70.0, 6.3, 98.5), Vector3(-70.0, 6.25, 101.0), 4.0)
	_check(absf(end.y - 6.25) < 0.1 and end.z < 100.0, "the kerb did not stop the player: ended at %s" % end)
	# and a jump gets over it (and he falls off the roof)
	player.global_position = Vector3(-70.0, 6.3, 99.2)
	player.velocity = Vector3.ZERO
	player.rotation.y = PI
	for i in 3:
		await physics_frame
	Input.action_press("move_forward")
	player.set("_jump_buf", 0.3)  # the same as a Space press (player.gd reads key events, which a test does not send)
	var over := false
	var peak := 0.0
	for i in 120:
		await physics_frame
		over = over or player.global_position.z > 100.3
		peak = maxf(peak, player.global_position.y - 6.25)
	Input.action_release("move_forward")
	_check(over, "a jump does not get over the 0.45 m kerb (ended at %s, jump peak %.2f m)" % [player.global_position, peak])
	print("DEPOT6 WSTRIP jump peak over the roof: %.2f m" % peak)
	# the ladder up the workshops' north wall from the annex roof to the landing on the hall top
	var lad: Node3D = null
	for n in b.find_children("*", "Node3D", true, false):
		if n is Ladder and absf(float(n.get("top_y")) - 10.0) < 0.01 and absf((n.get("base") as Vector3).y - 6.25) < 0.01:
			lad = n
	_check(lad != null, "the roof ladder drHal (6.25 -> 10) was not built")
	if lad == null:
		return
	var ex: Vector3 = lad.get("exit")
	_check(absf(_floor_y(ex.x, ex.z, 11.5) - 10.0) < 0.05, "the ladder exit has no floor at 10 m")
	_check(_capsule_free(Vector3(ex.x, 10.05, ex.z)), "no room to stand at the top of the ladder")
	var land := _reach([Vector2(ex.x, ex.z)], 10.0, Rect2(-62.5, 95.0, 5.0, 3.0))
	_check(land.size() >= 15, "the landing dachHal is too small to walk on: %d spots" % land.size())
	_check(_ray_hits(Vector3(-60.0, 10.5, 97.0), Vector3(-60.0, 10.5, 97.6)), "the landing has no handrail on its north side")
	_check(_ray_hits(Vector3(-62.5, 10.5, 96.4), Vector3(-61.8, 10.5, 96.4)), "the landing has no handrail on its west side")
	_check(not _ray_hits(Vector3(-60.0, 10.1, 96.8), Vector3(-60.0, 11.9, 96.8)), "no headroom over the top of the ladder")
	# a real climb: grab it on the roof, hold W, arrive on the landing
	player.global_position = Vector3(-60.0, 6.3, 96.8)
	player.velocity = Vector3.ZERO
	await physics_frame
	player.call("start_climb", lad)
	Input.action_press("move_forward")
	for i in 600:
		await physics_frame
		if not player.get("ladder_active"):
			break
	Input.action_release("move_forward")
	for i in 20:
		await physics_frame
	var p := player.global_position
	_check(absf(p.y - 10.0) < 0.15 and Vector2(p.x - ex.x, p.z - ex.z).length() < 0.6, "the climb ended at %s, wanted the landing near %s" % [p, ex])
