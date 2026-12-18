# Headless test of depot 6 stage 6c part A1 (#507, scripts/depot6/depot6_office.gd): office rooms, gatehouses, barriers.
#   godot --headless --path godot -s res://test/depot6_office_test.gd
# Checks: the player WALKS, on each of the 3 floors, from the stairwell east landing through the stairwell door into the
# corridor along it and into every room through its door (and a wall between two doors stops him); on the ground floor
# from the west door through the vestibule and corridor to the gatehouse; a ray at eye height out through each gatehouse
# window hits nothing within 1.5 m (and the wall next to a window is hit); no partition overlaps the stair flights or
# landings; the barriers' posts and arms overlap no other collider.
# Part A2 (furniture): no prop collider stands in a keep-out (stairs, stairwell, vestibule, 1 m round partition doors, 1.2 m round
# outer doors, the corridor, 1 m in front of a gatehouse window for anything above the 1.0 m sill); at most 10 % of the props
# were dropped; the manager's safe and both gatehouse tables exist.
# Prints "DEPOT6 OFFICE OK" (exit 0) or "DEPOT6 OFFICE FAIL: <reason>" (exit 1).
extends SceneTree

const TIMEOUT_MS := 300000
const FLOOR_Y := [0.0, 3.3, 6.6]

var _fails: Array[String] = []
var _builder: Node3D
var _player: CharacterBody3D
var _space: PhysicsDirectSpaceState3D
var _started_ms := 0

func _initialize() -> void:
	_started_ms = Time.get_ticks_msec()
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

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

# Walks and checks the player ended near `to` at the floor height `y`.
func _reach(what: String, from: Vector3, to: Vector3, y: float, seconds := 6.0) -> void:
	var p: Vector3 = await _walk(from, to, seconds)
	var miss := Vector2(p.x - to.x, p.z - to.z).length()
	_check(miss < 0.9 and absf(p.y - y) < 0.25, "%s: ended at (%.2f, %.2f, %.2f), wanted near (%.2f, %.2f) at y %.1f" % [what, p.x, p.y, p.z, to.x, to.z, y])

func _run() -> void:
	var packed := load("res://scenes/places/depot6.tscn") as PackedScene
	_builder = packed.instantiate()
	root.add_child(_builder)
	await _ticks(3)
	_player = _builder.get_node("Player") as CharacterBody3D
	_space = root.get_world_3d().direct_space_state
	var off: Dictionary = _builder.office
	_check(not off.is_empty(), "Depot6Office.build gave nothing")
	_check(int(off.get("lamperia_quads", 0)) > 100, "too few lamperia quads: %s" % off.get("lamperia_quads"))
	_check(int(off.get("floor_quads", 0)) == 24, "floor quads %s, wanted 24 (8 rooms x 3 floors)" % off.get("floor_quads"))
	_test_partitions(off)
	_test_windows()
	_test_barriers(off)
	_test_props(off)
	for fi in 3:
		await _walk_floor(fi, off)
	await _walk_ground_through()
	_finish()

# No partition overlaps the stair flights or the landings (the only walls there are the ones the plan names).
func _test_partitions(off: Dictionary) -> void:
	var keep_out := [
		AABB(Vector3(-92.6, -1.0, 148.0), Vector3(1.4, 12.0, 4.1)),   # west landing + vestibule strip
		AABB(Vector3(-86.2, -1.0, 148.0), Vector3(1.6, 12.0, 4.1)),   # east landing (x -86.2 .. -84.6)
		AABB(Vector3(-91.2, -1.0, 149.5), Vector3(5.0, 12.0, 1.2)),   # flight 1
		AABB(Vector3(-91.2, -1.0, 150.9), Vector3(5.0, 12.0, 1.2)),   # flight 2
	]
	for p in off["partitions"]:
		var bb: AABB = p["aabb"]
		for k in keep_out:
			_check(not bb.grow(-0.001).intersects(k), "partition %s (floor %d) overlaps a stair flight or landing" % [p["id"], p["floor"]])
		for g in p["gaps"]:
			_check(float(g[1]) - float(g[0]) >= 1.0 - 1e-6, "partition %s: a door is narrower than 1 m" % p["id"])

