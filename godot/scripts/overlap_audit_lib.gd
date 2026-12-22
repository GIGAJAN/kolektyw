# Finds solids that pass into each other in a built scene (#653). Read-only: it never changes the scene.
# Used by tools/overlap_audit.gd and test/overlap_audit_test.gd. Rules and thresholds: data/overlap_audit.json.
# Why islands: the baked and merged meshes put many separate things into one MeshInstance3D, so the unit that is
# checked is one connected piece of a mesh (vertices welded by position), named "<node path> [material]#<n>".
extends RefCounted

const WELD := 0.001
const RAY_EPS := 0.0002
# Slightly skewed, so a ray does not run along the faces and edges of the (mostly axis-aligned) geometry.
const RAY_DIRS := [Vector3(0.9991, 0.0312, 0.0287), Vector3(0.0271, 0.9992, 0.0294), Vector3(0.0306, 0.0283, 0.9991)]

var cfg: Dictionary
var map_name := ""
var objects: Array = []  # see _add_island
var stats := {"meshes": 0, "triangles": 0, "islands": 0, "closed": 0, "multi_meshes": 0, "max_islands": 0, "max_islands_at": "", "multimesh_instances": 0}
var _cache := {}  # Mesh -> Array of local islands
var _palette_by_color := {}

func _init(config: Dictionary, map := "") -> void:
	cfg = config
	map_name = map
	var consts: Dictionary = (load("res://scripts/palette.gd") as GDScript).get_script_constant_map()
	for k in consts:
		if consts[k] is Color:
			_palette_by_color[(consts[k] as Color).to_html(false)] = k

# ---------------------------------------------------------------- collecting

# force_visible: nodes whose own `visible = false` is only streaming (depot6 hall interiors) and must still be audited.
func collect(root: Node, force_visible: Array = []) -> void:
	_walk(root, "", Transform3D.IDENTITY, force_visible)

func _walk(node: Node, path: String, parent_xf: Transform3D, force: Array) -> void:
	var xf := parent_xf
	if node is Node3D:
		var n3 := node as Node3D
		if not n3.visible and not force.has(n3):
			return
		xf = n3.transform if n3.top_level else parent_xf * n3.transform
	if path != "" and _matches_any(path, cfg.get("skip_nodes", [])):
		return
	if node is CharacterBody3D or node is Camera3D:  # the player with arms, guards, dog
		return
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mi := node as MeshInstance3D
		add_mesh(mi.mesh, xf, path, _material_name(mi.get_active_material(0) if mi.mesh.get_surface_count() > 0 else null))
	elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
		var mm := (node as MultiMeshInstance3D).multimesh
		if mm.mesh != null:
			stats["multi_meshes"] += 1
			var n := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			var mat := (node as MultiMeshInstance3D).material_override
			if mat == null and mm.mesh.get_surface_count() > 0:
				mat = mm.mesh.surface_get_material(0)
			for i in n:
				stats["multimesh_instances"] += 1
				add_mesh(mm.mesh, xf * mm.get_instance_transform(i), "%s/inst%d" % [path, i], _material_name(mat))
	for c in node.get_children():
		# Automatic names (@MeshInstance3D@123) differ between a headless and a windowed run; the child position does not.
		var seg := String(c.name)
		if seg.begins_with("@"):
			seg = "%s-%d" % [c.get_class(), c.get_index()]
		_walk(c, seg if path == "" else path + "/" + seg, xf, force)

func _material_name(mat: Material) -> String:
	if mat == null:
		return "-"
	if mat.resource_path != "" and not mat.resource_path.contains("::"):
		return mat.resource_path.get_file().get_basename()
	if mat.resource_name != "":
		return mat.resource_name
	if mat is StandardMaterial3D:
		var sm := mat as StandardMaterial3D
		if sm.albedo_texture != null and sm.albedo_texture.resource_path != "" and not sm.albedo_texture.resource_path.contains("::"):
			return sm.albedo_texture.resource_path.get_file().get_basename()
		var hex := sm.albedo_color.to_html(false)
		return _palette_by_color.get(hex, "#" + hex)
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
		return (mat as ShaderMaterial).shader.resource_path.get_file().get_basename()
	return mat.get_class()

