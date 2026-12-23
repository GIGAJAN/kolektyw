# One mesh from simple shapes whose faces all lie on ONE painted sheet (#1050): one draw call per thing, however many pieces.
# Rects are pixels on the sheet. The frame `at` puts the next shapes; `wob` metres of seeded lean keeps corners from being square.
extends RefCounted

var at := Transform3D.IDENTITY
var wob := 0.0
var corners := 2.0  # how square lathe() turns: 2 = round, 4 = a tin with rounded corners, 8 = nearly a box
var rng := RandomNumberGenerator.new()
var _st := SurfaceTool.new()
var _px: float

func _init(sheet_px: int, rnd_seed: int) -> void:
	_px = float(sheet_px)
	rng.seed = rnd_seed
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)

static func skin(path: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.9
	m.metallic_specular = 0.12
	return m

func mesh(mat: Material) -> ArrayMesh:
	var out := _st.commit()
	out.surface_set_material(0, mat)
	return out

func put(parent: Node3D, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(mat)
	mi.material_override = mat
	parent.add_child(mi)
	return mi

# Turns the triangle so that it faces `out` (Godot: clockwise from the front).
func tri(p: Array, uv: Array, normals: Array, out: Vector3) -> void:
	var order := [0, 1, 2] if (p[1] - p[0]).cross(p[2] - p[0]).dot(out) < 0.0 else [0, 2, 1]
	for i: int in order:
		_st.set_normal((at.basis * (normals[i] as Vector3)).normalized())
		_st.set_uv((uv[i] as Vector2) / _px)
		_st.add_vertex(at * (p[i] as Vector3))

# Corners in turn, from the picture's top left round to its bottom left.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, r: Rect2, out: Vector3, normals: Array = []) -> void:
	if r.size.x > 1.0 and r.size.y > 1.0:
		r = r.grow(-0.5)
	var uv := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var n := normals
	if n.is_empty():
		var flat := (b - a).cross(d - a) + (d - c).cross(b - c)
		if flat.dot(out) < 0.0:
			flat = -flat
		n = [flat, flat, flat, flat]
	tri([a, b, c], [uv[0], uv[1], uv[2]], [n[0], n[1], n[2]], out)
	tri([a, c, d], [uv[0], uv[2], uv[3]], [n[0], n[2], n[3]], out)

# A piece of `r` that fits w x h metres at `ppm`, somewhere random in it, so two boards never show the same spot.
func part(r: Rect2, w: float, h: float, ppm: float) -> Rect2:
	var s := Vector2(minf(w * ppm, r.size.x), minf(h * ppm, r.size.y)).max(Vector2(2, 2))
	return Rect2(r.position + Vector2(rng.randf() * (r.size.x - s.x), rng.randf() * (r.size.y - s.y)), s)

# `faces`: one Rect2 for all sides (each takes its own piece of it at `ppm`), or {"top": Rect2, "side": ...} stretched over the face.
func box(size: Vector3, pos: Vector3, faces: Variant, rot := Vector3.ZERO, ppm := 900.0, taper := 1.0) -> void:
	var was := at
	at = at * Transform3D(Basis.from_euler(rot), pos)
	var h := size * 0.5
	var c := []
	for y: float in [1.0, -1.0]:
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var k := taper if y > 0.0 else 1.0
			c.append(Vector3(q.x * h.x * k, y * h.y, q.y * h.z * k) + Vector3(rng.randf_range(-wob, wob), rng.randf_range(-wob, wob), rng.randf_range(-wob, wob)))
	for f: Array in [["top", 0, 1, 2, 3, Vector3.UP, size.x, size.z], ["bottom", 7, 6, 5, 4, Vector3.DOWN, size.x, size.z], ["front", 3, 2, 6, 7, Vector3.BACK, size.x, size.y],
		["back", 1, 0, 4, 5, Vector3.FORWARD, size.x, size.y], ["left", 0, 3, 7, 4, Vector3.LEFT, size.z, size.y], ["right", 2, 1, 5, 6, Vector3.RIGHT, size.z, size.y]]:
		var r: Rect2
		if faces is Dictionary:
			var name: String = f[0]
			if not faces.has(name):
				name = "side" if faces.has("side") and name != "top" and name != "bottom" else "all"
				if not faces.has(name):
					continue
			r = faces[name] if not name in ["all"] else part(faces[name], f[6], f[7], ppm)
		else:
			r = part(faces, f[6], f[7], ppm)
		quad(c[f[1]], c[f[2]], c[f[3]], c[f[4]], r, f[5])
	at = was

# A turned shape: `profile` = [radius, height] from the top down; the picture goes once round (x) and down the profile (y).
# `lid` / `under` close it with a round piece cut out of a square picture; `flat`: that picture is laid on from above instead. dent: metres the wall gives way, by place.
func lathe(profile: Array, sides: int, r: Rect2, lid := Rect2(), under := Rect2(), dent := 0.0, squash := Vector2.ONE, flat := Rect2()) -> void:
	var length := 0.0
	var down := [0.0]
	for i in range(1, profile.size()):
		length += Vector2(profile[i][0], profile[i][1]).distance_to(Vector2(profile[i - 1][0], profile[i - 1][1]))
		down.append(length)
	r = r.grow(-0.5)
	var ring := []
	var turn := rng.randf() * TAU if corners <= 2.0 else TAU / sides * 0.5
	for i in profile.size():
		var row := []
		for s in sides + 1:
			var a := turn + TAU * (s % sides) / sides
			var q := float(profile[i][0])
			if corners > 2.0:
				q /= pow(pow(absf(cos(a)), corners) + pow(absf(sin(a)), corners), 1.0 / corners)
			q += dent * sin(a * 2.0 + turn * 7.0 + float(profile[i][1]) * 23.0) * minf(1.0, q * 40.0)
			row.append(Vector3(cos(a) * q * squash.x, profile[i][1], sin(a) * q * squash.y))
		ring.append(row)
	for i in profile.size() - 1:
		var slope := Vector2(float(profile[i][1]) - float(profile[i + 1][1]), float(profile[i + 1][0]) - float(profile[i][0]))  # outward, up
		for s in sides:
			var p := [ring[i][s], ring[i][s + 1], ring[i + 1][s + 1], ring[i + 1][s]]
			var n := []
			for v: int in [0, 1, 1, 0]:
				var a := turn + TAU * (s + v) / sides
				n.append(Vector3(cos(a) * slope.x, slope.y, sin(a) * slope.x))
			var y0: float = r.position.y + r.size.y * float(down[i]) / length
			var y1: float = r.position.y + r.size.y * float(down[i + 1]) / length
			var x0 := r.end.x - r.size.x * s / sides  # from right to left, so words read right from outside
			var x1 := r.end.x - r.size.x * (s + 1) / sides
			var uv := [Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]
			var out: Vector3 = n[0] + n[1]
			if flat.size.x > 0.0:
				for k in 4:
					uv[k] = flat.get_center() + Vector2(p[k].x, p[k].z) / float(profile[-1][0]) * (flat.size * 0.5 - Vector2.ONE)
			if (p[0] as Vector3).distance_squared_to(p[1]) > 1e-12:
				tri([p[0], p[1], p[2]], [uv[0], uv[1], uv[2]], [n[0], n[1], n[2]], out)
			if (p[3] as Vector3).distance_squared_to(p[2]) > 1e-12:
				tri([p[0], p[2], p[3]], [uv[0], uv[2], uv[3]], [n[0], n[2], n[3]], out)
	for e: Array in [[lid, 0, Vector3.UP], [under, profile.size() - 1, Vector3.DOWN]]:
		if (e[0] as Rect2).size.x > 0.0:
			_fan(ring[e[1]], e[0], e[2])

func _fan(row: Array, r: Rect2, out: Vector3) -> void:
	var c := r.get_center()
	var mid := Vector3.ZERO
	var most := 0.0001
	for v: Vector3 in row:
		mid += v / row.size()
	for v: Vector3 in row:
		most = maxf(most, Vector2(v.x, v.z).length())
	mid = Vector3(0, mid.y, 0)
	var spot := func(v: Vector3) -> Vector2: return c + Vector2(v.x, v.z) / most * (r.size * 0.5 - Vector2.ONE)
	for s in row.size() - 1:
		tri([mid, row[s], row[s + 1]], [c, spot.call(row[s]), spot.call(row[s + 1])], [out, out, out], out)

# The same, lying along x (top of the profile towards +x), for pipes and bottles laid down.
func along(from: Vector3, to: Vector3) -> Transform3D:
	var y := (to - from).normalized()
	var x := (Vector3.FORWARD if absf(y.y) > 0.9 else Vector3.UP).cross(y).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), from)

