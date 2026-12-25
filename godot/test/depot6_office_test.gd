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
# #618 layout checks (on all 3 floors): no partition overlaps another partition or the shell; none ends inside a window and no window
# crosses a floor slab; every room has a door and every door leads from one room into another; a grid walk from the stairs (agent
# radius 0.25 m, doors, furniture and stair rails count) reaches every room, the vestibule and the gatehouse, and the upper floors have
# no hole to the vestibule void; every lamperia face lies on a real wall (partition or shell) and every shell wall has paint.
# Prints "DEPOT6 OFFICE OK" (exit 0) or "DEPOT6 OFFICE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const TIMEOUT_MS := 300000
const FLOOR_Y := [0.0, 3.3, 6.6]

var _fails: Array[String] = []
var _builder: Node3D
var _player: CharacterBody3D
var _space: PhysicsDirectSpaceState3D
var _started_ms := 0

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	Depot6Doors.start_open = true  # this test walks through the doorways; the doors themselves: doors_test.gd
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
	var bulbs := root.find_children("*", "SpotLight3D", true, false).filter(func(l: Node) -> bool: return l.has_meta("office"))  # the porter and the dispatcher have a light on
	_check(bulbs.size() == 2, "office lights: %d, wanted 2" % bulbs.size())
	for id: String in ["N1", "N2"]:
		var rc: Array = (off["rooms"] as Array).filter(func(r: Dictionary) -> bool: return r["id"] == id)[0]["rect"]
		_check(bulbs.any(func(l: SpotLight3D) -> bool: return l.shadow_enabled and l.global_position.y < 3.0 and l.global_position.x > rc[0] and l.global_position.x < rc[1] and l.global_position.z > rc[2] and l.global_position.z < rc[3]), "no light in room %s" % id)
	_check(int(off.get("floor_quads", 0)) == 3 * (off["rooms"] as Array).size(), "floor quads %s, wanted 3 x %d rooms" % [off.get("floor_quads"), (off["rooms"] as Array).size()])
	_test_partitions(off)
	_test_layout(off)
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
			_check(float(g[1]) - float(g[0]) >= 0.9 - 1e-6, "partition %s: a door is narrower than 0.9 m" % p["id"])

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

# --- #618 layout: wall rectangles ---------------------------------------------------------------------------------

# Every outer wall segment of the office buildings as {aabb, rec}, from the facade records (the real shell, T = shells.json wallT).
func _shell_bands() -> Array:
	var t := float(GameData.load_data("depot6/shells")["wallT"])
	var out := []
	for r in Depot6Facade.records:
		if not ["biuro", "portiernia"].has(String(r["id"])):
			continue
		var c := float(r["c"])
		var inward: bool = (r["side"] == "W" or r["side"] == "S")
		var c0 := c if inward else c - t
		var size_c := t
		var bb: AABB
		if r["axis"] == "x":
			bb = AABB(Vector3(float(r["a0"]), 0.0, c0), Vector3(float(r["a1"]) - float(r["a0"]), float(r["h"]), size_c))
		else:
			bb = AABB(Vector3(c0, 0.0, float(r["a0"])), Vector3(size_c, float(r["h"]), float(r["a1"]) - float(r["a0"])))
		var base := float(r.get("base", 0.0))  # the end walls above the lobby and the gatehouse start at 3.3 m
		bb.position.y = base
		bb.size.y -= base
		out.append({"aabb": bb, "rec": r})
	return out

func _floors_data(off: Dictionary) -> Array:
	return GameData.load_data("depot6/office")["floors"]

func _in(rc: Array, x: float, z: float) -> bool:
	return x >= float(rc[0]) and x <= float(rc[1]) and z >= float(rc[2]) and z <= float(rc[3])

# The places a person can stand on floor fi: every room + the stairwell + (ground floor) the vestibule and the gatehouse.
func _areas(off: Dictionary, fi: int) -> Dictionary:
	var a := {"stairwell": [-92.6, -84.6, 148.0, 152.1]}
	for r in off["rooms"]:
		a[String(r["id"])] = r["rect"]
	if fi == 0:
		a["vestibule"] = [-95.1, -92.6, 144.0, 149.0]
		a["gatehouse"] = [-66.8, -63.9, 143.9, 151.6]
	return a

func _area_at(areas: Dictionary, x: float, z: float) -> String:
	for k in areas:
		if _in(areas[k], x, z):
			return String(k)
	return ""

