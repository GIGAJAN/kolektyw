# Depot 6 wagon and shunter detail (#493): bogies with real wheels, buffers, couplers, and one dress function per kind.
# Everything stays inside the wagon's collider box (len x w x h), so the one collider and the track fit are unchanged.
# Local frame: a = along the wagon (0 = centre), c = across (mirrored by box2), y = height ABOVE THE RAIL TOP.
# Geometry is merged per colour (mesh_merge.gd), so detail costs triangles, not draw calls.
class_name Depot6RollingParts
extends RefCounted

const SIDES := 8
var z: Depot6Zone
var o: Vector2
var d: Vector2
var rt: float

func _init(zone: Depot6Zone, origin: Vector2, dir: Vector2, rail_top: float) -> void:
	z = zone
	o = origin
	d = dir
	rt = rail_top

# Box in the wagon frame, y above the rail top.
func box(a0: float, a1: float, c0: float, c1: float, y0: float, y1: float, col: String) -> void:
	z.obox(o, d, a0, a1, c0, c1, rt + y0, rt + y1, col)

# The same box on both sides of the wagon (c0..c1 and -c1..-c0).
func box2(a0: float, a1: float, c0: float, c1: float, y0: float, y1: float, col: String) -> void:
	box(a0, a1, c0, c1, y0, y1, col)
	box(a0, a1, -c1, -c0, y0, y1, col)

# Box at an end: a0, a1 are distances from the centre, sg = +1 / -1 picks the end.
func abox(sg: float, a0: float, a1: float, c0: float, c1: float, y0: float, y1: float, col: String) -> void:
	box(minf(sg * a0, sg * a1), maxf(sg * a0, sg * a1), c0, c1, y0, y1, col)

func _w(v: Vector3) -> Vector3:
	return Vector3(o.x + d.x * v.x - d.y * v.y, rt + v.z, o.y + d.y * v.x + d.x * v.y)

func _wv(v: Vector3) -> Vector3:
	return Vector3(d.x * v.x - d.y * v.y, v.z, d.y * v.x + d.x * v.y)

# 8-sided cylinder. axis 0 = along the wagon, 1 = across, 2 = up; (a, c, y) = centre of the start face, l = length.
func cyl(axis: int, a: float, c: float, y: float, r: float, l: float, col: String) -> void:
	var cn := [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)][axis] as Vector3
	var ring0: Array[Vector3] = []
	var ring1: Array[Vector3] = []
	var rad: Array[Vector3] = []
	for i in SIDES:
		var t := TAU * (float(i) + 0.5) / float(SIDES)
		var u := cos(t) * r
		var v := sin(t) * r
		var rv := Vector3(cos(t), sin(t), 0.0)
		var p := Vector3(a, c, y)
		match axis:
			0:
				p += Vector3(0, u, v); rv = Vector3(0, cos(t), sin(t))
			1:
				p += Vector3(u, 0, v); rv = Vector3(cos(t), 0, sin(t))
			_:
				p += Vector3(u, v, 0)
		ring0.append(_w(p))
		ring1.append(_w(p + cn * l))
		rad.append(_wv(rv))
	var centre0 := _w(Vector3(a, c, y))
	var centre1 := _w(Vector3(a, c, y) + cn * l)
	for i in SIDES:
		var j := (i + 1) % SIDES
		var n := (rad[i] + rad[j]).normalized()
		z.tri(ring0[i], ring0[j], ring1[j], n, col)
		z.tri(ring0[i], ring1[j], ring1[i], n, col)
		z.tri(centre0, ring0[i], ring0[j], -_wv(cn), col)
		z.tri(centre1, ring1[i], ring1[j], _wv(cn), col)

# Two bogies: side frames, bolster, two wheelsets each (wheels, axle, axle boxes, leaf springs).
func bogies(k: Dictionary) -> void:
	var bat := float(k["bogieAt"])
	var bl := float(k["bogieLen"]) / 2.0
	var off := minf(0.9, bl - 0.45)
	for sg in [1.0, -1.0]:
		var a0: float = sg * bat
		box2(a0 - bl, a0 + bl, 0.92, 1.08, 0.55, 0.85, "steel")
		box(a0 - 0.45, a0 + 0.45, -0.95, 0.95, 0.6, 0.8, "steel")
		for ax in [1.0, -1.0]:
			var aa: float = a0 + ax * off
			box(aa - 0.04, aa + 0.04, -0.75, 0.75, 0.38, 0.46, "coal")
			box2(aa - 0.17, aa + 0.17, 0.78, 0.98, 0.3, 0.6, "steel")
			box2(aa - 0.5, aa + 0.5, 0.9, 1.0, 0.62, 0.68, "steel")
			cyl(1, aa, 0.62, 0.42, 0.42, 0.12, "coal")
			cyl(1, aa, -0.74, 0.42, 0.42, 0.12, "coal")
			cyl(1, aa, 0.74, 0.42, 0.12, 0.08, "steel")
			cyl(1, aa, -0.82, 0.42, 0.12, 0.08, "steel")

