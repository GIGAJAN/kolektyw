# Depot 6 groves (#490): the self-sown scrub of the JS depot (src/raid/depotTrees.js + depot2/trees.js) as Godot meshes:
# thin white birches with black marks, dark crooked black locusts with hanging pods, low shrubs. Late autumn, mostly bare.
# One mesh per 50 m cell: real bark on the trunks, twigs, leaves and shrubs as see-through cards (#713). Trunks get box colliders, shrubs
# you walk through.
class_name Depot6Trees
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SEED := 77
const CELL := 50.0
const EDGE_STEP := 20.0
const TRUNK_TOP := 3.0  # trunk colliders stand 0..3 m
const TILES := 4.0  # cards in a row of growth_cards.png
const BUSH := 0  # first of the four cards of each kind
const WEED := 4
const GRASS := 8
const SPRAY := 12
const THIN := 0  # limbs: bark of the thin dark twigs, birch, locust
const BIRCH := 1
const LOCUST := 2

static var _mat: ShaderMaterial
static var _twins: Array[ShaderMaterial] = []   # twin()

# One mesh being built: flat-shaded limbs with bark (UV = metres round and along) and see-through cards (UV = place in the picture).
class Batch:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	# `out` = a direction pointing away from the solid, so the face is wound the way Godot wants (clockwise seen from outside).
	func tri(p0: Vector3, p1: Vector3, p2: Vector3, t0: Vector2, t1: Vector2, t2: Vector2, out: Vector3, kind: Vector2) -> void:
		var cr := (p1 - p0).cross(p2 - p0)
		if cr.length_squared() < 1e-12:
			return
		if cr.dot(out) > 0.0:
			var tp := p1
			p1 = p2
			p2 = tp
			var tt := t1
			t1 = t2
			t2 = tt
			cr = -cr
		var nn := -cr.normalized()
		v.append_array([p0, p1, p2])
		n.append_array([nn, nn, nn])
		uv.append_array([t0, t1, t2])
		uv2.append_array([kind, kind, kind])

	# An upright card: foot = middle of its bottom edge, along = half its width, up = its height. Lit like the ground it stands on.
	func card(foot: Vector3, along: Vector3, up: Vector3, tile: int, mirror: bool) -> void:
		var a := Vector2(tile % 4, tile / 4) / TILES
		var u0 := a.x + (1.0 / TILES if mirror else 0.0)
		var u1 := a.x + (0.0 if mirror else 1.0 / TILES)
		var v1 := a.y + 1.0 / TILES
		v.append_array([foot - along, foot + along, foot + along + up, foot - along, foot + along + up, foot - along + up])
		uv.append_array([Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, a.y), Vector2(u0, v1), Vector2(u1, a.y), Vector2(u0, a.y)])
		for i in 6:
			n.append(Vector3.UP)
			uv2.append(Vector2.ZERO)

	# The finished mesh and its middle, or null when nothing grew here.
	func mesh() -> Dictionary:
		if v.is_empty():
			return {}
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for p in v:
			lo = lo.min(p)
			hi = hi.max(p)
		var centre := (lo + hi) * 0.5
		var moved := PackedVector3Array()
		moved.resize(v.size())
		for i in v.size():
			moved[i] = v[i] - centre
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = moved
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		m.surface_set_material(0, Depot6Trees.material())
		return {"mesh": m, "pos": centre, "radius": (hi - lo).length() * 0.5, "tris": v.size() / 3}

# One material for every tree, bush and tuft (#713): shaders/growth_photo.gdshader, pictures from tools/bake_photo_old.py.
static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/growth_photo.gdshader")
		_mat.set_shader_parameter("cards", load("res://textures/photo/growth_cards.png"))
		_mat.set_shader_parameter("bark", load("res://textures/photo/growth_bark.png"))
		_mat.set_shader_parameter("masks", load("res://textures/photo/wall_masks.png"))
	return _mat

## Where the torch's pool lies on the ground and how much of it is there (#1216, scripts/torch_ground.gd): the growth in it is lit on both sides.
static func pool(at: Vector3, share: float, look: Vector2) -> void:
	for m: ShaderMaterial in ([_mat] if _mat != null else []) + _twins:
		m.set_shader_parameter("pool", Vector3(at.x, at.z, share))
		m.set_shader_parameter("pool_look", look)

## The same material with other pictures on its cards (the pond's reeds). Made here, so that the torch's pool reaches it too.
static func twin(pictures: Texture2D) -> ShaderMaterial:
	var m := material().duplicate() as ShaderMaterial
	m.set_shader_parameter("cards", pictures)
	_twins.append(m)
	return m