func add_mesh(mesh: Mesh, xf: Transform3D, path: String, material: String) -> void:
	if not _cache.has(mesh):
		_cache[mesh] = _islands(mesh.get_faces())
	var islands: Array = _cache[mesh]
	stats["meshes"] += 1
	stats["islands"] += islands.size()
	if islands.size() > 1:
		if islands.size() > stats["max_islands"]:
			stats["max_islands"] = islands.size()
			stats["max_islands_at"] = path
	for i in islands.size():
		var isl: Dictionary = islands[i]
		stats["triangles"] += (isl["faces"] as PackedVector3Array).size() / 3
		if isl["closed"]:
			stats["closed"] += 1
		_add_island(isl, xf, "%s [%s]#%d" % [path, material, i], path, material)

# Splits a triangle soup into connected pieces; a piece is closed when every edge is shared by an even number (2+) of triangles.
func _islands(faces: PackedVector3Array) -> Array:
	var ids := {}  # welded position -> index
	var idx := PackedInt32Array()
	idx.resize(faces.size())
	for i in faces.size():
		var key := Vector3i((faces[i] / WELD).round())
		var id: int = ids.get(key, -1)
		if id < 0:
			id = ids.size()
			ids[key] = id
		idx[i] = id
	var parent := PackedInt32Array()
	parent.resize(ids.size())
	for i in parent.size():
		parent[i] = i
	for t in faces.size() / 3:
		var a := _find(parent, idx[t * 3])
		for k in [1, 2]:
			var b := _find(parent, idx[t * 3 + k])
			if a != b:
				parent[b] = a
	var groups := {}
	for t in faces.size() / 3:
		var i0 := idx[t * 3]
		var i1 := idx[t * 3 + 1]
		var i2 := idx[t * 3 + 2]
		if i0 == i1 or i1 == i2 or i0 == i2:
			continue  # degenerate
		var r := _find(parent, i0)
		if not groups.has(r):
			groups[r] = {"faces": PackedVector3Array(), "edges": {}}
		var g: Dictionary = groups[r]
		var f: PackedVector3Array = g["faces"]
		f.append(faces[t * 3])
		f.append(faces[t * 3 + 1])
		f.append(faces[t * 3 + 2])
		g["faces"] = f
		var edges: Dictionary = g["edges"]
		for e in [[i0, i1], [i1, i2], [i2, i0]]:
			var k := Vector2i(mini(e[0], e[1]), maxi(e[0], e[1]))
			edges[k] = int(edges.get(k, 0)) + 1
	var out := []
	for r in groups:
		var closed := true
		for c in (groups[r]["edges"] as Dictionary).values():
			if c % 2 != 0:
				closed = false
				break
		out.append({"faces": groups[r]["faces"], "closed": closed})
	return out

func _find(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]  # path halving (PackedInt32Array is passed by reference in Godot 4)
		i = parent[i]
	return i

func _add_island(isl: Dictionary, xf: Transform3D, label: String, path: String, material: String) -> void:
	var local: PackedVector3Array = isl["faces"]
	var f := PackedVector3Array()
	f.resize(local.size())
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	var big := 0.0
	var big_n := Vector3.UP
	for i in local.size():
		f[i] = xf * local[i]
		lo = lo.min(f[i])
		hi = hi.max(f[i])
		if i % 3 == 2:
			var c := (f[i - 1] - f[i - 2]).cross(f[i] - f[i - 2])
			if c.length_squared() > big:
				big = c.length_squared()
				big_n = c.normalized()
	# Thickness along the largest face too: a tilted sticker has a fat box but is still flat.
	var a := INF
	var b := -INF
	for v in f:
		var d := v.dot(big_n)
		a = minf(a, d)
		b = maxf(b, d)
	var size := hi - lo
	objects.append({"label": label, "path": path, "material": material, "faces": f, "closed": isl["closed"], "lo": lo, "hi": hi,
		"thick": minf(b - a, minf(size.x, minf(size.y, size.z))), "tm": null})

# ---------------------------------------------------------------- rules

func _rule_applies(rule: Dictionary) -> bool:
	return not rule.has("map") or String(rule["map"]) == map_name

func _matches_any(text: String, rules: Array) -> bool:
	for r in rules:
		if _rule_applies(r) and text.match(String(r["pattern"])):
			return true
	return false

# Why a pair is allowed by the config, or "" when it has to be checked.
func _allowed(a: Dictionary, b: Dictionary) -> String:
	var la: String = a["label"]
	var lb: String = b["label"]
	for r in cfg.get("allowed_pairs", []):
		if not _rule_applies(r):
			continue
		var pa := String(r["a"])
		var pb := String(r["b"])
		if (la.match(pa) and lb.match(pb)) or (lb.match(pa) and la.match(pb)):
			return "pair"
	if _is_band(a, b) or _is_band(b, a):
		return "band"
	for r in cfg.get("same_object", []):
		if not _rule_applies(r):
			continue
		var pat := String(r["pattern"])
		if la.match(pat) and lb.match(pat):
			if r.get("same_mesh", false):
				if a["path"] == b["path"]:
					return "same_object"
				continue
			var n := int(r["levels"])
			var sa: PackedStringArray = String(a["path"]).split("/")
			var sb: PackedStringArray = String(b["path"]).split("/")
			if sa.size() >= n and sb.size() >= n and sa.slice(0, n) == sb.slice(0, n):
				return "same_object"
	return ""