# Buffer beam, buffers (stem + 8-sided plate), screw coupling and brake hoses at both ends. warning = yellow/black beam (shunter).
func ends(k: Dictionary, cm: Dictionary, warning: bool) -> void:
	var half := float(k["len"]) / 2.0
	var bw := minf(float(k["w"]) / 2.0 - 0.05, 1.5 if warning else 1.3)
	var by := float(cm["bufY"])
	var ba := float(cm["bufAcross"])
	for sg in [1.0, -1.0]:
		if warning:
			var n := 10
			for i in n:
				var c0 := -bw + 2.0 * bw * float(i) / float(n)
				abox(sg, half - 0.38, half - 0.2, c0, c0 + 2.0 * bw / float(n), 0.8, 1.35, "yellow" if i % 2 == 0 else "warnBlack")
		else:
			abox(sg, half - 0.38, half - 0.2, -bw, bw, 0.85, 1.3, "steel")
		for ac in [1.0, -1.0]:
			var cc: float = ac * ba
			abox(sg, half - 0.2, half - 0.1, cc - 0.06, cc + 0.06, by - 0.06, by + 0.06, "steel")
			cyl(0, half - 0.1 if sg > 0.0 else -half, cc, by, 0.19, 0.1, "steel")
		abox(sg, half - 0.5, half - 0.02, -0.05, 0.05, by - 0.13, by - 0.03, "steel")
		abox(sg, half - 0.55, half - 0.4, -0.12, 0.12, 0.6, by - 0.13, "coal")
		abox(sg, half - 0.12, half - 0.02, -0.04, 0.04, 0.78, by - 0.03, "steel")
		for hc in [0.45, -0.5]:
			abox(sg, half - 0.3, half - 0.25, hc, hc + 0.05, 0.75, 1.0, "coal")

# Sole bars, centre beam and brake cylinder under a wagon body.
func underframe(body: float, fl: float) -> void:
	box2(-body, body, 0.9, 1.3, 0.9, fl, "steel")
	box(-body, body, -0.12, 0.12, 0.95, fl, "steel")
	cyl(1, 0.0, -0.35, 0.8, 0.2, 0.7, "steel")

# Roof rounded in three steps (steel); peak at h - 0.1 so vents can stand on it. Body top is at h - ROOF.
const ROOF := 0.35
func roof(body: float, hw: float, h: float) -> void:
	box(-body, body, -hw, hw, h - ROOF, h - 0.25, "steel")
	box(-body, body, -(hw - 0.25), hw - 0.25, h - 0.25, h - 0.17, "steel")
	box(-body, body, -(hw - 0.6), hw - 0.6, h - 0.17, h - 0.1, "steel")

# --- Detail helpers (#617). All inside the collider box; they add triangles only, colours are merged per colour. ---

# Painted wagon number as seven-segment glyphs (stencil) on a side: a0 = left edge along the wagon, y0 = bottom, sg = side (+1 / -1).
# Digits come from the placement position, so a rebuilt place shows the same numbers.
func stencil_number(a0: float, y0: float, c: float, sg: float, col: String, digits: int = 6) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2(roundf(o.x * 10.0), roundf(o.y * 10.0)))
	var gw := 0.14  # glyph width; height 0.24, stroke 0.03
	var hh := 0.21
	# segments as [x0, v0, x1, v1] on a 0..1 grid: bottom, middle, top, lower-left, lower-right, upper-left, upper-right
	var segs := [[0.0, 0.0, 1.0, 0.0], [0.0, 0.5, 1.0, 0.5], [0.0, 1.0, 1.0, 1.0], [0.0, 0.0, 0.0, 0.5], [1.0, 0.0, 1.0, 0.5], [0.0, 0.5, 0.0, 1.0], [1.0, 0.5, 1.0, 1.0]]
	for g in digits:
		var ga := a0 + float(g) * (gw + 0.08)
		var mask := rng.randi_range(40, 126)
		for si in 7:
			if (mask >> si) & 1 == 0:
				continue
			var sm: Array = segs[si]
			var xa: float = ga + float(sm[0]) * (gw - 0.03)
			var ya: float = y0 + float(sm[1]) * hh
			var yb: float = y0 + float(sm[3]) * hh + 0.03
			if sm[1] == sm[3]:  # horizontal stroke
				side_box(xa, xa + 0.03 + (gw - 0.06), ya, ya + 0.03, c, sg, col)
			else:
				side_box(xa, xa + 0.03, ya, yb, c, sg, col)

