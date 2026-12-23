# Parts every locomotive of depot 6 is put together from (the shunter depot6_tgm.gd, the VL10 depot6_vl10_body.gd): windows and louvre
# grilles set INTO a wall, lamps, dished and spoked wheels, leaf springs, handrails, steps, ribbed insulators. `p` = the pen with the photo
# paint, `a` = the pen for glass, copper and insulators (depot6_loco_atlas.gd). Frame: +z along, x across, y from the rail head (m).
class_name Depot6LocoKit
extends RefCounted

const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Atlas := preload("res://scripts/depot6/depot6_loco_atlas.gd")

static func rect(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(minf(x0, x1), minf(y0, y1)), Vector2(maxf(x0, x1), minf(y0, y1)), Vector2(maxf(x0, x1), maxf(y0, y1)), Vector2(minf(x0, x1), maxf(y0, y1))])

# A rectangle with rounded corners, `n` facets each.
static func round_rect(x0: float, y0: float, x1: float, y1: float, r: float, n := 2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: Array in [[x1 - r, y1 - r, 0.0], [x0 + r, y1 - r, 0.5], [x0 + r, y0 + r, 1.0], [x1 - r, y0 + r, 1.5]]:
		for i in n + 1:
			var a: float = PI * (float(c[2]) + 0.5 * i / n)
			out.append(Vector2(float(c[0]) + cos(a) * r, float(c[1]) + sin(a) * r))
	return out

static func circle(c: Vector2, r: float, n: int, turn := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(c + Vector2.from_angle(TAU * i / n + turn) * r)
	return out

# Two discs of different size and the web between them, as one outline: a crank, a gear case.
static func pear(c0: Vector2, r0: float, c1: Vector2, r1: float, n: int) -> PackedVector2Array:
	var pts := circle(c0, r0, n)
	pts.append_array(circle(c1, r1, n))
	var out := Geometry2D.convex_hull(pts)
	out.resize(out.size() - 1)
	return out

static func flip(poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(poly.size() - 1, -1, -1):   # backwards: the outline keeps turning the same way
		out.append(Vector2(-poly[i].x, poly[i].y))
	return out

# Skin between two rings with the same number of points; every face looks away from `from`.
static func skin(p: Pen, r0: Array, r1: Array, from: Vector3, closed := false) -> void:
	for i in r0.size() - (0 if closed else 1):
		var j := (i + 1) % r0.size()
		var mid: Vector3 = (r0[i] + r0[j] + r1[i] + r1[j]) * 0.25
		p.quad(r0[i], r0[j], r1[j], r1[i], mid - from)

# The hole's lining and a frame `wide` round it, `proud` of the wall. The wall itself must have the hole `poly`.
static func frame(p: Pen, at: Vector3, du: Vector3, dv: Vector3, out: Vector3, poly: PackedVector2Array, wide: float, deep: float, proud: float) -> void:
	var big := Geometry2D.offset_polygon(poly, wide, Geometry2D.JOIN_MITER)
	p.plate(at, du, dv, out, big[0], [poly], 0.0, proud, "fr")
	for i in poly.size():
		var q := poly[i]
		var r := poly[(i + 1) % poly.size()]
		var mid := (q + r) * 0.5
		var c := Vector2.ZERO
		for k in poly:
			c += k / poly.size()
		var u := at + du * q.x + dv * q.y
		var v := at + du * r.x + dv * r.y
		p.quad(u - out * deep, v - out * deep, v + out * proud, u + out * proud, du * (c - mid).x + dv * (c - mid).y)

# A window: frame, lining, and the pane `deep` behind the wall. hole = a smashed pane: only shards stand in the frame, black behind.
static func window(p: Pen, a: Pen, at: Vector3, du: Vector3, dv: Vector3, out: Vector3, poly: PackedVector2Array, wide := 0.04, deep := 0.045, proud := 0.018, cell := "glass", hole := PackedVector2Array()) -> void:
	frame(p, at, du, dv, out, poly, wide, deep, proud)
	var from := a.v.size()
	a.plate(at, du, dv, out, poly, [] if hole.is_empty() else [hole], 0.0, -deep, "f")
	Atlas.stamp(a, from, cell, du, dv)
	if not hole.is_empty():
		var look := p.look
		var tint := p.tint
		p.paint("black", Pen.HOLE)
		p.plate(at, du, dv, out, poly, [], 0.0, -deep - 0.12, "f")
		p.look = look
		p.tint = tint

# A louvre grille in a hole: frame, lining, dark behind, tilted slats that shed the rain. w along du, h along dv, `at` = its middle.
static func grille(p: Pen, at: Vector3, du: Vector3, dv: Vector3, out: Vector3, w: float, h: float, slats: int, deep := 0.08, wide := 0.03, proud := 0.015, lost := -1) -> void:
	var look := p.look
	var tint := p.tint
	frame(p, at, du, dv, out, rect(-w / 2.0, -h / 2.0, w / 2.0, h / 2.0), wide, deep, proud)
	p.paint("black", Pen.HOLE)
	var u := du * w * 0.5
	p.quad(at - u - dv * h * 0.5 - out * deep, at + u - dv * h * 0.5 - out * deep, at + u + dv * h * 0.5 - out * deep, at - u + dv * h * 0.5 - out * deep, out)
	p.look = look
	p.tint = tint
	var step := h / slats
	for i in slats:
		if i == lost:
			continue
		var y := -h * 0.5 + step * i
		var sag := dv * (0.03 if i == lost + 1 and lost >= 0 else 0.0)   # the neighbour of a lost slat hangs
		var lip := at + dv * (y + 0.004) + out * 0.004                   # the outer, lower edge
		var top := at + dv * (y + step * 0.80) - out * deep * 0.75       # the inner, upper edge
		p.quad(lip - u, lip + u - sag, top + u - sag, top - u, out + dv)
		p.quad(lip - u, lip + u - sag, lip + u - sag + dv * 0.013, lip - u + dv * 0.013, out)

# A lamp: a drum along `axis` with a rim, the dead lens sunk into it. visor = m the peak sticks out over it.
static func lamp(p: Pen, a: Pen, at: Vector3, axis: Vector3, up: Vector3, r: float, long: float, sides := 10, visor := 0.0, cell := "lens") -> void:
	p.lathe(at, axis, up, [Vector2(r * 0.72, -long), Vector2(r * 0.93, -long * 0.75), Vector2(r * 0.93, -0.035), Vector2(r, -0.03), Vector2(r, 0.0), Vector2(r * 0.84, 0.0), Vector2(r * 0.80, -0.04)], sides, true)
	var from := a.v.size()
	a.lathe(at, axis, up, [Vector2(r * 0.82, -0.035), Vector2(0.0, -0.02)], sides, true)
	Atlas.stamp(a, from, cell, up.cross(axis), up)
	if visor > 0.0:
		var side := axis.cross(up)
		for i in 4:
			var d0 := up * cos(-1.2 + 0.6 * i) + side * sin(-1.2 + 0.6 * i)
			var d1 := up * cos(-0.6 + 0.6 * i) + side * sin(-0.6 + 0.6 * i)
			var f0 := axis * visor * (1.0 if i > 0 else 0.35)
			var f1 := axis * visor * (1.0 if i < 3 else 0.35)
			for o: float in [1.0, -1.0]:
				p.quad(at + d0 * r * 1.02, at + d1 * r * 1.02, at + d1 * r * 1.06 + f1, at + d0 * r * 1.06 + f0, (d0 + d1) * o)

# A stack of spring leaves seen from the side: long leaves on top, the ends bent by `bow` (m, + = up). `at` = the middle of its underside.
static func leaf_spring(p: Pen, at: Vector3, along: Vector3, up: Vector3, out: Vector3, half: float, leaves: int, leaf: float, wide: float, bow: float) -> void:
	var right := PackedVector2Array()
	for i in leaves:
		var reach := half * (0.30 + 0.70 * (i + 1.0) / leaves)
		var y := leaf * i
		if i == 0:
			right.append(Vector2(0.0, y))
		right.append(Vector2(reach, y + bow * pow(reach / half, 2.0)))
		right.append(Vector2(reach, y + leaf + bow * pow(reach / half, 2.0)))
	var top := leaf * leaves
	right.append(Vector2(half * 0.5, top + bow * 0.25))
	right.append(Vector2(0.0, top))
	for i in range(right.size() - 2, 0, -1):
		right.append(Vector2(-right[i].x, right[i].y))
	p.plate(at, along, up, out, right, [], -wide * 0.5, wide * 0.5)

# A bar along `path` held off the wall on short feet at the listed points; `wall` = from the bar to the wall.
static func rail(p: Pen, path: Array, r: float, feet: Array, wall: Vector3, sides := 4) -> void:
	p.tube(path, r, sides, true)
	for f: Vector3 in feet:
		p.tube([f, f + wall], r * 0.9, 3)

# A wheel of side s on the axle at (y, z): flange inside, tread on the rail, `spokes` holes through it (0 = a dished disc).
static func wheel(p: Pen, s: float, y: float, z: float, r: float, sides: int, spokes: int) -> void:
	var at := Vector3(0, y, z)
	var out := Vector3(s, 0, 0)
	var down := Vector3.DOWN
	var rim := r - 0.085
	p.paint("steel", Pen.GEAR, 0.0, 1.0)  # rolled bright by the rail
	p.lathe(at, out, down, [Vector2(r + 0.028, 0.737), Vector2(r, 0.765), Vector2(r - 0.008, 0.89)], sides)
	p.paint("steel", Pen.GEAR, 0.3)
	p.lathe(at, out, down, [Vector2(rim if spokes > 0 else 0.0, 0.745), Vector2(r + 0.028, 0.737)], sides)
	p.paint("steel", Pen.GEAR, 0.1)
	if spokes == 0:
		p.lathe(at, out, down, [Vector2(r - 0.008, 0.89), Vector2(rim, 0.888), Vector2(rim - 0.03, 0.835), Vector2(r * 0.36, 0.80), Vector2(r * 0.30, 0.875), Vector2(r * 0.16, 0.895), Vector2(0.0, 0.895)], sides)
		return
	p.lathe(at, out, down, [Vector2(r - 0.008, 0.89), Vector2(rim, 0.888), Vector2(rim - 0.01, 0.85)], sides)
	var holes: Array = []
	for i in spokes:
		var a := TAU * (i + 0.5) / spokes
		var half := PI / spokes
		holes.append(PackedVector2Array([Vector2.from_angle(a - half * 0.70) * (rim - 0.04), Vector2.from_angle(a + half * 0.70) * (rim - 0.04), Vector2.from_angle(a + half * 0.45) * r * 0.36, Vector2.from_angle(a - half * 0.45) * r * 0.36]))
	p.plate(at, Vector3.BACK, Vector3.UP, out, circle(Vector2.ZERO, rim, sides, PI * 0.5), holes, 0.775, 0.85, "fbh")
	p.lathe(at, out, down, [Vector2(r * 0.30, 0.85), Vector2(r * 0.27, 0.90), Vector2(0.0, 0.90)], 8)

# Steps you can look through: two side plates and treads between them. Side s, z0..z1, from the lowest tread up to `top`.
static func steps(p: Pen, s: float, x0: float, x1: float, z0: float, z1: float, heights: Array, top: float, bent := 0.0) -> void:
	p.paint("steel", Pen.GEAR, 0.1)
	var low := float(heights[0]) - 0.05
	for z: float in [z0, z1]:
		p.plate(Vector3(0, 0, z), Vector3(s, 0, 0), Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(x0 + 0.06, low), Vector2(x1, low), Vector2(x1, low + 0.10), Vector2(x0 + 0.09, top), Vector2(x0, top), Vector2(x0, low + 0.25)]), [], -0.008, 0.008)
	for i in heights.size():
		var y := float(heights[i])
		var tilt := bent if i == 0 else 0.0   # the lowest one gets all the kicks
		p.paint("steel", Pen.GEAR, 0.0, 0.6)
		var lo := Vector3(minf(s * x0, s * x1), y - 0.022, z0 + 0.008)
		var hi := Vector3(maxf(s * x0, s * x1), y, z1 - 0.008)
		var home := p.xf
		p.xf = home * Transform3D(Basis(Vector3.RIGHT, tilt), (lo + hi) * 0.5) * Transform3D(Basis.IDENTITY, -(lo + hi) * 0.5)
		p.box(lo, hi)
		p.xf = home

# A ribbed insulator standing at `at`, h high.
static func insulator(a: Pen, at: Vector3, r: float, h: float, sheds: int, sides := 7) -> void:
	var prof: Array = [Vector2(r * 0.55, 0.0)]
	for i in sheds:
		var y := h * (i + 0.35) / sheds
		prof.append_array([Vector2(r * 0.55, y), Vector2(r, y - h * 0.06 / sheds), Vector2(r * 0.62, y + h * 0.34 / sheds)])
	prof.append_array([Vector2(r * 0.5, h), Vector2(0.0, h)])
	var from := a.v.size()
	a.lathe(at, Vector3.UP, Vector3.BACK, prof, sides)
	Atlas.stamp(a, from, "glaze", Vector3.RIGHT, Vector3.UP)

# One mesh out of several pens: [[pen, material], ...] in this order.
static func mesh(list: Array) -> Dictionary:
	var out := ArrayMesh.new()
	var tris := 0
	var far := 0.0
	for e: Array in list:
		var p: Pen = e[0]
		if p.v.is_empty():
			continue
		var one := p.mesh(e[1])
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, one.surface_get_arrays(0))
		out.surface_set_material(out.get_surface_count() - 1, e[1])
		tris += p.tris()
		for q in p.v:
			far = maxf(far, q.length())
	return {"mesh": out, "tris": tris, "radius": far, "surfaces": out.get_surface_count()}

# The photo paint of `kind` with the numbers of this vehicle's own data on top.
static func paint_material(kind: String, look: Dictionary) -> ShaderMaterial:
	var m := Depot6RollingLook.material(kind)
	for k: String in look:
		m.set_shader_parameter(k, float(look[k]))
	return m
