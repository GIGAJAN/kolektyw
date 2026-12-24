# Depot 6 foundry: the see-through windows (depot6_foundry_glass.gd) are real holes in the wall MESH, the wall COLLIDER stays whole.
#   godot --headless --path godot -s res://test/depot6_foundry_glass_test.gd
# Prints "DEPOT6_FOUNDRY_GLASS OK" (exit 0) or "DEPOT6_FOUNDRY_GLASS FAIL: <reason>" (exit 1).
extends SceneTree

const THICK := 0.4
var _solid: Array[TriangleMesh] = []
var _glass: Array[TriangleMesh] = []

func _initialize() -> void:
	_run()

func _face(r: Dictionary, a: float, y: float, o: float) -> Vector3:
	var u: float = float(r["c"]) + float(r["out"]) * o
	return Vector3(u, y, a) if r["axis"] == "z" else Vector3(a, y, u)

# Triangles near the window, the see-through ones apart from the rest.
func _collect(map: Node3D, near: AABB) -> void:
	_solid = []
	_glass = []
	for m: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		# the walkway inside runs right along the wall: you see it through the glass, it is not the wall
		if m.mesh == null or String(m.name).begins_with("Gallery") or not (m.global_transform * m.get_aabb()).intersects(near):
			continue
		for k in m.mesh.get_surface_count():
			var arr := m.mesh.surface_get_arrays(k)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if arr[Mesh.ARRAY_INDEX] != null:
				var flat := PackedVector3Array()
				for i: int in arr[Mesh.ARRAY_INDEX]:
					flat.append(v[i])
				v = flat
			var tm := TriangleMesh.new()
			if v.is_empty() or not tm.create_from_faces(m.global_transform * v):
				continue
			var mat := m.get_active_material(k) as BaseMaterial3D
			(_glass if mat != null and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else _solid).append(tm)

# Does the straight line through the wall at (a, y) meet one of these, from 0.15 m outside to just past the inner face?
func _meets(soup: Array[TriangleMesh], r: Dictionary, a: float, y: float) -> bool:
	return soup.any(func(tm: TriangleMesh) -> bool: return not tm.intersect_segment(_face(r, a, y, 0.15), _face(r, a, y, -THICK - 0.03)).is_empty())

# The first thing of the hall (props, walkways, their posts) with a triangle in this box, "" when it is free.
func _in_the_way(map: Node3D, interior: Node3D, box: AABB) -> String:
	for m: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not (interior.is_ancestor_of(m) or String(m.name).begins_with("Gallery")) or String(map.get_path_to(m)).contains("MoonPatches"):
			continue
		if not (m.global_transform * m.get_aabb()).intersects(box):
			continue
		var v := m.mesh.get_faces()
		for i in range(0, v.size(), 3):
			if box.intersects(AABB(m.global_transform * v[i], Vector3.ZERO).expand(m.global_transform * v[i + 1]).expand(m.global_transform * v[i + 2])):
				return String(m.name)
	return ""

# The weigher's hut (yard.json hutWindow): see-through in both panes, wall under and beside it, the collider shut.
func _hut(b: Node3D, space: PhysicsDirectSpaceState3D, fails: Array[String]) -> void:
	var w: Dictionary = preload("res://scripts/game_data.gd").load_data("depot6/yard")["hutWindow"]
	var r := {"axis": "x", "c": float(w["z"]), "out": -1.0}
	var x0 := float(w["x0"])
	var x1 := float(w["x1"])
	var y0 := float(w["y0"])
	var y1 := float(w["y1"])
	_collect(b, AABB(Vector3(x0 - 1.0, y0 - 1.0, r["c"] - 0.2), Vector3(x1 - x0 + 2.0, y1 - y0 + 2.0, 0.7)))
	var open := 0
	for j in 5:
		for i in 10:
			var a := lerpf(x0, x1, (i + 0.52) / 10.0)
			var y := lerpf(y0, y1, (j + 0.53) / 5.0)
			if _meets(_solid, r, a, y):
				fails.append("hut: something opaque at %.2f, %.2f" % [a, y])
			open += 0 if _meets(_glass, r, a, y) else 1
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(_face(r, a, y, 0.3), _face(r, a, y, -0.3))).is_empty():
				fails.append("hut: the wall collider has a hole")
	if open > 4:  # of 50: the one broken corner
		fails.append("hut: %d of 50 points without glass" % open)
	for q: Array in [[x0 - 0.3, y0 + 0.3], [x1 + 0.3, y0 + 0.3], [(x0 + x1) * 0.5 + 0.2, y0 - 0.2], [(x0 + x1) * 0.5 + 0.2, y1 + 0.2]]:
		if not _meets(_solid, r, q[0], q[1]):
			fails.append("hut: no wall at %.2f, %.2f" % q)
	print("hut: see-through, %d of 50 points in the broken corner" % open)

