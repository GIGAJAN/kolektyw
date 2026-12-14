# Depot 6 groves (#490): the self-sown scrub of the JS depot (src/raid/depotTrees.js + depot2/trees.js) as Godot meshes:
# thin white birches with black marks, dark crooked black locusts with hanging pods, low shrubs. Late autumn, mostly bare.
# One mesh per 50 m cell, coloured vertices, flat shading. Trunks get box colliders, shrubs you walk through.
class_name Depot6Trees
extends RefCounted

const SEED := 77
const CELL := 50.0
const EDGE_STEP := 20.0
const TRUNK_TOP := 3.0  # trunk colliders stand 0..3 m
const ICO := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
	[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]

static var _mat: StandardMaterial3D
static var _ico_v: Array = []

# One mesh being built: flat-shaded triangles with a colour per vertex.
class Batch:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	# `out` = a direction pointing away from the solid, so the face is wound the way Godot wants (clockwise seen from outside).
	func tri(p0: Vector3, p1: Vector3, p2: Vector3, c0: Color, c1: Color, c2: Color, out: Vector3) -> void:
		var cr := (p1 - p0).cross(p2 - p0)
		if cr.length_squared() < 1e-12:
			return
		if cr.dot(out) > 0.0:
			var tp := p1
			p1 = p2
			p2 = tp
			var tc := c1
			c1 = c2
			c2 = tc
			cr = -cr
		var nn := -cr.normalized()
		v.append_array([p0, p1, p2])
		n.append_array([nn, nn, nn])
		c.append_array([c0, c1, c2])

static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.95
		_mat.metallic_specular = 0.2
	return _mat

static func _k(c: Color, f: float) -> Color:
	return Color(c.r * f, c.g * f, c.b * f)

# Bark colour at a point: mode 1 = birch (white, black bands, dark foot), 2 = locust (dark furrows), 0 = flat.
static func _bark(mode: int, p: Vector3, base: Color, salt: float) -> Color:
	if mode == 1:
		if p.y < 0.5:
			return base.lerp(Palette.BIRCH_MARK, 0.7)
		if sin(p.y * 7.1 + p.x * 3.0 + salt) > 0.72:
			return Palette.BIRCH_MARK
		return _k(base, 0.9 + fposmod(p.y * 13.7, 1.0) * 0.1)
	if mode == 2:
		return _k(base, 0.8 + 0.35 * absf(sin(p.x * 40.0 + p.z * 37.0)))
	return base

# A tapered cylinder from a to b (radius r0 at a, r1 at b); barked ones get 5 rings so the bands show.
static func _limb(b: Batch, a: Vector3, to: Vector3, r0: float, r1: float, col: Color, mode: int, seg: int, salt := 0.0) -> void:
	var d := to - a
	var ax := d.normalized()
	var ref := Vector3.RIGHT if absf(ax.x) < 0.9 else Vector3.UP
	var u := ax.cross(ref).normalized()
	var w := ax.cross(u)
	var rings := 5 if mode > 0 else 1
	var prev_p: Array = []
	var prev_c: Array = []
	var prev_cen := a
	for j in rings + 1:
		var t := float(j) / rings
		var cen := a.lerp(to, t)
		var r := lerpf(r0, r1, t)
		var ps: Array = []
		var cs: Array = []
		for k in seg:
			var th := TAU * k / seg
			var p := cen + (u * cos(th) + w * sin(th)) * r
			ps.append(p)
			cs.append(_bark(mode, p, col, salt))
		if j > 0:
			for k in seg:
				var k2 := (k + 1) % seg
				var o: Vector3 = (prev_p[k] + prev_p[k2]) * 0.5 - prev_cen
				b.tri(prev_p[k], prev_p[k2], ps[k], prev_c[k], prev_c[k2], cs[k], o)
				b.tri(prev_p[k2], ps[k2], ps[k], prev_c[k2], cs[k2], cs[k], o)
		prev_p = ps
		prev_c = cs
		prev_cen = cen

# A flattened low-poly blob (icosahedron) for leaves and shrub bushes.
static func _clump(b: Batch, at: Vector3, size: float, col: Color, squash: float, r: RandomNumberGenerator) -> void:
	if _ico_v.is_empty():
		var t := (1.0 + sqrt(5.0)) / 2.0
		for p in [[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t], [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]]:
			_ico_v.append(Vector3(p[0], p[1], p[2]).normalized())
	var e := Vector3(r.randf() * 3.0, r.randf() * 3.0, r.randf() * 3.0)
	var sc := Vector3(1.0 + r.randf() * 0.3, squash + r.randf() * 0.2, 1.0 + r.randf() * 0.3)
	var bs := Basis.from_euler(e) * Basis.from_scale(sc)
	var pv: Array = []
	for p in _ico_v:
		pv.append(at + bs * (p * size))
	for f in ICO:
		var p0: Vector3 = pv[f[0]]
		var p1: Vector3 = pv[f[1]]
		var p2: Vector3 = pv[f[2]]
		b.tri(p0, p1, p2, col, col, col, (p0 + p1 + p2) / 3.0 - at)