# A flat strip proud of a side wall: c = wall face, 0.015 thick, on side sg.
func side_box(a0: float, a1: float, y0: float, y1: float, c: float, sg: float, col: String) -> void:
	box(a0, a1, minf(sg * c, sg * (c + 0.015)), maxf(sg * c, sg * (c + 0.015)), y0, y1, col)

# Row of rivet heads (tiny cubes) on both sides, from a0 to a1, at height y, on the face at c.
func rivets(a0: float, a1: float, c: float, y: float, pitch: float) -> void:
	var a := a0
	while a <= a1:
		box2(a - 0.02, a + 0.02, c, c + 0.02, y, y + 0.04, "steel")
		a += pitch

# End ladder: two rails and rungs on the end face, between floor and top.
func end_ladder(body: float, fl: float, top: float, rungs: int = 8) -> void:
	for sg in [1.0, -1.0]:
		abox(sg, body, body + 0.05, 0.3, 0.36, fl + 0.1, top - 0.1, "steel")
		abox(sg, body, body + 0.05, -0.36, -0.3, fl + 0.1, top - 0.1, "steel")
		for i in rungs:
			var y := fl + 0.25 + float(i) * (top - fl - 0.6) / float(rungs - 1)
			abox(sg, body, body + 0.05, -0.3, 0.3, y, y + 0.04, "steel")

# Things hanging under the floor: air reservoir, water tank, battery boxes, brake rods, all between the bogies.
func underframe_gear(body: float, fl: float, tank: bool) -> void:
	cyl(0, 1.4, 0.0, 0.85, 0.2, 2.6, "steel")  # air reservoir along the centre line
	box(-1.2, -0.1, -0.32, 0.32, 0.75, 0.95, "steel")  # brake distributor
	for sg in [1.0, -1.0]:
		box(sg * 4.1 - 0.7, sg * 4.1 + 0.7, 0.75, 1.15, 0.78, fl - 0.08, "coal")
		box(sg * 4.1 - 0.7, sg * 4.1 + 0.7, -1.15, -0.75, 0.78, fl - 0.08, "coal")  # battery boxes (both sides)
		box(sg * 4.1 - 0.72, sg * 4.1 + 0.72, 0.75, 1.17, fl - 0.12, fl - 0.08, "steel")  # their lids
		box(sg * 4.1 - 0.72, sg * 4.1 + 0.72, -1.17, -0.75, fl - 0.12, fl - 0.08, "steel")
	if tank:
		cyl(0, -4.5, 0.0, 0.8, 0.3, 3.4, "steel")  # water tank
		box(-4.2, -3.9, -0.34, 0.34, 0.6, 0.65, "steel")
	var rod := body * 0.7
	box(-rod, rod, -0.04, 0.04, 0.88, 0.92, "steel")  # brake pull rod
	box(-rod, rod, 0.35, 0.39, 0.85, 0.89, "steel")

