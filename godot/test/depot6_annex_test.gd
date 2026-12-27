# Headless test of the workshops' annex (#945, scripts/depot6/depot6_annex.gd): a real player walks from the yard gate through every
# room and out by the new door into the workshops, into the guard's den, and down the cellar stairs and up again; the door at the
# foot is solid and stays shut. The boilers are solid, the way past them is free, no pipe ends in the air or touches a glass-block window.
#   godot --headless --path godot --fixed-fps 60 -s res://test/depot6_annex_test.gd
# Prints "DEPOT6 ANNEX OK" (exit 0) or "DEPOT6 ANNEX FAIL: <reason>" (exit 1).
extends SceneTree

const ROUTES := {
	"gate to the new workshop door": [Vector3(-77, 0, 102), Vector3(-77, 0, 98), Vector3(-74, 0, 97.7), Vector3(-72, 0, 97.7), Vector3(-70.5, 0, 96.5), Vector3(-61, 0, 96.5), Vector3(-54, 0, 96.5), Vector3(-46, 0, 96.6), Vector3(-46, 0, 94.3)],
	"past the boilers, close to them": [Vector3(-72.5, 0, 97.7), Vector3(-72.4, 0, 98.0), Vector3(-70.6, 0, 98.0), Vector3(-65, 0, 98.0)],
	"past the pump": [Vector3(-61, 0, 96.5), Vector3(-60, 0, 98.6), Vector3(-56, 0, 98.6), Vector3(-55.7, 0, 96.5)],
	"new door back to the store and out": [Vector3(-46, 0, 94.3), Vector3(-46, 0, 96.6), Vector3(-54, 0, 96.5), Vector3(-63, 0, 96.5)],
	"to the bunk, the table and round the stool": [Vector3(-79, 0, 97.7), Vector3(-83.2, 0, 97.4), Vector3(-83.0, 0, 96.5), Vector3(-83.0, 0, 97.2), Vector3(-85.6, 0, 97.2), Vector3(-85.6, 0, 96.0), Vector3(-86.3, 0, 97.9)],
	"to the switchboard and the workbench": [Vector3(-64.1, 0, 97.4), Vector3(-64.1, 0, 96.2), Vector3(-62.6, 0, 96.5), Vector3(-60.5, 0, 96.5), Vector3(-58.7, 0, 96.3)],
	"to the gas cage, the cylinders and the shelf": [Vector3(-54, 0, 96.5), Vector3(-54.4, 0, 98.2), Vector3(-51.0, 0, 98.8), Vector3(-51.0, 0, 96.5), Vector3(-48.2, 0, 96.4), Vector3(-45.2, 0, 96.5), Vector3(-43.7, 0, 96.5)],
	"past the bench and the fire board": [Vector3(-74.0, 0, 97.7), Vector3(-74.2, 0, 96.2), Vector3(-74.2, 0, 98.6), Vector3(-79.0, 0, 99.0), Vector3(-79.0, 0, 97.7)],
	"guard's den": [Vector3(-77, 0, 98), Vector3(-79, 0, 97.7), Vector3(-84, 0, 97.7), Vector3(-85.3, 0, 98.8), Vector3(-87.1, 0, 98.8)],
	"cellar stairs down and up": [Vector3(-46, 0, 96.8), Vector3(-43.7, 0, 97.6), Vector3(-43.7, 0, 99.1), Vector3(-49.0, -2.5, 99.1), Vector3(-43.7, 0, 99.1)],
}