static func _birch(b: Batch, x: float, z: float, r: RandomNumberGenerator, s: float) -> float:
	var h := (4.5 + r.randf() * 3.5) * s
	var lean := Vector3((r.randf() - 0.5) * 0.5, 1.0, (r.randf() - 0.5) * 0.5).normalized()
	var base := Vector3(x, 0.0, z)
	var top := base + lean * h
	_limb(b, base, top, 0.12 * s, 0.03 * s, Palette.PLASTER, 1, 6, x)
	# a few thin branches from the upper half, and the odd clump of leaves left
	for i in 4 + int(r.randf() * 4.0):
		var from := base.lerp(top, 0.45 + r.randf() * 0.5)
		var a := r.randf() * TAU
		var o := (0.8 + r.randf() * 1.4) * s
		var to := from + Vector3(cos(a) * o, (0.3 + r.randf() * 0.9) * s, sin(a) * o)
		_limb(b, from, to, 0.035 * s, 0.01, Palette.BIRCH_MARK, 0, 4)
		if r.randf() < 0.6:
			_clump(b, to + Vector3(0, -0.15, 0), (0.35 + r.randf() * 0.35) * s, Palette.STRAW if r.randf() < 0.6 else Palette.CONCRETE_MOSSY, 0.45, r)
	if r.randf() < 0.7:
		_clump(b, top, 0.5 * s, Palette.STRAW, 0.5, r)
	return 0.12 * s

static func _robinia(b: Batch, x: float, z: float, r: RandomNumberGenerator, s: float) -> float:
	# a crooked trunk in three kinks, forking at the top
	var p := Vector3(x, 0.0, z)
	var pts: Array = [p]
	for i in 3:
		p = p + Vector3((r.randf() - 0.5) * 0.9 * s, (1.1 + r.randf() * 0.8) * s, (r.randf() - 0.5) * 0.9 * s)
		pts.append(p)
	for i in 3:
		_limb(b, pts[i], pts[i + 1], (0.17 - i * 0.04) * s, (0.13 - i * 0.04) * s, Palette.ROBINIA_BARK, 2, 6)
	var crown: Vector3 = pts[3]
	for i in 3 + int(r.randf() * 3.0):
		var a := r.randf() * TAU
		var ln := (1.3 + r.randf() * 1.6) * s
		var mid := crown + Vector3(cos(a) * ln * 0.5, (0.4 + r.randf() * 0.6) * s, sin(a) * ln * 0.5)
		var a2 := a + (r.randf() - 0.5)
		var a3 := a + (r.randf() - 0.5)
		var end := mid + Vector3(cos(a2) * ln * 0.6, (0.1 + r.randf() * 0.5) * s, sin(a3) * ln * 0.6)
		_limb(b, crown, mid, 0.07 * s, 0.05 * s, Palette.ROBINIA_BARK, 0, 5)
		_limb(b, mid, end, 0.05 * s, 0.015, Palette.ROBINIA_BARK, 0, 4)
		# thin, sparse foliage and a few hanging pods
		if r.randf() < 0.75:
			_clump(b, end, (0.45 + r.randf() * 0.4) * s, Palette.GUARD_GREEN if r.randf() < 0.5 else Palette.GRASS_DULL, 0.35, r)
		for k in 2:
			if r.randf() < 0.5:
				continue
			var pod := end + Vector3((r.randf() - 0.5) * 0.6, -0.3 - r.randf() * 0.2, (r.randf() - 0.5) * 0.6)
			_limb(b, pod, pod + Vector3(0.03, -0.3, 0), 0.025, 0.02, Palette.LOCUST_POD, 0, 3)
	return 0.17 * s

static func _shrub(b: Batch, x: float, z: float, r: RandomNumberGenerator, s: float) -> void:
	var cols: Array = [Palette.GRASS_DULL, Palette.GUARD_GREEN, Palette.DIRT, Palette.GRASS_LIGHT]
	for i in 3 + int(r.randf() * 4.0):
		var at := Vector3(x + (r.randf() - 0.5) * 1.4 * s, (0.35 + r.randf() * 0.5) * s, z + (r.randf() - 0.5) * 1.4 * s)
		_clump(b, at, (0.4 + r.randf() * 0.35) * s, cols[int(r.randf() * cols.size())], 0.7, r)
	# bare twigs sticking out of it
	for i in 4:
		var a := r.randf() * TAU
		var from := Vector3(x, 0.0, z)
		_limb(b, from, from + Vector3(cos(a) * 0.9 * s, (1.0 + r.randf() * 0.9) * s, sin(a) * 0.9 * s), 0.025, 0.008, Palette.ROBINIA_BARK, 0, 3)