func _run() -> void:
	var fails: Array[String] = []
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	await physics_frame
	var cfg: Dictionary = preload("res://scripts/game_data.gd").load_data("depot6/shells")
	var recs := Depot6FoundryGlass.records
	if recs.is_empty() or recs.size() != (cfg["foundry"]["seeThrough"] as Array).size():
		fails.append("%d windows built, %d asked for" % [recs.size(), (cfg["foundry"]["seeThrough"] as Array).size()])
	var space := b.get_world_3d().direct_space_state
	var cell: Dictionary = b.get("cells").get_cell("odlewnia")
	var patterns := {}
	var sashes := 0
	for r: Dictionary in recs:
		var name := "%s %.1f" % [r["side"], (float(r["a0"]) + float(r["a1"])) * 0.5]
		var a0: float = r["a0"]
		var a1: float = r["a1"]
		var y0: float = r["y0"]
		var yt: float = r["yt"]
		var rise: float = r["rise"]
		var lo := _face(r, a0 - 1.0, y0 - 1.0, 0.2)
		_collect(b, AABB(lo, Vector3.ZERO).expand(_face(r, a1 + 1.0, yt + 1.5, -0.6)))
		var pw := (a1 - a0) / int(r["nc"])
		var ph := (yt - y0) / int(r["nr"])
		var clear := 0
		var empty := 0
		for j: int in r["nr"]:
			for i: int in r["nc"]:
				var c := Vector2i(i, j)
				var a := a0 + (i + 0.5) * pw
				var y := y0 + (j + 0.52) * ph  # off the diagonal two triangles share
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(_face(r, a, y, 0.3), _face(r, a, y, -0.3))).is_empty():
					fails.append("%s: the wall collider has a hole at pane %s" % [name, c])
				if (r["painted"] as Array).has(c):
					continue
				if (r["sash"] as Rect2i).has_point(c):  # its bars hang askew into the hall: only the wall itself must be gone
					continue
				if _meets(_solid, r, a, y):
					fails.append("%s: something opaque in pane %s" % [name, c])
				else:
					clear += 1
				if not _meets(_glass, r, a, y):
					empty += 1
					if not (r["broken"] as Array).has(c):
						fails.append("%s: no glass in pane %s" % [name, c])
		if not _meets(_solid, r, a0 - 0.3, y0 + 1.0) or not _meets(_solid, r, a1 + 0.3, y0 + 1.0):
			fails.append(name + ": no wall beside the window, the test is blind")
		if rise > 0.0:
			for q: Array in [[a0 + 0.15, yt + rise * 0.8], [a1 - 0.15, yt + rise * 0.8]]:
				if not _meets(_solid, r, q[0], q[1]):
					fails.append("%s: you see through the corner over the arch at %.2f, %.2f" % [name, q[0], q[1]])
			var beside := (a0 + a1) * 0.5 + pw * 0.25  # between the bars, with six columns and with three
			if _meets(_solid, r, beside, yt + rise * 0.4) or not _meets(_glass, r, beside, yt + rise * 0.4):
				fails.append(name + ": the glass does not reach up into the arch")
		if (r["broken"] as Array).size() > 5 or (r["painted"] as Array).size() > 2:  # a person asked for few
			fails.append("%s: %d panes broken, %d painted" % [name, (r["broken"] as Array).size(), (r["painted"] as Array).size()])
		var pattern := str([r["nc"], r["nr"], r["broken"]])
		if patterns.has(pattern):
			fails.append(name + ": the same broken panes as in another window")
		patterns[pattern] = true
		var ajar: Rect2i = r["sash"]
		if ajar.has_area():
			sashes += 1
			# the room the open sash swings through, inside the wall's inner face
			var swing := AABB(_face(r, a0 + ajar.position.x * pw, y0 + ajar.position.y * ph, -THICK), Vector3.ZERO).expand(_face(r, a0 + ajar.end.x * pw, y0 + ajar.end.y * ph, -THICK - 0.35))
			var hit := _in_the_way(b, cell["interior"], swing)
			if hit != "":
				fails.append("%s: the open sash runs into %s" % [name, hit])
		var eye := _face(r, (a0 + a1) * 0.5, 0.0, 4.0)
		b.get("cells").update(eye.x, eye.z)
		if not (cell["interior"] as Node3D).visible:
			fails.append(name + ": the hall is not drawn for someone looking in")
		print("%s: %d x %d panes, %d see-through, %d broken (%d quite empty), %d painted, sash %s" % [name, r["nc"], r["nr"], clear, (r["broken"] as Array).size(), empty, (r["painted"] as Array).size(), r["sash"]])
	_hut(b, space, fails)
	if sashes < 2:
		fails.append("only %d windows stand ajar" % sashes)
	if fails.is_empty():
		print("DEPOT6_FOUNDRY_GLASS OK")
		quit(0)
	else:
		print("DEPOT6_FOUNDRY_GLASS FAIL: ", "; ".join(fails.slice(0, 6)))
		quit(1)
