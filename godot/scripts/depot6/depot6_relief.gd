# Hills and scarps of depot 6 (#1147): a few patches where the ground rises above the flat floor of the map. at(x, z) is the one answer
# to "how high is the ground here"; the mesh, the collider, the trees, the grass and the loose things all ask it. The ground is only ever
# raised, never dug: the old floor stays below, so everything that counts on y 0 elsewhere is untouched. Heights are kept on a grid
# and read back over the same two triangles per square that you walk on, so nothing floats or sinks. Numbers: data/depot6/relief.json.
# Only while depot 6 is being built or stands (`on`): the trees and the grass are used by other places too.
class_name Depot6Relief
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

# One patch as a grid: heights at the corners of the squares, row by row (x runs fastest).
class Patch:
	var rect := Rect2()
	var cell := 0.5
	var nx := 0
	var nz := 0
	var h := PackedFloat32Array()
	var pond := {}  # not empty: the flat floor is cut out under this patch and its ground goes below 0

	func at(x: float, z: float) -> float:
		var fx := (x - rect.position.x) / cell
		var fz := (z - rect.position.y) / cell
		if fx < 0.0 or fz < 0.0 or fx > nx - 1 or fz > nz - 1:
			return 0.0
		var i := mini(int(fx), nx - 2)
		var j := mini(int(fz), nz - 2)
		var u := fx - i
		var v := fz - j
		var k := j * nx + i
		if u >= v:  # the square is cut from its low corner to its high one, see mesh()
			return h[k] + (h[k + 1] - h[k]) * u + (h[k + nx + 1] - h[k + 1]) * v
		return h[k] + (h[k + nx + 1] - h[k + nx]) * u + (h[k + nx] - h[k]) * v

static var on := false
static var _patches: Array[Patch] = []

static func start() -> void:
	if _patches.is_empty():
		var d := GameData.load_data("depot6/relief")
		for p: Dictionary in d["patches"]:
			_patches.append(_grid(p, d))
	on = true

static func clear() -> void:
	on = false
	_patches = []

# Where the flat floor of the map must be cut out: under the ponds.
static func holes() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for p in _patches:
		if not p.pond.is_empty():
			out.append(p.rect)
	return out

# How deep the water stands at x, z (0 = dry ground).
static func water(x: float, z: float) -> float:
	if on:
		for p in _patches:
			if not p.pond.is_empty() and p.rect.has_point(Vector2(x, z)):
				return maxf(float(p.pond["water"]) - p.at(x, z), 0.0)
	return 0.0

static func at(x: float, z: float) -> float:
	if on:
		for p in _patches:
			if p.rect.has_point(Vector2(x, z)):
				return p.at(x, z)
	return 0.0

# Steepness of the ground in degrees.
static func slope(x: float, z: float) -> float:
	var e := 0.3
	return rad_to_deg(atan(Vector2(at(x + e, z) - at(x - e, z), at(x, z + e) - at(x, z - e)).length() / (2.0 * e)))

static func _grid(p: Dictionary, d: Dictionary) -> Patch:
	var o := Patch.new()
	var r: Array = p["rect"]
	o.cell = float(d["cell"])
	o.pond = p.get("pond", {})
	o.nx = int(round((float(r[2]) - float(r[0])) / o.cell)) + 1
	o.nz = int(round((float(r[3]) - float(r[1])) / o.cell)) + 1
	o.rect = Rect2(r[0], r[1], (o.nx - 1) * o.cell, (o.nz - 1) * o.cell)
	var n := FastNoiseLite.new()
	n.seed = int(d["seed"])
	n.frequency = 1.0
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	var ro: Dictionary = d["rough"]
	o.h.resize(o.nx * o.nz)
	for j in o.nz:
		for i in o.nx:
			var q := o.rect.position + Vector2(i, j) * o.cell
			var w := q / float(ro["wander_m"])
			var s := q + Vector2(n.get_noise_2d(w.x, w.y), n.get_noise_2d(w.x + 40.0, w.y - 25.0)) * float(ro["wander"])
			var y := 0.0
			for hl: Array in p["hills"]:
				y = _join(y, _hill(hl, s))
			for sc: Dictionary in p["scarps"]:
				y = _join(y, _scarp(sc, s))
			var l := q / float(ro["lumps_m"])
			y *= 1.0 + float(ro["lumps"]) * n.get_noise_2d(l.x - 90.0, l.y)
			if not o.pond.is_empty():
				y = _pond(o.pond, q, n)
			var rim := minf(minf(q.x - o.rect.position.x, o.rect.end.x - q.x), minf(q.y - o.rect.position.y, o.rect.end.y - q.y))
			y *= smoothstep(0.0, 1.0, rim / float(p["fade"]))
			o.h[j * o.nx + i] = y if absf(y) > 0.004 else 0.0
	if not o.pond.is_empty():
		_settle(o, float(o.pond["steepest"]))
	return o

