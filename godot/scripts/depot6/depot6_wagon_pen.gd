# Draws the solids of a real-shaped wagon (depot6_running_gear.gd, depot6_box_wagon.gd) into ONE mesh with the photo paint of
# shaders/rolling_wear.gdshader. Flat shading; every face is turned towards the `out` hint, so mirroring through `xf` is safe.
# What the shader reads per point: UV2 = (paint family, part), COLOR.r = 1 - extra dirt, COLOR.g = across a riveted flange (1 = none),
# COLOR.b = 1 - worn to bare steel, UV = lettering, or metres from the middle of a round face, or (metres along the roof arc, 0).
class_name Depot6WagonPen
extends RefCounted

# What a face is (UV2.y). PANE = a window of the coach (UV = its place in coach_windows.png), SCRAP = what lies in the open wagon. LEAF and HARDWARE are the sliding door's (depot6_box_door.gd).
enum {BODY, LEAF, HARDWARE, FRAME, ROOF, GEAR, HOLE, PLANK, ROUND, PANE, SCRAP}

var v := PackedVector3Array()
var n := PackedVector3Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var col := PackedColorArray()

var xf := Transform3D.IDENTITY
var look := Vector2.ZERO      # UV2 of what is drawn next
var tint := Color(1, 1, 1)    # COLOR of what is drawn next
var letters := false          # the lettering of the side runs over it

static var _families: Array = []

func paint(family: String, part: int, dirt := 0.0, worn := 0.0) -> void:
	if _families.is_empty():
		_families = Depot6RollingLook.cfg()["families"]
	look = Vector2(_families.find(family), part)
	tint = Color(1.0 - dirt, 1.0, 1.0 - worn)

func tri(a: Vector3, b: Vector3, c: Vector3, out: Vector3, ua := Vector2(-1, -1), ub := Vector2(-1, -1), uc := Vector2(-1, -1)) -> void:
	a = xf * a
	b = xf * b
	c = xf * c
	var g := (b - a).cross(c - a)
	if g.length_squared() < 1e-14:
		return
	if g.dot(xf.basis * out) > 0.0:  # Godot: front faces wind clockwise
		var t := b
		b = c
		c = t
		var ut := ub
		ub = uc
		uc = ut
	else:
		g = -g
	g = g.normalized()
	if letters:  # the same map as the old side pictures: 12 x 2.9 m from the middle of the side, 1.3 m above the rail
		var way := -1.0 if a.x > 0.0 else 1.0
		ua = Vector2(0.5 + way * a.z / 12.0, (a.y - 1.3) / 2.9)
		ub = Vector2(0.5 + way * b.z / 12.0, (b.y - 1.3) / 2.9)
		uc = Vector2(0.5 + way * c.z / 12.0, (c.y - 1.3) / 2.9)
	v.append_array([a, b, c])
	n.append_array([g, g, g])
	uv.append_array([ua, ub, uc])
	uv2.append_array([look, look, look])
	col.append_array([tint, tint, tint])

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	tri(a, b, c, out)
	tri(a, c, d, out)

# A box; `skip` = letters of the faces nobody can see: x X y Y z Z (small = the low side).
func box(lo: Vector3, hi: Vector3, skip := "") -> void:
	var m := (lo + hi) * 0.5
	var h := (hi - lo) * 0.5
	for f: Array in [["x", Vector3.LEFT], ["X", Vector3.RIGHT], ["y", Vector3.DOWN], ["Y", Vector3.UP], ["z", Vector3.FORWARD], ["Z", Vector3.BACK]]:
		if skip.contains(f[0]):
			continue
		var o: Vector3 = f[1]
		var s := Vector3(o.y, o.z, o.x)
		var t := o.cross(s)
		quad(m + (o - s - t) * h, m + (o + s - t) * h, m + (o + s + t) * h, m + (o - s + t) * h, o)