# Where the groves go: one at every hand-placed TREES spot, a ring along the map edge every 20 m (kept clear of everything).
static func plan(areas: Dictionary, trk: Dictionary, env: Depot6TreesEnv) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = SEED
	var m: Dictionary = trk["MAP"]
	var x0 := float(m["minX"])
	var x1 := float(m["maxX"])
	var z0 := float(m["minZ"])
	var z1 := float(m["maxZ"])
	var groves: Array = []
	for t in areas["TREES"]:
		groves.append({"x": float(t[0]), "z": float(t[1]), "rad": 4.0, "trees": 2, "shrubs": 3, "mix": 0.5, "strict": false})
	var edge: Array = []
	var x := x0 + 3.0
	while x < x1:
		edge.append([x + r.randf() * 4.0, z0 + 3.0 + r.randf() * 3.0])
		edge.append([x + r.randf() * 4.0, z1 - 3.0 - r.randf() * 3.0])
		x += EDGE_STEP
	var z := z0 + 10.0
	while z < z1 - 8.0:
		edge.append([x0 + 3.0 + r.randf() * 3.0, z + r.randf() * 4.0])
		edge.append([x1 - 3.0 - r.randf() * 3.0, z + r.randf() * 4.0])
		z += EDGE_STEP
	for e in edge:
		env.localise(e[0], e[1], 0.0, true)
		if env.open(e[0], e[1]):
			groves.append({"x": e[0], "z": e[1], "rad": 4.5, "trees": 2, "shrubs": 3, "mix": 0.5, "strict": true})
	return groves

# Grows every grove. Returns {cells: {key: Batch}, trunks: [[x, z, half width]], shrubs: n}.
static func generate(groves: Array, env: Depot6TreesEnv) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = SEED + 1
	var cells := {}
	var trunks: Array = []
	var shrubs := 0
	for g in groves:
		var key := "%d,%d" % [floori(g["x"] / CELL), floori(g["z"] / CELL)]
		if not cells.has(key):
			cells[key] = Batch.new()
		var b: Batch = cells[key]
		env.localise(g["x"], g["z"], g["rad"], g["strict"])
		for i in int(g["trees"]):
			var at := _place(g, env, r)
			if at.x > 1e8:
				continue
			var s := 0.7 + r.randf() * 0.5
			var trunk := _birch(b, at.x, at.y, r, s) if r.randf() < float(g["mix"]) else _robinia(b, at.x, at.y, r, s)
			trunks.append([at.x, at.y, trunk + 0.05])
		for i in int(g["shrubs"]):
			var at2 := _place(g, env, r)
			if at2.x > 1e8:
				continue
			_shrub(b, at2.x, at2.y, r, 0.7 + r.randf() * 0.7)
			shrubs += 1
	return {"cells": cells, "trunks": trunks, "shrubs": shrubs}

static func _place(g: Dictionary, env: Depot6TreesEnv, r: RandomNumberGenerator) -> Vector2:
	for tries in 30:
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * float(g["rad"])
		var x: float = g["x"] + cos(a) * d
		var z: float = g["z"] + sin(a) * d
		if env.open(x, z):
			return Vector2(x, z)
	return Vector2(1e9, 1e9)

# Builds the groves into the trees zone: trunk colliders now, the meshes when the zone is finished.
static func build(zone: Depot6Zone, areas: Dictionary, trk: Dictionary, items: Array, holes: Array, spawn: Vector2) -> Dictionary:
	var env := Depot6TreesEnv.make(areas, trk, items, holes, spawn)
	var groves := plan(areas, trk, env)
	var out := generate(groves, env)
	for t in out["trunks"]:
		zone.collider(t[0] - t[2], t[0] + t[2], 0.0, TRUNK_TOP, t[1] - t[2], t[1] + t[2])
	var tris := 0
	for key in out["cells"]:
		var b: Batch = out["cells"][key]
		if b.v.is_empty():
			continue
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		for p in b.v:
			lo = lo.min(p)
			hi = hi.max(p)
		var centre := (lo + hi) * 0.5
		for i in b.v.size():
			b.v[i] -= centre
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = b.v
		arrays[Mesh.ARRAY_NORMAL] = b.n
		arrays[Mesh.ARRAY_COLOR] = b.c
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material())
		zone.custom_meshes.append({"mesh": mesh, "pos": centre, "radius": (hi - lo).length() * 0.5, "tris": b.v.size() / 3})
		tris += b.v.size() / 3
	return {"groves": groves.size(), "trunks": out["trunks"].size(), "shrubs": out["shrubs"], "meshes": zone.custom_meshes.size(), "tris": tris}
