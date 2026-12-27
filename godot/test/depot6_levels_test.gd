# Headless test of depot 6 stage 5 levels (#464, scripts/depot6/depot6_levels.gd).
#   godot --headless --path godot -s res://test/depot6_levels_test.gd
# Checks: every walkway of levels.json ELEVATED has a floor at its height where a stair or ladder arrives, with room to
# stand; the player WALKS up every stair and down-and-up the stairs to the tunnel; walks the tunnel under the pits;
# pit and tunnel floors are at their depth; ladders end on their walkway; a walkway blocks a ray from below (sight);
# every step of the stairs up is carried by a beam or slab.
# Prints "DEPOT6 LEVELS OK" (exit 0) or "DEPOT6 LEVELS FAIL: <reason>" (exit 1).
extends SceneTree

const TIMEOUT_MS := 240000

const LATHE_PIT := Rect2(-86, 75.9, 8, 2.6)  # levels.json UNDER.pits

var _fails: Array[String] = []
var _builder: Node3D
var _player: CharacterBody3D
var _space: PhysicsDirectSpaceState3D
var _started_ms := 0

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	_started_ms = Time.get_ticks_msec()
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

# Height of the first floor under (x, z) below y `from`, or -INF.
func _floor_y(x: float, z: float, from: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from, z), Vector3(x, from - 30.0, z))
	var hit := _space.intersect_ray(q)
	return float((hit["position"] as Vector3).y) if not hit.is_empty() else -INF

func _capsule_free(p: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.95, 0))
	return _space.intersect_shape(q, 1).is_empty()

func _face(d: Vector2) -> void:
	_player.rotation.y = atan2(-d.x, -d.y)

# Puts the player at `from` facing `to`, holds W until it is past `to` (or time runs out). Returns where it ended.
func _walk(from: Vector3, to: Vector3, seconds: float) -> Vector3:
	_player.global_position = from
	_player.velocity = Vector3.ZERO
	_face(Vector2(to.x - from.x, to.z - from.z))
	await _ticks(3)
	Input.action_press("move_forward")
	var d := Vector2(to.x - from.x, to.z - from.z)
	for i in int(seconds * 60.0):
		await physics_frame
		var p := _player.global_position
		if Vector2(p.x - from.x, p.z - from.z).dot(d) >= d.length_squared():
			break
	Input.action_release("move_forward")
	await _ticks(10)
	return _player.global_position

func _run() -> void:
	var packed := load("res://scenes/places/depot6.tscn") as PackedScene
	_builder = packed.instantiate()
	root.add_child(_builder)
	await _ticks(3)
	_player = _builder.get_node("Player") as CharacterBody3D
	_space = root.get_world_3d().direct_space_state
	var lv: Dictionary = _builder.levels
	_check(lv.get("slabs", []).size() >= 18, "too few walkways")
	_check(lv.get("ladders", []).size() >= 10, "ladders missing: %d" % lv.get("ladders", []).size())
	_test_off_facade(lv)
	_test_arrivals(lv)
	_test_pits_and_tunnel(lv)
	_test_sight(lv)
	_test_support(lv)
	await _test_stairs(lv)
	await _test_tunnel_walk(lv)
	await _test_lathe_pit(lv)
	_finish()

# Stairs or a ladder arrive on this walkway.
func _has_way_up(lv: Dictionary, slab: Dictionary, seen := []) -> bool:
	seen.append(slab["id"])
	for st in lv["stairs"]:
		var hi: Vector3 = st["hi"]
		if absf(hi.y - float(slab["h"])) < 0.01 and (slab["rect"] as Rect2).grow(0.05).has_point(Vector2(hi.x, hi.z)):
			return true
	for l in lv["ladders"]:
		var ex: Vector3 = l["exit"]
		if absf(ex.y - float(slab["h"])) < 0.01 and (slab["rect"] as Rect2).has_point(Vector2(ex.x, ex.z)):
			return true
	for o in lv["slabs"]:  # or it goes on from one that has: decks and beams in a row (#1163)
		if not seen.has(o["id"]) and absf(float(o["h"]) - float(slab["h"])) < 0.01 and (o["rect"] as Rect2).grow(0.05).intersects(slab["rect"]) and _has_way_up(lv, o, seen):
			return true
	return false