# A body of revolution round `axis` through `at`; profile = (radius, way along the axis), walked so that the outside lies on the right:
# along the outside with the way growing. `up` = where the first corner points. Round faces get metres from the middle as UV.
func lathe(at: Vector3, axis: Vector3, up: Vector3, profile: Array, sides: int, half_turn := false) -> void:
	var side := axis.cross(up)
	for k in profile.size() - 1:
		var p: Vector2 = profile[k]
		var q: Vector2 = profile[k + 1]
		for i in sides:
			var a0 := TAU * i / sides + (PI / sides if half_turn else 0.0)
			var a1 := a0 + TAU / sides
			var d0 := up * cos(a0) + side * sin(a0)
			var d1 := up * cos(a1) + side * sin(a1)
			var out := (d0 + d1).normalized() * (q.y - p.y) - axis * (q.x - p.x)
			var c0 := Vector2(cos(a0), sin(a0))
			var c1 := Vector2(cos(a1), sin(a1))
			var a := at + d0 * p.x + axis * p.y
			var b := at + d1 * p.x + axis * p.y
			var c := at + d1 * q.x + axis * q.y
			var d := at + d0 * q.x + axis * q.y
			if p.x > 0.0:
				tri(a, b, c, out, c0 * p.x, c1 * p.x, c1 * q.x)
			if q.x > 0.0:
				tri(a, c, d, out, c0 * p.x, c1 * q.x, c0 * q.x)

