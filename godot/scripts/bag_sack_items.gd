# The things in the open sack (#678) as small models, in their real size (metres), lying the way they lie: y 0 is what they
# rest on. One mesh per thing, all on one atlas (bag_sack_art.gd). The floor pickups are still plain rings and discs, so only
# their colours could be reused; pickup_item.gd can take these models later through mesh_of().
# To add a thing: a function _i_<item id> here and its parts in bag_sack_art.gd; without one it is a parcel tied with string.
extends RefCounted

const Art := preload("res://scripts/bag_sack_art.gd")

const COATED := ["hacksaw", "jack", "angle_grinder", "screwdriver", "pliers", "insulated_gloves", "crowbar", "wrench", "voltage_tester", "battery_plates", "power_cable_copper", "power_cable_aluminium"]

static var _meshes := {}
static var _mat: StandardMaterial3D

var _st := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()
var _coated := false            # this thing uses _tint / _dust (a mesh has vertex colours on all its corners or on none)
var _tint := Color.WHITE        # a coat over the atlas picture (#1050), always from Palette; put it back to white after use
var _dust := Color.TRANSPARENT  # what has settled on the faces that look up; transparent = none

static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_texture = load(Art.DIR + "things.png")
		_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		_mat.roughness = 1.0
		_mat.metallic_specular = 0.0
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.vertex_color_use_as_albedo = true  # a coat of paint or dust over a part of the atlas (_tint); white = as painted
		_mat.vertex_color_is_srgb = true
	return _mat

static func has_model(id: String) -> bool:
	return (load("res://scripts/bag_sack_items.gd") as GDScript).new().has_method("_i_" + id)

static func mesh_of(id: String) -> ArrayMesh:
	if not _meshes.has(id):
		var me: RefCounted = load("res://scripts/bag_sack_items.gd").new()
		_meshes[id] = me.call("_build", id)
	return _meshes[id]

func _build(id: String) -> ArrayMesh:
	_rng.seed = 678 + absi(id.hash()) % 10000
	_coated = id in COATED
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if has_method("_i_" + id):
		call("_i_" + id)
	else:
		_i_parcel()
	return _st.commit()

# ---- building blocks ----

# One triangle, turned so its front looks along its normals.
func _tri(p: Array, n: Array, uv: Array) -> void:
	var face: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	var order := [0, 2, 1] if face.dot(n[0] + n[1] + n[2]) > 0.0 else [0, 1, 2]
	for i: int in order:
		if _coated:
			_st.set_color(_tint if _dust.a == 0.0 else _tint.lerp(_dust, smoothstep(0.1, 0.95, n[i].y)))
		_st.set_normal(n[i])
		_st.set_uv(uv[i])
		_st.add_vertex(p[i])

func _uv(r: Rect2, u: float, v: float) -> Vector2:
	return r.position + r.size * Vector2(clampf(u, 0.0, 1.0), clampf(v, 0.0, 1.0))

func _quad4(p: Array, n: Array, uv: Array) -> void:
	_tri([p[0], p[1], p[2]], [n[0], n[1], n[2]], [uv[0], uv[1], uv[2]])
	_tri([p[0], p[2], p[3]], [n[0], n[2], n[3]], [uv[0], uv[2], uv[3]])

# A flat picture: `c` its middle, `u` half its width (picture right), `v` half its height (picture down).
func _flat(part: String, c: Vector3, u: Vector3, v: Vector3, n: Vector3, cut := Rect2(0, 0, 1, 1)) -> void:
	var r := Art.rect(part)
	r = Rect2(r.position + r.size * cut.position, r.size * cut.size)
	_quad4([c - u - v, c + u - v, c + u + v, c - u + v], [n, n, n, n], [_uv(r, 0, 0), _uv(r, 1, 0), _uv(r, 1, 1), _uv(r, 0, 1)])

# A box: `top` picture on +y (picture down = +z), `side` on the four sides and below. `b` turns it.
func _box(top: String, side: String, c: Vector3, s: Vector3, b := Basis.IDENTITY) -> void:
	var h := s * 0.5
	_flat(top, c + b.y * h.y, b.x * h.x, b.z * h.z, b.y)
	_flat(side, c - b.y * h.y, b.x * h.x, b.z * h.z, -b.y)
	_flat(side, c + b.z * h.z, b.x * h.x, -b.y * h.y, b.z)
	_flat(side, c - b.z * h.z, -b.x * h.x, -b.y * h.y, -b.z)
	_flat(side, c + b.x * h.x, -b.z * h.z, -b.y * h.y, b.x, Rect2(0, 0, clampf(s.z / maxf(s.x, 0.001), 0.2, 1.0), 1))
	_flat(side, c - b.x * h.x, b.z * h.z, -b.y * h.y, -b.x, Rect2(0, 0, clampf(s.z / maxf(s.x, 0.001), 0.2, 1.0), 1))

# A round thing along a path; the picture runs its whole length.
func _tube(part: String, path: PackedVector3Array, r: float, sides := 5, cap := "", closed := false) -> void:
	var rc := Art.rect(part)
	var rings := []
	var norms := []
	var total := 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	var us := [0.0]
	var last := path.size() - 1
	var x := Vector3.ZERO
	for i in path.size():
		var d := (path[mini(i + 1, last)] - path[maxi(i - 1, 0)])
		if closed and (i == 0 or i == last):
			d = path[1] - path[last - 1]
		d = d.normalized()
		x = (x - d * x.dot(d)) if i > 0 else d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT)
		x = x.normalized()
		var y := x.cross(d)
		var ring := []
		var nr := []
		for k in sides + 1:
			var a := TAU * k / sides
			var n := x * cos(a) + y * sin(a)
			nr.append(n)
			ring.append(path[i] + n * r)
		rings.append(ring)
		norms.append(nr)
		if i > 0:
			us.append(us[i - 1] + path[i].distance_to(path[i - 1]) / total)
	for i in last:
		for k in sides:
			_quad4([rings[i][k], rings[i + 1][k], rings[i + 1][k + 1], rings[i][k + 1]], [norms[i][k], norms[i + 1][k], norms[i + 1][k + 1], norms[i][k + 1]],
				[_uv(rc, us[i], float(k) / sides), _uv(rc, us[i + 1], float(k) / sides), _uv(rc, us[i + 1], float(k + 1) / sides), _uv(rc, us[i], float(k + 1) / sides)])
	if cap != "":
		for e: Array in [[0, 1], [last, last - 1]]:
			_disc(cap, path[e[0]], (path[e[0]] - path[e[1]]).normalized(), r, sides)

func _disc(part: String, c: Vector3, n: Vector3, r: float, segs := 10, spin := 0.0) -> void:
	var rc := Art.rect(part)
	var u := (Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.BACK)
	u = (u - n * u.dot(n)).normalized().rotated(n, spin)
	var v := u.cross(n) * -1.0
	if n.y > 0.0 and v.dot(Vector3.BACK) < 0.0:
		v = -v
	for k in segs:
		var a := Vector2.from_angle(TAU * k / segs)
		var b := Vector2.from_angle(TAU * (k + 1) / segs)
		_tri([c, c + (u * a.x + v * a.y) * r, c + (u * b.x + v * b.y) * r], [n, n, n],
			[_uv(rc, 0.5, 0.5), _uv(rc, 0.5 + a.x * 0.5, 0.5 + a.y * 0.5), _uv(rc, 0.5 + b.x * 0.5, 0.5 + b.y * 0.5)])

# A turned shape: profile of (radius, height) from `o` along `b`.y; `sq` squeezes it along b.z.
func _lathe(part: String, prof: Array, segs: int, o := Vector3.ZERO, b := Basis.IDENTITY, sq := 1.0) -> void:
	var rc := Art.rect(part)
	var len := 0.0
	var vs := [0.0]
	for i in range(1, prof.size()):
		len += (prof[i] as Vector2).distance_to(prof[i - 1])
		vs.append(len)
	for i in prof.size() - 1:
		var p: Vector2 = prof[i]
		var q: Vector2 = prof[i + 1]
		var t := (q - p).normalized()
		for k in segs:
			var pts := []
			var ns := []
			var uvs := []
			for e: Array in [[p, k, i], [p, k + 1, i], [q, k + 1, i + 1], [q, k, i + 1]]:
				var a := Vector3(cos(TAU * e[1] / segs), 0, sin(TAU * e[1] / segs))
				var w: Vector2 = e[0]
				pts.append(o + b * Vector3(a.x * w.x, w.y, a.z * w.x * sq))
				ns.append((b * Vector3(a.x * t.y, -t.x, a.z * t.y)).normalized())
				uvs.append(_uv(rc, float(e[1]) / segs, vs[e[2]] / len))
			_quad4(pts, ns, uvs)

# A shape cut out of plate (or a flat rubber hand): the outline in x, z, from y0 to y1, its top rim taken in by `bevel`. The
# picture is laid once over the whole outline; `far` = the coat at its -z end (dirt that gathers at one end).
func _slab(part: String, pts: PackedVector2Array, y0: float, y1: float, b := Basis.IDENTITY, o := Vector3.ZERO, bevel := 0.0, far := Color.TRANSPARENT, cut := Rect2(0, 0, 1, 1)) -> void:
	var r := Art.rect(part)
	r = Rect2(r.position + r.size * cut.position, r.size * cut.size)
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	var near := _tint
	var turn := 1.0 if Geometry2D.is_polygon_clockwise(pts) else -1.0
	var top := PackedVector2Array()
	for i in pts.size():
		var d0 := (pts[i] - pts[i - 1]).normalized()
		var d1 := (pts[(i + 1) % pts.size()] - pts[i]).normalized()
		top.append(pts[i] - (d0 + d1).normalized().orthogonal() * turn * bevel)
	var uv := func(p: Vector2) -> Vector2: return _uv(r, (p.x - box.position.x) / box.size.x, (p.y - box.position.y) / box.size.y)
	var coat := func(p: Vector2) -> void:
		if far.a > 0.0:
			_tint = far.lerp(near, clampf((p.y - box.position.y) / box.size.y * 1.6, 0.0, 1.0))
	var tris := Geometry2D.triangulate_polygon(pts)
	for i in range(0, tris.size(), 3):
		for f: Array in [[top, y1, b.y], [pts, y0, -b.y]]:
			var q := []
			var t := []
			for k in 3:
				var p: Vector2 = f[0][tris[i + k]]
				q.append(o + b * Vector3(p.x, f[1], p.y))
				t.append(uv.call(p))
			coat.call((pts[tris[i]] + pts[tris[i + 1]] + pts[tris[i + 2]]) / 3.0)
			_tri(q, [f[2], f[2], f[2]], t)
	for i in pts.size():
		var j := (i + 1) % pts.size()
		var e := (pts[j] - pts[i]).normalized().orthogonal() * turn
		var n := (b * Vector3(e.x, 0.5 if bevel > 0.0 else 0.0, e.y)).normalized()
		coat.call((pts[i] + pts[j]) * 0.5)
		_quad4([o + b * Vector3(top[i].x, y1, top[i].y), o + b * Vector3(top[j].x, y1, top[j].y), o + b * Vector3(pts[j].x, y0, pts[j].y), o + b * Vector3(pts[i].x, y0, pts[i].y)],
			[n, n, n, n], [uv.call(top[i]), uv.call(top[j]), uv.call(pts[j]), uv.call(pts[i])])
	_tint = near