# Two hills that touch: the higher one counts, with the crease between them filled in a little.
static func _join(a: float, b: float) -> float:
	return maxf(a, b) + 0.35 * minf(a, b) * (1.0 - absf(a - b) / maxf(maxf(a, b), 0.001))

# A hollow with a bank all round, level at the bottom. Its shore is no oval: lobes push it out into bays and in as tongues of land, two
# waves fray it, and the bank is steep here and a shallow marsh there.
static func _pond(p: Dictionary, q: Vector2, n: FastNoiseLite) -> float:
	var c: Array = p["at"]
	var r: Array = p["r"]
	var l := (q - Vector2(c[0], c[1])).rotated(-deg_to_rad(p["deg"]))
	var inside := (1.0 - Vector2(l.x / float(r[0]), l.y / float(r[1])).length()) * minf(r[0], r[1])  # metres from the shore, inwards
	for b: Array in p["lobes"]:
		inside += float(b[3]) * (0.5 + 0.5 * cos(PI * minf(q.distance_to(Vector2(b[0], b[1])) / float(b[2]), 1.0)))
	for f: Array in p["fray"]:
		inside += float(f[0]) * 1.4 * n.get_noise_2d(q.x / float(f[1]) + 13.0, q.y / float(f[1]) - 7.0)
	var k: Array = p["bank"]
	var t := clampf(0.5 + n.get_noise_2d(q.x / float(k[2]) - 31.0, q.y / float(k[2]) + 5.0), 0.0, 1.0)
	return -float(p["depth"]) * _ramp(inside / lerpf(k[0], k[1], t))

# Earth slides down a bank steeper than `deg`: no corner lies lower under its neighbours than that slope allows, so whatever the lobes make
# of the shore, you can climb out everywhere.
static func _settle(o: Patch, deg: float) -> void:
	var fall := tan(deg_to_rad(deg)) * o.cell
	for back: bool in [false, true, false, true]:
		var s := -1 if back else 1
		for m in o.h.size():
			var k := o.h.size() - 1 - m if back else m
			var i := k % o.nx
			var j := k / o.nx
			for d: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1)]:
				var a := i + d.x * s
				var b := j + d.y * s
				if a >= 0 and b >= 0 and a < o.nx and b < o.nz:
					o.h[k] = maxf(o.h[k], o.h[b * o.nx + a] - fall * (1.414 if d.x * d.y != 0 else 1.0))

static func _hill(hl: Array, q: Vector2) -> float:
	var l := (q - Vector2(hl[0], hl[1])).rotated(-deg_to_rad(hl[4]))
	return float(hl[5]) * (0.5 + 0.5 * cos(PI * minf(Vector2(l.x / float(hl[2]), l.y / float(hl[3])).length(), 1.0)))