func rod(from: Vector3, to: Vector3, radius: float, r: Rect2, sides := 6, lid := Rect2(), to_radius := -1.0) -> void:
	var was := at
	at = at * along(from, to)
	lathe([[to_radius if to_radius >= 0.0 else radius, from.distance_to(to)], [radius, 0.0]], sides, r, lid, lid)
	at = was

# A bent tube through `pts`: hoses, cords, handles.
func tube(pts: Array, radius: float, r: Rect2, sides := 5) -> void:
	var rows := []
	var side := Vector3.ZERO
	for i in pts.size():
		var d := ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		if side == Vector3.ZERO:
			side = (Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).cross(d)
		side = (side - d * side.dot(d)).normalized()
		var up := d.cross(side)
		var row := []
		for s in sides + 1:
			var a := TAU * s / sides
			row.append(side * cos(a) + up * sin(a))
		rows.append(row)
	r = r.grow(-0.5)
	for i in pts.size() - 1:
		for s in sides:
			var n := [rows[i][s], rows[i + 1][s], rows[i + 1][s + 1], rows[i][s + 1]]
			var p := [pts[i] + n[0] * radius, pts[i + 1] + n[1] * radius, pts[i + 1] + n[2] * radius, pts[i] + n[3] * radius]
			var x0 := r.position.x + r.size.x * i / (pts.size() - 1)
			var x1 := r.position.x + r.size.x * (i + 1) / (pts.size() - 1)
			var y0 := r.position.y + r.size.y * s / sides
			var y1 := r.position.y + r.size.y * (s + 1) / sides
			var out: Vector3 = n[0] + n[2]
			tri([p[0], p[1], p[2]], [Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1)], [n[0], n[1], n[2]], out)
			tri([p[0], p[2], p[3]], [Vector2(x0, y0), Vector2(x1, y1), Vector2(x0, y1)], [n[0], n[2], n[3]], out)