# A hoop, strap or rim round a body (barrel, tank wagon, skip): on two axes it shares the centre and stands a little
# proud on both sides, along the third it is short and does not reach far past the body. Two separate things that clip are not concentric like that.
func _is_band(ring: Dictionary, body: Dictionary) -> bool:
	var band: Dictionary = cfg.get("band", {})
	if band.is_empty():
		return false
	var proud := float(band["max_proud_cm"]) / 100.0
	var off := float(band["max_off_centre_cm"]) / 100.0
	var d_lo: Vector3 = body["lo"] - ring["lo"]  # > 0: the ring sticks out on the low side
	var d_hi: Vector3 = ring["hi"] - body["hi"]
	for skip in 3:  # the axis of the hoop
		var ok: bool = d_lo[skip] <= proud and d_hi[skip] <= proud and (ring["hi"] - ring["lo"])[skip] <= 0.5 * (body["hi"] - body["lo"])[skip]
		for axis in 3:
			if axis == skip:
				continue
			ok = ok and d_lo[axis] > 0.002 and d_hi[axis] > 0.002 and d_lo[axis] <= proud and d_hi[axis] <= proud and absf(d_lo[axis] - d_hi[axis]) <= off * 2.0
		if ok:
			return true
	return false

# ---------------------------------------------------------------- the audit

# -> {"hits": [...], "vegetation": [...], "contained": [...], "unchecked": [...], "counts": {...}}; hits sorted deepest first.
func run(progress := false) -> Dictionary:
	var min_d := float(cfg.get("min_depth_cm", 2.0)) / 100.0
	var flat := float(cfg.get("flat_cm", 1.5)) / 100.0
	var list := []
	var counts := {"objects": 0, "flat_ignored": 0, "name_ignored": 0, "candidates": 0, "allowed": 0, "soft_pairs": 0, "checked": 0, "unchecked": 0, "open_both": 0}
	for o in objects:
		if _matches_any(o["label"], cfg.get("ignore", [])):
			counts["name_ignored"] += 1
		elif o["thick"] < flat:
			counts["flat_ignored"] += 1
		else:
			list.append(o)
	counts["objects"] = list.size()
	list.sort_custom(func(p, q): return p["lo"].x < q["lo"].x)
	var hits := []
	var contained := []
	var unchecked := []
	var vegetation := []
	var soft := {}
	for o in list:
		soft[o["label"]] = _matches_any(o["label"], cfg.get("soft", []))
	var t_last := Time.get_ticks_msec()
	for i in list.size():
		var a: Dictionary = list[i]
		if progress and Time.get_ticks_msec() - t_last > 15000:
			t_last = Time.get_ticks_msec()
			print("  ... %d/%d objects, %d pairs checked, %d hits" % [i, list.size(), counts["checked"], hits.size()])
		var ahi: Vector3 = a["hi"]
		var alo: Vector3 = a["lo"]
		for j in range(i + 1, list.size()):
			var b: Dictionary = list[j]
			var blo: Vector3 = b["lo"]
			if blo.x > ahi.x - min_d:
				break
			var bhi: Vector3 = b["hi"]
			var lo := alo.max(blo)
			var hi := ahi.min(bhi)
			if hi.x - lo.x <= min_d or hi.y - lo.y <= min_d or hi.z - lo.z <= min_d:
				continue
			counts["candidates"] += 1
			if _allowed(a, b) != "":
				counts["allowed"] += 1
				continue
			var sa: bool = soft[a["label"]]
			var sb: bool = soft[b["label"]]
			if sa and sb:
				counts["soft_pairs"] += 1  # bush through bush: how the foliage is made
				continue
			if not a["closed"] and not b["closed"]:
				counts["open_both"] += 1  # neither has an inside: nothing to measure
				continue
			_check(a, b, lo, hi, min_d, vegetation if sa or sb else hits, contained, unchecked, counts)
	hits.sort_custom(func(p, q): return p["depth_cm"] > q["depth_cm"])
	vegetation.sort_custom(func(p, q): return p["depth_cm"] > q["depth_cm"])
	contained.sort_custom(func(p, q): return p["depth_cm"] > q["depth_cm"])
	return {"hits": hits, "vegetation": vegetation, "contained": contained, "unchecked": unchecked, "counts": counts}

