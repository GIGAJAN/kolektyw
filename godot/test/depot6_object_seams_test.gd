# Depot 6 object seams on the REAL map (#616): builds depot 6 and finds every place where two flat faces of the SAME material lie in
# the same plane and touch edge to edge, but belong to DIFFERENT objects (different CUSTOM2/3 frame). The whole-object shaders lay
# their layout out per object, so such a join is a visible seam (the pattern, stains and bricks break there). The rendered repeat test
# only sees five synthetic surfaces built correctly; this one sees every piece the builders made.
#   godot --headless --path godot -s res://test/depot6_object_seams_test.gd
# Prints the worst joins (where, which material, how long) and "DEPOT6_OBJECT_SEAMS OK" or "... FAIL" (exit 1).
extends SceneTree

# Metres of join allowed over the whole depot. Before Depot6Merge.unify(): 22 500 m. Left today (#616, 2026-12-20): building corners
# (a wall's end cap flush with the next wall's face), stacked steel/concrete pieces of pits and doors, about 2 000 m of mostly
# short edges. The limit holds that line; lower it as those are joined.
const MAX_TOTAL := 2100.0
const EPS := 0.011  # 1 cm grid for "same plane" / "same edge"

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)

# A frame key "lo|hi|seed": flat when one axis is <= 1.2 m (a wall, a floor, a roof sheet), like Depot6Merge.unify().
static func _flat(fk: String) -> bool:
	var lo := fk.get_slice("|", 0).split_floats(",")
	var hi := fk.get_slice("|", 1).split_floats(",")
	for k in 3:
		if hi[k] - lo[k] <= 1.2:
			return true
	return false

static func _r(v: float) -> int:
	return roundi(v / 0.01)

func _run() -> void:
	var d := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(d)
	await process_frame
	var all := []
	_meshes(d, all)
	var edges := {}  # "mat|axis|sign|plane|edgeaxis|edgecoord" -> Array of [lo, hi, frame, side, centre]
	var tris := 0
	for mi: MeshInstance3D in all:
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var arr := mi.mesh.surface_get_arrays(0)
		var f0: Variant = arr[Mesh.ARRAY_CUSTOM2]
		var f1: Variant = arr[Mesh.ARRAY_CUSTOM3]
		if f0 == null or f1 == null:
			continue
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: Variant = arr[Mesh.ARRAY_INDEX]
		var mat := mi.mesh.surface_get_material(0)
		# Only procedural whole-object shaders lay a pattern out per object; flat colours cannot show a seam. The ground is drawn from
		# the ground MAP (kind edges = real edges between grass, asphalt, concrete), so its area frames are exempt too.
		if not (mat is ShaderMaterial) or (mat as ShaderMaterial).shader.resource_path.ends_with("ground_wear.gdshader"):
			continue
		var mid := str(mat.get_instance_id()) if mat != null else "none"
		var xf := mi.global_transform
		var n_tri: int = (idx as PackedInt32Array).size() / 3 if idx != null else vs.size() / 3
		for t in n_tri:
			var i0: int = idx[t * 3] if idx != null else t * 3
			var i1: int = idx[t * 3 + 1] if idx != null else t * 3 + 1
			var i2: int = idx[t * 3 + 2] if idx != null else t * 3 + 2
			var a := xf * vs[i0]
			var b := xf * vs[i1]
			var c := xf * vs[i2]
			var nrm := (b - a).cross(c - a)
			if nrm.length() < 1e-6:
				continue
			nrm = nrm.normalized()
			var ax := -1
			for k in 3:
				if absf(nrm[k]) > 0.999:
					ax = k
			if ax < 0:
				continue  # only axis-aligned faces: walls, floors, slabs, panels
			tris += 1
			var fk := "%.2f,%.2f,%.2f|%.2f,%.2f,%.2f|%.3f" % [f0[i0 * 4], f0[i0 * 4 + 1], f0[i0 * 4 + 2], f1[i0 * 4], f1[i0 * 4 + 1], f1[i0 * 4 + 2], f0[i0 * 4 + 3]]
			var ua := (ax + 1) % 3
			var va := (ax + 2) % 3
			var u0 := minf(a[ua], minf(b[ua], c[ua]))
			var u1 := maxf(a[ua], maxf(b[ua], c[ua]))
			var v0 := minf(a[va], minf(b[va], c[va]))
			var v1 := maxf(a[va], maxf(b[va], c[va]))
			var g := "%s|%d|%d|%d" % [mid, ax, 1 if nrm[ax] > 0.0 else -1, _r(a[ax])]
			var cen := (a + b + c) / 3.0
			# a face's edges: along u at v0/v1, along v at u0/u1; side 0 = low edge, 1 = high edge
			for e in [[ "u", _r(v0), u0, u1, 0], ["u", _r(v1), u0, u1, 1], ["v", _r(u0), v0, v1, 0], ["v", _r(u1), v0, v1, 1]]:
				var key := "%s|%s|%d" % [g, e[0], e[1]]
				if not edges.has(key):
					edges[key] = []
				(edges[key] as Array).append([e[2], e[3], fk, e[4], cen, mat])
	var total := 0.0
	var pairs := {}  # "frameA||frameB" -> [length, sample position, material path]
	for key in edges:
		var lst: Array = edges[key]
		if lst.size() < 2:
			continue
		for i in lst.size():
			var p: Array = lst[i]
			if p[3] != 1:
				continue
			for j in lst.size():
				var q: Array = lst[j]
				if q[3] != 0 or q[2] == p[2]:
					continue
				if not _flat(p[2]) and not _flat(q[2]):
					continue  # two solid objects side by side (garages in a row, wagons): separate real things, a real seam
				var ov := minf(p[1], q[1]) - maxf(p[0], q[0])
				if ov <= 0.02:
					continue
				total += ov
				var pk: String = (p[2] + "||" + q[2]) if p[2] < q[2] else (q[2] + "||" + p[2])
				if not pairs.has(pk):
					var m: Material = p[5]
					var mname := m.resource_path.get_file() if m != null and m.resource_path != "" else (str(m.shader.resource_path.get_file()) if m is ShaderMaterial else str(m))
					pairs[pk] = [0.0, p[4], mname]
				pairs[pk][0] += ov
	var ks := pairs.keys()
	ks.sort_custom(func(x, y): return pairs[x][0] > pairs[y][0])
	print("faces checked %d, joins between different objects: %d, total %.1f m" % [tris, ks.size(), total])
	var by_mat := {}
	for k in ks:
		by_mat[pairs[k][2]] = float(by_mat.get(pairs[k][2], 0.0)) + pairs[k][0]
	print("by material: ", by_mat)
	for k in ks.slice(0, 25):
		var pp: Vector3 = pairs[k][1]
		print("  %6.1f m  %-28s at (%.1f, %.1f, %.1f)   %s" % [pairs[k][0], pairs[k][2], pp.x, pp.y, pp.z, k])
	if tris < 100000 or total > MAX_TOTAL:
		print("DEPOT6_OBJECT_SEAMS FAIL: %.1f m of joins between different objects of one material in one plane (> %.1f)" % [total, MAX_TOTAL])
		quit(1)
	else:
		print("DEPOT6_OBJECT_SEAMS OK")
		quit(0)