func covered(k: Dictionary, colour: String) -> void:
	var body := float(k["body"]) / 2.0
	var hw := float(k["w"]) / 2.0
	var hb := hw - 0.05
	var fl := float(k["floor"])
	var h := float(k["h"])
	var top := h - ROOF
	underframe(body, fl)
	box(-body, body, -hb, hb, fl, top, colour)
	roof(body, hw, h)
	var a := -body + 0.35
	while a < body - 0.3:
		if absf(a) > 2.2:
			box2(a - 0.05, a + 0.05, hb, hw, fl, top, colour)
		a += 1.2
	box2(-body, body, hb, hw - 0.01, top - 0.15, top - 0.05, "steel")
	# sliding door with its top and bottom rail
	box2(-0.95, 0.95, hb, hw - 0.02, fl + 0.1, fl + 2.3, colour)
	box2(-0.98, -0.92, hb, hw, fl + 0.1, fl + 2.3, "steel")
	box2(0.92, 0.98, hb, hw, fl + 0.1, fl + 2.3, "steel")
	box2(-1.9, 1.9, hb, hw, fl + 2.35, fl + 2.43, "steel")
	box2(-1.9, 1.9, hb, hw - 0.02, fl + 0.02, fl + 0.08, "steel")
	box2(0.7, 0.8, hw - 0.02, hw, fl + 1.0, fl + 1.3, "coal")
	# end ladder
	box(body, body + 0.05, 0.3, 0.36, fl + 0.1, top - 0.1, "steel")
	box(body, body + 0.05, -0.36, -0.3, fl + 0.1, top - 0.1, "steel")
	for i in 8:
		var y := fl + 0.25 + float(i) * (top - fl - 0.6) / 7.0
		box(body, body + 0.05, -0.3, 0.3, y, y + 0.04, "steel")

func open_wagon(k: Dictionary, colour: String) -> void:
	var body := float(k["body"]) / 2.0
	var hw := float(k["w"]) / 2.0
	var hb := hw - 0.05
	var fl := float(k["floor"])
	var top := float(k["h"])
	var t := 0.1
	underframe(body, fl)
	box(-body, body, -hb, hb, fl, fl + 0.1, colour)
	box(-body + t, body - t, -hb + t, hb - t, fl + 0.1, fl + 0.12, "woodDark")
	box2(-body, body, hb - t, hb, fl, top, colour)
	for sg in [1.0, -1.0]:
		abox(sg, body - t, body, -hb, hb, fl, top, colour)
	for i in 9:
		var a := -body + 0.1 + float(i) * (2.0 * body - 0.2) / 8.0
		box2(a - 0.06, a + 0.06, hb, hw, fl, top, "steel")
	box2(-body, body, hb - t - 0.02, hw, top - 0.08, top, "steel")
	box2(-body, body, hb, hw - 0.01, fl + 0.9, fl + 1.0, "steel")
	# side flaps: outlines of three drop doors
	for fa in [-4.0, -1.3, 1.3, 4.0]:
		box2(fa - 0.02, fa + 0.02, hb, hw - 0.02, fl + 0.15, fl + 0.9, "steel")
	box2(-4.0, 4.0, hb, hw - 0.02, fl + 0.15, fl + 0.19, "steel")
	open_extra(k, hw, hb, fl, top, body)

# Open wagon detail (#617): hinges and latches on the drop doors, rim rivets, end ladders, hand brake, a heap of scrap inside, number.
func open_extra(k: Dictionary, hw: float, hb: float, fl: float, top: float, body: float) -> void:
	underframe_gear(body, fl, false)
	for fa in [-2.65, 2.65]:  # door pairs: latch bar and handle
		box2(fa - 0.35, fa + 0.35, hw - 0.02, hw + 0.0, fl + 0.5, fl + 0.53, "steel")
		box2(fa - 0.04, fa + 0.04, hw - 0.02, hw + 0.0, fl + 0.35, fl + 0.75, "steel")
	for fa in [-5.6, -4.0, -1.3, 1.3, 4.0, 5.6]:  # hinges on the bottom of each flap
		box2(fa - 0.06, fa + 0.06, hb, hw - 0.005, fl + 0.14, fl + 0.19, "steel")
	rivets(-body + 0.3, body - 0.3, hw - 0.02, top - 0.2, 0.5)
	rivets(-body + 0.3, body - 0.3, hw - 0.02, fl + 0.95, 0.5)
	end_ladder(body, fl, top, 7)
	# hand brake post + wheel on one end platform
	box(body - 0.5, body - 0.3, 0.9, 1.1, fl, top - 0.55, "steel")
	cyl(2, body - 0.4, 1.0, top - 0.55, 0.05, 0.4, "steel")
	cyl(2, body - 0.4, 1.0, top - 0.17, 0.26, 0.04, "steel")  # hand brake wheel, flat on top of the post
	# a heap of scrap inside, seeded by the wagon position, below the rim so the collider stays the same
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2(roundf(o.x * 10.0), roundf(o.y * 10.0))) + 7
	for i in 14:
		var a := rng.randf_range(-body + 0.6, body - 0.6)
		var c := rng.randf_range(-hb + 0.4, hb - 0.4)
		var s := rng.randf_range(0.3, 0.9)
		var hgt := rng.randf_range(0.15, 0.55) * (1.0 - absf(a) / body * 0.5)
		box(a - s, a + s, c - s * 0.7, c + s * 0.7, fl + 0.12, fl + 0.12 + hgt, "rust" if rng.randf() < 0.6 else "coal")
	stencil_number(-5.6, fl + 0.3, hw - 0.015, 1.0, "yellow")
	stencil_number(3.0, fl + 0.3, hw - 0.015, -1.0, "yellow")