func _check(a: Dictionary, b: Dictionary, lo: Vector3, hi: Vector3, min_d: float, hits: Array, contained: Array, unchecked: Array, counts: Dictionary) -> void:
	var best := {"depth": 0.0, "point": Vector3.ZERO}
	var in_b := 0
	var in_a := 0
	var cut := false
	var deadline := Time.get_ticks_msec() + int(cfg.get("pair_time_ms", 1500))
	for side in 2:
		var src: Dictionary = a if side == 0 else b
		var dst: Dictionary = b if side == 0 else a
		if not dst["closed"]:
			continue
		if (dst["faces"] as PackedVector3Array).size() / 3 > int(cfg.get("max_solid_triangles", 20000)):
			cut = true
			continue
		var pts := _samples(src["faces"], lo, hi)
		if pts[1]:
			cut = true
		for p in pts[0]:
			if Time.get_ticks_msec() > deadline:
				cut = true
				break
			if not inside(dst, p):
				continue
			if side == 0:
				in_b += 1
			else:
				in_a += 1
			# Only a point farther from the surface than the best so far can raise the depth.
			var d := _surface_distance(dst["faces"], p, best["depth"])
			if d > best["depth"]:
				best["depth"] = d
				best["point"] = p
	var found: bool = best["depth"] > min_d
	if cut and not found:
		counts["unchecked"] += 1
		unchecked.append({"a": a["label"], "b": b["label"], "point": _arr((lo + hi) * 0.5)})
		return
	counts["checked"] += 1
	if not found:
		return
	var row := {"a": a["label"], "b": b["label"], "point": _arr(best["point"]), "depth_cm": snappedf(best["depth"] * 100.0, 0.1),
		"a_in_b": in_b, "b_in_a": in_a, "partial": cut,
		"a_center": _arr((a["lo"] + a["hi"]) * 0.5), "a_size": _arr(a["hi"] - a["lo"]),
		"b_center": _arr((b["lo"] + b["hi"]) * 0.5), "b_size": _arr(b["hi"] - b["lo"])}
	if _is_contained(a, b) or _is_contained(b, a):
		contained.append(row)
	else:
		hits.append(row)

# The small one is wholly inside a much bigger solid (an item in a cupboard): reported apart, never dropped.
func _is_contained(small: Dictionary, big: Dictionary) -> bool:
	if not big["closed"]:
		return false
	var m := Vector3.ONE * 0.005
	var s: Vector3 = small["hi"] - small["lo"]
	var g: Vector3 = big["hi"] - big["lo"]
	if g.x * g.y * g.z < 4.0 * s.x * s.y * s.z:
		return false
	var lo: Vector3 = big["lo"] - m
	var hi: Vector3 = big["hi"] + m
	if small["lo"] != (small["lo"] as Vector3).max(lo) or small["hi"] != (small["hi"] as Vector3).min(hi):
		return false
	var centre: Vector3 = (small["lo"] + small["hi"]) * 0.5
	var f: PackedVector3Array = small["faces"]
	for i in range(0, f.size(), maxi(1, f.size() / 40)):
		if not inside(big, f[i].lerp(centre, 0.02)):
			return false
	return true

# Parity of ray crossings, majority of three directions. Boxes welded into one piece keep their touching faces twice:
# both must be counted (they cancel out). TriangleMesh finds only one of two faces in the same place, so small pieces
# (nearly all of them) are counted triangle by triangle.
func inside(o: Dictionary, p: Vector3) -> bool:
	var faces: PackedVector3Array = o["faces"]
	var slow := faces.size() <= 1800
	var yes := 0
	var no := 0
	for dir: Vector3 in RAY_DIRS:
		var n := 0
		if slow:
			for t in range(0, faces.size(), 3):
				if Geometry3D.ray_intersects_triangle(p, dir, faces[t], faces[t + 1], faces[t + 2]) != null:
					n += 1
		else:
			var tm := triangle_mesh(o)
			var from := p
			while n < 200:
				var h := tm.intersect_ray(from, dir)
				if h.is_empty():
					break
				n += 1
				from = (h["position"] as Vector3) + dir * RAY_EPS
		if n % 2 == 1:
			yes += 1
		else:
			no += 1
		if yes == 2 or no == 2:
			break
	return yes >= 2

