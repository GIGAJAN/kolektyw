# Depot 6 foundry: real glass in the baked walls (depot6_foundry_glass.gd) and a hole behind it in the wall MESH, the wall COLLIDER stays whole.
#   godot --headless --path godot -s res://test/depot6_foundry_glass_test.gd
# Prints "DEPOT6_FOUNDRY_GLASS OK" (exit 0) or "DEPOT6_FOUNDRY_GLASS FAIL: <reason>" (exit 1).
extends SceneTree

const THICK := 0.4
var _solid: Array[TriangleMesh] = []
var _glass: Array[TriangleMesh] = []
var _faces := PackedVector3Array()  # all opaque triangles near the window, for sight lines: they are one-sided

func _initialize() -> void:
	_run()

func _face(r: Dictionary, a: float, y: float, o: float) -> Vector3:
	var u: float = float(r["c"]) + float(r["out"]) * o
	return Vector3(u, y, a) if r["axis"] == "z" else Vector3(a, y, u)

# Triangles near the window, the see-through ones apart from the rest.
func _collect(map: Node3D, near: AABB) -> void:
	_solid = []
	_glass = []
	_faces = PackedVector3Array()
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
			var clear := mat != null and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
			(_glass if clear else _solid).append(tm)
			if not clear:
				_faces.append_array(m.global_transform * v)

# Does the straight line through the wall at (a, y) meet one of these, from 0.15 m outside to just past the inner face?
func _meets(soup: Array[TriangleMesh], r: Dictionary, a: float, y: float, from := 0.15, to := -THICK - 0.03) -> bool:
	return soup.any(func(tm: TriangleMesh) -> bool: return not tm.intersect_segment(_face(r, a, y, from), _face(r, a, y, to)).is_empty())

# Sight lines from the hall that pass the opening just outside its edge, where strip of wall and baked shape meet: something must turn its face to each.
func _slits(r: Dictionary, edge: Array) -> int:
	var lines := []
	for q: Array in edge:
		for eye: Vector3 in [_face(r, r["at"] - 2.5, 1.7, -4.0), _face(r, r["at"], 5.0, -3.0), _face(r, r["at"] + 2.5, 9.0, -4.0)]:
			var p := _face(r, q[0], q[1], -0.185)
			lines.append([eye, p + (p - eye).normalized() * 0.6, false])
	var tris := PackedVector3Array()
	for i in range(0, _faces.size(), 3):  # only what lies in the wall
		var mid := (_faces[i] + _faces[i + 1] + _faces[i + 2]) / 3.0
		var o := ((mid.x if r["axis"] == "z" else mid.z) - float(r["c"])) * float(r["out"])
		if o > -0.6 and o < 0.3:
			tris.append_array([_faces[i], _faces[i + 1], _faces[i + 2]])
	for i in range(0, tris.size(), 3):
		var n := (tris[i + 2] - tris[i]).cross(tris[i + 1] - tris[i])
		for l: Array in lines:
			if not l[2] and n.dot(l[1] - l[0]) < 0.0 and Geometry3D.segment_intersects_triangle(l[0], l[1], tris[i], tris[i + 1], tris[i + 2]) != null:
				l[2] = true
	return lines.filter(func(l: Array) -> bool: return not l[2]).size()

# Is this point of the window behind a sheet of tin nailed over it?
func _tinned(r: Dictionary, u: float, y: float) -> bool:
	return (r["tin"] as Array).any(func(t: Array) -> bool:
		var q := (Vector2(u, y) - Vector2(t[0], t[1])).rotated(-deg_to_rad(t[4]))
		return q.x > -0.03 and q.x < float(t[2]) + 0.03 and q.y > -0.03 and q.y < float(t[3]) + 0.03)