func coach(k: Dictionary, colour: String) -> void:
	var body := float(k["body"]) / 2.0
	var half := float(k["len"]) / 2.0
	var hw := float(k["w"]) / 2.0
	var hb := hw - 0.1
	var fl := float(k["floor"])
	var h := float(k["h"])
	var top := h - ROOF
	underframe(body, fl)
	box(-body, body, -hb, hb, fl, top, colour)
	roof(body, hw, h)
	# window row: belts proud of the wall, then every window gets a frame with a mullion, a drop-light bar and a latch (#617)
	box2(-9.7, 9.7, hb, hw - 0.03, fl + 0.78, fl + 0.88, colour)
	box2(-9.7, 9.7, hb, hw - 0.03, fl + 2.05, fl + 2.15, colour)
	for i in 11:
		var a := -9.0 + 1.8 * float(i)
		box2(a - 0.5, a + 0.5, hb, hb + 0.015, fl + 0.9, fl + 2.05, "glass")
		box2(a - 0.55, a - 0.48, hb, hw - 0.03, fl + 0.88, fl + 2.05, "steel")  # frame posts, proud of the glass
		box2(a + 0.48, a + 0.55, hb, hw - 0.03, fl + 0.88, fl + 2.05, "steel")
		box2(a - 0.48, a + 0.48, hb, hw - 0.035, fl + 1.55, fl + 1.6, "steel")  # drop-light bar: the upper part opens
		box2(a - 0.02, a + 0.02, hb, hw - 0.04, fl + 0.9, fl + 2.05, "steel")  # mullion
		box2(a + 0.2, a + 0.3, hw - 0.04, hw - 0.02, fl + 1.5, fl + 1.65, "coal")  # latch
		box2(a - 0.55, a + 0.55, hw - 0.03, hw - 0.01, fl + 0.78, fl + 0.82, "steel")  # sill drip
		var pa := a + 0.9  # seam strip on the pillar between this window and the next
		if i < 10:
			box2(pa - 0.015, pa + 0.015, hb, hw - 0.03, fl + 0.1, fl + 0.78, "coal")
			box2(pa - 0.015, pa + 0.015, hb, hw - 0.03, fl + 2.15, top - 0.15, "coal")
	box2(-body, body, hb, hw - 0.03, fl + 0.4, fl + 0.43, "coal")  # skirt seam
	box2(-body, body, hb, hw - 0.02, fl, fl + 0.12, "steel")  # lower skirt rail
	rivets(-body + 0.4, body - 0.4, hw - 0.03, fl + 0.82, 0.45)
	rivets(-body + 0.4, body - 0.4, hw - 0.03, fl + 2.09, 0.45)
	box2(-body, body, hb, hw - 0.01, top - 0.15, top - 0.05, "steel")  # rain gutter along the eaves
	box2(-body, body, hw - 0.05, hw, top - 0.05, top + 0.04, "steel")
	stencil_number(-6.0, fl + 0.28, hw - 0.015, 1.0, "yellow")
	stencil_number(3.5, fl + 0.28, hw - 0.015, -1.0, "yellow")
	box2(-1.5, -0.4, hb, hw - 0.035, fl + 0.45, fl + 0.7, "coal")  # service hatch panel
	underframe_gear(body, fl, true)
	# end doors with two steps below, grab rails, handles and the gangway on both end faces
	for sg in [1.0, -1.0]:
		var a: float = sg * 10.7
		box2(a - 0.5, a + 0.5, hb, hw - 0.04, fl + 0.05, fl + 2.35, "steel")
		box2(a - 0.2, a + 0.2, hw - 0.04, hw - 0.02, fl + 1.4, fl + 2.1, "glass")
		box2(a - 0.22, a - 0.18, hw - 0.04, hw - 0.01, fl + 1.38, fl + 2.12, "coal")  # window frame
		box2(a + 0.18, a + 0.22, hw - 0.04, hw - 0.01, fl + 1.38, fl + 2.12, "coal")
		box2(a - 0.2, a + 0.2, hw - 0.04, hw - 0.01, fl + 1.36, fl + 1.4, "coal")
		box2(a - 0.2, a + 0.2, hw - 0.04, hw - 0.01, fl + 2.1, fl + 2.14, "coal")
		box2(a - 0.4, a - 0.3, hw - 0.04, hw - 0.01, fl + 0.9, fl + 1.1, "steel")  # door handle plate
		box2(a - 0.38, a - 0.32, hw - 0.01, hw - 0.003, fl + 0.95, fl + 1.05, "coal")
		box2(a - 0.02, a + 0.02, hw - 0.04, hw - 0.01, fl + 0.1, fl + 2.3, "coal")  # door seam
		var ga: float = a - sg * 0.6  # grab rail on the inner side of the door
		box2(ga - 0.025, ga + 0.025, hw - 0.12, hw - 0.01, fl + 0.1, fl + 2.1, "steel")
		box2(ga - 0.07, ga + 0.07, hw - 0.12, hw - 0.07, fl + 0.1, fl + 0.14, "steel")
		box2(ga - 0.07, ga + 0.07, hw - 0.12, hw - 0.07, fl + 2.06, fl + 2.1, "steel")
		box2(a - 0.45, a + 0.45, hw - 0.45, hw - 0.05, 0.55, 0.6, "steel")
		box2(a - 0.45, a + 0.45, hw - 0.45, hw - 0.05, 0.9, 0.95, "steel")
		box2(a - 0.45, a - 0.4, hw - 0.45, hw - 0.05, 0.55, 0.95, "steel")  # step stringers
		box2(a + 0.4, a + 0.45, hw - 0.45, hw - 0.05, 0.55, 0.95, "steel")
		abox(sg, body - 0.05, half - 0.03, -0.55, 0.55, fl + 0.1, fl + 2.3, "steel")  # bellows, with dark folds on its end face
		for fc in 5:
			var fx := -0.44 + 0.22 * float(fc)
			abox(sg, half - 0.04, half, fx - 0.035, fx + 0.035, fl + 0.12, fl + 2.28, "coal")
		abox(sg, body - 0.05, half, -0.62, -0.55, fl + 0.05, fl + 2.35, "steel")  # gangway frame
		abox(sg, body - 0.05, half, 0.55, 0.62, fl + 0.05, fl + 2.35, "steel")
		abox(sg, body - 0.05, half, -0.62, 0.62, fl + 2.3, fl + 2.35, "steel")
		abox(sg, body - 0.05, half, -0.62, 0.62, fl + 0.05, fl + 0.1, "steel")
		abox(sg, body + 0.02, half - 0.04, -0.58, 0.58, fl + 0.75, fl + 0.79, "steel")
		abox(sg, body + 0.02, half - 0.04, -0.58, 0.58, fl + 1.5, fl + 1.54, "steel")
		abox(sg, body, body + 0.03, -0.2, 0.2, top - 0.65, top - 0.35, "steel")  # marker lamp: housing, faded lens
		abox(sg, body + 0.03, body + 0.05, -0.13, 0.13, top - 0.58, top - 0.42, "yellow")
	for va in [-6.0, 0.0, 6.0]:
		box(va - 0.15, va + 0.15, -0.15, 0.15, h - 0.1, h - 0.04, "steel")
		box(va - 0.25, va + 0.25, -0.25, 0.25, h - 0.04, h, "steel")