# A coil of cable thrown down flat: no two loops alike, the ends stick out.
func _coil(part: String, rad: float, wire: float, loops: int, segs: int, sides: int, cap := "", mess := 1.0, oval := 0.85) -> PackedVector3Array:
	var path := PackedVector3Array()
	var per_layer := maxi(2, ceili(loops / 2.0))
	var n := loops * segs
	var lobes := []
	for l in loops + 2:
		lobes.append([_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(0.0, TAU)])
	for i in n + 1:
		var t := float(i) / segs
		var l := int(t)
		var f := smoothstep(0.0, 1.0, t - l)
		var la: Array = lobes[l]
		var lb: Array = lobes[l + 1]
		var a := t * TAU
		var lane := lerpf(l % per_layer, (l + 1) % per_layer, f)
		var lay := lerpf(l / per_layer, (l + 1) / per_layer, f)
		var r := rad - lane * wire * 1.9 + sin(a * 2.0 + lerpf(la[2], lb[2], f)) * wire * 0.7 * mess
		var c := Vector2(lerpf(la[0], lb[0], f), lerpf(la[1], lb[1], f)) * wire * 0.9 * mess
		path.append(Vector3(cos(a) * r + c.x, wire * (1.0 + 1.75 * lay) + absf(sin(a * 1.5 + l)) * wire * 0.35 * mess, sin(a) * r * oval + c.y))
	# The free ends leave the coil
	var d0 := (path[0] - path[1]).normalized()
	path[0] += d0 * wire * 2.0 + Vector3(wire * 1.6, 0, 0)
	var d1 := (path[n] - path[n - 1]).normalized()
	path.append(path[n] + (d1 + Vector3(0.5, -0.1, 0)).normalized() * rad * 0.42)
	_tube(part, path, wire, sides, cap)
	return path

# A tie round the bundle of a coil, at the angle `a`.
func _tie(part: String, a: float, rad: float, wire: float, loops: int, oval := 0.85, wide := 0.006) -> void:
	var lanes := maxi(2, ceili(loops / 2.0))
	var half := lanes * wire * 0.95 + wire * 0.6
	var top := wire * 4.3
	var c := Vector3(cos(a) * (rad - half + wire * 1.2), 0, sin(a) * (rad - half + wire * 1.2) * oval)
	var o := Vector3(cos(a), 0, sin(a) * oval).normalized()
	var p := PackedVector3Array()
	for k in 7:
		var q := TAU * k / 6
		p.append(c + o * cos(q) * (half + wire * 0.5) + Vector3.UP * (top * 0.5 + sin(q) * top * 0.56))
	_tube(part, p, wide, 4, "", true)

# ---- cables ----

func _i_extension_cord() -> void:
	var p := _coil("wire_cord", 0.125, 0.0075, 5, 13, 4, "", 1.5, 0.74)
	_tie("wire_cord", 2.5, 0.125, 0.0075, 5, 0.74, 0.0075)
	var b := Basis(Vector3.UP, 0.5)
	_box("socket", "plug", Vector3(0.02, 0.018, 0.0), Vector3(0.135, 0.036, 0.052), b)
	var e := p[p.size() - 1]
	_box("plug", "plug", e + Vector3(0.012, 0.006, 0.0), Vector3(0.045, 0.028, 0.034), Basis(Vector3.UP, 0.9))
	for z in [-0.009, 0.009]:
		_box("silver", "silver", e + Vector3(0.012, 0.006, 0) + Basis(Vector3.UP, 0.9) * Vector3(0.031, 0, z), Vector3(0.02, 0.005, 0.005), Basis(Vector3.UP, 0.9))

func _i_telephone_cable() -> void:
	var p := _coil("wire_phone", 0.14, 0.0125, 4, 13, 5, "", 0.8, 0.9)
	for a in [0.9, 3.6]:
		_tie("string", a, 0.14, 0.0125, 4, 0.9, 0.004)
	# The end is stripped: a brush of thin coloured pairs
	var e := p[p.size() - 1]
	var d := (e - p[p.size() - 2]).normalized()
	for k in 8:
		var s := d.rotated(Vector3.UP, (k - 3.5) * 0.2) + Vector3.UP * _rng.randf_range(-0.05, 0.35)
		_flat("pairs", e + s * 0.035, s * 0.037, Vector3.UP.cross(s).normalized() * 0.0035, (Vector3.UP - s * s.y).normalized(), Rect2(0, (k % 4) * 0.25, 1, 0.25))

# Thick black cable (#1050): the rubber is black underneath and grey with dust on top, and both ends are sawn off and
# stripped, so bright metal shows in the dark.
func _power(core: String, cap: String) -> void:
	_tint = Palette.FELT_GREY
	_dust = Palette.SILICATE_DARK
	var p := _coil("wire_phone", 0.165, 0.0215, 3, 14, 6, "", 0.6, 0.92)
	_tint = Color.WHITE
	_dust = Color.TRANSPARENT
	for e: Array in [[p[0], p[1]], [p[p.size() - 1], p[p.size() - 2]]]:
		var d: Vector3 = ((e[0] - e[1]).normalized() + Vector3.UP * 0.45).normalized()
		_disc(cap, e[0], d, 0.0215, 8)
		_tube("wire_coax", PackedVector3Array([e[0], e[0] + d * 0.014]), 0.0175, 7, cap)   # the paper wrap
		_tube(core, PackedVector3Array([e[0], e[0] + d * 0.075]), 0.0145, 6, core)
	_tie("string", 2.2, 0.165, 0.0215, 3, 0.92, 0.005)
	_tie("string", 4.4, 0.165, 0.0215, 3, 0.92, 0.005)
func _i_power_cable_copper() -> void:
	_power("wire_copper", "cut_copper")
func _i_power_cable_aluminium() -> void:
	_power("silver", "cut_alu")
func _i_coax_cable() -> void:
	var p := _coil("wire_coax", 0.115, 0.006, 6, 13, 4, "", 1.7, 0.95)
	_tie("tape", 1.2, 0.115, 0.006, 6, 0.95, 0.007)
	_tie("tape", 4.0, 0.115, 0.006, 6, 0.95, 0.007)
	var e := p[p.size() - 1]
	var d := (e - p[p.size() - 2]).normalized()
	_tube("silver", PackedVector3Array([e, e + d * 0.028]), 0.011, 6, "silver")
func _i_lead_sheathed_cable() -> void:
	_coil("wire_lead", 0.185, 0.031, 2, 15, 7, "cut_lead", 0.5, 0.88)
	_tie("steel", 2.4, 0.185, 0.031, 2, 0.88, 0.005)
func _i_catenary_wire() -> void:
	_coil("wire_copper", 0.2, 0.0075, 8, 13, 4, "", 1.3, 0.94)
	for a in [0.6, 2.7, 4.6]:
		_tie("steel", a, 0.2, 0.0075, 8, 0.94, 0.004)

# The iron ring of a small motor with its copper heads bulging out
func _i_motor_winding() -> void:
	_lathe("laminate", [Vector2(0.072, 0.03), Vector2(0.105, 0.03), Vector2(0.105, 0.1), Vector2(0.072, 0.1), Vector2(0.072, 0.03)], 16)
	for y in [0.022, 0.108]:
		var p := PackedVector3Array()
		for k in 17:
			var a := TAU * k / 16
			p.append(Vector3(cos(a), 0, sin(a)) * (0.083 + 0.004 * sin(a * 5.0)) + Vector3(0, y + 0.004 * sin(a * 3.0), 0))
		_tube("winding", p, 0.021, 6, "", true)
	for k in 3:
		_tube("wire_cord" if k == 1 else "wire_power", PackedVector3Array([Vector3(0.08, 0.12, 0.02 * k), Vector3(0.11, 0.135, 0.03 * k), Vector3(0.13, 0.1, 0.04 * k), Vector3(0.14, 0.05, 0.05 * k)]), 0.004, 3)

func _i_traction_motor() -> void:
	var b := Basis(Vector3.FORWARD, PI * 0.5)  # lies on its side, shaft along x
	var o := Vector3(-0.15, 0.135, 0)
	_lathe("motor_body", [Vector2(0.12, 0.0), Vector2(0.135, 0.015), Vector2(0.135, 0.285), Vector2(0.12, 0.3)], 14, o, b)
	_disc("motor_end", o, Vector3.LEFT, 0.12, 14)
	_disc("motor_end", o + Vector3(0.3, 0, 0), Vector3.RIGHT, 0.12, 14)
	_tube("steel", PackedVector3Array([Vector3(0.14, 0.135, 0), Vector3(0.22, 0.135, 0)]), 0.021, 8, "cut_steel")
	_box("motor_box", "motor_box", Vector3(-0.03, 0.275, 0.01), Vector3(0.12, 0.05, 0.09), Basis(Vector3.UP, 0.06))
	for z in [-0.085, 0.085]:
		_box("steel", "steel", Vector3(0, 0.012, z), Vector3(0.24, 0.024, 0.05))

# ---- iron ----

func _i_scrap_rod() -> void:
	_tube("pipe", PackedVector3Array([Vector3(-0.29, 0.025, 0.02), Vector3(-0.1, 0.025, 0.0), Vector3(0.08, 0.025, 0.0), Vector3(0.29, 0.028, 0.035)]), 0.021, 8, "cut_steel")
	_tube("steel", PackedVector3Array([Vector3(-0.3, 0.027, 0.021), Vector3(-0.245, 0.027, 0.016)]), 0.029, 8, "cut_steel")  # a coupling left on the end
	_tube("steel", PackedVector3Array([Vector3(-0.2, 0.009, 0.045), Vector3(0.0, 0.009, 0.05), Vector3(0.24, 0.009, 0.066)]), 0.009, 5, "steel")  # and a bar

func _i_scrap_radiator() -> void:
	for i in 3:
		var x := (i - 1) * 0.094 + _rng.randf_range(-0.002, 0.002)
		for z in [-0.034, 0.034]:  # two water columns per rib, the old cast-iron kind
			_lathe("rad_side", [Vector2(0.012, -0.235), Vector2(0.037, -0.215), Vector2(0.03, -0.16), Vector2(0.03, 0.16), Vector2(0.037, 0.215), Vector2(0.012, 0.235)], 8,
				Vector3(x, 0.04 + (0.034 + z) * 1.03, 0), Basis(Vector3.RIGHT, PI * 0.5), 1.0)
		_flat("rad_front", Vector3(x, 0.115, 0), Vector3(0.02, 0, 0), Vector3(0, 0, 0.17), Vector3.UP)
	for z in [-0.2, 0.2]:
		_tube("pipe", PackedVector3Array([Vector3(-0.155, 0.074, z), Vector3(0.155, 0.074, z)]), 0.026, 8, "cut_steel")