# A curve through a few points, for tube().
static func bend(pts: Array, steps := 4) -> Array:
	var c := Curve3D.new()
	for i in pts.size():
		var t := ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)) / 6.0
		c.add_point(pts[i], -t, t)
	var out := []
	for i in (pts.size() - 1) * steps + 1:
		out.append(c.samplef(float(i) / steps))
	return out

# A flat outline (x, y) pushed out to `depth` along z, centred. The picture's height is the outline's height.
func slab(outline: PackedVector2Array, depth: float, face: Rect2, edge: Rect2, both := true) -> void:
	var lo := outline[0]
	var hi := outline[0]
	for q in outline:
		lo = lo.min(q)
		hi = hi.max(q)
	var f := face.grow(-0.5)
	var spot := func(q: Vector2) -> Vector2: return f.position + Vector2((q.x - lo.x) / (hi.x - lo.x), (hi.y - q.y) / (hi.y - lo.y)) * f.size
	var idx := Geometry2D.triangulate_polygon(outline)
	for z: float in ([1.0, -1.0] if both else [1.0]):
		for i in range(0, idx.size(), 3):
			var p := []
			var uv := []
			for k in 3:
				var q := outline[idx[i + k]]
				p.append(Vector3(q.x, q.y, z * depth * 0.5))
				uv.append(spot.call(q))
			var n := Vector3(0, 0, z)
			tri(p, uv, [n, n, n], n)
	var turn := signf(_area(outline))
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var d := (b - a) * turn
		var n := Vector3(d.y, -d.x, 0)
		quad(Vector3(a.x, a.y, -depth * 0.5), Vector3(b.x, b.y, -depth * 0.5), Vector3(b.x, b.y, depth * 0.5), Vector3(a.x, a.y, depth * 0.5), part(edge, a.distance_to(b), depth, 900.0), n)