# Straight in the middle, rounded at foot and crest: 0 at 0, 1 at 1, never steeper than 1.25.
static func _ramp(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	if t < 0.2:
		return 3.125 * t * t
	if t > 0.8:
		return 1.0 - 3.125 * (1.0 - t) * (1.0 - t)
	return 0.125 + 1.25 * (t - 0.2)

static func _scarp(sc: Dictionary, q: Vector2) -> float:
	var pts: Array = sc["pts"]
	var best := INF
	var side := 0.0
	var walked := 0.0
	var along := 0.0
	for i in range(1, pts.size()):
		var a := Vector2(pts[i - 1][0], pts[i - 1][1])
		var b := Vector2(pts[i][0], pts[i][1])
		var c := Geometry2D.get_closest_point_to_segment(q, a, b)
		var dist := c.distance_to(q)
		if dist < best:
			best = dist
			side = (b - a).normalized().cross(q - a)
			along = walked + a.distance_to(c)
		walked += a.distance_to(b)
	# the line is the crest: the steep side falls away on the left (+), the long back on the right
	var y := _ramp(1.0 - best / float(sc["steep"])) if side > 0.0 else 0.5 + 0.5 * cos(PI * minf(best / float(sc["back"]), 1.0))
	var ends := float(sc["ends"])
	return float(sc["h"]) * y * smoothstep(0.0, ends, along) * smoothstep(0.0, ends, walked - along)

# The raised ground: one mesh and one collider per patch, both from the same triangles; squares that stay on the floor are left out.
static func build(zone: Depot6Zone, parent: Node3D, material: Material) -> Dictionary:
	var tris := 0
	var top := 0.0
	var body := StaticBody3D.new()
	body.name = "Relief"
	parent.add_child(body)
	for p in _patches:
		var v := PackedVector3Array()
		var nn := PackedVector3Array()
		for j in p.nz - 1:
			for i in p.nx - 1:
				var k := j * p.nx + i
				if p.pond.is_empty() and p.h[k] + p.h[k + 1] + p.h[k + p.nx] + p.h[k + p.nx + 1] <= 0.0:
					continue
				var c := [_corner(p, i, j), _corner(p, i + 1, j), _corner(p, i + 1, j + 1), _corner(p, i, j + 1)]
				for t: int in [0, 1, 2, 0, 2, 3]:  # clockwise seen from above: the front side in Godot
					v.append(c[t])
				for t: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
					nn.append(_normal(p, t.x, t.y))
		if v.is_empty():
			continue
		for q in v:
			top = maxf(top, q.y)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = nn
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		m.surface_set_material(0, material)
		zone.custom_meshes.append({"mesh": m, "pos": Vector3.ZERO, "radius": 0.0, "tris": v.size() / 3, "name": "Relief"})
		tris += v.size() / 3
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(v)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
	return {"tris": tris, "top": top, "patches": _patches.size()}

static func _corner(p: Patch, i: int, j: int) -> Vector3:
	return Vector3(p.rect.position.x + i * p.cell, p.h[j * p.nx + i], p.rect.position.y + j * p.cell)

static func _normal(p: Patch, i: int, j: int) -> Vector3:
	var x0 := _corner(p, maxi(i - 1, 0), j)
	var x1 := _corner(p, mini(i + 1, p.nx - 1), j)
	var z0 := _corner(p, i, maxi(j - 1, 0))
	var z1 := _corner(p, i, mini(j + 1, p.nz - 1))
	return (z1 - z0).cross(x1 - x0).normalized()

# Bare earth on the steep faces, on the ground map (after everything else is on it).
static func paint(p: Depot6GroundMap.Painter) -> void:
	if not on:
		return
	var ba: Dictionary = GameData.load_data("depot6/relief")["bare"]
	var im: Image = p.imgs["dirt"]
	for pt in _patches:
		var px := p.px(pt.rect.position.x, pt.rect.position.y, pt.rect.end.x, pt.rect.end.y)
		for y in range(px.position.y, px.end.y):
			for x in range(px.position.x, px.end.x):
				var q := p.org + (Vector2(x, y) + Vector2(0.5, 0.5)) / p.res
				if is_zero_approx(pt.at(q.x, q.y)):
					continue
				var w := 0.85 * smoothstep(float(ba["from"]), float(ba["to"]), slope(q.x, q.y))
				if w > im.get_pixel(x, y).r:
					im.set_pixel(x, y, Color(w, w, w))

# The extra groves: like the others, but off the things on the old allotments too.
static func groves() -> Array:
	var d := GameData.load_data("depot6/relief")
	return (d["groves"] as Array).map(func(g: Dictionary) -> Dictionary:
		var o := g.duplicate()
		o["strict"] = false
		return o)

# Where no tree of these groves may stand, as a question: call(x, z). On the meadow west of the station only the usual rules hold;
# round the pond also its water and paths (#1155), from the garages north also the beds and paths, the guards' beats, and the wrecks and stacks (#1154).
static func no_tree(areas: Dictionary, no: Dictionary) -> Callable:
	var plots := Depot6WildPlots.blocked(areas)
	var beats := beats()
	var wrecks := footprints(Depot6Wrecks.solids())
	var band: Array = no["band"]
	return func(x: float, z: float) -> bool:
		if z <= 77.0:
			return Depot6Pond.no_tree(x, z)
		if z <= float(band[0]):
			return plots.call(x, z, 0.8)
		var q := Vector2(x, z)
		return z < float(band[1]) or plots.call(x, z, float(no["path"])) or off_beats(beats, q) < float(no["beat"]) or off_boxes(wrecks, q) < float(no["wreck"])

# Every guard's walk as pairs of points.
static func beats() -> Array:
	var out := []
	for g: Dictionary in GameData.load_data("depot6/guards")["pois"]:
		var ro: Array = g["route"]
		for i in ro.size():
			var to: Dictionary = ro[(i + 1) % ro.size()]
			out.append([Vector2(ro[i]["x"], ro[i]["z"]), Vector2(to["x"], to["z"])])
	return out

static func off_beats(list: Array, q: Vector2) -> float:
	var best := INF
	for b: Array in list:
		best = minf(best, Geometry2D.get_closest_point_to_segment(q, b[0], b[1]).distance_to(q))
	return best

# Solids {xf, size} seen from above: [turn back to its own axes, half its size].
static func footprints(solids: Array) -> Array:
	return solids.map(func(s: Dictionary) -> Array: return [(s["xf"] as Transform3D).affine_inverse(), (s["size"] as Vector3) * 0.5])

static func off_boxes(list: Array, q: Vector2) -> float:
	var best := INF
	for b: Array in list:
		var l: Vector3 = (b[0] as Transform3D) * Vector3(q.x, 0.0, q.y)
		best = minf(best, Vector2(maxf(absf(l.x) - b[1].x, 0.0), maxf(absf(l.z) - b[1].z, 0.0)).length())
	return best