func loco(k: Dictionary, cm: Dictionary, colour: String) -> void:
	var half := float(k["len"]) / 2.0
	var hw := float(k["w"]) / 2.0
	var fy0 := float(k["frameY0"])
	var fy1 := float(k["frameY1"])
	var hhw := float(k["hoodW"]) / 2.0
	var cab := float(k["cabLen"]) / 2.0
	var cat := float(k["cabAt"])
	var cabw := float(k["cabW"]) / 2.0
	var cw := cabw - 0.1
	var h := float(k["h"])
	var c0 := cat - cab
	var c1 := cat + cab
	var hood0 := -float(k["hoodLen"]) / 2.0
	var hood1 := float(k["hoodLen"]) / 2.0
	box(-half, half, -hw, hw, fy0, fy1, "steel")
	box(-1.8, 1.8, -0.9, 0.9, 0.5, fy0, "steel")  # fuel tank under the deck
	# long hood (two steps), louvre panel with slats, side stripe, radiator grille at the end
	box(hood0, c0, -hhw, hhw, fy1, 2.5, colour)
	box(hood0 + 0.2, c0 - 0.1, -(hhw - 0.2), hhw - 0.2, 2.5, float(k["hoodTop"]), colour)
	box2(-5.2, -1.4, hhw - 0.03, hhw + 0.02, 1.6, 2.3, "steel")
	for j in 4:
		var y := 1.65 + 0.16 * float(j)
		box2(-5.2, -1.4, hhw, hhw + 0.04, y, y + 0.07, colour)
	box2(hood0, c0, hhw, hhw + 0.015, 2.35, 2.48, "yellow")
	box(hood0 - 0.08, hood0, -0.9, 0.9, 1.55, 2.8, "steel")
	for i in 5:
		var gc := -0.8 + 0.4 * float(i)
		box(hood0 - 0.12, hood0 - 0.08, gc - 0.03, gc + 0.03, 1.6, 2.75, colour)
	box(-4.5, -3.3, -0.5, 0.5, float(k["hoodTop"]), float(k["hoodTop"]) + 0.15, "steel")
	cyl(2, -2.0, 0.5, float(k["hoodTop"]), 0.14, 0.7, "steel")
	cyl(2, -2.0, 0.5, float(k["hoodTop"]) + 0.7, 0.2, 0.08, "steel")
	# short hood, sand boxes beside it
	box(c1, hood1, -1.2, 1.2, fy1, 2.6, colour)
	box2(c1, hood1, 1.2, 1.215, 2.15, 2.3, "yellow")
	box2(5.2, 6.0, 1.2, 1.45, fy1, 1.85, "steel")
	box2(5.15, 6.05, 1.2, 1.46, 1.85, 1.9, colour)
	# headlamps: housing + faded lens (no real light)
	box2(hood0 - 0.12, hood0, 0.8, 1.1, 2.35, 2.65, "steel")
	box2(hood0 - 0.16, hood0 - 0.12, 0.87, 1.03, 2.42, 2.58, "yellow")
	box2(hood1, hood1 + 0.12, 0.7, 0.95, 2.0, 2.3, "steel")
	box2(hood1 + 0.12, hood1 + 0.16, 0.76, 0.89, 2.07, 2.23, "yellow")
	# cab: walls, roof, dark windows, side stripe, steps
	box(c0, c1, -cw, cw, fy1, h - 0.15, colour)
	box(c0 - 0.1, c1 + 0.1, -cabw, cabw, h - 0.15, h, "steel")
	box2(c0, c1, cw, cw + 0.015, 2.2, 2.35, "yellow")
	box2(c0 + 0.5, c1 - 0.5, cw, cw + 0.02, 2.6, 3.8, "cabGlass")
	box2(cat - 0.05, cat + 0.05, cw, cw + 0.025, 2.6, 3.8, colour)
	box2(c0 - 0.03, c0, 0.25, 1.2, 3.3, 4.0, "cabGlass")
	box2(c1, c1 + 0.03, 0.25, 1.2, 2.9, 3.9, "cabGlass")
	box2(1.6, 2.4, 1.25, 1.5, 0.42, 0.47, "steel")
	box2(1.6, 2.4, 1.25, 1.5, 0.72, 0.77, "steel")
	# handrails along the platform beside both hoods
	for seg in [[-6.3, c0 - 0.1, 6], [c1 + 0.1, 6.3, 3]]:
		var r0 := float(seg[0])
		var r1 := float(seg[1])
		var np := int(seg[2])
		box2(r0, r1, 1.44, 1.5, fy1 + 0.9, fy1 + 0.95, "yellow")
		box2(r0, r1, 1.44, 1.5, fy1 + 0.45, fy1 + 0.49, "yellow")
		for i in np:
			var pa := r0 + (r1 - r0) * float(i) / float(np - 1)
			box2(pa - 0.02, pa + 0.02, 1.46, 1.5, fy1, fy1 + 0.95, "steel")