func _i_manhole_lid() -> void:  # whole and in its real size (#1128): it fills the sack from side to side
	_lathe("manhole_edge", [Vector2(0.31, 0.037), Vector2(0.31, 0.004), Vector2(0.302, 0.0)], 24)
	_disc("steel", Vector3.ZERO, Vector3.DOWN, 0.302, 12)
	_lathe("manhole_edge", [Vector2(0.302, 0.04), Vector2(0.31, 0.037)], 24)
	_disc("manhole_lid", Vector3(0, 0.04, 0), Vector3.UP, 0.303, 24)

func _i_scrap_rim() -> void:
	_lathe("rim_barrel", [Vector2(0.178, 0.0), Vector2(0.182, 0.008), Vector2(0.168, 0.018), Vector2(0.146, 0.05), Vector2(0.146, 0.085), Vector2(0.168, 0.112), Vector2(0.182, 0.124), Vector2(0.178, 0.132), Vector2(0.16, 0.112), Vector2(0.138, 0.085)], 18)
	_lathe("rim_barrel", [Vector2(0.138, 0.085), Vector2(0.125, 0.075)], 18)
	var rc := Art.rect("rim_face")
	# The dish: out from the hub, a raised ring, then down to the barrel
	var prof := [Vector2(0.0, 0.074), Vector2(0.05, 0.074), Vector2(0.085, 0.098), Vector2(0.128, 0.074)]
	for i in 3:
		for k in 18:
			var pts := []
			var uvs := []
			for e: Array in [[prof[i], k], [prof[i], k + 1], [prof[i + 1], k + 1], [prof[i + 1], k]]:
				var a := Vector2.from_angle(TAU * e[1] / 18)
				pts.append(Vector3(a.x * e[0].x, e[0].y, a.y * e[0].x))
				uvs.append(_uv(rc, 0.5 + a.x * e[0].x / 0.26, 0.5 + a.y * e[0].x / 0.26))
			var t: Vector2 = (prof[i + 1] - prof[i]).normalized()
			var m := Vector2.from_angle(TAU * (k + 0.5) / 18)
			var n := Vector3(-t.y * m.x, t.x, -t.y * m.y)
			_quad4(pts, [n, n, n, n], uvs)

# A short piece of rail cut off with a torch
func _i_scrap_beam() -> void:
	var L := 0.17
	var prof := [Vector2(-0.066, 0.0), Vector2(0.066, 0.0), Vector2(0.066, 0.01), Vector2(0.012, 0.028), Vector2(0.009, 0.1), Vector2(0.034, 0.112), Vector2(0.034, 0.142), Vector2(0.026, 0.15),
		Vector2(-0.026, 0.15), Vector2(-0.034, 0.142), Vector2(-0.034, 0.112), Vector2(-0.009, 0.1), Vector2(-0.012, 0.028), Vector2(-0.066, 0.01)]
	var side := Art.rect("rail_side")
	var top := Art.rect("rail_top")
	for i in prof.size():
		var p: Vector2 = prof[i]
		var q: Vector2 = prof[(i + 1) % prof.size()]
		var d := (q - p).normalized()
		var n := Vector3(0, -d.x, d.y)
		var on_top := i in [6, 7, 8]
		var va := (p.x + 0.036) / 0.072 if on_top else 1.0 - p.y / 0.15
		var vb := (q.x + 0.036) / 0.072 if on_top else 1.0 - q.y / 0.15
		var rc := top if on_top else side
		var sl := 0.012  # nobody cuts square by hand
		_quad4([Vector3(-L - p.y * 0.1, p.y, p.x), Vector3(L + p.x * sl * 20.0 * 0.1, p.y, p.x), Vector3(L + q.x * sl * 20.0 * 0.1, q.y, q.x), Vector3(-L - q.y * 0.1, q.y, q.x)],
			[n, n, n, n], [_uv(rc, 0, va), _uv(rc, 1, va), _uv(rc, 1, vb), _uv(rc, 0, vb)])
	var e := Art.rect("rail_end")
	for s in [-1.0, 1.0]:
		for q: Array in [[0, 1, 2, 13], [13, 2, 3, 12], [12, 3, 4, 11], [11, 4, 5, 10], [10, 5, 6, 9], [9, 6, 7, 8]]:
			var pts := []
			var uvs := []
			for k: int in q:
				var p: Vector2 = prof[k]
				pts.append(Vector3(-L - p.y * 0.1 if s < 0.0 else L + p.x * 0.024, p.y, p.x))
				uvs.append(_uv(e, p.x / 0.15 + 0.5, 1.0 - p.y / 0.15))
			var n := Vector3(s, 0, 0)
			_quad4(pts, [n, n, n, n], uvs)

func _i_stone() -> void:
	_stone(0.0)

# About its own middle: in the hand and in the air (#837).
func _i_stone_held() -> void:
	_rng.seed = 678 + absi("stone".hash()) % 10000   # the very same lump
	_stone(-0.0475)

func _stone(up: float) -> void:
	var prof := [Vector2(0.0, 0.0), Vector2(0.05, 0.008), Vector2(0.068, 0.04), Vector2(0.052, 0.078), Vector2(0.02, 0.095), Vector2(0.0, 0.094)]
	var lump := []
	for i in 7:
		lump.append(_rng.randf_range(0.78, 1.15))
	var rc := Art.rect("stone")
	for i in 5:
		for k in 7:
			var pts := []
			var uvs := []
			for e: Array in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var a: float = TAU * e[1] / 7.0
				var g: float = lump[int(e[1]) % 7] * (1.0 + 0.12 * sin(e[0] * 2.1 + e[1] % 7 * 1.7))
				pts.append(Vector3(cos(a) * prof[e[0]].x * g, up + prof[e[0]].y * (0.9 + 0.1 * g), sin(a) * prof[e[0]].x * g * 0.85))
				uvs.append(_uv(rc, e[1] / 7.0, e[0] / 5.0))
			var n: Vector3 = (pts[2] - pts[0]).cross(pts[3] - pts[1]).normalized()
			if n.dot((pts[0] + pts[2]) * 0.5 - Vector3(0, up + 0.045, 0)) < 0.0:
				n = -n
			_quad4(pts, [n, n, n, n], uvs)  # flat faces: broken concrete

# A ring-end of smoked sausage: bent, pinched and tied at both ends with string (#324)
func _i_sausage() -> void:
	var p := PackedVector3Array()
	for k in 9:
		var a := lerpf(-0.95, 0.95, k / 8.0)
		p.append(Vector3(sin(a) * 0.1, 0.024, 0.07 - cos(a) * 0.1))
	_tube("sausage", p, 0.024, 7, "sausage")
	for e: Array in [[0, 1], [8, 7]]:
		var d := (p[e[0]] - p[e[1]]).normalized()
		_tube("string", PackedVector3Array([p[e[0]], p[e[0]] + d * 0.012]), 0.008, 5, "string")
		_tube("string", PackedVector3Array([p[e[0]] + d * 0.012, p[e[0]] + d * 0.03 + Vector3(0, -0.012, 0)]), 0.0025, 3)

# An empty bottle on its side, neck away from you (stood up in the wardrobe the neck is on top) (#755)
func _i_bottle() -> void:
	_bottle(Vector3(0, 0.036, 0), Basis(Vector3.RIGHT, -PI * 0.5))

# The same one standing about its own middle: in the hand, in the air, and dropped on the floor (thrown_bottle.gd).
func _i_bottle_held() -> void:
	_bottle(Vector3.ZERO, Basis.IDENTITY)

# [height, radius] from the dented bottom to the lip: 0.5 l, 28 cm. The picture lies straight down it (its top = the lip), so what
# is painted at a height stays there. A piece is out of the lip.
const BOTTLE := [[-0.128, 0.0], [-0.14, 0.03], [-0.132, 0.036], [-0.07, 0.036], [0.015, 0.036], [0.04, 0.036], [0.062, 0.027], [0.085, 0.015], [0.128, 0.013], [0.13, 0.016], [0.14, 0.015]]
func _bottle(o: Vector3, b: Basis) -> void:
	const SEGS := 10
	const CHIP := {2: 0.005, 3: 0.011}   # corner of the lip -> metres missing
	var rc := Art.rect("bottle")
	var last := BOTTLE.size() - 1
	for i in last:
		for k in SEGS:
			var pts := []
			var ns := []
			var uvs := []
			for e: Array in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var y: float = BOTTLE[e[0]][0] - (float(CHIP.get(int(e[1]) % SEGS, 0.0)) if e[0] >= last - 1 else 0.0)
				var r: float = BOTTLE[e[0]][1]
				var way := Vector3(cos(TAU * e[1] / SEGS), 0, sin(TAU * e[1] / SEGS))
				var lean := (Vector2(BOTTLE[i + 1][0], BOTTLE[i + 1][1]) - Vector2(BOTTLE[i][0], BOTTLE[i][1])).normalized()
				pts.append(o + b * (way * r + Vector3.UP * y))
				ns.append((b * (way * lean.x - Vector3.UP * lean.y)).normalized())
				uvs.append(_uv(rc, float(e[1]) / SEGS, (0.14 - y) / 0.28))
			_quad4(pts, ns, uvs)

# An empty food tin on its side (#756): 10 cm, rolled rims, the body crushed in on one side, the lid cut and bent up. No
# label. The whole model is here (bag, hand, flight, floor), the picture in _p_tin / _p_tin_end.
func _i_tin_can() -> void:
	const SEGS := 10
	var rc := Art.rect("tin")
	var rings := [[0.0355, -0.05], [0.037, -0.046], [0.0345, -0.041], [0.0345, -0.012], [0.0345, 0.012], [0.0345, 0.041], [0.037, 0.046], [0.0355, 0.05]]
	var at := func(i: int, k: int) -> Vector3:
		var a := TAU * (k % SEGS) / SEGS
		var r := float(rings[i][0])
		if (i == 3 or i == 4) and k % SEGS in [2, 3]:
			r *= 0.72 if i == 3 else 0.84   # the dent
		return Vector3(cos(a) * r, 0.037 - sin(a) * r, -float(rings[i][1]))   # axis along -z: "stand" sets it upright
	for i in rings.size() - 1:
		for k in SEGS:
			var p := [at.call(i, k), at.call(i, k + 1), at.call(i + 1, k + 1), at.call(i + 1, k)]
			var n: Vector3 = ((p[2] - p[0]) as Vector3).cross(p[3] - p[1]).normalized()
			var mid: Vector3 = (p[0] + p[2]) * 0.5
			if n.dot(mid - Vector3(0, 0.037, mid.z)) < 0.0:
				n = -n
			var u0 := float(k) / SEGS
			var u1 := float(k + 1) / SEGS
			var v0 := float(i) / (rings.size() - 1)
			var v1 := float(i + 1) / (rings.size() - 1)
			_quad4(p, [n, n, n, n], [_uv(rc, u0, v0), _uv(rc, u1, v0), _uv(rc, u1, v1), _uv(rc, u0, v1)])
	_disc("tin_end", Vector3(0, 0.037, 0.048), Vector3.BACK, 0.0355, SEGS)
	_disc("tin_end", Vector3(0, 0.037, -0.046), Vector3.FORWARD, 0.0355, SEGS)
	# the lid, cut round with a knife and left bent up from the far end
	_disc("tin_end", Vector3(0, 0.0915, -0.064), Vector3(0, 0.6, 0.8), 0.027, 8, 0.4)