# A bar, rod or hose along `path`.
func tube(path: Array, r: float, sides: int, caps := false) -> void:
	var rings: Array = []
	var way0: Vector3 = (path[1] - path[0] as Vector3).normalized()
	var u := way0.cross(Vector3.UP if absf(way0.y) < 0.9 else Vector3.RIGHT).normalized()
	for i in path.size():
		var way: Vector3 = ((path[mini(i + 1, path.size() - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized()
		u = (u - way * u.dot(way)).normalized()
		var w := way.cross(u)
		var ring: Array[Vector3] = []
		for s in sides:
			var a := TAU * (s + 0.5) / sides
			ring.append(path[i] + (u * cos(a) + w * sin(a)) * r)
		rings.append(ring)
	for i in path.size() - 1:
		for s in sides:
			var t := (s + 1) % sides
			var mid: Vector3 = (rings[i][s] + rings[i][t] - path[i] * 2.0)
			quad(rings[i][s], rings[i][t], rings[i + 1][t], rings[i + 1][s], mid)
	if caps:
		for e: Array in [[rings[0], path[0] - path[1]], [rings[-1], path[-1] - path[-2]]]:
			for s in range(1, sides - 1):
				tri(e[0][0], e[0][s], e[0][s + 1], e[1])

# A plate with holes cut from sheet: `outline` and `holes` lie in the plane (at, du, dv), the plate reaches from t0 to t1 along `out`.
# faces: "f" front (t1), "b" back (t0), "r" the rim, "h" the insides of the holes.
func plate(at: Vector3, du: Vector3, dv: Vector3, out: Vector3, outline: PackedVector2Array, holes: Array, t0: float, t1: float, faces := "fbrh") -> void:
	# cut into strips through the middle of every hole: the pieces then have no holes and can be made into triangles
	var cuts: Array[float] = []
	for h: PackedVector2Array in holes:
		var mid := 0.0
		for p in h:
			mid += p.x / h.size()
		if not cuts.any(func(c: float) -> bool: return absf(c - mid) < 0.001):
			cuts.append(mid)
	cuts.sort()
	cuts.append(1e3)
	var pieces: Array[PackedVector2Array] = []
	var from := -1e3
	for c in cuts:
		if cuts.size() == 1:
			pieces.append(outline)
			break
		for part in Geometry2D.intersect_polygons(outline, PackedVector2Array([Vector2(from, -1e3), Vector2(c, -1e3), Vector2(c, 1e3), Vector2(from, 1e3)])):
			var left: Array[PackedVector2Array] = [part]
			for h: PackedVector2Array in holes:
				var next: Array[PackedVector2Array] = []
				for l in left:
					next.append_array(Geometry2D.clip_polygons(l, h))
				left = next
			pieces.append_array(left)
		from = c
	for p in pieces:
		var idx := Geometry2D.triangulate_polygon(p)
		if idx.is_empty():
			push_error("depot6 wagon pen: a plate cannot be cut into triangles")
		for k in range(0, idx.size(), 3):
			var q: Array[Vector3] = []
			for j in 3:
				q.append(at + du * p[idx[k + j]].x + dv * p[idx[k + j]].y)
			if faces.contains("f"):
				tri(q[0] + out * t1, q[1] + out * t1, q[2] + out * t1, out)
			if faces.contains("b"):
				tri(q[0] + out * t0, q[1] + out * t0, q[2] + out * t0, -out)
	if faces.contains("r"):
		_rim(at, du, dv, out, outline, t0, t1, 1.0)
	if faces.contains("h"):
		for h: PackedVector2Array in holes:
			_rim(at, du, dv, out, h, t0, t1, -1.0)

func _rim(at: Vector3, du: Vector3, dv: Vector3, out: Vector3, poly: PackedVector2Array, t0: float, t1: float, side: float) -> void:
	var turn := side if Geometry2D.is_polygon_clockwise(poly) else -side
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		var e := (q - p).normalized()
		var o := (du * -e.y + dv * e.x) * turn
		var a := at + du * p.x + dv * p.y
		var b := at + du * q.x + dv * q.y
		quad(a + out * t0, b + out * t0, b + out * t1, a + out * t1, o)

# A pressed-steel hat profile lying on a wall: from a to b, `out` away from the wall. Flanges with rivets, two real flanks, a crown.
# end = (crown, deep) at b, when the profile grows slimmer on its way.
func hat(a: Vector3, b: Vector3, out: Vector3, crown: float, deep: float, flange := 0.045, end := Vector2.ZERO) -> void:
	var across := (b - a).normalized().cross(out).normalized()
	var foot := crown + 0.012
	var keep := tint
	for s: float in [-1.0, 1.0]:
		var i := across * s * foot
		var o := across * s * (foot + flange)
		var c := across * s * crown + out * deep
		var e := c if end == Vector2.ZERO else across * s * end.x + out * end.y
		if flange > 0.0:
			var lift := out * 0.006
			var first := col.size()
			quad(a + i + lift, b + i + lift, b + o + lift, a + o + lift, out)
			for k in range(first, col.size()):  # 0 .. 0.4 across the flange: the shader finds the middle for the rivets
				var off := (xf.affine_inverse() * v[k] - a - i).dot(across * s) / flange
				col[k].g = clampf(off, 0.0, 1.0) * 0.4
		tint = Color(keep.r - 0.3, 1.0, keep.b)  # soot gathers on the flanks: the post stands out even where a lamp shines straight at it
		quad(a + i, b + i, b + e, a + c, across * s)
		tint = keep
	if end == Vector2.ZERO:
		end = Vector2(crown, deep)
	quad(a + across * crown + out * deep, b + across * end.x + out * end.y, b - across * end.x + out * end.y, a - across * crown + out * deep, out)

# One facet of a roof from z0 to z1; a, b = x, y and the metres along the arc; its four corners raised by lift = (a z0, b z0, a z1, b z1).
func facet(a: Vector3, b: Vector3, z0: float, z1: float, lift := Vector4.ZERO) -> void:
	var out := Vector3(a.y - b.y, b.x - a.x, 0)
	var ua := Vector2(a.z, 0)
	var ub := Vector2(b.z, 0)
	tri(Vector3(a.x, a.y + lift.x, z0), Vector3(b.x, b.y + lift.y, z0), Vector3(b.x, b.y + lift.w, z1), out, ua, ub, ub)
	tri(Vector3(a.x, a.y + lift.x, z0), Vector3(b.x, b.y + lift.w, z1), Vector3(a.x, a.y + lift.z, z1), out, ua, ub, ua)

func tris() -> int:
	return v.size() / 3

func mesh(m: Material) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_COLOR] = col
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_material(0, m)
	return out