# The two round windows in the gables: glass or a hole in all nine panes, wall round them, the hall drawn before them.
func _rounds(b: Node3D, cell: Dictionary, fails: Array[String]) -> void:
	if Depot6FoundryGlass.rounds.size() != 2:
		fails.append("%d round windows, not 2" % Depot6FoundryGlass.rounds.size())
	for r: Dictionary in Depot6FoundryGlass.rounds:
		var name := "round %s" % r["side"]
		_collect(b, AABB(_face(r, r["at"] - 3.0, r["y"] - 2.5, 0.2), Vector3.ZERO).expand(_face(r, r["at"] + 3.0, r["y"] + 2.5, -0.6)))
		for i in 3:
			for j in 3:
				var q := Vector2((i - 1) * 0.86 + 0.02, (j - 1) * 0.86 + 0.03)
				var a := float(r["at"]) + float(r["dir"]) * q.x
				if _meets(_solid, r, a, r["y"] + q.y):
					fails.append("%s: something opaque in pane %d %d" % [name, i, j])
				if _meets(_glass, r, a, r["y"] + q.y) == (r["broken"] as Array).has(Vector2i(i, j)):
					fails.append("%s: pane %d %d is not what it should be" % [name, i, j])
		var edge := []
		for k in 36:
			var d := Vector2.from_angle(TAU * k / 36.0) * (float(r["r"]) + 0.015)
			edge.append([float(r["at"]) + d.x, float(r["y"]) + d.y])
			if not _meets(_solid, r, float(r["at"]) + d.x * 1.3, float(r["y"]) + d.y * 1.3, 0.15, -0.1) or not _meets(_solid, r, float(r["at"]) + d.x * 1.3, float(r["y"]) + d.y * 1.3, -0.19):
				fails.append("%s: no wall beside it at %d degrees" % [name, k * 10])
		var open := _slits(r, edge)
		if open > 0 or (r["broken"] as Array).size() > 5:
			fails.append("%s: %d sight lines slip out, %d holes" % [name, open, (r["broken"] as Array).size()])
		var eye := _face(r, r["at"], 0.0, 4.0)
		b.get("cells").update(eye.x, eye.z)
		if not (cell["interior"] as Node3D).visible:
			fails.append(name + ": the hall is not drawn for someone looking in")