# A tapered cylinder from a to b (radius r0 at a, r1 at b); trunks get 5 rings. mode = whose bark.
static func _limb(b: Batch, a: Vector3, to: Vector3, r0: float, r1: float, mode: int, seg: int, salt := 0.0) -> void:
	var d := to - a
	var ax := d.normalized()
	var ref := Vector3.RIGHT if absf(ax.x) < 0.9 else Vector3.UP
	var u := ax.cross(ref).normalized()
	var w := ax.cross(u)
	var rings := 5 if mode > 0 else 1
	var kind := Vector2(BIRCH if mode == BIRCH else LOCUST, fposmod(salt * 0.37 + a.z * 0.61, 1.0))
	var round_m := TAU * maxf(r0, 0.03)
	var prev_p: Array = []
	var prev_cen := a
	for j in rings + 1:
		var t := float(j) / rings
		var cen := a.lerp(to, t)
		var r := lerpf(r0, r1, t)
		var ps: Array = []
		for k in seg:
			var th := TAU * k / seg
			ps.append(cen + (u * cos(th) + w * sin(th)) * r)
		if j > 0:
			var y0 := a.y + d.length() * float(j - 1) / rings
			var y1 := a.y + d.length() * t
			for k in seg:
				var k2 := (k + 1) % seg
				var o: Vector3 = (prev_p[k] + prev_p[k2]) * 0.5 - prev_cen
				var x0 := round_m * k / seg
				var x1 := round_m * (k + 1) / seg
				b.tri(prev_p[k], prev_p[k2], ps[k], Vector2(x0, y0), Vector2(x1, y0), Vector2(x0, y1), o, kind)
				b.tri(prev_p[k2], ps[k2], ps[k], Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1), o, kind)
		prev_p = ps
		prev_cen = cen

# What the autumn left at the end of a branch: two crossed cards of twigs with a few leaves, hanging a little. (Six draws from r, as the
# old green balls took: every trunk and its collider stays where it was.)
static func _spray(b: Batch, at: Vector3, size: float, tile: int, r: RandomNumberGenerator) -> void:
	var yaw := r.randf() * PI
	var lean := Vector3(r.randf() - 0.5, 0.0, r.randf() - 0.5) * size
	var tall := size * (1.9 + r.randf() * 0.5)
	var wide := size * (1.2 + r.randf() * 0.3)
	var mirror := r.randf() < 0.5
	for k in 2:
		var a := yaw + k * PI * 0.5
		b.card(at - Vector3(0, tall * 0.42, 0) - lean * 0.5, Vector3(cos(a), 0.0, sin(a)) * wide, Vector3(0, tall, 0) + lean, SPRAY + tile, mirror != (k == 1))

static func _birch(b: Batch, x: float, z: float, r: RandomNumberGenerator, s: float) -> float:
	var h := (4.5 + r.randf() * 3.5) * s
	var lean := Vector3((r.randf() - 0.5) * 0.5, 1.0, (r.randf() - 0.5) * 0.5).normalized()
	var base := Vector3(x, Depot6Relief.at(x, z) - 0.05 * signf(Depot6Relief.at(x, z)), z)
	var top := base + lean * h
	_limb(b, base, top, 0.12 * s, 0.03 * s, BIRCH, 6, x)
	# a few thin branches from the upper half, and the odd spray of leaves left
	for i in 4 + int(r.randf() * 4.0):
		var from := base.lerp(top, 0.45 + r.randf() * 0.5)
		var a := r.randf() * TAU
		var o := (0.8 + r.randf() * 1.4) * s
		var to := from + Vector3(cos(a) * o, (0.3 + r.randf() * 0.9) * s, sin(a) * o)
		_limb(b, from, to, 0.035 * s, 0.01, THIN, 4)
		if r.randf() < 0.6:
			var size := (0.35 + r.randf() * 0.35) * s
			_spray(b, to + Vector3(0, -0.15, 0), size, 0 if r.randf() < 0.6 else 1, r)
	if r.randf() < 0.7:
		_spray(b, top, 0.5 * s, 0, r)
	return 0.12 * s

static func _robinia(b: Batch, x: float, z: float, r: RandomNumberGenerator, s: float) -> float:
	# a crooked trunk in three kinks, forking at the top
	var p := Vector3(x, Depot6Relief.at(x, z) - 0.05 * signf(Depot6Relief.at(x, z)), z)
	var pts: Array = [p]
	for i in 3:
		p = p + Vector3((r.randf() - 0.5) * 0.9 * s, (1.1 + r.randf() * 0.8) * s, (r.randf() - 0.5) * 0.9 * s)
		pts.append(p)
	for i in 3:
		_limb(b, pts[i], pts[i + 1], (0.17 - i * 0.04) * s, (0.13 - i * 0.04) * s, LOCUST, 6)
	var crown: Vector3 = pts[3]
	for i in 3 + int(r.randf() * 3.0):
		var a := r.randf() * TAU
		var ln := (1.3 + r.randf() * 1.6) * s
		var mid := crown + Vector3(cos(a) * ln * 0.5, (0.4 + r.randf() * 0.6) * s, sin(a) * ln * 0.5)
		var a2 := a + (r.randf() - 0.5)
		var a3 := a + (r.randf() - 0.5)
		var end := mid + Vector3(cos(a2) * ln * 0.6, (0.1 + r.randf() * 0.5) * s, sin(a3) * ln * 0.6)
		_limb(b, crown, mid, 0.07 * s, 0.05 * s, THIN, 5)
		_limb(b, mid, end, 0.05 * s, 0.015, THIN, 4)
		# thin, sparse foliage and a few hanging pods
		if r.randf() < 0.75:
			var size := (0.45 + r.randf() * 0.4) * s
			_spray(b, end, size, 2 if r.randf() < 0.5 else 3, r)
		for k in 2:
			if r.randf() < 0.5:
				continue
			var pod := end + Vector3((r.randf() - 0.5) * 0.6, -0.3 - r.randf() * 0.2, (r.randf() - 0.5) * 0.6)
			_limb(b, pod, pod + Vector3(0.03, -0.3, 0), 0.025, 0.02, THIN, 3)
	return 0.17 * s