func _test_layout(off: Dictionary) -> void:
	var floors: Array = _floors_data(off)
	var shell := _shell_bands()
	var parts: Array = off["partitions"]
	# 1. no partition overlaps another one or the shell (touching faces are fine)
	for i in parts.size():
		var a: AABB = parts[i]["aabb"]
		for j in range(i + 1, parts.size()):
			if int(parts[i]["floor"]) == int(parts[j]["floor"]):
				_check(not a.grow(-0.002).intersects(parts[j]["aabb"]), "partitions %s and %s overlap on floor %d" % [parts[i]["id"], parts[j]["id"], parts[i]["floor"]])
		if parts[i]["id"] == "gate" or parts[i]["id"] == "vest":
			continue  # these two are part of the shell: they run into its corners on purpose
		for sb in shell:
			_check(not a.grow(-0.002).intersects(sb["aabb"]), "partition %s (floor %d) overlaps the shell wall %s" % [parts[i]["id"], parts[i]["floor"], (sb["rec"] as Dictionary)["id"]])
	# 2. windows: inside one floor, and no partition ends in one
	for sb in shell:
		var rec: Dictionary = sb["rec"]
		for w in rec["windows"]:
			var ok := false
			for f in floors:
				if float(w["y0"]) >= float(f["y"]) + 0.3 and float(w["y1"]) <= float(f["y"]) + float(f["h"]) - 0.2:
					ok = true
			_check(ok, "window %s..%s (y %.1f..%.1f) on wall %s %s crosses a floor slab" % [w["a0"], w["a1"], w["y0"], w["y1"], rec["id"], rec["side"]])
			var wb := AABB()
			if rec["axis"] == "x":
				wb = AABB(Vector3(float(w["a0"]), float(w["y0"]), (sb["aabb"] as AABB).position.z), Vector3(float(w["a1"]) - float(w["a0"]), float(w["y1"]) - float(w["y0"]), 0.4)).grow(0.15)
			else:
				wb = AABB(Vector3((sb["aabb"] as AABB).position.x, float(w["y0"]), float(w["a0"])), Vector3(0.4, float(w["y1"]) - float(w["y0"]), float(w["a1"]) - float(w["a0"]))).grow(0.15)
			for p in parts:
				_check(not (p["aabb"] as AABB).intersects(wb), "partition %s (floor %d) runs into a window of wall %s %s at %.2f..%.2f" % [p["id"], p["floor"], rec["id"], rec["side"], w["a0"], w["a1"]])
	# 3. every room has a door; every door has a room (or the stairwell, vestibule, gatehouse) on both sides
	for fi in 3:
		var areas := _areas(off, fi)
		var doors_of := {}
		for p in parts:
			if int(p["floor"]) != fi:
				continue
			var bb: AABB = p["aabb"]
			for g in p["gaps"]:
				var gm := (float(g[0]) + float(g[1])) * 0.5
				var cx := bb.position.x + bb.size.x * 0.5
				var cz := bb.position.z + bb.size.z * 0.5
				var pa := Vector2(gm, cz - 0.7) if p["axis"] == "x" else Vector2(cx - 0.7, gm)
				var pb := Vector2(gm, cz + 0.7) if p["axis"] == "x" else Vector2(cx + 0.7, gm)
				var ra := _area_at(areas, pa.x, pa.y)
				var rb := _area_at(areas, pb.x, pb.y)
				_check(ra != "" and rb != "" and ra != rb, "floor %d: a door of %s at %.2f leads nowhere (%s | %s)" % [fi, p["id"], gm, ra, rb])
				doors_of[ra] = int(doors_of.get(ra, 0)) + 1
				doors_of[rb] = int(doors_of.get(rb, 0)) + 1
		for r in off["rooms"]:
			_check(int(doors_of.get(String(r["id"]), 0)) >= 1, "floor %d: room %s has no door" % [fi, r["id"]])
	# 4. walk the plan on a grid from the stairs
	for fi in 3:
		_flood(off, fi, shell)
	# 5. lamperia faces lie on walls; every wall of the office has paint on its inside
	var solids: Array = []  # {aabb, floor or -1}
	for p in parts:
		solids.append({"aabb": p["aabb"], "floor": int(p["floor"])})
	for sb in shell:
		solids.append({"aabb": sb["aabb"], "floor": -1})
	for sb in off["solids"]:  # the wall between the two flights of stairs
		solids.append({"aabb": sb["aabb"], "floor": -1})
	for f in off["faces"]:
		var fi := roundi((float(f["y"]) - 0.0) / 3.3)
		var plane := float(f["c"])
		for hy: float in [float(f["y"]) + 0.05, (float(f["y"]) + float(f["top"])) * 0.5, float(f["top"]) - 0.05]:  # a wall may be two walls above each other
			var covered: Array = []  # ranges along the face covered by a wall whose surface is this face's plane
			for sd in solids:
				if int(sd["floor"]) != -1 and int(sd["floor"]) != fi:
					continue
				var bb: AABB = sd["aabb"]
				var lo := bb.position.z if f["axis"] == "x" else bb.position.x
				var hi := lo + (bb.size.z if f["axis"] == "x" else bb.size.x)
				var a0 := bb.position.x if f["axis"] == "x" else bb.position.z
				var a1 := a0 + (bb.size.x if f["axis"] == "x" else bb.size.z)
				var surface := hi if float(f["side"]) > 0.0 else lo  # the room is on the + side: the wall's + face
				if absf(surface - plane) < 0.02 and bb.position.y <= hy and bb.end.y >= hy:
					covered.append([a0, a1])
			_check(_covers(covered, float(f["a0"]), float(f["a1"])), "lamperia face %s (floor %d) at %s=%.2f %.2f..%.2f does not lie on a wall" % [f["id"], fi, f["axis"], plane, f["a0"], f["a1"]])
	for sb in shell:  # the inside of every shell wall of the office floors has paint (a face on its inner plane)
		var rec: Dictionary = sb["rec"]
		if String(rec["id"]) != "biuro" or float(rec["h"]) < 6.0 or float(rec["a1"]) - float(rec["a0"]) < 20.0:  # the two long walls only
			continue
		var bb: AABB = sb["aabb"]
		var inner_plane := (bb.position.z + bb.size.z) if (rec["side"] == "S") else (bb.position.z) if rec["side"] == "N" else (bb.position.x + bb.size.x) if rec["side"] == "W" else bb.position.x
		var a0 := float(rec["a0"])
		var a1 := float(rec["a1"])
		var faces_here: Array = []
		for f in off["faces"]:
			if f["zone"] == "biuro" and f["axis"] == rec["axis"] and absf(float(f["c"]) - inner_plane) < 0.02 and absf(float(f["y"])) < 0.01:
				faces_here.append([float(f["a0"]), float(f["a1"])])
		if rec["side"] in ["S", "N"]:  # the long walls: painted over their whole inside length, floor 0
			_check(_covers(faces_here, -92.6, -67.4), "the inside of the %s wall has gaps in its lamperia: %s" % [rec["side"], faces_here])