# Every walkway: where a stair or ladder arrives there is floor at its height and room to stand.
func _test_arrivals(lv: Dictionary) -> void:
	for s in lv["slabs"]:
		var r: Rect2 = s["rect"]
		var h: float = s["h"]
		var spots := []
		for st in lv["stairs"]:
			var hi: Vector3 = st["hi"]
			if absf(hi.y - h) < 0.01 and r.grow(0.05).has_point(Vector2(hi.x, hi.z)):
				var lo: Vector3 = st["lo"]
				var u := Vector2(hi.x - lo.x, hi.z - lo.z).normalized()
				spots.append(Vector2(hi.x, hi.z) + u * 0.5)
		for l in lv["ladders"]:
			var ex: Vector3 = l["exit"]
			if absf(ex.y - h) < 0.01 and r.has_point(Vector2(ex.x, ex.z)):
				spots.append(Vector2(ex.x, ex.z))
			var foot: Vector3 = l["base"]
			if absf(foot.y - h) < 0.01 and r.has_point(Vector2(foot.x, foot.z)):  # a ladder that starts here (the landings under the open skylights, #612)
				spots.append(Vector2(foot.x, foot.z))
		if spots.is_empty():  # a walkway that joins one with a way up (the workshop balcony and its landing, #606)
			for o in lv["slabs"]:
				if o != s and absf(float(o["h"]) - h) < 0.01 and (o["rect"] as Rect2).grow(0.05).intersects(r) and _has_way_up(lv, o):
					spots.append(r.get_center())
		if s["id"] == "kladkaOs":  # the footbridge over the basins (#1125) has concrete blocks for steps; depot6_water_station_test.gd walks up them
			spots.append(Vector2(r.position.x + 0.5, r.get_center().y))
		if spots.is_empty() and s["id"] == "estCiep":  # the heat pipe deck: its ladder stood by the old boiler house (#1163), no way up for now
			continue
		_check(not spots.is_empty(), "walkway %s (%.1f m) has no stairs and no ladder" % [s["id"], h])
		for p in spots:
			var fy := _floor_y(p.x, p.y, h + 1.5)
			_check(absf(fy - h) < 0.05, "walkway %s: floor at (%.1f, %.1f) is %.2f, wanted %.2f" % [s["id"], p.x, p.y, fy, h])
			_check(_capsule_free(Vector3(p.x, h + 0.05, p.y)), "walkway %s: no room to stand at (%.1f, %.1f)" % [s["id"], p.x, p.y])
	for l in lv["ladders"]:  # the climbing line is free from the ground to the top
		var b: Vector3 = l["base"]
		var y: float = b.y + 0.1  # a roof ladder (#607) starts on the roof
		while y < float(l["top"]) - 1.0:
			_check(_capsule_free(Vector3(b.x, y, b.z)), "ladder %s: blocked at %.1f m" % [l["id"], y])
			y += 1.0