# A dead shrub: a few crossed cards of bare twigs, growing out of the ground close together.
static func _shrub(b: Batch, x: float, z: float, r: RandomNumberGenerator, s: float) -> void:
	for i in 3 + int(r.randf() * 4.0):
		var at := Vector3(x + (r.randf() - 0.5) * 1.4 * s, (0.35 + r.randf() * 0.5) * s, z + (r.randf() - 0.5) * 1.4 * s)
		var size := (0.4 + r.randf() * 0.35) * s
		var tile := BUSH + int(r.randf() * 4.0)
		var yaw := r.randf() * PI
		var lean := Vector3(r.randf() - 0.5, 0.0, r.randf() - 0.5) * size * 0.5
		var tall := at.y + size * (0.9 + r.randf() * 0.4)
		var mirror := r.randf() < 0.5
		r.randf()  # keeps the draws in step: the trunks after this shrub stay where their colliders were
		for k in 2:
			var a := yaw + k * PI * 0.5
			b.card(Vector3(at.x, Depot6Relief.at(at.x, at.z) - 0.05, at.z), Vector3(cos(a), 0.0, sin(a)) * size * 1.15, Vector3(0, tall, 0) + lean, tile, mirror != (k == 1))
	# bare twigs sticking out of it
	for i in 4:
		var a := r.randf() * TAU
		var from := Vector3(x, Depot6Relief.at(x, z), z)
		_limb(b, from, from + Vector3(cos(a) * 0.9 * s, (1.0 + r.randf() * 0.9) * s, sin(a) * 0.9 * s), 0.025, 0.008, THIN, 3)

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
static func generate(groves: Array, env: Depot6TreesEnv, seed_ := SEED + 1, no := Callable()) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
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
			var at := _place(g, env, r, no)
			if at.x > 1e8:
				continue
			var s := 0.7 + r.randf() * 0.5
			var trunk := _birch(b, at.x, at.y, r, s) if r.randf() < float(g["mix"]) else _robinia(b, at.x, at.y, r, s)
			trunks.append([at.x, at.y, trunk + 0.05])
		for i in int(g["shrubs"]):
			var at2 := _place(g, env, r, no)
			if at2.x > 1e8:
				continue
			# One on the yard's slabs is still grown, into nothing: every draw after it stays where it was (#1275).
			var covers := Depot6OvergrownYard.shrub_covers_path(at2.x, at2.y)
			_shrub(Batch.new() if covers else b, at2.x, at2.y, r, 0.7 + r.randf() * 0.7)
			shrubs += 0 if covers else 1
	return {"cells": cells, "trunks": trunks, "shrubs": shrubs}

static func _place(g: Dictionary, env: Depot6TreesEnv, r: RandomNumberGenerator, no := Callable()) -> Vector2:
	for tries in 30:
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * float(g["rad"])
		var x: float = g["x"] + cos(a) * d
		var z: float = g["z"] + sin(a) * d
		if env.open(x, z) and not (no.is_valid() and no.call(x, z)):
			return Vector2(x, z)
	return Vector2(1e9, 1e9)

# Builds the groves into the trees zone: trunk colliders now, the meshes when the zone is finished.
static func build(zone: Depot6Zone, areas: Dictionary, trk: Dictionary, items: Array, holes: Array, spawn: Vector2) -> Dictionary:
	var env := Depot6TreesEnv.make(areas, trk, items, holes, spawn)
	var groves := plan(areas, trk, env)
	var out := generate(groves, env)
	var hills := GameData.load_data("depot6/relief")
	var more := generate(Depot6Relief.groves(), env, int(hills["groveSeed"]), Depot6Relief.no_tree(areas, hills["noTrees"]))  # the groves on the hills (#1147)
	for t in out["trunks"] + more["trunks"]:
		var y := Depot6Relief.at(t[0], t[1])
		zone.collider(t[0] - t[2], t[0] + t[2], maxf(y - 0.5, 0.0), y + TRUNK_TOP, t[1] - t[2], t[1] + t[2])
	var tris := 0
	for b: Batch in (out["cells"] as Dictionary).values() + (more["cells"] as Dictionary).values():
		var m := b.mesh()
		if m.is_empty():
			continue
		zone.custom_meshes.append(m)
		tris += b.v.size() / 3
	return {"groves": groves.size(), "trunks": out["trunks"].size(), "shrubs": out["shrubs"], "meshes": zone.custom_meshes.size(), "tris": tris, "more": more["trunks"]}
