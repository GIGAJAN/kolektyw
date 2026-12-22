# The game's own vehicle models (raid_vehicle.gd) made ready to be looked at from close by (#687): the same parts in the same
# places, but as one mesh with one whole painted picture (garage_yard_art.gd), big boxes with softened edges and a leaning cabin.
# A picture holds the vehicle's side, front, top and back (see place()); every point takes the pixel that lies straight behind it.
extends RefCounted

const Raid := preload("res://scripts/raid_vehicle.gd")

# l, h, w = metres the pictures cover (length, height, width; w 0 = only the side). soft = radius of the big boxes' edges.
# door = the driver's door on the side picture (x, y from the ground). screen = where the price card leans [x, y, z, lean in degrees].
# roof = where the sack lies. lamps = [x, y, z, half size].
const KINDS := {
	"car": {"l": 4.4, "h": 1.6, "w": 1.8, "soft": 0.07, "door": Rect2(-0.18, 0.36, 0.9, 1.04), "side": 0.845, "screen": Vector4(0.74, 1.22, 0.3, 36.0), "roof": Vector3(-0.25, 1.5, 0.0), "lamps": Vector4(2.1, 0.7, 0.6, 0.075)},
	"van": {"l": 4.6, "h": 2.3, "w": 2.1, "soft": 0.3, "door": Rect2(0.98, 0.72, 0.78, 1.18), "side": 0.945, "screen": Vector4(2.1, 1.62, 0.4, 14.0), "roof": Vector3(0.1, 2.06, 0.1), "lamps": Vector4(2.2, 1.0, 0.62, 0.09)},
	"bike": {"l": 2.1, "h": 1.1, "w": 0.0, "soft": 0.0, "roof": Vector3(-0.72, 0.64, -0.07), "lamps": Vector4(0.6, 0.8, 0.0, 0.05)},
}

# Where a point of the vehicle is on its picture, in metres. `face`: 0 side, 1 front, 2 top, 3 back.
static func place(k: Dictionary, p: Vector3, face: int) -> Vector2:
	var l: float = k["l"]
	var h: float = k["h"]
	var w: float = k["w"]
	match face:
		1:
			return Vector2(l + w * 0.5 - p.z, h - p.y)
		2:
			return Vector2(l * 0.5 + p.x, h + w * 0.5 + p.z)
		3:
			return Vector2(l + w * 0.5 + p.z, h * 2.0 - p.y)
	return Vector2(l * 0.5 + p.x, h - p.y)

static func sheet_size(k: Dictionary) -> Vector2:
	var w: float = k["w"]
	return Vector2(k["l"] + w, k["h"] + (maxf(w, k["h"]) if w > 0.0 else 0.0))

# The boxes stand straight; a real windscreen, bonnet and loaf do not.
static func lean(kind: String, p: Vector3) -> Vector3:
	if kind == "car":
		var t := clampf((p.y - 0.93) / 0.58, 0.0, 1.2)
		p.x -= t * (0.42 * clampf((p.x + 0.15) / 1.05, 0.0, 1.0) - 0.3 * clampf(-(p.x + 0.15) / 1.05, 0.0, 1.0))
		p.z *= 1.0 - 0.13 * t
		if p.y > 0.8 and p.y < 0.96:
			p.y -= 0.09 * clampf((p.x - 0.9) / 1.15, 0.0, 1.0) + 0.05 * clampf((-p.x - 1.2) / 0.85, 0.0, 1.0)
		if p.y < 0.5:
			p.z *= 0.96
	elif kind == "van":
		var t := clampf((p.y - 1.25) / 0.82, 0.0, 1.0)
		p.x -= 0.2 * t * clampf(p.x / 2.15, -0.35, 1.0)
		p.z *= 1.0 - 0.1 * t
	return p

static func mesh(kind: String) -> ArrayMesh:
	var model := Raid.build(kind)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	_walk(st, kind, model, Transform3D.IDENTITY)
	model.free()
	st.generate_normals()
	return st.commit()

static func _walk(st: SurfaceTool, kind: String, n: Node3D, xf: Transform3D) -> void:
	if n is MeshInstance3D:
		var m := (n as MeshInstance3D).mesh
		var c := ((n as MeshInstance3D).material_override as StandardMaterial3D).albedo_color
		if c != Palette.NIGHT_SKY:  # the glass is painted on the body itself
			if m is BoxMesh and (m as BoxMesh).size.x > 1.0 and kind != "bike":
				_soft_box(st, kind, xf, (m as BoxMesh).size * 0.5)
			else:
				_plain(st, kind, xf, m, m is CylinderMesh or m is TorusMesh)
	for c in n.get_children():
		_walk(st, kind, c, xf * (c as Node3D).transform)

static func _vertex(st: SurfaceTool, kind: String, p: Vector3, face: int) -> void:
	var k: Dictionary = KINDS[kind]
	st.set_uv(place(k, p, face) / sheet_size(k))
	st.add_vertex(lean(kind, p))

static func _face(k: Dictionary, n: Vector3) -> int:
	if float(k["w"]) <= 0.0:
		return 0
	var a := n.abs()
	if a.z >= a.x and a.z >= a.y:
		return 0
	if a.y > a.x:
		return 2
	return 1 if n.x > 0.0 else 3

static func _plain(st: SurfaceTool, kind: String, xf: Transform3D, m: Mesh, round: bool) -> void:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, idx.size(), 3):
		var p := [xf * v[idx[i]], xf * v[idx[i + 1]], xf * v[idx[i + 2]]]
		var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0])
		var f := 0 if round else _face(KINDS[kind], n)  # a wheel is painted as seen from the side, its tread takes the rim's black
		for q: Vector3 in p:
			_vertex(st, kind, q, f)

static func _soft_box(st: SurfaceTool, kind: String, xf: Transform3D, h: Vector3) -> void:
	var r := minf(KINDS[kind]["soft"], h[h.min_axis_index()])
	var lines := []
	for ax in 3:
		var l: Array = [-h[ax], -h[ax] + r * 0.35, -h[ax] + r]
		var inner := 2.0 * (h[ax] - r)
		var n := int(inner / 0.42)
		for i in range(1, n):
			l.append(-h[ax] + r + inner * i / n)
		l.append_array([h[ax] - r, h[ax] - r * 0.35, h[ax]])
		lines.append(l)
	for f: Array in [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT],
			[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.RIGHT, Vector3.BACK, Vector3.DOWN]]:
		var u: Vector3 = f[0]
		var w: Vector3 = f[1]
		var us: Array = lines[u.abs().max_axis_index()]
		var ws: Array = lines[w.abs().max_axis_index()]
		var face := _face(KINDS[kind], f[2])
		for i in us.size() - 1:
			for j in ws.size() - 1:
				var c := []
				for q: Vector2i in [Vector2i(i, j + 1), Vector2i(i + 1, j + 1), Vector2i(i + 1, j), Vector2i(i, j)]:
					var p: Vector3 = u * float(us[q.x]) + w * float(ws[q.y]) + (f[2] as Vector3) * h
					var core := p.clamp(-h + Vector3.ONE * r, h - Vector3.ONE * r)
					c.append(xf * (core + (p - core).normalized() * r))
				for t: int in [0, 1, 2, 0, 2, 3]:
					_vertex(st, kind, c[t], face)