# A ray at eye height from 1 m inside, straight out through each gatehouse window, 1.5 m long: open. The wall beside it: closed.
func _test_windows() -> void:
	# [name, window middle, outward direction, a point of solid wall beside it on the same wall (plan x, z)]
	var spots := [
		["office gatehouse, north window", Vector2(-65.5, 152.0), Vector2(0, 1), Vector2(-64.2, 152.0)],
		["office gatehouse, east window", Vector2(-63.5, 146.0), Vector2(1, 0), Vector2(-63.5, 144.6)],
		["standalone gatehouse, east window", Vector2(23.0, 39.5), Vector2(1, 0), Vector2(23.0, 41.0)],
		["standalone gatehouse, south window", Vector2(22.3, 38.0), Vector2(0, -1), Vector2(19.8, 38.0)],
	]
	for s in spots:
		var at: Vector2 = s[1]
		var out: Vector2 = s[2]
		var start := at - out
		var q := PhysicsRayQueryParameters3D.create(Vector3(start.x, 1.6, start.y), Vector3(start.x + out.x * 1.5, 1.6, start.y + out.y * 1.5))
		var hit := _space.intersect_ray(q)
		_check(hit.is_empty(), "%s: the ray hits something at %s" % [s[0], hit.get("position", "?")])
		var wall: Vector2 = (s[3] as Vector2) - out  # 1 m in, beside the opening: must hit the wall
		var q2 := PhysicsRayQueryParameters3D.create(Vector3(wall.x, 1.6, wall.y), Vector3(wall.x + out.x * 1.5, 1.6, wall.y + out.y * 1.5))
		_check(not _space.intersect_ray(q2).is_empty(), "%s: the wall beside it is open too" % s[0])

func _fl(y: float) -> int:
	var f := 0
	for i in 3:
		if y >= FLOOR_Y[i] - 0.05:
			f = i
	return f

# Furniture: independent keep-out list (the brief's numbers), checked against every prop collider.
func _test_props(off: Dictionary) -> void:
	var placed := int(off.get("props_placed", 0))
	var dropped: Array = off.get("props_dropped", [])
	print("office props: %d placed, %d dropped %s" % [placed, dropped.size(), dropped])
	_check(placed >= 100, "too few props placed: %d" % placed)
	_check(float(dropped.size()) <= 0.1 * float(placed + dropped.size()), "more than 10 %% of the props dropped: %d of %d" % [dropped.size(), placed + dropped.size()])
	var cols: Array = off.get("prop_colliders", [])
	_check(cols.size() >= 60, "too few prop colliders: %d" % cols.size())
	var everywhere: Array[Rect2] = [
		Rect2(-91.2, 149.5, 5.0, 1.2).grow(0.6), Rect2(-91.2, 150.9, 5.0, 1.2).grow(0.6),
		Rect2(-92.6, 148.0, 8.2, 4.1), Rect2(-95.1, 144.4, 2.5, 4.2)]
	var solid_only: Array[Rect2] = [Rect2(-92.6, 145.8, 25.4, 2.0)]  # the corridor
	var ground: Array[Rect2] = [
		Rect2(-63.5, 148.0, 0.0, 1.2).grow(1.2), Rect2(-66.4, 143.5, 1.2, 0.0).grow(1.2), Rect2(-95.5, 146.0, 0.0, 1.2).grow(1.2),
		Rect2(20.4, 38.0, 1.2, 0.0).grow(1.0)]
	var windows: Array[Rect2] = [Rect2(-66.4, 150.6, 1.8, 1.0), Rect2(-64.9, 145.2, 1.0, 1.6), Rect2(21.6, 38.6, 1.0, 1.8), Rect2(21.9, 38.4, 0.7, 1.0)]
	var doors: Array[Array] = [[], [], []]  # per floor: partition door gaps grown 1 m
	for pt in off["partitions"]:
		var bb: AABB = pt["aabb"]
		for g in pt["gaps"]:
			var r := Rect2(float(g[0]), bb.position.z, float(g[1]) - float(g[0]), bb.size.z) if pt["axis"] == "x" else Rect2(bb.position.x, float(g[0]), bb.size.x, float(g[1]) - float(g[0]))
			doors[int(pt["floor"])].append(r.grow(1.0))
	var safes := 0
	for cb in cols:
		var a: AABB = cb
		var fi := _fl(a.position.y)
		var r := Rect2(a.position.x, a.position.z, a.size.x, a.size.z).grow(-0.005)
		var tag := "prop collider at (%.2f, %.2f) floor %d" % [a.position.x, a.position.z, fi]
		for k in everywhere:
			_check(not k.intersects(r), tag + " blocks the stairs")
		for k in solid_only:
			_check(not k.intersects(r), tag + " stands in the corridor")
		for k in doors[fi]:
			_check(not (k as Rect2).intersects(r), tag + " is within 1 m of a door")
		if fi == 0:
			for k in ground:
				_check(not k.intersects(r), tag + " is within reach of an outer door")
			if a.position.y + a.size.y > 1.0:
				for k in windows:
					_check(not k.intersects(r), tag + " blocks the view out of a gatehouse window")
		if absf(a.size.x - 0.6) < 1e-3 and absf(a.size.y - 0.8) < 1e-3 and fi == 2:
			safes += 1
	_check(safes == 1, "wanted one safe on the top floor, found %d" % safes)
	var gate_tables := 0
	for pr in off["prop_list"]:
		if String(pr["kind"]) == "table" and String(pr["room"]).begins_with("gate"):
			gate_tables += 1
	_check(gate_tables == 2, "wanted a table in each gatehouse, found %d" % gate_tables)

