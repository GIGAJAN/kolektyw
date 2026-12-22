# Building blocks for small things made in code (#681): flat pieces, boxes, bars, turned parts and flat hands, each wearing a
# baked picture with hard pixels. A picture is one whole surface; `r` = the part of it a piece shows.
extends RefCounted

static var _mats := {}

static func mat(path: String, cut := false) -> StandardMaterial3D:
	if not _mats.has(path):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(path)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.roughness = 0.9
		m.metallic_specular = 0.1
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if cut:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
		_mats[path] = m
	return _mats[path]

# Something that shines by itself (a flame, a lit tube).
static func glow(c: Color, tex: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func st() -> SurfaceTool:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	return s

static func done(s: SurfaceTool, m: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(mi)
	return mi

# One triangle, wound so that its front is where the normal points; each corner = [place, uv, normal].
static func tri(s: SurfaceTool, a: Array, b: Array, c: Array) -> void:
	var out: Vector3 = a[2] + b[2] + c[2]
	for v: Array in ([a, b, c] if (c[0] - a[0]).cross(b[0] - a[0]).dot(out) > 0.0 else [a, c, b]):
		s.set_normal(v[2])
		s.set_uv(v[1])
		s.add_vertex(v[0])

# Four corners in order round the piece.
static func four(s: SurfaceTool, p: Array) -> void:
	tri(s, p[0], p[1], p[2])
	tri(s, p[0], p[2], p[3])

const ROUND := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]

# `o` = its top-left corner as seen, `u` along the picture, `v` down the picture.
static func face(s: SurfaceTool, o: Vector3, u: Vector3, v: Vector3, r := Rect2(0, 0, 1, 1)) -> void:
	var n := v.cross(u).normalized()
	four(s, ROUND.map(func(k: Vector2) -> Array: return [o + u * k.x + v * k.y, r.position + r.size * k, n]))

static func quad(m: Material, o: Vector3, u: Vector3, v: Vector3, parent: Node3D, r := Rect2(0, 0, 1, 1)) -> MeshInstance3D:
	var s := st()
	face(s, o, u, v, r)
	return done(s, m, parent)

# The top shows `r`, the sides take strips of it along the edge they touch, so a stain runs over the edge.
static func box(m: Material, c: Vector3, z: Vector3, parent: Node3D, r := Rect2(0, 0, 1, 1), turn := Vector3.ZERO) -> MeshInstance3D:
	var s := st()
	var h := z * 0.5
	var a := r.position
	var e := r.size
	var deep := minf(1.0, z.y / z.z) * e.y
	var wide := minf(1.0, z.y / z.x) * e.x
	face(s, Vector3(-h.x, h.y, -h.z), Vector3(z.x, 0, 0), Vector3(0, 0, z.z), r)
	face(s, Vector3(-h.x, -h.y, h.z), Vector3(z.x, 0, 0), Vector3(0, 0, -z.z), r)
	face(s, Vector3(-h.x, h.y, h.z), Vector3(z.x, 0, 0), Vector3(0, -z.y, 0), Rect2(a + Vector2(0, e.y - deep), Vector2(e.x, deep)))
	face(s, Vector3(h.x, h.y, -h.z), Vector3(-z.x, 0, 0), Vector3(0, -z.y, 0), Rect2(a, Vector2(e.x, deep)))
	for side: float in [-1.0, 1.0]:
		var u0 := a.x if side < 0.0 else a.x + e.x
		four(s, ROUND.map(func(k: Vector2) -> Array:
			return [Vector3(h.x * side, h.y - z.y * k.y, -h.z + z.z * k.x), Vector2(u0 - side * wide * k.y, a.y + e.y * k.x), Vector3(side, 0, 0)]))
	var mi := done(s, m, parent)
	mi.position = c
	mi.rotation_degrees = turn
	return mi

# A square bar from a to b.
static func bar(m: Material, a: Vector3, b: Vector3, thick: float, parent: Node3D, r := Rect2(0, 0, 1, 1)) -> MeshInstance3D:
	var s := st()
	var d := b - a
	var x := d.cross(Vector3.BACK if absf(d.normalized().z) < 0.9 else Vector3.UP).normalized() * thick * 0.5
	var y := x.cross(d).normalized() * thick * 0.5
	var ring := [x + y, y - x, -x - y, x - y]
	for i in 4:
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % 4]
		var n := (p + q).normalized()
		four(s, ROUND.map(func(k: Vector2) -> Array:
			return [p.lerp(q, k.x) + a + d * k.y, r.position + r.size * Vector2((i + k.x) * 0.25, k.y), n]))
	return done(s, m, parent)