# The cut-out catalytic converter (#862): a fat flattened can, pushed in in the middle, with a stub of rusty pipe at each end.
func _i_catalytic_converter() -> void:
	var along := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))  # the lathe's axis laid along x, flattened from above
	_lathe("pipe", [Vector2(0.03, -0.17), Vector2(0.07, -0.14), Vector2(0.085, -0.1), Vector2(0.086, -0.04), Vector2(0.072, 0.01),
		Vector2(0.085, 0.06), Vector2(0.084, 0.11), Vector2(0.068, 0.14), Vector2(0.03, 0.17)], 10, Vector3(0, 0.056, 0), along, 0.65)
	for s: float in [-1.0, 1.0]:
		_tube("pipe", PackedVector3Array([Vector3(s * 0.16, 0.056, 0), Vector3(s * 0.23, 0.056, s * 0.008)]), 0.026, 7, "cut_steel")

# The tools on the kiosk's shelf (#864, #1050), lying flat, in their real size. Second-hand: chipped paint over rust
# (rad_front under a coat), blue tape where a grip gave way. The nails they hang on in the kiosk are above -z.
func _i_hacksaw() -> void:
	_tint = Palette.EYE_IRIS_LIGHT
	_slab("rad_front", PackedVector2Array([Vector2(-0.168, 0.012), Vector2(-0.17, -0.062), Vector2(-0.15, -0.088), Vector2(0.105, -0.094), Vector2(0.128, -0.075),
		Vector2(0.134, 0.01), Vector2(0.119, 0.012), Vector2(0.112, -0.064), Vector2(0.1, -0.077), Vector2(-0.143, -0.071), Vector2(-0.154, -0.055), Vector2(-0.152, 0.012)]), 0.003, 0.015)  # the bow, one piece
	_tint = Color.WHITE
	_slab("wire_lead", PackedVector2Array([Vector2(-0.165, -0.004), Vector2(0.13, -0.007), Vector2(0.13, 0.01), Vector2(-0.02, 0.012), Vector2(-0.165, 0.013)]), 0.009, 0.0115)  # the blade
	_tube("pipe", PackedVector3Array([Vector3(-0.166, 0.01, 0.004), Vector3(-0.196, 0.01, 0.004)]), 0.006, 6, "silver")  # the screw that pulls it tight
	_slab("silver", PackedVector2Array([Vector2(-0.192, -0.017), Vector2(-0.182, -0.017), Vector2(-0.18, 0.024), Vector2(-0.19, 0.026)]), 0.006, 0.014)  # its wing nut
	_slab("veneer", PackedVector2Array([Vector2(0.126, -0.03), Vector2(0.15, -0.036), Vector2(0.172, 0.0), Vector2(0.196, 0.062), Vector2(0.19, 0.078), Vector2(0.158, 0.08), Vector2(0.15, 0.04), Vector2(0.128, 0.014)]), 0.0, 0.026, Basis.IDENTITY, Vector3.ZERO, 0.004)  # the grip
	_slab("tape", PackedVector2Array([Vector2(0.142, 0.018), Vector2(0.182, 0.016), Vector2(0.196, 0.05), Vector2(0.15, 0.054)]), -0.001, 0.0285, Basis.IDENTITY, Vector3.ZERO, 0.002)

func _i_jack() -> void:  # a scissor jack, wound down low: a flat diamond on its foot
	var up := Basis(Vector3.RIGHT, PI * 0.5)  # cut out lying, stood up: -z of the outline is up
	_slab("pipe", PackedVector2Array([Vector2(-0.075, 0.0), Vector2(-0.066, -0.014), Vector2(0.06, -0.014), Vector2(0.078, 0.0)]), -0.04, 0.04, up)
	_tint = Palette.BRICK_LIGHT
	for s: float in [-1.0, 1.0]:
		for q: Array in [[0.016, 0.066], [0.126, 0.074]]:
			var lift: float = 0.004 if q[0] > 0.05 else 0.0   # the upper arms sit inside the lower ones
			for z: float in [-0.024, 0.024]:
				var a := Vector2(s * 0.02, -q[0])
				var b := Vector2(s * 0.13, -q[1])
				var n := (b - a).normalized().orthogonal() * 0.0105
				_slab("rad_front", PackedVector2Array([a - n, b - n * 0.8, b + n * 0.8, a + n]), -0.003, 0.003, up, Vector3(0, 0, z - signf(z) * lift * 1.5), 0.0, Color.TRANSPARENT, Rect2(0.0, 0.3 + 0.2 * s, 1.0, 0.3))
	_tint = Color.WHITE
	_slab("rail_side", PackedVector2Array([Vector2(-0.036, -0.126), Vector2(-0.044, -0.15), Vector2(-0.026, -0.14), Vector2(0.024, -0.141), Vector2(0.043, -0.153), Vector2(0.035, -0.127)]), -0.03, 0.03, up)  # the saddle, its horns up
	_tube("wire_lead", PackedVector3Array([Vector3(-0.15, 0.07, 0), Vector3(0.158, 0.07, 0)]), 0.0085, 7, "silver")  # the screw
	for s: float in [-1.0, 1.0]:
		_box("rim_barrel", "rim_barrel", Vector3(s * 0.13, 0.07, 0), Vector3(0.024, 0.03, 0.058))
	_tube("pipe", PackedVector3Array([Vector3(0.155, 0.07, 0), Vector3(0.19, 0.074, 0.002), Vector3(0.196, 0.015, 0.012), Vector3(0.235, 0.01, 0.016)]), 0.007, 6, "silver")  # the crank

func _i_angle_grinder() -> void:  # put down on its back: the disc is up
	var lie := Basis(Vector3.BACK, PI * 0.5)  # the lathe's axis laid along -x
	_tint = Palette.LAMPERIA_PALE
	_lathe("rad_front", [Vector2(0.0, -0.05), Vector2(0.034, -0.05), Vector2(0.036, 0.03), Vector2(0.027, 0.05), Vector2(0.025, 0.13), Vector2(0.032, 0.15), Vector2(0.03, 0.172), Vector2(0.0, 0.175)], 9, Vector3(0, 0.036, 0), lie)
	_tint = Color.WHITE
	_lathe("wire_power", [Vector2(0.0365, 0.014), Vector2(0.0375, 0.017), Vector2(0.0375, 0.026), Vector2(0.0365, 0.029)], 9, Vector3(0, 0.036, 0), lie)  # the vents
	_lathe("tape", [Vector2(0.0275, 0.075), Vector2(0.0285, 0.078), Vector2(0.028, 0.112), Vector2(0.027, 0.115)], 9, Vector3(0, 0.036, 0), lie)
	_box("rim_barrel", "rim_barrel", Vector3(0.082, 0.036, 0), Vector3(0.068, 0.054, 0.058), Basis(Vector3.UP, 0.04))  # the gear head
	_tube("silver", PackedVector3Array([Vector3(0.088, 0.06, 0), Vector3(0.088, 0.088, 0)]), 0.017, 8, "silver")
	_disc("cut_steel", Vector3(0.088, 0.078, 0), Vector3(0.03, 1.0, 0.02).normalized(), 0.066, 14)
	_disc("dome_top", Vector3(0.088, 0.0785, 0), Vector3(0.03, 1.0, 0.02).normalized(), 0.0655, 14)  # the disc, half worn away
	_disc("silver", Vector3(0.088, 0.089, 0), Vector3.UP, 0.02, 6)  # its nut
	var guard := PackedVector2Array()
	for i in 8:
		guard.append(Vector2.from_angle(PI * (0.55 + 0.9 * i / 7.0)) * 0.076)
	for i in 8:
		guard.append(Vector2.from_angle(PI * (1.45 - 0.9 * i / 7.0)) * 0.05)
	_tint = Palette.GLASS_BLOCK
	_slab("rad_side", guard, 0.082, 0.086, Basis.IDENTITY, Vector3(0.088, 0, 0))
	_tint = Color.WHITE
	_tube("silver", PackedVector3Array([Vector3(0.085, 0.036, 0.02), Vector3(0.085, 0.038, 0.05)]), 0.007, 6)
	_lathe("wire_power", [Vector2(0.012, 0.0), Vector2(0.017, 0.012), Vector2(0.013, 0.05), Vector2(0.017, 0.085), Vector2(0.0, 0.092)], 7, Vector3(0.085, 0.038, 0.045), Basis(Vector3.RIGHT, PI * 0.5))  # the side grip
	_tube("wire_power", PackedVector3Array([Vector3(-0.17, 0.036, 0), Vector3(-0.205, 0.026, 0.008), Vector3(-0.215, 0.012, 0.045), Vector3(-0.18, 0.008, 0.07), Vector3(-0.13, 0.008, 0.062)]), 0.0065, 5, "cut_copper")  # the flex, cut short

# The fuse box tools (#848): a screwdriver with a chipped red wooden grip, pliers with one grip taped, thick rubber gloves.
func _i_screwdriver() -> void:
	var lie := Basis(Vector3.BACK, PI * 0.5)
	_tint = Palette.GUARD_NOSE
	_lathe("rad_side", [Vector2(0.0, 0.115), Vector2(0.013, 0.113), Vector2(0.0185, 0.1), Vector2(0.0175, 0.07), Vector2(0.0195, 0.04), Vector2(0.012, 0.014), Vector2(0.013, 0.004)], 8, Vector3(0, 0.0195, 0), lie)
	_tint = Color.WHITE
	_lathe("tape", [Vector2(0.0185, 0.072), Vector2(0.0195, 0.07), Vector2(0.0205, 0.05), Vector2(0.0195, 0.046)], 8, Vector3(0, 0.0195, 0), lie)
	_tube("rim_barrel", PackedVector3Array([Vector3(-0.012, 0.0195, 0), Vector3(0.014, 0.0195, 0)]), 0.0125, 8, "silver")  # the ferrule
	_tube("wire_lead", PackedVector3Array([Vector3(0.012, 0.0195, 0), Vector3(0.118, 0.0195, 0.001)]), 0.0055, 6)
	_slab("silver", PackedVector2Array([Vector2(0.112, -0.005), Vector2(0.126, -0.0105), Vector2(0.142, -0.009), Vector2(0.143, 0.0075), Vector2(0.126, 0.011), Vector2(0.112, 0.006)]), 0.017, 0.022)  # the flat tip, a corner gone