# The barriers do not poke into the fence, its gate posts or anything else.
func _test_barriers(off: Dictionary) -> void:
	_check((off["barriers"] as Array).size() == 2, "wanted 2 barriers")
	for b in off["barriers"]:
		for key in ["post", "arm"]:
			var bb: AABB = b[key]
			for zn in _builder.zones:
				for bx in (_builder.zones[zn] as Depot6Zone).boxes:
					var c: Vector3 = bx[0]
					var s: Vector3 = bx[1]
					var o := AABB(c - s * 0.5, s)
					if _same(o, b["post"]) or _same(o, b["arm"]):
						continue  # the barrier's own colliders (the arm sits 2.5 cm into the post on purpose)
					_check(not bb.grow(-0.001).intersects(o), "barrier %s %s overlaps a collider in zone %s at (%.2f, %.2f, %.2f)" % [b["id"], key, zn, c.x, c.y, c.z])

func _same(a: AABB, b: AABB) -> bool:
	return a.position.distance_to(b.position) < 1e-3 and a.size.distance_to(b.size) < 1e-3

func _walk_floor(fi: int, off: Dictionary) -> void:
	var y: float = FLOOR_Y[fi] + 0.05
	var fy: float = FLOOR_Y[fi]
	var tag := "floor %d" % fi
	await _reach(tag + ": landing to corridor", Vector3(-85.4, y, 149.0), Vector3(-85.4, y, 146.8), fy)
	await _reach(tag + ": along the corridor", Vector3(-91.5, y, 146.8), Vector3(-68.0, y, 146.8), fy, 10.0)
	for dx in [-89.0, -82.5, -76.0, -70.0]:
		await _reach(tag + ": south room door %.1f" % dx, Vector3(dx, y, 146.8), Vector3(dx, y, 143.0), fy)
	for dx in [-81.0, -75.0, -69.5]:
		await _reach(tag + ": north room door %.1f" % dx, Vector3(dx, y, 146.8), Vector3(dx, y, 150.0), fy)
	if fi == 0:  # a wall between two doors holds: walking south from x -80.5 stops at the corridor wall (z 145.8)
		var p: Vector3 = await _walk(Vector3(-80.5, y, 146.8), Vector3(-80.5, y, 143.0), 3.0)
		_check(p.z > 145.8, "the corridor south wall between two doors does not stop the player (z %.2f)" % p.z)

# Ground floor: from the west door through the vestibule and the corridor, and through the gatehouse partition door.
func _walk_ground_through() -> void:
	await _reach("west door to the gatehouse", Vector3(-96.2, 0.05, 146.6), Vector3(-65.3, 0.05, 147.0), 0.0, 14.0)

func _finish() -> void:
	if _fails.is_empty():
		print("DEPOT6 OFFICE OK")
		quit(0)
	else:
		for f in _fails:
			print("DEPOT6 OFFICE FAIL: %s" % f)
		quit(1)

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _started_ms > TIMEOUT_MS:
		print("DEPOT6 OFFICE FAIL: timed out")
		quit(1)
	return false