func _test_pits_and_tunnel(lv: Dictionary) -> void:
	for p in lv["pits"]:
		var r: Rect2 = p
		if r.is_equal_approx(LATHE_PIT):
			continue  # a machine stands in its middle: _test_lathe_pit
		var fy := _floor_y(r.get_center().x, r.get_center().y, -0.2)  # from inside the pit: wagons stand over it
		_check(absf(fy + 1.4) < 0.05, "pit at z %.1f: floor %.2f, wanted -1.4" % [r.get_center().y, fy])
	for t in lv["tunnels"]:
		var r: Rect2 = t["rect"]
		var c := r.get_center()
		for p in lv["pits"]:  # where the tunnel crosses a pit you look down into the tunnel
			var pr: Rect2 = p
			if pr.intersects(r):
				var fy := _floor_y(c.x, pr.get_center().y, -0.2)
				_check(absf(fy + float(t["depth"])) < 0.05, "tunnel under the pit at z %.1f: floor %.2f" % [pr.get_center().y, fy])
		var gy := _floor_y(c.x, 46.0, 1.0)  # between pits the ground is whole above the tunnel
		_check(absf(gy) < 0.05, "ground over the tunnel at z 46 is %.2f, wanted 0" % gy)
		_check(_floor_y(c.x, 46.0, -0.5) < -float(t["depth"]) + 0.05, "tunnel floor at z 46 missing")
		_check(_capsule_free(Vector3(c.x, -float(t["depth"]) + 0.05, 46.0)), "no headroom in the tunnel at z 46")

# Floors block sight: a ray from under a walkway up through it hits.
func _test_sight(lv: Dictionary) -> void:
	for s in lv["slabs"]:
		if s["id"] != "pomWag1" and s["id"] != "warP1":
			continue
		var c: Vector2 = (s["rect"] as Rect2).get_center()
		var q := PhysicsRayQueryParameters3D.create(Vector3(c.x, 1.6, c.y), Vector3(c.x, float(s["h"]) + 2.0, c.y))
		_check(not _space.intersect_ray(q).is_empty(), "a ray goes up through walkway %s" % s["id"])

# No stairs hang in the air: every step of a flight up touches the beam (or slab) that carries it, and that beam reaches
# from the floor to the deck.
func _test_support(lv: Dictionary) -> void:
	var flights := 0
	for st in lv["stairs"]:
		if not st.has("support"):
			continue  # stairs down are solid concrete
		flights += 1
		var prof: PackedVector2Array = st["support"]
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for p in prof:
			lo = lo.min(p)
			hi = hi.max(p)
		_check(absf(lo.y - (st["lo"] as Vector3).y) < 0.01, "stairs %s: the beam does not stand on the floor" % st["id"])
		_check(absf(hi.y - (st["hi"] as Vector3).y) < 0.15, "stairs %s: the beam does not reach the deck" % st["id"])
		_check(_drawn(st, prof), "stairs %s: the beam is not drawn" % st["id"])
		for t in st["treads"]:
			var box := PackedVector2Array([Vector2(t[0], t[2]), Vector2(t[1], t[2]), Vector2(t[1], t[3]), Vector2(t[0], t[3])])
			_check(not Geometry2D.intersect_polygons(box, prof).is_empty(), "stairs %s: the step at %.2f m hangs in the air" % [st["id"], t[3]])
	_check(flights >= 10, "only %d flights up have a support" % flights)

# The beam is really in the meshes you see: its two lower corners (foot and top), on both sides of the flight.
func _drawn(st: Dictionary, prof: PackedVector2Array) -> bool:
	var lo: Vector3 = st["lo"]
	var hi: Vector3 = st["hi"]
	var u := Vector3(hi.x - lo.x, 0, hi.z - lo.z).normalized()
	var side := Vector3(-u.z, 0, u.x) * (float(st["w"]) * 0.5)
	var want: Array[Vector3] = []
	for p in [prof[0], prof[1]]:
		for sg in [-1.0, 1.0]:
			want.append(Vector3(lo.x, p.y, lo.z) + u * p.x + side * sg)
	for m: MeshInstance3D in _builder.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or want.is_empty():
			continue
		var box := (m.global_transform * m.mesh.get_aabb()).grow(0.03)
		if not want.any(func(p: Vector3) -> bool: return box.has_point(p)):
			continue
		for s in m.mesh.get_surface_count():
			for q: Vector3 in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var g := m.global_transform * q
				for i in range(want.size() - 1, -1, -1):
					if g.distance_squared_to(want[i]) < 0.0004:
						want.remove_at(i)
	return want.is_empty()