func triangle_mesh(o: Dictionary) -> TriangleMesh:
	if o["tm"] == null:
		var tm := TriangleMesh.new()
		tm.create_from_faces(o["faces"])
		o["tm"] = tm
	return o["tm"]

# Points on the parts of src's triangles that lie in the common box (the triangles are clipped to it first, so a long
# rod crossing a thin plate is sampled where it crosses, although none of its vertices is there). -> [points, was_cut]
func _samples(faces: PackedVector3Array, lo: Vector3, hi: Vector3) -> Array:
	var step := float(cfg.get("sample_step_cm", 10.0)) / 100.0
	var limit := int(cfg.get("max_samples", 1500))
	var seen := {}
	var out := PackedVector3Array()
	var polys := []
	var area := 0.0
	for t in range(0, faces.size(), 3):
		var p0 := faces[t]
		var p1 := faces[t + 1]
		var p2 := faces[t + 2]
		var tlo := p0.min(p1).min(p2)
		var thi := p0.max(p1).max(p2)
		if tlo.x > hi.x or tlo.y > hi.y or tlo.z > hi.z or thi.x < lo.x or thi.y < lo.y or thi.z < lo.z:
			continue
		var poly := PackedVector3Array([p0, p1, p2])
		for axis in 3:
			poly = _clip(poly, axis, lo[axis], 1.0)
			poly = _clip(poly, axis, hi[axis], -1.0)
		if poly.size() < 3:
			continue
		polys.append(poly)
		for k in range(1, poly.size() - 1):
			area += (poly[k] - poly[0]).cross(poly[k + 1] - poly[0]).length() * 0.5
	# Big shared areas get a coarser grid, so the limit does not leave one side of the box unsampled.
	step = maxf(step, sqrt(area / maxf(1.0, limit * 0.3)))
	var add := func(p: Vector3) -> void:
		var key := Vector3i((p / 0.002).round())
		if not seen.has(key):
			seen[key] = true
			out.append(p)
	# Cheap points of every polygon first (centre, edge middles, corners), the fine grid after them.
	for poly: PackedVector3Array in polys:
		var c := Vector3.ZERO
		for p in poly:
			c += p
		c /= poly.size()
		add.call(c)
		for k in poly.size():
			add.call((poly[k] + poly[(k + 1) % poly.size()]) * 0.5)
			add.call(poly[k].lerp(c, 0.001))
		if out.size() >= limit:
			return [out, true]
	for poly: PackedVector3Array in polys:
		for k in range(1, poly.size() - 1):
			var e1 := poly[k] - poly[0]
			var e2 := poly[k + 1] - poly[0]
			var n := mini(60, ceili(maxf(e1.length(), maxf(e2.length(), (e2 - e1).length())) / step))
			if n < 2:
				continue
			for u in range(0, n + 1):
				for v in range(0, n + 1 - u):
					add.call(poly[0] + e1 * (float(u) / n) + e2 * (float(v) / n))
				if out.size() >= limit * 2:
					return [out, true]
	return [out, false]

# Keeps the part of a convex polygon where sign * (p[axis] - at) >= 0.
func _clip(poly: PackedVector3Array, axis: int, at: float, sign_: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := poly.size()
	for i in n:
		var p := poly[i]
		var q := poly[(i + 1) % n]
		var dp := sign_ * (p[axis] - at)
		var dq := sign_ * (q[axis] - at)
		if dp >= 0.0:
			out.append(p)
		if (dp > 0.0 and dq < 0.0) or (dp < 0.0 and dq > 0.0):
			out.append(p.lerp(q, dp / (dp - dq)))
	return out

# Distance from p to the nearest triangle; returns early (with <= floor_) once it cannot beat floor_.
func _surface_distance(faces: PackedVector3Array, p: Vector3, floor_: float) -> float:
	var best := INF
	for t in range(0, faces.size(), 3):
		var a := faces[t]
		var b := faces[t + 1]
		var c := faces[t + 2]
		if best < INF:
			var lo := a.min(b).min(c)
			var hi := a.max(b).max(c)
			if p.distance_squared_to(p.clamp(lo, hi)) >= best * best:
				continue
		var d := p.distance_to(closest_on_triangle(p, a, b, c))
		if d < best:
			best = d
			if best <= floor_:
				break
	return best

# Ericson, Real-Time Collision Detection 5.1.5.
static func closest_on_triangle(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and d4 - d3 >= 0.0 and d5 - d6 >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var den := 1.0 / (va + vb + vc)
	return a + ab * (vb * den) + ac * (vc * den)

static func _arr(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