static func _area(o: PackedVector2Array) -> float:
	var s := 0.0
	for i in o.size():
		s += o[i].cross(o[(i + 1) % o.size()])
	return s

# A net of points [rows][columns], seen from the `out` side and, if `both`, from behind too: rags, bent tin.
func grid(net: Array, r: Rect2, out: Vector3, both := true) -> void:
	r = r.grow(-0.5)
	var rows := net.size() - 1
	var cols: int = (net[0] as Array).size() - 1
	for i in rows:
		for k in cols:
			var part_of := Rect2(r.position + r.size * Vector2(float(k) / cols, float(i) / rows), r.size / Vector2(cols, rows)).grow(0.5)
			quad(net[i][k], net[i][k + 1], net[i + 1][k + 1], net[i + 1][k], part_of, out)
			if both:
				quad(net[i][k], net[i][k + 1], net[i + 1][k + 1], net[i + 1][k], part_of, -out)

# A skin over closed rings of points (each the same number, in turn): forged and cast shapes. x of the picture runs round, y from
# ring to ring (`flip`: the other way round). Flat faces, as a hammer leaves them.
func loft(rings: Array, r: Rect2, flip := false) -> void:
	r = r.grow(-0.5)
	var n: int = (rings[0] as Array).size()
	var share := [0.0]
	for k in n:
		share.append(share[k] + (rings[0][k] as Vector3).distance_to(rings[0][(k + 1) % n]))
	for i in rings.size() - 1:
		var mid := Vector3.ZERO
		for k in n:
			mid += ((rings[i][k] as Vector3) + rings[i + 1][k]) / (2.0 * n)
		var axis: Vector3 = Vector3.ZERO
		for k in n:
			axis += ((rings[i + 1][k] as Vector3) - rings[i][k]) / n
		var way := 0.0  # which side of an edge is outside, also where the shape is hollow
		for k in n:
			var e: Vector3 = rings[i][(k + 1) % n] - rings[i][k]
			way += e.cross(axis).dot((rings[i][k] as Vector3) + e * 0.5 - mid + axis * 0.5)
		for k in n:
			var a: Vector3 = rings[i][k]
			var b: Vector3 = rings[i][(k + 1) % n]
			var x0: float = r.position.x + r.size.x * share[k] / share[n]
			var x1: float = r.position.x + r.size.x * share[k + 1] / share[n]
			if flip:
				x0 = r.end.x + r.position.x - x0
				x1 = r.end.x + r.position.x - x1
			var y := r.size.y / (rings.size() - 1)
			quad(a, b, rings[i + 1][(k + 1) % n], rings[i + 1][k], Rect2(x0, r.position.y + y * i, x1 - x0, y), (b - a).cross(axis) * signf(way))

# Closes a ring lying flat; the picture is its box from above.
func cap(ring: Array, r: Rect2, out: Vector3) -> void:
	var lo := Vector2.INF
	var hi := -Vector2.INF
	var flat := PackedVector2Array()
	for v: Vector3 in ring:
		var q := Vector2(v.x, v.z)
		flat.append(q)
		lo = lo.min(q)
		hi = hi.max(q)
	r = r.grow(-0.5)
	var idx := Geometry2D.triangulate_polygon(flat)
	for i in range(0, idx.size(), 3):
		var p := []
		var uv := []
		for k in 3:
			p.append(ring[idx[i + k]])
			uv.append(r.position + (flat[idx[i + k]] - lo) / (hi - lo) * r.size)
		tri(p, uv, [out, out, out], out)