# The player walks every stair: up from the bottom, ending at the top height.
func _test_stairs(lv: Dictionary) -> void:
	for st in lv["stairs"]:
		var lo: Vector3 = st["lo"]
		var hi: Vector3 = st["hi"]
		var u := Vector2(hi.x - lo.x, hi.z - lo.z).normalized()
		var start := Vector3(lo.x - u.x * 0.6, lo.y + 0.05, lo.z - u.y * 0.6)
		var goal := Vector3(hi.x + u.x * 0.4, hi.y, hi.z + u.y * 0.4)
		var end := await _walk(start, goal, 8.0)
		_check(absf(end.y - hi.y) < 0.15 and Vector2(end.x - hi.x, end.z - hi.z).dot(u) > 0.0,
			"stairs %s: walked from %s, ended at %s (top %s)" % [st["id"], start, end, hi])

# Down the back-rooms stairs' bottom, along the tunnel under the loco-hall pits, to the workshop stairs.
func _test_tunnel_walk(lv: Dictionary) -> void:
	for t in lv["tunnels"]:
		var r: Rect2 = t["rect"]
		var x := r.get_center().x
		var y := -float(t["depth"]) + 0.05
		var end := await _walk(Vector3(x, y, 55.8), Vector3(x, y, r.end.y - 0.8), 12.0)
		_check(end.z > r.end.y - 1.2 and absf(end.y + float(t["depth"])) < 0.15, "tunnel walk ended at %s" % end)

# The pit of the wheel lathe (#609): down the ramp at its west end, past the front of the machine to the far end, and out again.
func _test_lathe_pit(lv: Dictionary) -> void:
	_check((lv["pits"] as Array).any(func(r: Rect2) -> bool: return r.is_equal_approx(LATHE_PIT)), "the wheel lathe has no pit")
	var z := LATHE_PIT.end.y - 0.6
	var down := await _walk(Vector3(-86.8, 0.15, z), Vector3(-79.0, 0.0, z), 8.0)
	_check(absf(down.y + 1.4) < 0.1 and down.x > -79.3, "lathe pit: walked in, ended at %s" % down)
	var up := await _walk(down, Vector3(-86.6, 0.0, z), 8.0)
	_check(absf(up.y - 0.1) < 0.1 and up.x < -86.2, "lathe pit: walked out, ended at %s" % up)

func _finish() -> void:
	if _fails.is_empty():
		print("DEPOT6 LEVELS OK")
		quit(0)
	else:
		for f in _fails:
			print("DEPOT6 LEVELS FAIL: %s" % f)
		quit(1)

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _started_ms > TIMEOUT_MS:
		print("DEPOT6 LEVELS FAIL: timed out")
		quit(1)
	return false

# No deck may end level with the outer face of a wall: its edge flickers through the bricks.
func _test_off_facade(lv: Dictionary) -> void:
	for s in lv["slabs"]:
		if not s.has("drawn"):
			continue
		var r: Rect2 = s["drawn"]
		for w in Depot6Facade.records:
			if float(s["h"]) <= float(w["base"]) or float(s["h"]) - 0.2 >= float(w["h"]):
				continue
			var along_z: bool = w["axis"] == "z"
			var from := r.position.y if along_z else r.position.x
			var to := r.end.y if along_z else r.end.x
			if minf(to, w["a1"]) - maxf(from, w["a0"]) < 0.05:
				continue
			var mid := r.get_center().x if along_z else r.get_center().y
			if (float(w["c"]) - mid) * float(w["out"]) < 0.0:
				continue  # a deck outside that butts against the wall: the two faces look at each other, nobody sees them
			for edge: float in ([r.position.x, r.end.x] if along_z else [r.position.y, r.end.y]):
				_check(absf(edge - float(w["c"])) > 0.01, "deck %s ends in the outer face of %s %s" % [s["id"], w["id"], w["side"]])