func _covers(ranges: Array, a0: float, a1: float) -> bool:
	var r := ranges.duplicate()
	r.sort_custom(func(p, q): return p[0] < q[0])
	var at := a0
	for e in r:
		if float(e[0]) <= at + 0.02:
			at = maxf(at, float(e[1]))
	return at >= a1 - 0.02

# Grid walk: free cells = not within 0.25 m of a wall piece (partitions without their door gaps, shell with its doors), a stair
# rail/solid or a prop collider that reaches above the knee. Seeded on the stairwell landing.
func _flood(off: Dictionary, fi: int, shell: Array) -> void:
	var fy: float = FLOOR_Y[fi]
	var gx0 := -97.0
	var gz0 := 139.0
	var cell := 0.1
	var nx := 360
	var nz := 160
	var blocked := PackedByteArray()
	blocked.resize(nx * nz)
	var rad := 0.25
	var boxes: Array = []  # Rect2 in plan
	var knee := fy + 0.3
	var head := fy + 1.7
	for p in off["partitions"]:
		if int(p["floor"]) != fi:
			continue
		var bb: AABB = p["aabb"]
		var ax_x: bool = p["axis"] == "x"
		var a0 := bb.position.x if ax_x else bb.position.z
		var a1 := a0 + (bb.size.x if ax_x else bb.size.z)
		var from := a0
		for g in p["gaps"]:
			boxes.append(_plan_rect(bb, ax_x, from, float(g[0])))
			from = float(g[1])
		boxes.append(_plan_rect(bb, ax_x, from, a1))
	for sb in shell:
		var bb: AABB = sb["aabb"]
		var rec: Dictionary = sb["rec"]
		if bb.position.y > head or bb.end.y < knee:
			continue  # not on this floor
		var ax_x: bool = rec["axis"] == "x"
		var a0 := bb.position.x if ax_x else bb.position.z
		var a1 := a0 + (bb.size.x if ax_x else bb.size.z)
		var from := a0
		var ops: Array = (rec["openings"] as Array).duplicate()
		ops.sort_custom(func(p, q): return p["a"] < q["a"])
		for o in ops:
			if fi == 0 and float(o["top"]) > 2.0:
				boxes.append(_plan_rect(bb, ax_x, from, float(o["a"])))
				from = float(o["b"])
		boxes.append(_plan_rect(bb, ax_x, from, a1))
	for s in off["solids"]:
		var sbb: AABB = s["aabb"]
		if sbb.position.y + sbb.size.y > knee and sbb.position.y < head:
			boxes.append(Rect2(sbb.position.x, sbb.position.z, sbb.size.x, sbb.size.z))
	for cb in off["prop_colliders"]:
		var pbb: AABB = cb
		if pbb.position.y < head and pbb.position.y + pbb.size.y > knee and pbb.position.y >= fy - 0.01 and pbb.position.y < fy + 1.0:
			boxes.append(Rect2(pbb.position.x, pbb.position.z, pbb.size.x, pbb.size.z))
	for r in boxes:
		var g := (r as Rect2).grow(rad)
		for ix in range(maxi(0, floori((g.position.x - gx0) / cell)), mini(nx, ceili((g.end.x - gx0) / cell))):
			for iz in range(maxi(0, floori((g.position.y - gz0) / cell)), mini(nz, ceili((g.end.y - gz0) / cell))):
				blocked[iz * nx + ix] = 1
	var seen := PackedByteArray()
	seen.resize(nx * nz)
	var seed := Vector2i(roundi((-85.4 - gx0) / cell), roundi((149.0 - gz0) / cell))
	_check(blocked[seed.y * nx + seed.x] == 0, "floor %d: the stairwell landing is blocked" % fi)
	var queue: Array[Vector2i] = [seed]
	seen[seed.y * nx + seed.x] = 1
	var qi := 0
	while qi < queue.size():
		var c := queue[qi]
		qi += 1
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + dv
			if n.x < 0 or n.y < 0 or n.x >= nx or n.y >= nz:
				continue
			var k := n.y * nx + n.x
			if blocked[k] == 0 and seen[k] == 0:
				seen[k] = 1
				queue.append(n)
	var reached := func(x: float, z: float) -> bool: return seen[roundi((z - gz0) / cell) * nx + roundi((x - gx0) / cell)] == 1
	var areas := _areas(off, fi)
	for k in areas:
		if k == "stairwell":
			continue
		var rc: Array = areas[k]
		var any := false
		for ix in range(ceili((float(rc[0]) + 0.3 - gx0) / cell), floori((float(rc[1]) - 0.3 - gx0) / cell)):
			for iz in range(ceili((float(rc[2]) + 0.3 - gz0) / cell), floori((float(rc[3]) - 0.3 - gz0) / cell)):
				if seen[iz * nx + ix] == 1:
					any = true
		_check(any, "floor %d: nobody can walk from the stairs into %s" % [fi, k])
	for p in off["partitions"]:  # the middle of every door gap is reached
		if int(p["floor"]) != fi:
			continue
		var bb: AABB = p["aabb"]
		for g in p["gaps"]:
			var gm := (float(g[0]) + float(g[1])) * 0.5
			var x: float = gm if p["axis"] == "x" else bb.position.x + bb.size.x * 0.5
			var z: float = bb.position.z + bb.size.z * 0.5 if p["axis"] == "x" else gm
			_check(reached.call(x, z), "floor %d: the door of %s at %.2f cannot be reached" % [fi, p["id"], gm])
	if fi > 0:  # the vestibule void must not be reachable on the upper floors
		_check(not reached.call(-94.0, 146.5), "floor %d: the corridor is open to the vestibule void" % fi)
		_check(not reached.call(-94.0, 148.5), "floor %d: the stairwell is open to the vestibule void" % fi)

func _plan_rect(bb: AABB, ax_x: bool, a: float, b: float) -> Rect2:
	if ax_x:
		return Rect2(a, bb.position.z, maxf(0.0, b - a), bb.size.z)
	return Rect2(bb.position.x, a, bb.size.x, maxf(0.0, b - a))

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
	for p in off["partitions"]:  # through every door of the corridor walls, 1.4 m into the room behind it (the grid walk below goes deeper)
		if int(p["floor"]) != fi or not (p["id"] in ["corrS", "corrN"]):
			continue
		var south: bool = p["id"] == "corrS"
		for g in p["gaps"]:
			var dx := (float(g[0]) + float(g[1])) * 0.5
			if not south and dx < -84.0 and dx > -87.0:
				continue  # the stairwell door: walked above
			await _reach("%s: %s door %.1f" % [tag, p["id"], dx], Vector3(dx, y, 146.8), Vector3(dx, y, 144.4 if south else 149.2), fy)
	if fi == 0:  # a wall between two doors holds: walking south from x -79.6 stops at the corridor wall (z 145.8)
		var p: Vector3 = await _walk(Vector3(-79.6, y, 146.8), Vector3(-79.6, y, 143.0), 3.0)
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