func _i_pliers() -> void:
	for s: float in [-1.0, 1.0]:
		var y := 0.002 if s > 0.0 else 0.0
		var m := func(l: Array) -> PackedVector2Array:
			var out := PackedVector2Array()
			for p: Array in l:
				out.append(Vector2(p[0], p[1] * s))
			return out
		# one half in one piece: the jaw on the far side of the joint, the bare arm on the near one
		_slab("wire_lead", m.call([[0.082, -0.002], [0.08, -0.011], [0.045, -0.021], [0.012, -0.02], [-0.008, -0.01], [-0.03, 0.012], [-0.05, 0.024], [-0.052, 0.034], [-0.025, 0.026], [0.004, 0.017], [0.02, 0.002]]), y, y + 0.014, Basis.IDENTITY, Vector3.ZERO, 0.002)
		_tint = Palette.GUARD_NOSE
		var grip := [[-0.036, 0.013], [-0.06, 0.022], [-0.1, 0.027], [-0.136, 0.022], [-0.142, 0.03], [-0.134, 0.043], [-0.1, 0.046], [-0.06, 0.042], [-0.034, 0.029]]
		_slab("rad_side", m.call(grip), -0.001, 0.018, Basis.IDENTITY, Vector3.ZERO, 0.004)
		_tint = Color.WHITE
		if s > 0.0:
			_slab("tape", m.call([[-0.07, 0.022], [-0.112, 0.0245], [-0.114, 0.047], [-0.072, 0.0455]]), -0.002, 0.0195, Basis.IDENTITY, Vector3.ZERO, 0.003)
	_tube("rim_barrel", PackedVector3Array([Vector3(0.004, 0.0, 0), Vector3(0.004, 0.021, 0)]), 0.0095, 8, "silver")  # the rivet
	for i in 3:   # the teeth between the jaws
		_box("wire_power", "wire_power", Vector3(0.05 + i * 0.011, 0.0165, 0), Vector3(0.004, 0.0015, 0.009))

func _i_insulated_gloves() -> void:  # one laid half over the other: long cuffs, the fingers black with work
	var hand := PackedVector2Array([Vector2(-0.062, 0.16), Vector2(0.064, 0.156), Vector2(0.047, 0.06), Vector2(0.054, -0.02), Vector2(0.062, -0.078), Vector2(0.052, -0.09), Vector2(0.04, -0.082), Vector2(0.034, -0.036),
		Vector2(0.037, -0.112), Vector2(0.026, -0.122), Vector2(0.014, -0.114), Vector2(0.011, -0.042), Vector2(0.011, -0.122), Vector2(-0.001, -0.132), Vector2(-0.013, -0.122), Vector2(-0.014, -0.04),
		Vector2(-0.02, -0.105), Vector2(-0.032, -0.112), Vector2(-0.043, -0.1), Vector2(-0.046, -0.012), Vector2(-0.082, -0.05), Vector2(-0.096, -0.048), Vector2(-0.1, -0.034), Vector2(-0.07, 0.03), Vector2(-0.046, 0.064)])
	for g: Array in [[Vector3(-0.036, 0.0, 0.0), 0.2, 1.0], [Vector3(0.044, 0.018, 0.012), -0.16, -1.0]]:
		var b := Basis(Vector3.UP, g[1])
		var pts := PackedVector2Array()
		for p in hand:
			pts.append(Vector2(p.x * float(g[2]), p.y))
		_tint = Palette.BRASS if float(g[2]) < 0.0 else Palette.BRASS_DARK
		_slab("gauze", pts, 0.0, 0.021, b, g[0], 0.0045, Palette.VARNISH_LIGHT)
		_tint = Palette.PAPER
		_tube("splint_rag", PackedVector3Array([g[0] + b * Vector3(-0.064 * float(g[2]), 0.012, 0.158), g[0] + b * Vector3(0.0, 0.017, 0.163), g[0] + b * Vector3(0.066 * float(g[2]), 0.012, 0.154)]), 0.0085, 6, "wire_power")  # the rolled rim
		_tint = Palette.WOOD
		for z: float in [0.052, 0.066]:   # creases at the wrist
			_flat("strap", (g[0] as Vector3) + b * Vector3(0.0, 0.0215, z), b * Vector3(0.036, 0, 0.004), b * Vector3(0, 0, 0.0016), Vector3.UP)
	_tint = Color.WHITE

# The crowbar (#1212): hexagonal bar; at -x a gooseneck with a forked claw, at +x a flat chisel tip bent a little. Worn brick-red
# paint on the hook's end only, dark steel for the rest. The hook curls towards -z; it has no name or stamp on it.
func _i_crowbar() -> void:
	const Y := 0.033
	var hook := Vector2(-0.19, -0.05)   # the middle of the bend
	var rings := [[Vector2(0.283, -0.027), 0.0015, 0.019], [Vector2(0.262, -0.017), 0.005, 0.0195], [Vector2(0.232, -0.005), 0.0085, 0.016],
		[Vector2(0.2, 0.0), 0.014, 0.014], [Vector2(0.07, 0.002), 0.014, 0.014], [Vector2(-0.02, 0.0015), 0.014, 0.014],
		[Vector2(-0.045, 0.001), 0.014, 0.014], [Vector2(-0.062, 0.0005), 0.014, 0.014], [Vector2(-0.085, 0.0), 0.014, 0.014], [Vector2(-0.14, 0.0), 0.014, 0.014]]   # [x z, half thick, half wide]
	for i in 7:
		var a := PI * (0.5 + 0.155 * i)
		rings.append([hook + Vector2(cos(a), sin(a)) * 0.05, 0.014 - 0.0006 * i, 0.014 + 0.0006 * i])
	rings.append([Vector2(-0.158, -0.1), 0.0085, 0.024])   # where the claw splits
	_bar(rings, Y, 0.0)
	for s: float in [-1.0, 1.0]:   # its two prongs, one a little shorter: snapped
		var tip := 0.0 if s > 0.0 else 0.007
		_bar([[Vector2(-0.166, -0.1), 0.0085, 0.011], [Vector2(-0.135, -0.098), 0.006, 0.009], [Vector2(-0.088 - tip, -0.088), 0.002, 0.0065]], Y + s * 0.0135, s * 0.013)
	_tint = Color.WHITE

# A forged bar with six sides along `rings` (see _i_crowbar), its middle at height y; `apart` = how far its end leans to the side.
func _bar(rings: Array, y: float, apart: float) -> void:
	var steel := Art.rect("wire_lead")
	var red := Art.rect("rad_front")
	var last := rings.size() - 1
	var at := []
	for i in rings.size():
		var d: Vector2 = ((rings[mini(i + 1, last)][0] as Vector2) - rings[maxi(i - 1, 0)][0]).normalized()
		var ring := []
		for k in 7:
			var a := TAU * k / 6.0
			var p: Vector2 = rings[i][0] + d.orthogonal() * sin(a) * float(rings[i][1]) * 1.15
			ring.append(Vector3(p.x, y + apart * i / last + cos(a) * float(rings[i][2]), p.y))
		at.append(ring)
	for i in last:
		var mid: Vector2 = (rings[i][0] + rings[i + 1][0]) * 0.5
		for k in 6:
			# the paint ends raggedly, has come off where the bend is knocked about, and is gone from the thin working edge
			var painted: bool = mid.x < [-0.06, -0.1, -0.05, -0.07, 0.0, -0.1][k] and float(rings[i + 1][1]) > 0.0062 and not [i, k] in [[10, 1], [11, 1], [12, 4], [13, 2], [8, 4]]
			var bare: bool = minf(rings[i][1], rings[i + 1][1]) < 0.0062   # the edges that do the work are rubbed bright
			var rc := red if painted else (Art.rect("silver") if bare else steel)
			_tint = Palette.BRICK_LIGHT if painted else Palette.SILICATE
			var p := [at[i][k], at[i + 1][k], at[i + 1][k + 1], at[i][k + 1]]
			var n: Vector3 = ((p[2] - p[0]) as Vector3).cross(p[3] - p[1]).normalized()
			var c := Vector3(mid.x, y + apart * (i + 0.5) / last, mid.y)
			if n.dot((p[0] + p[2]) * 0.5 - c) < 0.0:
				n = -n
			var uv := []
			for q: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var x: float = (rings[q[0]][0] as Vector2).x
				if painted:
					uv.append(_uv(rc, (x + 0.245) / 0.27, 0.12 + 0.13 * q[1] + (0.06 if mid.y < -0.05 else 0.0)))
				else:
					uv.append(_uv(rc, (x + 0.25) / 0.54, q[1] / 6.0))
			_quad4(p, [n, n, n, n], uv)
	for e: int in [0, last]:   # both ends closed
		var out: Vector2 = ((rings[e][0] as Vector2) - rings[1 if e == 0 else last - 1][0]).normalized()
		_tint = Palette.SILICATE
		for k in [1, 2, 3, 4]:
			_tri([at[e][0], at[e][k], at[e][k + 1]], [Vector3(out.x, 0, out.y), Vector3(out.x, 0, out.y), Vector3(out.x, 0, out.y)], [_uv(steel, 0.1, 0.2), _uv(steel, 0.11, 0.2), _uv(steel, 0.11, 0.6)])

