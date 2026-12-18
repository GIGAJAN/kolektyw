# Kaban's trunk (#534), ported 1:1 from src/raid/guardJacket.js: a real beer drum under a knitted sweater,
# and the quilted jacket hanging open over it, its two flaps pushed apart by the belly and wrapping round
# its sides. The belly is not a ball stuck on a box: the sweater and the jacket are one shape, a trunk that
# swells forward from the chest, is widest just above the belt and tucks back in underneath, so it hangs
# over the belt. Below the belly the flaps drop straight down, the way cloth does when something pushes it out.
#
# Everything is in the body group's space: metres, the guard facing +Z (the JS frame), y up.
# The angle theta goes round the trunk from the front (+Z, theta = 0) towards +X.
class_name GuardJacket
extends RefCounted

const G := preload("res://scripts/npc/guard_gfx.gd")
const COAT_OFF := 0.026

var j: Dictionary

func _init(jacket: Dictionary) -> void:
	j = jacket

static func smooth(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

# How much of the belly there is at height y: nothing on the upper chest, swelling down to the widest
# point, then curling back in underneath (a quarter ellipse), so the underside faces the ground.
func swell(y: float) -> float:
	if y >= j.peak:
		return smooth(j.chest, j.peak, y)
	if y <= j.beltTop:
		return 0.0
	var t: float = (j.peak - y) / (j.peak - j.beltTop)
	return sqrt(maxf(0.0, 1.0 - t * t))

# A point on the trunk surface, pushed out by `off` (the jacket sits on top of the sweater). The bulge is
# strongest straight ahead and fades round the sides (cos^2), with a little extra width at the sides.
func point(theta: float, y: float, off := 0.0) -> Vector3:
	var s := swell(y)
	var shoulder := smooth(j.top - 0.11, j.top, y)   # rounding into the shoulders
	var a: float = j.A * (1.0 - 0.14 * shoulder) + j.side * s
	var b: float = j.B * (1.0 - 0.12 * shoulder)
	var c := cos(theta)
	var sn := sin(theta)
	var front := c * c if c > 0.0 else 0.0
	return Vector3(sn * (a + off), y, c * (b + off) + j.out * s * front)

# The jacket: below the belly's widest point it hangs straight down from there.
func jacket_point(theta: float, y: float, off := 0.0) -> Vector3:
	var p := point(theta, maxf(y, j.peak), off)
	p.y = y
	return p

# Half the angle of the gap between the flaps: a narrow V at the collar, opening up as the belly pushes
# the flaps apart, and a bit more where they hang free.
func opening(y: float) -> float:
	return 0.20 + 0.22 * smooth(j.top - 0.05, 1.20, y) + 0.38 * smooth(1.20, j.peak, y) + 0.06 * smooth(j.peak, j.hem, y)

# Turns a mesh so its local +Z looks out of the trunk at angle theta.
func place(mesh: Node3D, theta: float, y: float, off: float, on_jacket := true) -> Node3D:
	mesh.position = jacket_point(theta, y, off) if on_jacket else point(theta, y, off)
	mesh.rotation.y = theta
	return mesh

## Builds the trunk into `body`.
func build(body: Node3D, v: Dictionary) -> void:
	var tau := TAU
	var top: float = j.top
	var sweater_rows: Array = [j.bottom, j.beltTop - 0.02, j.beltTop, 0.88, 0.91, 0.94, 0.97, j.peak, 1.04, 1.10, 1.17, 1.25, 1.33, 1.40, top - 0.03, top]

	# --- the sweater: the body itself ---
	var round_fn := func(u: float, y: float) -> Vector3: return point(u * tau, y)
	body.add_child(G.sheet(28, sweater_rows, round_fn, Palette.GUARD_SWEATER))
	var ring_at := func(y: float) -> Array:
		var r := []
		for i in 28:
			r.append(point(float(i) / 28.0 * tau, y))
		return r
	body.add_child(G.lid(ring_at.call(top), Vector3(0.0, top + 0.015, 0.0), Palette.GUARD_SWEATER, true))
	body.add_child(G.lid(ring_at.call(j.bottom), Vector3(0.0, j.bottom, 0.0), Palette.GUARD_SWEATER, false))
	# A couple of knitted ribs across the belly, so it reads as a sweater stretched over it.
	for y in [0.92, 1.06]:
		var rib_fn := func(u: float, yy: float) -> Vector3: return point(-0.75 + u * 1.5, yy, 0.004)
		body.add_child(G.sheet(10, [y, y + 0.012], rib_fn, Palette.GUARD_COAT_DARK))

	# --- the jacket, open ---
	var jacket_rows: Array = [j.hem, j.hem + 0.06, 0.84, 0.90, 0.95, j.peak, 1.04, 1.10, 1.17, 1.24, 1.31, 1.37, 1.42, top - 0.02, top + 0.01]
	var coat_off := func(y: float) -> float:
		return COAT_OFF - 0.018 * smooth(top - 0.04, top + 0.01, y)   # closes onto the shoulders
	var flap_angle := func(u: float, y: float) -> float:
		var a := opening(y)
		return a + u * (tau - 2.0 * a)
	var coat_fn := func(u: float, y: float) -> Vector3:
		return jacket_point(flap_angle.call(u, y), y, coat_off.call(y))
	body.add_child(G.sheet(26, jacket_rows, coat_fn, Palette.GUARD_COAT, true))
	# Shoulder seam over the top, so the gap between sweater and jacket can't be seen from above.
	var seam_fn := func(u: float, w: float) -> Vector3:
		var th: float = flap_angle.call(u, top + 0.01)
		return point(th, top + 0.01 + 0.004 * w, float(coat_off.call(top + 0.01)) * (1.0 - w))
	body.add_child(G.sheet(26, [0.0, 1.0], seam_fn, Palette.GUARD_COAT, true))

	# Quilting stitched round the jacket, and the worn hem.
	for y in [0.88, 1.02, 1.16, 1.30]:
		var quilt_fn := func(u: float, yy: float) -> Vector3:
			return jacket_point(flap_angle.call(u, y), yy, COAT_OFF + 0.004)
		body.add_child(G.sheet(24, [y, y + 0.009], quilt_fn, Palette.GUARD_QUILT))
	var hem_fn := func(u: float, yy: float) -> Vector3:
		return jacket_point(flap_angle.call(u, j.hem), yy, COAT_OFF + 0.006)
	body.add_child(G.sheet(24, [j.hem, j.hem + 0.035], hem_fn, Palette.GUARD_COAT_DARK, true))

	# The front edges of the two flaps: a thick seam down each, and the open zip on one.
	for side in [-1.0, 1.0]:
		var pts := []
		for y in jacket_rows:
			if y <= top:
				pts.append(jacket_point(side * opening(y), y, COAT_OFF + 0.004))
		body.add_child(G.tube(pts, 24, 0.012, 5, Palette.GUARD_COAT_DARK))
		if side > 0.0:
			var zp := []
			for y in jacket_rows:
				if y <= top - 0.04:
					zp.append(jacket_point(opening(y) - 0.035, y, COAT_OFF + 0.006))
			body.add_child(G.tube(zp, 24, 0.006, 4, Palette.GUARD_ZIP))
			# the pull, dangling at the bottom of the open zip
			body.add_child(place(G.box(0.016, 0.03, 0.008, Palette.GUARD_ZIP), opening(float(j.hem) + 0.05) - 0.03, float(j.hem) + 0.03, COAT_OFF + 0.012))

	# --- collar: the knitted neck of the sweater, a fake-fur collar standing up at the back, and its two
	# points lying on the open flaps ---
	var neck_r: float = v.neckR
	body.add_child(G.at(G.cyl(neck_r * 1.45, neck_r * 1.6, 0.06, Palette.GUARD_SWEATER, 9), 0.0, top + 0.02, 0.01))
	var a0 := opening(top) + 0.15
	var collar_fn := func(u: float, y: float) -> Vector3:
		var th := a0 + u * (tau - 2.0 * a0)
		var p := point(th, top - 0.03, 0.03)
		p *= 0.82 + 0.05 * (y - top) / 0.05   # leans in to the neck
		p.y = y
		return p
	body.add_child(G.sheet(16, [top - 0.03, top + 0.05], collar_fn, Palette.GUARD_COLLAR_FUR, true))
	for s in [-1.0, 1.0]:
		var lap := place(G.box(0.09, 0.14, 0.02, Palette.GUARD_COLLAR_FUR), s * (opening(top - 0.08) + 0.08), top - 0.08, COAT_OFF + 0.008)
		lap.rotation.z = s * 0.45
		body.add_child(lap)
	# The collar tab on the left with its pin; the right one fell off years ago.
	var tab := place(G.box(0.040, 0.026, 0.006, Palette.GUARD_COAT_DARK), -0.62, top - 0.13, COAT_OFF + 0.006)
	tab.rotation.z = 0.35
	body.add_child(tab)
	body.add_child(place(G.box(0.012, 0.012, 0.006, Palette.GUARD_BRASS), -0.62, top - 0.13, COAT_OFF + 0.01))

	# OKHRANA patch on the left breast, the labour-veteran pin under it, crooked.
	body.add_child(place(G.box(0.12, 0.05, 0.006, Palette.GUARD_PATCH), -0.72, 1.29, COAT_OFF + 0.004))
	body.add_child(place(G.box(0.10, 0.014, 0.004, Palette.GUARD_PATCH_TEXT), -0.72, 1.29, COAT_OFF + 0.008))
	var ribbon := place(G.box(0.022, 0.030, 0.006, Palette.GUARD_RIBBON), -0.80, 1.20, COAT_OFF + 0.004)
	ribbon.rotation.z = 0.25
	body.add_child(ribbon)

	# A whistle he never blows, on a cord, lying on the sweater over the chest.
	var cord := place(G.box(0.006, 0.16, 0.006, Palette.GUARD_BELT), -0.14, top - 0.10, 0.006, false)
	cord.rotation.z = 0.2
	body.add_child(cord)
	var whistle := place(G.cyl(0.011, 0.011, 0.05, Palette.GUARD_TORCH, 6), -0.24, top - 0.18, 0.014, false)
	whistle.rotation.x = PI / 2.0
	body.add_child(whistle)

	# Two patch pockets low on the flaps, round at the sides of the belly; the right flap torn and hanging,
	# and the bottle sticking out of the right one.
	for s in [-1.0, 1.0]:
		var th: float = s * (opening(0.86) + 0.42)
		body.add_child(place(G.box(0.15, 0.14, 0.012, Palette.GUARD_COAT_DARK), th, 0.84, COAT_OFF + 0.004))
		var flap := place(G.box(0.16, 0.03, 0.014, Palette.GUARD_COAT), th, 0.925, COAT_OFF + 0.01)
		if s > 0.0:
			flap.rotation.z = -0.45
		body.add_child(flap)
		if s > 0.0:
			var bottle := place(G.cyl(0.035, 0.035, 0.18, Palette.GUARD_BOTTLE, 7), th + 0.05, 0.91, COAT_OFF + 0.03)
			bottle.rotation.z = 0.12
			body.add_child(bottle)

	# --- the belt, under the belly; the buckle half hidden by the overhang ---
	var belt_y: float = float(j.beltTop) - 0.035
	var belt_fn := func(u: float, y: float) -> Vector3: return point(u * tau, y, 0.012)
	body.add_child(G.sheet(28, [belt_y - 0.035, belt_y + 0.035], belt_fn, Palette.GUARD_BELT))
	body.add_child(place(G.box(0.07, 0.055, 0.02, Palette.GUARD_BUCKLE), 0.0, belt_y, 0.02, false))
	# Keys on the belt, front right, under the belly. He jingles before you ever see him.
	var keys := place(Node3D.new(), 0.5, belt_y - 0.03, 0.02, false)
	keys.add_child(G.cyl(0.020, 0.020, 0.005, Palette.GUARD_BRASS))
	for i in 3:
		var k := G.at(G.box(0.008, 0.055, 0.003, Palette.GUARD_ZIP), -0.008 + i * 0.008, -0.034, 0.004)
		k.rotation.z = (i - 1) * 0.22
		keys.add_child(k)
	body.add_child(keys)
	# The ring for the dog's lead, on the belt front left, in the gap between the flaps.
	body.add_child(place(G.torus(0.022, 0.006, 5, 10, Palette.GUARD_BRASS), -0.6, belt_y - 0.01, 0.022, false))