var _fails: Array[String] = []

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	Depot6Doors.start_open = true
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	var map := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(map)
	for i in 5:
		await physics_frame
	var b: Node = map if map.get("annex") != null else map.find_child("Builder", true, false)
	var annex: Dictionary = b.get("annex")
	_check((annex["rooms"] as Array).size() == 6 and (annex["gaps"] as Array).size() == 5, "expected 6 rooms and 5 door gaps")
	var end := -88.0
	for room in (load("res://scripts/game_data.gd").load_data("depot6/buildings")["ANNEX"]["rooms"] as Array):
		_check(is_equal_approx(float(room["x"][0]), end), "unused space before room %s" % room["id"])
		end = float(room["x"][1])
	_check(is_equal_approx(end, -42.0), "unused space at the east end")
	var glass := _glass(map)
	print("glass blocks: ", glass)
	for r: Rect2 in annex["gaps"]:  # a partition never stands on the glass blocks of the outer wall
		for w in glass:
			_check(r.end.x < w.position.x or r.position.x > w.end.x, "partition at x %.1f stands on the window %s" % [r.get_center().x, w])
	var body := CharacterBody3D.new()  # the player's size, step and slope, without his input
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.9
	body.add_child(shape)
	body.floor_snap_length = 0.4
	map.add_child(body)
	for id: String in ROUTES:
		await _walk(body, id, ROUTES[id])
	var door: SwingDoor = map.find_child("CellarDoor", true, false)
	door.interactable.used.emit()
	for i in 30:
		await physics_frame
	_check(not door.is_open(), "the cellar door opened")
	_check(door.interactable.prompt_text == "Zamknięte", "the cellar door says '%s'" % door.interactable.prompt_text)
	var space := map.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-48.8, -1.5, 99.1), Vector3(-49.8, -1.5, 99.1)))
	_check(not hit.is_empty() and hit["collider"] == door.body, "the cellar door is not solid")
	_heat(map, annex)
	_furniture(map, annex)
	print("DEPOT6 ANNEX OK" if _fails.is_empty() else "DEPOT6 ANNEX FAIL: " + "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)

# The glass-block windows of the annex's outer wall, as the wall mesh was cut: x across, y up.
func _glass(map: Node3D) -> Array[Rect2]:
	var out := _windows(map, "N")
	_check(out.size() >= 5, "only %d windows found in the outer wall" % out.size())
	return out

func _windows(map: Node3D, side: String) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for s: Dictionary in map.get("_segs"):
		if s["r"]["id"] == "przybudowka" and s.get("side", "") == side:
			for w: Dictionary in s.get("wins", []):
				out.append(Rect2(w["a0"], w["y0"], w["a1"] - w["a0"], w["y1"] - w["y0"]))
	return out

# The boilers and the pipes (depot6_annex_props.gd): solid, clear of the way through and of every window; every pipe leads somewhere.
func _heat(map: Node3D, annex: Dictionary) -> void:
	var d: Dictionary = load("res://scripts/game_data.gd").load_data("depot6/buildings")["ANNEX"]["heat"]
	var info: Dictionary = annex["heat"]
	_check((info["boilers"] as Array).size() == 3 and (d["boilers"] as Array).size() == 3 and (info["runs"] as Array).size() == 6 and (d["runs"] as Array).size() == 6, "boilers or pipe runs missing")
	var space := map.get_world_3d().direct_space_state
	var wall_z := float(d["wallZ"])
	var tris := {}  # piece -> its corners on the map, three by three
	for b in d["boilers"]:
		tris[b["piece"]] = _corners(String(b["piece"]), float(b["x"]), d)
	for r in d["runs"]:
		tris[r["piece"]] = _corners(String(r["piece"]), float(r["x"][1]), d)
	# --- nothing on the glass: the outer wall and both end walls
	var walls := [[2, wall_z, _glass(map)]]  # axis across the wall, its inner face, its windows
	walls.append([0, float(d["runs"][0]["x"][0]), _windows(map, "W")])
	walls.append([0, float(d["runs"][5]["x"][1]), _windows(map, "E")])
	_check((walls[1][2] as Array).size() == 1 and (walls[2][2] as Array).size() == 1, "no windows found in the end walls")
	for id: String in tris:
		var hit := _on_glass(tris[id], walls)
		_check(hit == Vector3.INF, "%s hangs on a glass-block window at %s" % [id, hit])
	var across := PackedVector3Array([Vector3(-68.6, 5.0, 99.6), Vector3(-68.5, 2.5, 99.6), Vector3(-68.6, 2.5, 99.6)])
	_check(_on_glass(across, walls) != Vector3.INF, "the window check does not see a pipe that crosses a window")
	# --- solid, and not in the way
	for b in d["boilers"]:
		var x := float(b["x"])
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 1.2, 97.0), Vector3(x, 1.2, 99.0)))
		_check(not hit.is_empty() and absf(hit["position"].z - float(d["solid"][4])) < 0.02, "%s is not solid" % b["piece"])
	for q: Array in d["solids"]:
		var at := Vector3((float(q[0]) + float(q[1])) / 2.0, float(q[3]) - 0.2, 97.6)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3(0, 0, 2.1)))
		_check(not hit.is_empty() and absf(hit["position"].z - float(q[4])) < 0.02, "the thing at x %.1f is not solid" % at.x)
	for id: String in tris:
		for p: Vector3 in tris[id]:
			if p.z < 98.3 or p.z > wall_z + 0.05 or p.y < -0.02 or p.y > 6.12:
				_check(false, "%s sticks out at %s" % [id, p])
				break
	# --- the rooms' pipes meet inside the partitions
	var into := float(d["intoWall"])
	for i in range(1, 6):
		var x := (float(d["runs"][i - 1]["x"][1]) + float(d["runs"][i]["x"][0])) / 2.0
		for side: int in [i - 1, i]:
			for key: String in d["pipeY"]:
				var y := float(d["pipeY"][key])
				var ok := false
				for p: Vector3 in tris[d["runs"][side]["piece"]]:
					ok = ok or (absf(p.x - x) < 0.02 and Vector2(p.y - y, p.z - float(d["pipeZ"])).length() < 0.1)
				_check(ok, "the %s pipe of %s does not reach the partition at x %.1f" % [key, d["runs"][side]["piece"], x])
	_check(is_equal_approx(into, 0.1), "the pipes go %.2f into the walls, half a partition is 0.1" % into)
	# --- every open end is inside something
	var ends := 0
	var parts := _parts(tris)
	for i in parts.size():
		for c: Vector3 in parts[i]["ends"]:
			ends += 1
			_check(_held(c, i, parts, d), "a pipe of %s ends in the air at %s" % [parts[i]["id"], c])
	print("heat: %d parts, %d open ends" % [parts.size(), ends])
	_check(ends > 100, "only %d pipe ends found" % ends)
	_check(not _held(Vector3(-77, 3, 99), -1, parts, d), "the pipe-end check does not see the air")