# The adjustable wrench (#1287): a rusty handle with a hole at +x; at -x the head, turned aside, with the jaw open: the far
# jaw is one piece with the head, the near one slides along it when the knurled worm wheel in its window is turned. No name on it.
func _i_wrench() -> void:
	const Y := 0.0035   # the worm wheel stands out of the plate on both sides
	const RUSTY := Rect2(0.16, 0.56, 0.66, 0.42)   # the rail's rust without its mark and holes
	_slab("rail_side", PackedVector2Array([Vector2(-0.078, -0.015), Vector2(-0.05, -0.0115), Vector2(0.03, -0.0095), Vector2(0.095, -0.0115), Vector2(0.1135, -0.0115),
		Vector2(0.1135, 0.011), Vector2(0.095, 0.0115), Vector2(0.03, 0.01), Vector2(-0.05, 0.012), Vector2(-0.078, 0.017)]), Y + 0.001, Y + 0.012, Basis.IDENTITY, Vector3.ZERO, 0.002, Color.TRANSPARENT, RUSTY)
	_tint = Palette.SILICATE_DARK
	for s: float in [-1.0, 1.0]:   # the long hollow pressed into both sides, full of old dirt
		_flat("rail_side", Vector3(0.026, Y + 0.0065 + s * 0.0058, 0.0002), Vector3(0.064, 0, 0.0004), Vector3(0, 0, 0.0048), Vector3.UP * s, Rect2(0.2, 0.6, 0.6, 0.16))
	_tint = Color.WHITE
	var ring := PackedVector2Array()   # the eye at the end: a ring cut open by a hair, so the hole is a real one
	for i in 11:
		ring.append(Vector2(0.122, 0) + Vector2.from_angle(lerpf(0.001, TAU - 0.001, i / 10.0)) * 0.0142)
	for i in 9:
		ring.append(Vector2(0.1225, 0) + Vector2.from_angle(lerpf(TAU - 0.002, 0.002, i / 8.0)) * 0.0072)
	_slab("rail_side", ring, Y + 0.0005, Y + 0.0125, Basis.IDENTITY, Vector3.ZERO, 0.0, Color.TRANSPARENT, Rect2(0.66, 0.66, 0.14, 0.3))
	var turn := Basis(Vector3.UP, -0.36)
	var o := Vector3(-0.083, Y, 0.0)
	_tint = Palette.SILICATE
	_slab("wire_lead", PackedVector2Array([Vector2(-0.061, -0.012), Vector2(-0.062, -0.019), Vector2(-0.05, -0.031), Vector2(-0.03, -0.037), Vector2(-0.008, -0.032), Vector2(0.012, -0.018), Vector2(0.018, 0.002),
		Vector2(0.014, 0.018), Vector2(0.004, 0.031), Vector2(-0.01, 0.035), Vector2(-0.025, 0.033), Vector2(-0.025, -0.012)]), 0.0, 0.013, turn, o, 0.0018, Color.TRANSPARENT, Rect2(0.03, 0.0, 0.17, 1.0))
	_slab("wire_lead", PackedVector2Array([Vector2(-0.059, 0.012), Vector2(-0.019, 0.012), Vector2(-0.019, 0.04), Vector2(-0.033, 0.0395), Vector2(-0.05, 0.029), Vector2(-0.06, 0.018)]), 0.0015, 0.0155, turn, o, 0.0018, Color.TRANSPARENT, Rect2(0.5, 0.0, 0.14, 1.0))   # the sliding jaw
	_tint = Palette.SILICATE_LIGHT
	for s: float in [-1.0, 1.0]:   # both gripping faces are rubbed bright
		_flat("silver", o + turn * Vector3(-0.0435, 0.0068, s * 0.0118), turn * Vector3(0.0165, 0, 0), Vector3(0, 0.0045, 0), turn * Vector3(0, 0, -s))
	_tint = Palette.NEAR_BLACK
	for s: float in [-1.0, 1.0]:   # the window the wheel sits in
		_flat("silver", o + turn * Vector3(-0.0065, 0.0065 + s * 0.0069, 0.011), turn * Vector3(0.0112, 0, 0), turn * Vector3(0, 0, 0.0138), Vector3.UP * s)
	var along := turn * Basis(Vector3.RIGHT, PI * 0.5)
	var on := o + turn * Vector3(-0.0065, 0.0065, -0.0005)
	for i in 4:   # the wheel: four knurled ridges rubbed by thumbs, black grease in the grooves between them
		var z := 0.0062 * i
		_tint = Palette.SILICATE_LIGHT
		_lathe("silver", [Vector2(0.008, z), Vector2(0.0098, z + 0.0008), Vector2(0.0098, z + 0.0032), Vector2(0.008, z + 0.004)], 8, on, along)
		if i < 3:
			_tint = Palette.SILICATE_DARK
			_lathe("wire_power", [Vector2(0.008, z + 0.004), Vector2(0.008, z + 0.0062)], 8, on, along)
	_tint = Color.WHITE

# The voltage tester (#1288): a screwdriver-shaped pen, its tip at -x (the red screwdriver points the other way). A fat barrel of
# cream plastic gone yellow, a wide black window with the neon bulb in it, brown bakelite at both ends, a steel cap to touch with a
# finger and a pocket clip. Pale and dark in big pieces, so it is still a tester from across the kiosk. The bulb is dead grey:
# nothing here touches current. No name on it.
func _i_voltage_tester() -> void:
	const Y := 0.0155
	var o := Vector3(0, Y, 0)
	var lie := Basis(Vector3.BACK, PI * 0.5)   # heights of the profiles run from the cap (-) to the tip (+)
	_tint = Palette.SILICATE_LIGHT
	_lathe("silver", [Vector2(0.0, -0.081), Vector2(0.0075, -0.0805), Vector2(0.0095, -0.078), Vector2(0.0095, -0.0705)], 8, o, lie)   # the contact cap
	_tint = Palette.VARNISH
	_lathe("spoon", [Vector2(0.0095, -0.0715), Vector2(0.0135, -0.069), Vector2(0.014, -0.058)], 8, o, lie)
	_tint = Palette.PAPER   # yellowest and dirtiest where the fingers hold it
	_lathe("wire_coax", [Vector2(0.0135, -0.058), Vector2(0.0138, -0.044)], 8, o, lie)
	_tint = Palette.COAX_CREAM
	_lathe("wire_coax", [Vector2(0.0138, -0.044), Vector2(0.0132, 0.008)], 8, o, lie)
	_tint = Palette.PAPER
	_lathe("wire_coax", [Vector2(0.0132, 0.008), Vector2(0.0128, 0.016)], 8, o, lie)
	_tint = Palette.VARNISH
	_lathe("spoon", [Vector2(0.0128, 0.016), Vector2(0.0155, 0.02), Vector2(0.0155, 0.026), Vector2(0.006, 0.0365)], 8, o, lie)   # the rim keeps the finger off the steel
	_tint = Color.WHITE
	_tube("wire_power", PackedVector3Array([o + Vector3(-0.035, 0, 0), o + Vector3(-0.062, 0, 0.0005)]), 0.0052, 6, "wire_power")   # insulation down the shaft
	_tint = Palette.WHITEWASH_LIGHT
	_slab("silver", PackedVector2Array([Vector2(-0.06, -0.0036), Vector2(-0.069, -0.0036), Vector2(-0.074, -0.0062), Vector2(-0.0865, -0.0054), Vector2(-0.0855, 0.005), Vector2(-0.074, 0.0066), Vector2(-0.069, 0.0036), Vector2(-0.06, 0.0036)]), Y - 0.0013, Y + 0.0013)   # thin flat tip, a corner gone
	_tint = Palette.SOOT
	_box("silver", "silver", Vector3(0.008, Y + 0.0122, 0), Vector3(0.036, 0.0022, 0.0118))   # the window
	_tint = Palette.GLASS_BLOCK
	_box("silver", "silver", Vector3(0.008, Y + 0.0134, 0.0002), Vector3(0.023, 0.0018, 0.0056))   # the bulb
	_tint = Palette.SOOT
	_flat("silver", Vector3(0.006, Y + 0.0145, 0.0002), Vector3(0.007, 0, 0), Vector3(0, 0, 0.0008), Vector3.UP)   # its wires
	_tint = Palette.SILICATE_LIGHT
	_box("silver", "silver", Vector3(0.0545, Y + 0.0166, 0.001), Vector3(0.037, 0.0013, 0.0062), Basis(Vector3.UP, 0.05) * Basis(Vector3.BACK, 0.04))   # the pocket clip, bent a little
	_box("silver", "silver", Vector3(0.0715, Y + 0.013, 0), Vector3(0.0035, 0.0095, 0.0066))
	_tint = Color.WHITE

# What stays on the car: a stub of the exhaust with a torn lip, running from z 0 towards -z (catalytic_car.gd; not an item).
func _i_cat_stub() -> void:
	_tube("pipe", PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0, -0.05)]), 0.03, 8)
	var lip := [0.028, 0.008, 0.04, 0.014, 0.022, 0.006, 0.033, 0.012]
	for k in 8:
		var a := Vector2.from_angle(TAU * k / 8.0) * 0.031
		var b := Vector2.from_angle(TAU * (k + 1) / 8.0) * 0.031
		var tip := Vector3((a.x + b.x) * 0.62, (a.y + b.y) * 0.62, -0.05 - float(lip[k]))
		var out := Vector3(a.x + b.x, a.y + b.y, 0).normalized()
		var rc := Art.rect("cut_steel")
		_tri([Vector3(a.x, a.y, -0.05), Vector3(b.x, b.y, -0.05), tip], [out, out, out], [_uv(rc, 0, 0), _uv(rc, 1, 0), _uv(rc, 0.5, 1)])
	_disc("cut_steel", Vector3(0, 0, -0.045), Vector3.FORWARD, 0.029, 8)

# A roll of gauze lying on its side, its loose end unrolled a little (#771): a touch bigger than life, or it is a few pixels
func _i_bandage() -> void:
	var lie := Basis(Vector3.BACK, -PI * 0.5)  # the lathe's axis laid along x
	_lathe("gauze", [Vector2(0.032, -0.045), Vector2(0.035, -0.03), Vector2(0.035, 0.03), Vector2(0.032, 0.045)], 12, Vector3(0, 0.035, 0), lie)
	for s in [-1.0, 1.0]:
		_disc("gauze_end", Vector3(s * 0.045, 0.035, 0), Vector3(s, 0, 0), 0.032, 12)
	_flat("gauze", Vector3(0.004, 0.003, 0.055), Vector3(0.042, 0, 0), Vector3(0, 0, 0.028), Vector3.UP)

# The same roll in your hand (#837): no end lying on the table, but a strip pulled off the top that sags away from it.
const GAUZE_STRIP := [Vector3(-0.022, 0.069, 0.035), Vector3(-0.022, 0.073, 0.0), Vector3(-0.022, 0.074, -0.035), Vector3(-0.023, 0.069, -0.072), Vector3(-0.025, 0.057, -0.110), Vector3(-0.027, 0.038, -0.146), Vector3(-0.028, 0.012, -0.178), Vector3(-0.027, -0.022, -0.205), Vector3(-0.024, -0.062, -0.225)]
func _i_bandage_held() -> void:
	var lie := Basis(Vector3.BACK, -PI * 0.5)
	_lathe("gauze", [Vector2(0.032, -0.045), Vector2(0.035, -0.03), Vector2(0.035, 0.03), Vector2(0.032, 0.045)], 12, Vector3(0, 0.035, 0), lie)
	for s in [-1.0, 1.0]:
		_disc("gauze_end", Vector3(s * 0.045, 0.035, 0), Vector3(s, 0, 0), 0.032, 12)
	var n := GAUZE_STRIP.size() - 1
	for i in n:
		var a: Vector3 = GAUZE_STRIP[i]
		var b: Vector3 = GAUZE_STRIP[i + 1]
		_flat("gauze", (a + b) * 0.5, Vector3(0.018, 0, 0), (b - a) * 0.5, (b - a).cross(Vector3.RIGHT).normalized(), Rect2(0.2, float(i) / n, 0.45, 1.0 / n))