# Turned on a lathe round +z. `rings` = [z, radius]; the picture goes round once (u) and from the first ring to the last (v).
static func turned(m: Material, rings: Array, sides: int, parent: Node3D, r := Rect2(0, 0, 1, 1)) -> MeshInstance3D:
	var s := st()
	var long := 0.0
	var along := [0.0]
	for i in rings.size() - 1:
		long += Vector2(rings[i][0], rings[i][1]).distance_to(Vector2(rings[i + 1][0], rings[i + 1][1]))
		along.append(long)
	for i in rings.size() - 1:
		var slope := Vector2(rings[i][1] - rings[i + 1][1], rings[i + 1][0] - rings[i][0]).normalized()  # (z, outwards)
		for j in sides:
			four(s, ROUND.map(func(k: Vector2) -> Array:
				var ang := TAU * (j + k.x) / sides
				var out := Vector3(cos(ang), sin(ang), 0.0)
				var ring: Array = rings[i + int(k.y)]
				return [out * float(ring[1]) + Vector3.BACK * float(ring[0]), r.position + r.size * Vector2((j + k.x) / sides, along[i + int(k.y)] / long),
					(out * slope.y + Vector3.BACK * slope.x).normalized()]))
	return done(s, m, parent)

# A flat piece cut to an outline (x right, y up) facing +z; `area` = what of the outline's plane the picture covers.
static func cut(m: Material, outline: PackedVector2Array, z: float, area: Rect2, parent: Node3D, back := false) -> MeshInstance3D:
	var s := st()
	var corners := Array(outline).map(func(p: Vector2) -> Array:
		var uv := Vector2((p.x - area.position.x) / area.size.x, 1.0 - (p.y - area.position.y) / area.size.y)
		return [Vector3(p.x, p.y, z), Vector2(1.0 - uv.x, uv.y) if back else uv, Vector3.FORWARD if back else Vector3.BACK])
	var order := Geometry2D.triangulate_polygon(outline)
	for i in range(0, order.size(), 3):
		tri(s, corners[order[i]], corners[order[i + 1]], corners[order[i + 2]])
	return done(s, m, parent)

# Everything under `top` that never moves becomes one mesh per material (fewer draw calls); `moving` = nodes to leave alone.
static func merge(top: Node3D, moving: Array) -> void:
	var by := {}
	for mi: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false):
		if moving.any(func(n: Node) -> bool: return n == mi or n.is_ancestor_of(mi)):
			continue
		var key := [mi.material_override, mi.cast_shadow]
		if not by.has(key):
			by[key] = []
		by[key].append(mi)
	for key: Array in by:
		if by[key].size() < 2:
			continue
		var s := SurfaceTool.new()
		for mi: MeshInstance3D in by[key]:
			var t := mi.transform
			var up := mi.get_parent() as Node3D
			while up != top:
				t = up.transform * t
				up = up.get_parent() as Node3D
			s.append_from(mi.mesh, 0, t)
			mi.free()
		done(s, key[0], top).cast_shadow = key[1]

static func round_outline(radius: float, sides: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in sides:
		out.append(Vector2.from_angle(TAU * i / sides) * radius)
	return out

static func node(parent: Node3D, pos: Vector3, turn := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = turn
	parent.add_child(n)
	return n

static func lamp(parent: Node3D, pos: Vector3, c: Color, cfg: Dictionary) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = float(cfg["energy"])
	l.omni_range = float(cfg["range"])
	l.light_specular = 0.0
	l.position = pos
	l.visible = false
	parent.add_child(l)
	return l