# The furniture and the gas pipe: nothing on the glass, everything big is solid, every pipe and cable ends in a wall, a floor, a
# ceiling or a thing, every leaf in the partitions still swings both ways, no piece crosses into the next room.
func _furniture(map: Node3D, annex: Dictionary) -> void:
	var a: Dictionary = load("res://scripts/game_data.gd").load_data("depot6/buildings")["ANNEX"]
	var items: Array = (a["furniture"]["items"] as Array) + (a["gas"]["items"] as Array)
	_check((annex["furniture"] as Array).size() == items.size() and items.size() == 17, "%d of %d pieces of furniture stand" % [(annex["furniture"] as Array).size(), items.size()])
	var walls := [[2, float(a["heat"]["wallZ"]), _glass(map)], [0, -87.6, _windows(map, "W")], [0, -42.4, _windows(map, "E")]]
	var space := map.get_world_3d().direct_space_state
	var tris := {}
	var count := 0
	for it: Dictionary in items:
		var id := String(it["piece"])
		var zone := Depot6Zone.new("probe", {}, 0.0)
		Depot6AnnexProps.stand(zone, it, float(a["heat"]["floor"]))
		tris[id] = _put(zone)
		count += (tris[id] as PackedVector3Array).size() / 3
		var hit := _on_glass(tris[id], walls)
		_check(hit == Vector3.INF, "%s hangs on a glass-block window at %s" % [id, hit])
		var box := AABB(tris[id][0], Vector3.ZERO)
		for p: Vector3 in tris[id]:
			box = box.expand(p)
		print("%s: %d triangles, %s .. %s" % [id, (tris[id] as PackedVector3Array).size() / 3, box.position, box.end])
		for q: Array in it["solid"]:
			var at := Vector3((float(q[0]) + float(q[1])) / 2.0, float(q[3]) + 0.1, (float(q[4]) + float(q[5])) / 2.0)
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN))
			_check(not down.is_empty() and absf(down["position"].y - float(q[3])) < 0.02, "%s is not solid" % id)
			if (it["solid"] as Array).size() == 1:  # what you see stays inside what you bump into, but for a hand's breadth
				_check(box.position.x > float(q[0]) - 0.15 and box.end.x < float(q[1]) + 0.15 or id in ["gas_room", "gas_roof", "switchboard"], "%s is wider than its collider: %s" % [id, box])
		if id in ["feed", "gas_store", "gas_roof", "gas_forge"]:
			continue  # these go through walls
		for room: Dictionary in annex["rooms"]:
			var r: Rect2 = room["rect"]
			if r.has_point(Vector2(box.get_center().x, box.get_center().z)):
				_check(box.position.x > r.position.x - (0.12 if id != "gas_room" else 0.2) and box.end.x < r.end.x + 0.15, "%s goes through a side wall of %s: %s" % [id, room["id"], box])
	print("furniture and gas: %d triangles" % count)
	_check(count < 9000, "the furniture and the gas pipe have %d triangles" % count)
	var parts := _parts(tris)
	var ends := {}
	var probe := PhysicsPointQueryParameters3D.new()
	for i in parts.size():
		for c: Vector3 in parts[i]["ends"]:
			var id := String(parts[i]["id"])
			ends[id] = int(ends.get(id, 0)) + 1
			_check(_inside(space, probe, c) or _touches(c, i, parts), "a pipe of %s ends in the air at %s" % [id, c])
	print("open ends: ", ends)
	for id: String in ["feed", "switchboard", "gas_room", "gas_store", "gas_roof", "gas_forge"]:
		_check(ends.has(id), "no pipe end found on %s" % id)
	_check(not _inside(space, probe, Vector3(-52.5, 3, 98)), "the pipe-end check does not see the air")
	# --- the pipe is one pipe from room to room
	var g: Dictionary = a["gas"]
	for j: Array in [["gas_room", "gas_store", Vector3(float(g["partition"]), float(g["y"]), 99.685)], ["gas_store", "gas_roof", Vector3(float(g["endX"]), float(g["y"]), float(g["outZ"]))],
			["gas_roof", "gas_forge", Vector3(float(g["outX"]), float(g["y"]), float(g["forgeZ"]) + 0.05)]]:
		for id: String in [j[0], j[1]]:
			var ok := false
			for p: Vector3 in tris[id]:
				ok = ok or p.distance_to(j[2]) < 0.12
			_check(ok, "%s does not reach the joint at %s" % [id, j[2]])
	# --- the leaves
	var leaves := 0
	for r: Rect2 in annex["gaps"]:
		for door in (map.find_child("Doors", true, false) as Depot6Doors).doors:
			if Vector2(door.position.x - r.get_center().x, 0).length() < 0.3 and door.position.z > r.position.y - 0.3 and door.position.z < r.end.y + 0.3:
				leaves += 1
				_check(door.free_sides[1] and door.free_sides[-1], "the door at x %.1f cannot swing both ways" % door.position.x)
	_check(leaves == 5, "%d leaves found in the partitions, not 5" % leaves)