# The personal dressing pack (#784): a flat rubberised cushion, its two welded ends pressed thin and notched to tear.
# A bit bigger than life, like the gauze roll. The whole look is here and in _p_ipp / _p_ipp_side.
func _i_dressing() -> void:
	_box("ipp", "ipp_side", Vector3(0, 0.017, 0), Vector3(0.088, 0.034, 0.07))
	_box("ipp", "ipp_side", Vector3(0, 0.035, 0), Vector3(0.07, 0.004, 0.054))  # the swell of the wad inside
	for s in [-1.0, 1.0]:
		_box("ipp_side", "ipp_side", Vector3(s * 0.052, 0.012, 0), Vector3(0.016, 0.006, 0.064), Basis(Vector3.UP, s * 0.06))

# A splint (#785): two weathered slats side by side, a rag wound twice round both with its knot and a loose end.
func _i_splint() -> void:
	for s in [-1.0, 1.0]:
		_box("slat", "slat", Vector3(s * 0.004, 0.006, s * 0.022), Vector3(0.36, 0.012, 0.032), Basis(Vector3.UP, s * 0.02))
	for x in [-0.085, 0.092]:
		_box("splint_rag", "splint_rag", Vector3(x, 0.008, 0), Vector3(0.042, 0.018, 0.088), Basis(Vector3.UP, x * 0.9))
	_box("splint_rag", "splint_rag", Vector3(0.092, 0.022, 0.006), Vector3(0.022, 0.012, 0.024), Basis(Vector3.UP, 0.6))  # the knot
	_flat("splint_rag", Vector3(0.12, 0.003, 0.052), Vector3(0.012, 0, 0.008), Vector3(-0.012, 0, 0.022), Vector3.UP)

# A quarter bottle of vodka (czekuszka, #786): small, flat, lying on its back with the neck away. The whole look is here
# and in _p_vodka_glass / _p_vodka_label.
func _i_vodka(capped := true) -> void:
	var lie := Basis(Vector3.RIGHT, -PI * 0.5)  # the lathe's axis laid along -z
	var mid := Vector3(0, 0.02, 0)
	_lathe("vodka_glass", [Vector2(0.0, -0.085), Vector2(0.033, -0.083), Vector2(0.038, -0.075), Vector2(0.038, 0.028), Vector2(0.032, 0.045),
		Vector2(0.014, 0.06), Vector2(0.0, 0.062)], 12, mid, lie, 0.52)
	_lathe("vodka_label", [Vector2(0.0388, -0.06), Vector2(0.0388, 0.008)], 12, mid, lie, 0.53)
	_lathe("vodka_glass", [Vector2(0.012, 0.055), Vector2(0.012, 0.082), Vector2(0.014, 0.084)], 8, mid, lie)  # the neck
	if capped:
		_lathe("steel", [Vector2(0.0145, 0.083), Vector2(0.0145, 0.099), Vector2(0.0, 0.1)], 8, mid, lie)  # the tin cap

# In your hand (#837) the cap is off.
func _i_vodka_held() -> void:
	_i_vodka(false)

# ---- valuables: a bit bigger than life, or they would be a few pixels ----

func _i_medal() -> void:
	_lathe("coin_edge", [Vector2(0.03, 0.0), Vector2(0.03, 0.007)], 14, Vector3(0, 0, 0.032))
	_disc("medal", Vector3(0, 0.007, 0.032), Vector3.UP, 0.03, 14)
	_box("ribbon", "ribbon", Vector3(0, 0.006, -0.024), Vector3(0.044, 0.006, 0.04), Basis(Vector3.UP, 0.12))
	_box("coin_edge", "coin_edge", Vector3(0.002, 0.008, -0.045), Vector3(0.05, 0.007, 0.007), Basis(Vector3.UP, 0.12))
	_tube("silver", PackedVector3Array([Vector3(0, 0.007, -0.006), Vector3(0, 0.01, 0.002), Vector3(0, 0.007, 0.006)]), 0.004, 4)

func _i_wristwatch() -> void:
	_lathe("coin_edge", [Vector2(0.024, 0.002), Vector2(0.027, 0.008), Vector2(0.024, 0.015)], 12)
	_disc("watch", Vector3(0, 0.015, 0), Vector3.UP, 0.025, 12)
	_box("silver", "silver", Vector3(0.029, 0.008, 0), Vector3(0.007, 0.006, 0.006))
	for s in [-1.0, 1.0]:  # the strap lies in a loose curl
		var c := Vector3(0, 0.008, s * 0.024)
		var a := 0.0
		for k in 4:
			var d := Vector3(sin(a) * s, 0, cos(a) * s)
			var x: Vector3 = Vector3(d.z, 0, -d.x) * s
			_flat("strap", c + d * 0.012, d * 0.0125, x * 0.0125, Vector3.UP, Rect2(k * 0.25, 0, 0.25, 1))
			c += d * 0.024 + Vector3(0, -0.0015, 0)
			a += 0.2 if s > 0.0 else 0.35

func _i_old_coins() -> void:
	var at := [[0, 0, 0], [0.032, 0.012, 0], [-0.022, 0.028, 0], [0.012, -0.034, 0], [-0.034, -0.012, 0], [0.006, 0.01, 1], [-0.012, 0.004, 2], [0.03, -0.02, 1], [0.052, -0.008, 0], [-0.004, 0.056, 0]]
	for i in at.size():
		var r := 0.0205 if i % 3 else 0.017
		var o := Vector3(at[i][0], at[i][2] * 0.0055, at[i][1])
		_lathe("coin_edge", [Vector2(r, 0.0), Vector2(r, 0.005)], 9, o)
		_disc("coin_b" if i % 3 == 0 else "coin_a", o + Vector3(0, 0.005, 0), Vector3(_rng.randf_range(-0.06, 0.06), 1, _rng.randf_range(-0.06, 0.06)).normalized(), r, 9, _rng.randf_range(-0.7, 0.7))

func _i_silver_spoons() -> void:
	var rc := Art.rect("spoon")
	for i in 6:
		var b := Basis(Vector3.UP, (i - 2.5) * 0.13 + _rng.randf_range(-0.04, 0.04))
		var o := Vector3((i - 2.5) * 0.006, 0.004 + (i % 3) * 0.004, 0.05)
		# half widths along the spoon, bowl first, and how deep it sinks
		var w := [[0.0, 0.004, 0.004], [0.012, 0.015, 0.0], [0.028, 0.0175, -0.002], [0.044, 0.011, 0.002], [0.054, 0.0045, 0.006], [0.1, 0.0035, 0.007], [0.135, 0.0065, 0.005], [0.145, 0.004, 0.004]]
		for k in 7:
			var pts := []
			var uvs := []
			for e: Array in [[k, -1.0], [k + 1, -1.0], [k + 1, 1.0], [k, 1.0]]:
				var q: Array = w[e[0]]
				pts.append(o + b * Vector3(q[1] * e[1], q[2], -q[0]))
				uvs.append(_uv(rc, q[0] / 0.145, 0.5 + e[1] * 0.45 * q[1] / 0.0175))
			var n := (b * Vector3(0, 1, (w[k + 1][2] - w[k][2]) * 40.0)).normalized()
			_quad4(pts, [n, n, n, n], uvs)
	_tube("string", PackedVector3Array([Vector3(-0.022, 0.004, -0.025), Vector3(-0.012, 0.02, -0.028), Vector3(0.012, 0.021, -0.024), Vector3(0.022, 0.004, -0.027)]), 0.003, 4)

# ---- electronics ----

func _i_old_tv() -> void:  # on its back, the screen up
	_box("tv_front", "veneer", Vector3(0, 0.15, 0), Vector3(0.38, 0.17, 0.285))
	_box("steel", "steel", Vector3(0.0, 0.035, 0.0), Vector3(0.26, 0.07, 0.2))
	# The tube bulges out of the front
	var rc := Art.rect("tv_front")
	var c := Vector2(86.0 / 224, 76.0 / 168)
	var h := Vector2(62.0 / 224, 54.0 / 168)
	for i in 4:
		for k in 4:
			var pts := []
			var ns := []
			var uvs := []
			for e: Vector2 in [Vector2(i, k), Vector2(i + 1, k), Vector2(i + 1, k + 1), Vector2(i, k + 1)]:
				var q := e / 2.0 - Vector2.ONE
				var uv := c + q * h
				pts.append(Vector3((uv.x - 0.5) * 0.38, 0.2355 + 0.02 * (1.0 - q.x * q.x) * (1.0 - q.y * q.y), (uv.y - 0.5) * 0.285))
				ns.append(Vector3(q.x * 0.35, 1, q.y * 0.35).normalized())
				uvs.append(_uv(rc, uv.x, uv.y))
			_quad4(pts, ns, uvs)
	_lathe("plug", [Vector2(0.024, 0.0), Vector2(0.021, 0.018), Vector2(0.0, 0.018)], 9, Vector3((193.0 / 224 - 0.5) * 0.38, 0.235, (33.0 / 168 - 0.5) * 0.285))

func _i_old_radio() -> void:
	_box("radio_front", "radio_side", Vector3(0, 0.0425, 0), Vector3(0.27, 0.085, 0.18))
	for z in [25.0, 59.0]:
		_lathe("socket", [Vector2(0.02, 0.0), Vector2(0.017, 0.014)], 9, Vector3((137.0 / 168 - 0.5) * 0.27, 0.085, (z / 112 - 0.5) * 0.18))
		_disc("coin_a", Vector3((137.0 / 168 - 0.5) * 0.27, 0.099, (z / 112 - 0.5) * 0.18), Vector3.UP, 0.017, 9)
	_tube("strap", PackedVector3Array([Vector3(-0.1, 0.05, -0.09), Vector3(-0.075, 0.053, -0.118), Vector3(0.075, 0.048, -0.121), Vector3(0.1, 0.05, -0.09)]), 0.008, 5)

func _parts_on(list: Array, y: float) -> void:
	for p: Array in list:
		var s: Vector3 = p[1]
		_box(p[0], p[2] if p.size() > 2 else "plug", Vector3(p[3].x if p.size() > 3 else 0.0, y + s.y * 0.5, p[3].y if p.size() > 3 else 0.0), s)

func _i_circuit_board() -> void:
	_box("board_a", "board_a", Vector3(0, 0.008, 0), Vector3(0.18, 0.005, 0.14))
	var y := 0.0105
	_parts_on([["chip", Vector3(0.045, 0.01, 0.021), "plug", Vector2(-0.05, -0.035)], ["chip", Vector3(0.045, 0.01, 0.021), "plug", Vector2(0.01, -0.035)],
		["chip", Vector3(0.036, 0.01, 0.018), "plug", Vector2(-0.03, 0.012)], ["steel", Vector3(0.03, 0.026, 0.045), "steel", Vector2(0.062, 0.03)], ["contacts", Vector3(0.11, 0.004, 0.012), "contacts", Vector2(-0.02, 0.063)]], y)
	for p in [[0.055, -0.04], [0.075, -0.045], [0.02, 0.02], [-0.068, 0.03]]:
		_lathe("can", [Vector2(0.0085, 0.0), Vector2(0.0085, 0.024)], 7, Vector3(p[0], y, p[1]))
		_disc("silver", Vector3(p[0], y + 0.024, p[1]), Vector3.UP, 0.0085, 7)