# From inside the hall no line upwards reaches the sky but through a pane: eaves, ridge, gables, corners. Faces are one-sided.
func _sky(b: Node3D, fails: Array[String]) -> void:
	var soup := PackedVector3Array()
	var panes := PackedVector3Array()
	var hall := AABB(Vector3(-47, -1, 108), Vector3(26, 22, 33))
	for m: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not (m.global_transform * m.get_aabb()).intersects(hall):
			continue
		for k in m.mesh.get_surface_count():
			var mat := m.get_active_material(k) as BaseMaterial3D
			if mat != null and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var arr := m.mesh.surface_get_arrays(k)
			var v: PackedVector3Array = m.global_transform * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			for i in range(0, ix.size(), 3):
				if hall.intersects(AABB(v[ix[i]], Vector3.ZERO).expand(v[ix[i + 1]]).expand(v[ix[i + 2]]).grow(0.001)):
					soup.append_array([v[ix[i]], v[ix[i + 1]], v[ix[i + 2]]])
	for r: Dictionary in Depot6FoundryGlass.records:  # every window as one plug, its bars and holes with it
		var p := [_face(r, r["a0"], r["y0"], -0.1), _face(r, r["a1"], r["y0"], -0.1), _face(r, r["a1"], r["yt"] + r["rise"], -0.1), _face(r, r["a0"], r["yt"] + r["rise"], -0.1)]
		panes.append_array([p[0], p[1], p[2], p[0], p[2], p[3]])
	for r: Dictionary in Depot6FoundryGlass.rounds:
		for i in 12:
			var p := Vector2.from_angle(TAU * i / 12.0) * float(r["r"])
			var q := Vector2.from_angle(TAU * (i + 1) / 12.0) * float(r["r"])
			panes.append_array([_face(r, r["at"], r["y"], -0.1), _face(r, r["at"] + p.x, r["y"] + p.y, -0.1), _face(r, r["at"] + q.x, r["y"] + q.y, -0.1)])
	var walls := TriangleMesh.new()
	walls.create_from_faces(soup)
	var plugs := TriangleMesh.new()
	plugs.create_from_faces(panes)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1018
	var out := {}
	for eye: Vector3 in [Vector3(-38, 1.7, 124), Vector3(-45, 1.7, 110), Vector3(-31.5, 1.7, 110.5), Vector3(-31, 1.7, 139), Vector3(-44.6, 8.7, 125), Vector3(-41, 9.0, 137)]:
		for k in 5000:
			var d := Vector3.ZERO
			if k < 3000:  # at the eaves, the feet of the gables, the corners
				var t := rng.randf()
				var aim: Vector3 = [Vector3(-45.6, 14, lerpf(109, 140, t)), Vector3(-30.2, 14, lerpf(109, 140, t)), Vector3(lerpf(-46, -30, t), lerpf(14, 18.5, 1.0 - absf(t * 2.0 - 1.0)), 109.4), Vector3(lerpf(-46, -30, t), lerpf(14, 18.5, 1.0 - absf(t * 2.0 - 1.0)), 139.6)][k % 4]
				d = (aim + Vector3(rng.randfn(0, 0.12), rng.randfn(0, 0.12), rng.randfn(0, 0.12)) - eye).normalized()
			else:
				d = Vector3(rng.randfn(), absf(rng.randfn()) + 0.2, rng.randfn()).normalized()
			var from := eye
			var shut := not plugs.intersect_ray(eye, d).is_empty()
			while not shut:
				var hit := walls.intersect_ray(from, d)
				if hit.is_empty():
					break
				var f := int(hit["face_index"]) * 3
				if (soup[f + 2] - soup[f]).cross(soup[f + 1] - soup[f]).dot(d) < 0.0:
					shut = true
				from = (hit["position"] as Vector3) + d * 0.001
			if not shut:
				var at := eye + d * ((14.0 - eye.y) / d.y)
				if Rect2(-48, 107, 20, 35).has_point(Vector2(at.x, at.z)):  # flatter lines leave by the gate, under the roof
					out["%.0f %.0f from %.0f %.0f" % [at.x, at.z, eye.x, eye.z]] = 1
	if not out.is_empty():
		fails.append("the sky shows past the roof, where the line crosses 14 m: %s" % str(out.keys().slice(0, 12)))
	print("hall roof: 30000 lines from inside, %d places open to the sky" % out.size())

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
	var asked := (cfg["foundry"]["windows"] as Array)  # the list the dirt of the walls goes by
	if recs.size() != 17 or asked.size() != 17:
		fails.append("%d windows built, %d in shells.json" % [recs.size(), asked.size()])
	for r: Dictionary in recs:
		var here := [r["c"], r["at"], float(r["a1"]) - float(r["a0"]), r["y0"], r["yt"]]
		if not asked.any(func(w: Array) -> bool: return w[0] == r["side"] and range(5).all(func(k: int) -> bool: return absf(float(w[k + 1]) - float(here[k])) < 0.05)):
			fails.append("window %s %s %.1f is not in shells.json" % [r["name"], r["side"], r["at"]])
	var space := b.get_world_3d().direct_space_state
	var cell: Dictionary = b.get("cells").get_cell("odlewnia")
	for r: Dictionary in recs:
		var name := "%s %.1f" % [r["side"], r["at"]]
		var half := (float(r["a1"]) - float(r["a0"])) * 0.5
		var y0: float = r["y0"]
		var yt: float = r["yt"]
		var rise: float = r["rise"]
		var on := func(u: float) -> float: return float(r["at"]) + float(r["dir"]) * u
		var foot := func(u: float) -> float:
			for f: Array in r["fill"]:
				if u > float(f[0]) and u < float(f[1]):
					return f[2]
			return y0
		_collect(b, AABB(_face(r, r["a0"] - 1.0, y0 - 1.0, 0.2), Vector3.ZERO).expand(_face(r, r["a1"] + 1.0, yt + 1.5, -0.6)))
		var pw := half * 2.0 / int(r["nc"])
		var ph := (yt - y0) / int(r["nr"])
		var clear := 0
		var glazed := 0
		for j: int in r["nr"]:
			for i: int in r["nc"]:
				var c := Vector2i(i, j)  # from the left as seen from outside, from the top
				var u := (i + 0.46) * pw - half
				var y := yt - (j + 0.48) * ph  # off the diagonal two triangles share
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(_face(r, on.call(u), y, 0.3), _face(r, on.call(u), y, -0.3))).is_empty():
					fails.append("%s: the wall collider has a hole at pane %s" % [name, c])
				if y < foot.call(u):
					if not _meets(_solid, r, on.call(u), y, 0.15, -0.12) or not _meets(_solid, r, on.call(u), y, -0.19) or _meets(_glass, r, on.call(u), y):
						fails.append("%s: the bricked-up part is not shut at pane %s" % [name, c])
					continue
				if y - 0.5 * ph < foot.call(u) - 0.01:
					continue
				glazed += 1
				var dark: bool = (r["papered"] as Array).has(c) or _tinned(r, u, y)
				if not dark and _meets(_solid, r, on.call(u), y):
					fails.append("%s: something opaque in pane %s" % [name, c])
				if (r["papered"] as Array).has(c):
					if not _meets(_solid, r, on.call(u), y):
						fails.append("%s: the paper is gone from pane %s" % [name, c])
					continue
				clear += 0 if dark else 1
				var glass := _meets(_glass, r, on.call(u), y)
				if not glass and not (r["broken"] as Array).has(c):
					fails.append("%s: no glass in pane %s" % [name, c])
		for k: float in [-1.0, 1.0]:
			if not _meets(_solid, r, on.call(k * (half + 0.3)), yt - 0.5) or not _meets(_solid, r, on.call(k * (half + 0.3)), yt - 0.5, -0.19):
				fails.append(name + ": no wall beside the window")
			if rise > 0.0 and (not _meets(_solid, r, on.call(k * (half - 0.1)), yt + rise * 0.8, 0.15, -0.1) or not _meets(_solid, r, on.call(k * (half - 0.1)), yt + rise * 0.8, -0.19)):
				fails.append(name + ": you see through the corner over the arch")
		if not _meets(_solid, r, r["at"], yt + rise + 0.15, -0.19) or not _meets(_solid, r, r["at"], float(r["low"]) - 0.15, -0.19):
			fails.append(name + ": no wall over or under the window")
		if _meets(_solid, r, on.call(0.1), yt + (rise * 0.4 if rise > 0.0 else -0.05)):
			fails.append(name + ": the arch is not open to its top")
		var edge := []
		for k in 14:
			var y := lerpf(float(r["low"]) + 0.1, yt - 0.05, k / 13.0)
			edge.append_array([[on.call(-half - 0.012), y], [on.call(half + 0.012), y], [on.call(lerpf(-half, half, k / 13.0)), yt + rise + 0.012]])
		var open := _slits(r, edge)
		if open > 0:
			fails.append("%s: %d sight lines slip out between the wall and the shape" % [name, open])
		if (r["broken"] as Array).size() > 5:  # people asked for few
			fails.append("%s: %d panes broken" % [name, (r["broken"] as Array).size()])
		var eye := _face(r, r["at"], 0.0, 4.0)
		b.get("cells").update(eye.x, eye.z)
		if not (cell["interior"] as Node3D).visible:
			fails.append(name + ": the hall is not drawn for someone looking in")
		var seen := 0
		for j in 60:
			for i in 24:
				var u := lerpf(-half, half, (i + 0.47) / 24.0)
				seen += 0 if _meets(_solid, r, on.call(u), lerpf(y0, yt, (j + 0.53) / 60.0)) else 1
		if clear < 3:
			fails.append("%s: only %d clear panes" % [name, clear])
		print("%s: %d x %d panes, %d over the bricks, %d see-through, %d holes, %d cracked, %d papered; %d %% of the opening is see-through" % [name, r["nc"], r["nr"], glazed, clear,
			(r["broken"] as Array).size(), (r["cracked"] as Array).size(), (r["papered"] as Array).size(), roundi(seen / 14.4)])
	_rounds(b, cell, fails)
	_sky(b, fails)
	_hut(b, space, fails)
	if fails.is_empty():
		print("DEPOT6_FOUNDRY_GLASS OK")
		quit(0)
	else:
		print("DEPOT6_FOUNDRY_GLASS FAIL: ", "; ".join(fails.slice(0, 6)))
		quit(1)