func _inside(space: PhysicsDirectSpaceState3D, probe: PhysicsPointQueryParameters3D, c: Vector3) -> bool:
	probe.position = c
	return not space.intersect_point(probe, 1).is_empty()

func _touches(c: Vector3, own: int, parts: Array[Dictionary]) -> bool:
	for i in parts.size():
		if i != own:
			for box: AABB in parts[i]["boxes"]:
				if box.has_point(c):
					return true
	return false

# The first corner of a triangle nearer than 0.8 m to a wall and over one of its windows (grown by 0.1 m), INF = none.
func _on_glass(pts: PackedVector3Array, walls: Array) -> Vector3:
	for w in walls:
		var axis: int = w[0]
		for r: Rect2 in w[2]:
			var g := r.grow(0.1)
			for i in range(0, pts.size(), 3):
				var box := AABB(pts[i], Vector3.ZERO).expand(pts[i + 1]).expand(pts[i + 2])
				var near := minf(absf(box.position[axis] - float(w[1])), absf(box.end[axis] - float(w[1])))
				var u := 0 if axis == 2 else 2
				if near < 0.8 and box.end[u] > g.position.x and box.position[u] < g.end.x and box.end.y > g.position.y and box.position.y < g.end.y:
					return pts[i]
	return Vector3.INF