func _i_military_board() -> void:
	_box("board_b", "steel", Vector3(0, 0.01, 0), Vector3(0.22, 0.007, 0.175))
	var y := 0.0135
	var l := []
	for i in 3:
		for k in 2:
			l.append(["chip_gold", Vector3(0.034, 0.008, 0.034), "silver", Vector2(-0.062 + i * 0.05, -0.036 + k * 0.05)])
	l.append(["contacts", Vector3(0.17, 0.014, 0.018), "contacts", Vector2(0.0, 0.082)])
	l.append(["steel", Vector3(0.012, 0.018, 0.17), "steel", Vector2(-0.108, 0.0)])  # the metal rails of the rack
	l.append(["steel", Vector3(0.012, 0.018, 0.17), "steel", Vector2(0.108, 0.0)])
	_parts_on(l, y)
	for z in [-0.05, -0.02, 0.012]:
		_tube("winding", PackedVector3Array([Vector3(0.082, y + 0.01, z), Vector3(0.082, y + 0.01, z + 0.022)]), 0.0095, 7, "silver")

func _i_old_fridge() -> void:  # what is left of a fridge: the compressor, a black pot with cut copper pipes
	_lathe("dome", [Vector2(0.075, 0.02), Vector2(0.108, 0.04), Vector2(0.115, 0.1), Vector2(0.115, 0.135), Vector2(0.095, 0.178), Vector2(0.055, 0.198)], 16, Vector3.ZERO, Basis.IDENTITY, 0.86)
	var rc := Art.rect("dome_top")
	for k in 16:
		var a := Vector2.from_angle(TAU * k / 16)
		var b := Vector2.from_angle(TAU * (k + 1) / 16)
		_tri([Vector3(0, 0.203, 0), Vector3(a.x * 0.055, 0.198, a.y * 0.055 * 0.86), Vector3(b.x * 0.055, 0.198, b.y * 0.055 * 0.86)], [Vector3.UP, Vector3.UP, Vector3.UP],
			[_uv(rc, 0.5, 0.5), _uv(rc, 0.5 + a.x * 0.5, 0.5 + a.y * 0.5), _uv(rc, 0.5 + b.x * 0.5, 0.5 + b.y * 0.5)])
	_box("steel", "steel", Vector3(0, 0.011, 0), Vector3(0.27, 0.008, 0.13))
	for x in [-0.115, 0.115]:
		for z in [-0.045, 0.045]:
			_lathe("plug", [Vector2(0.016, 0.0), Vector2(0.013, 0.024), Vector2(0.0, 0.024)], 7, Vector3(x, 0, z))
	_tube("wire_copper", PackedVector3Array([Vector3(0.09, 0.13, 0.04), Vector3(0.13, 0.15, 0.06), Vector3(0.145, 0.19, 0.05), Vector3(0.12, 0.225, 0.01), Vector3(0.06, 0.235, -0.02)]), 0.0075, 6, "cut_copper")
	_tube("wire_copper", PackedVector3Array([Vector3(-0.085, 0.12, 0.045), Vector3(-0.125, 0.14, 0.075), Vector3(-0.13, 0.19, 0.085)]), 0.006, 6, "cut_copper")
	_box("socket", "plug", Vector3(-0.01, 0.1, 0.105), Vector3(0.075, 0.06, 0.035))

func _i_relay_silver() -> void:  # lies on its side, the clear cover long gone
	_box("relay_base", "relay_base", Vector3(0, 0.024, 0.045), Vector3(0.062, 0.048, 0.022))
	_tube("relay_coil", PackedVector3Array([Vector3(-0.008, 0.02, 0.034), Vector3(-0.008, 0.02, -0.026)]), 0.018, 9, "cut_steel")
	_box("steel", "steel", Vector3(-0.008, 0.02, -0.03), Vector3(0.042, 0.036, 0.005))
	for i in 3:
		_box("contacts", "contacts", Vector3(0.018 + i * 0.006, 0.034 - i * 0.012, 0.004), Vector3(0.004, 0.007, 0.062), Basis(Vector3.UP, 0.05 * (i - 1)))
		_lathe("silver", [Vector2(0.006, 0.0), Vector2(0.006, 0.006), Vector2(0.0, 0.006)], 7, Vector3(0.018 + i * 0.006, 0.037 - i * 0.012, -0.022))
	for x in [-0.018, 0.0, 0.018]:
		_box("silver", "silver", Vector3(x, 0.024, 0.062), Vector3(0.005, 0.012, 0.014))

# The farm's two finds (#857), from pictures already on the atlas. A small dented milk can lying on its side...
func _i_milk_can() -> void:
	var lie := Basis(Vector3.BACK, -PI * 0.5)  # the lathe's axis laid along x
	_lathe("silver", [Vector2(0.0, -0.17), Vector2(0.085, -0.17), Vector2(0.092, -0.14), Vector2(0.086, 0.04), Vector2(0.092, 0.06),
		Vector2(0.045, 0.11), Vector2(0.043, 0.14), Vector2(0.055, 0.145), Vector2(0.055, 0.17), Vector2(0.0, 0.17)], 10, Vector3(0, 0.094, 0), lie)
	_tube("silver", PackedVector3Array([Vector3(0.0, 0.185, 0), Vector3(0.05, 0.215, 0), Vector3(0.115, 0.17, 0), Vector3(0.14, 0.14, 0)]), 0.007, 5)

# ...and what is left of a dead battery (#1050): a cracked black case, its front broken out, the grey lead plates standing in rows.
func _i_battery_plates() -> void:
	var up := Basis(Vector3.RIGHT, PI * 0.5)
	_box("dome", "dome", Vector3(0, 0.005, 0), Vector3(0.2, 0.01, 0.12))
	_slab("dome", PackedVector2Array([Vector2(-0.1, 0.0), Vector2(-0.1, -0.09), Vector2(-0.03, -0.094), Vector2(0.0, -0.08), Vector2(0.05, -0.088), Vector2(0.1, -0.07), Vector2(0.1, 0.0)]), -0.003, 0.003, up, Vector3(0, 0, -0.057))
	_slab("dome", PackedVector2Array([Vector2(-0.1, 0.0), Vector2(-0.1, -0.086), Vector2(-0.082, -0.07), Vector2(-0.066, -0.03), Vector2(-0.02, -0.022), Vector2(0.012, -0.034), Vector2(0.03, -0.014), Vector2(0.1, -0.02), Vector2(0.1, 0.0)]), -0.003, 0.003, up, Vector3(0, 0, 0.057))  # the front: a jagged foot of it
	var side := Basis(Vector3.UP, PI * 0.5) * up
	_slab("dome", PackedVector2Array([Vector2(-0.057, 0.0), Vector2(-0.057, -0.086), Vector2(0.02, -0.088), Vector2(0.057, -0.09), Vector2(0.057, 0.0)]), -0.003, 0.003, side, Vector3(-0.099, 0, 0))
	_slab("dome", PackedVector2Array([Vector2(-0.057, 0.0), Vector2(-0.057, -0.02), Vector2(-0.01, -0.05), Vector2(0.057, -0.07), Vector2(0.057, 0.0)]), -0.003, 0.003, side, Vector3(0.099, 0, 0))
	for i in 9:   # the plates, white with sulphate at the top, none quite level, two pulled up
		var tall := 0.082 + _rng.randf_range(-0.006, 0.004) + (0.016 if i == 3 or i == 6 else 0.0)
		var lean := Basis(Vector3.BACK, _rng.randf_range(-0.05, 0.05) + (0.13 if i == 6 else 0.0)) * Basis(Vector3.UP, _rng.randf_range(-0.05, 0.05)) * side
		_tint = Palette.GUARD_CUFF_STEEL if i % 3 else Palette.GUARD_BUCKLE
		_slab("silver", PackedVector2Array([Vector2(-0.047, 0.0), Vector2(-0.047, -tall), Vector2(0.026, -tall), Vector2(0.028, -tall - 0.013), Vector2(0.04, -tall - 0.012), Vector2(0.041, -tall + 0.002), Vector2(0.047, -tall + 0.004), Vector2(0.047, 0.0)]),
			-0.0035, 0.0035, lean, Vector3(-0.08 + i * 0.0195, 0.01, 0.0), 0.0, Palette.CONCRETE_LIGHT)
	_tint = Color.WHITE

# The farm's electric motor (#857): a ribbed drum on two feet, the shaft out of one end, a terminal box on top.
func _i_electric_motor() -> void:
	var lie := Basis(Vector3.BACK, -PI * 0.5)  # the lathe's axis laid along x
	_lathe("steel", [Vector2(0.0, -0.17), Vector2(0.11, -0.17), Vector2(0.11, -0.14), Vector2(0.13, -0.13), Vector2(0.13, 0.13), Vector2(0.11, 0.14), Vector2(0.11, 0.17), Vector2(0.0, 0.17)], 12, Vector3(0, 0.155, 0), lie)
	_tube("cut_steel", PackedVector3Array([Vector3(0.17, 0.155, 0), Vector3(0.25, 0.155, 0)]), 0.028, 7, "cut_steel")
	for x: float in [-0.09, 0.09]:
		_box("steel", "steel", Vector3(x, 0.02, 0), Vector3(0.05, 0.04, 0.3))
	_box("steel", "cut_steel", Vector3(-0.02, 0.3, 0.0), Vector3(0.11, 0.06, 0.09))
	_tube("wire_copper", PackedVector3Array([Vector3(-0.07, 0.3, 0.03), Vector3(-0.15, 0.3, 0.07), Vector3(-0.19, 0.2, 0.11)]), 0.012, 6, "cut_copper")

func _i_parcel() -> void:
	_box("parcel", "parcel", Vector3(0, 0.05, 0), Vector3(0.17, 0.1, 0.13))

# The one that is always there
func _i__bolt() -> void:
	_tube("bolt", PackedVector3Array([Vector3(-0.004, 0.009, 0), Vector3(0.05, 0.006, 0)]), 0.0065, 6, "steel")
	_tube("steel", PackedVector3Array([Vector3(-0.015, 0.011, 0), Vector3(-0.004, 0.011, 0)]), 0.013, 6, "steel")
	_tube("steel", PackedVector3Array([Vector3(0.024, 0.01, 0), Vector3(0.033, 0.01, 0)]), 0.0125, 6, "steel")