# Splits the pieces into their joined-up parts (one tube, one box) and finds the open ends: loops of edges with one face only.
func _parts(tris: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in tris:
		var pts: PackedVector3Array = tris[id]
		var num := {}
		var at: Array[Vector3] = []
		var idx := PackedInt32Array()
		for p in pts:
			var key := Vector3i((p * 5000.0).round())
			if not num.has(key):
				num[key] = at.size()
				at.append(p)
			idx.append(num[key])
		var up := PackedInt32Array(range(at.size()))
		var used := {}
		for i in range(0, idx.size(), 3):
			for k in 3:
				var a := idx[i + k]
				var b := idx[i + (k + 1) % 3]
				_join(up, a, b)
				var e := Vector2i(mini(a, b), maxi(a, b))
				used[e] = int(used.get(e, 0)) + 1
		var rim := PackedInt32Array(range(at.size()))
		for e: Vector2i in used:
			if used[e] == 1:
				_join(rim, e.x, e.y)
		var loops := {}
		for e: Vector2i in used:
			if used[e] == 1:
				for v: int in [e.x, e.y]:
					(loops.get_or_add(_root(rim, v), {}) as Dictionary)[v] = true
		var by := {}
		for i in range(0, idx.size(), 3):
			var part: Dictionary = by.get_or_add(_root(up, idx[i]), {"id": id, "boxes": [], "ends": []})
			(part["boxes"] as Array).append(AABB(pts[i], Vector3.ZERO).expand(pts[i + 1]).expand(pts[i + 2]).grow(0.06))
		for l: int in loops:
			var mid := Vector3.ZERO
			for v: int in loops[l]:
				mid += at[v]
			mid /= (loops[l] as Dictionary).size()
			var size := 0.0
			for v: int in loops[l]:
				size = maxf(size, mid.distance_to(at[v]))
			if size > 0.005 and size < 0.10 and (loops[l] as Dictionary).size() > 4:  # a tube's mouth, not a point, the back of a box or of a boiler
				(by[_root(up, l)]["ends"] as Array).append(mid)
		for k in by:
			out.append(by[k])
	return out

func _root(up: PackedInt32Array, i: int) -> int:
	while up[i] != i:
		i = up[i]
	return i

func _join(up: PackedInt32Array, a: int, b: int) -> void:
	a = _root(up, a)
	b = _root(up, b)
	up[maxi(a, b)] = mini(a, b)

# Is this end of a pipe in a wall, the floor, the ceiling, a boiler, or up against another part?
func _held(c: Vector3, own: int, parts: Array[Dictionary], d: Dictionary) -> bool:
	if c.y < float(d["floor"]) or c.y > float(d["ceiling"]) or c.z > float(d["wallZ"]):
		return true
	for r in d["runs"]:
		if c.x < float(r["x"][0]) and c.x > float(r["x"][0]) - 0.25 or c.x > float(r["x"][1]) and c.x < float(r["x"][1]) + 0.25:
			return true
	for b in d["boilers"]:
		if Vector2(c.x - float(b["x"]), c.z - float(d["boilerZ"])).length() < 0.6 and c.y < 2.2:
			return true
	for i in parts.size():
		if i != own:
			for box: AABB in parts[i]["boxes"]:
				if box.has_point(c):
					return true
	return false

func _corners(piece: String, x: float, d: Dictionary) -> PackedVector3Array:
	var zone := Depot6Zone.new("probe", {}, 0.0)
	Depot6AnnexProps._hang(zone, piece, x, float(d["wallZ"]), float(d["floor"]))
	return _put(zone)

func _put(zone: Depot6Zone) -> PackedVector3Array:
	var out := PackedVector3Array()
	for s in zone.shapes:
		var pos: PackedVector3Array = s["layer"]["pos"]
		var put := Transform3D(Basis(Vector3.UP, s["yaw"]), s["pos"])
		for i: int in s["layer"]["idx"]:
			out.append(put * pos[i])
	return out

func _walk(body: CharacterBody3D, id: String, way: Array) -> void:
	body.global_position = way[0] + Vector3(0, 0.15, 0)
	body.velocity = Vector3.ZERO
	for i in range(1, way.size()):
		var to: Vector3 = way[i]
		var left := 900
		while left > 0 and Vector2(to.x - body.position.x, to.z - body.position.z).length() > 0.12:
			left -= 1
			var dir := Vector2(to.x - body.position.x, to.z - body.position.z).normalized() * 2.5
			body.velocity = Vector3(dir.x, body.velocity.y - 0.3 if not body.is_on_floor() else 0.0, dir.y)
			body.move_and_slide()
			await physics_frame
		if left == 0 or absf(body.position.y - to.y) > 0.3:
			_check(false, "%s: stuck at %s on the way to %s" % [id, body.position, to])
			return
