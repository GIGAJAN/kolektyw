# Parts of the VL10 locomotive under repair (#494, numbers in data/depot6/vl10.json): a frame helper that places boxes and
# extruded shapes in a section's own coordinates, plus the bogie, lifting jack, traction motor on its stand and the trestles
# with the removed side panels. The loco itself is built by depot6_vl10.gd. Everything here is visual; the colliders are
# added by the caller, so the inspection pit under the loco stays open.
class_name Depot6VL10Parts
extends RefCounted

# A frame: u runs from the middle of a section towards its cab (world x = cx + su * u), v across the track (world z = cz + v),
# h up from y0 (world y = y0 + h). Rolled-out bogies and the jacks use their own frames.
class Fr:
	var zone: Depot6Zone
	var cx: float
	var su: float
	var cz: float
	var y0: float

	func _init(z: Depot6Zone, x: float, s: float, zz: float, y: float) -> void:
		zone = z
		cx = x
		su = s
		cz = zz
		y0 = y

	func _xr(u0: float, u1: float) -> Vector2:
		var a := cx + su * u0
		var b := cx + su * u1
		return Vector2(minf(a, b), maxf(a, b))

	func box(u0: float, u1: float, v0: float, v1: float, h0: float, h1: float, pal: String) -> void:
		var x := _xr(u0, u1)
		zone.merge.box(x.x, x.y, y0 + h0, y0 + h1, cz + minf(v0, v1), cz + maxf(v0, v1), pal)

	func solid(u0: float, u1: float, v0: float, v1: float, h0: float, h1: float) -> void:
		var x := _xr(u0, u1)
		zone.collider(x.x, x.y, y0 + h0, y0 + h1, cz + minf(v0, v1), cz + maxf(v0, v1))

	# A profile in the side view (points (u, h)) pushed across the track from v0 to v1: the sloped cab nose, windscreens.
	func ext_uh(pts: Array, v0: float, v1: float, pal: String) -> void:
		var prof := PackedVector2Array()
		for p in pts:
			prof.append(Vector2(cx + su * float((p as Vector2).x), y0 + float((p as Vector2).y)))
		zone.merge.extrude(prof, "z", cz + v0, cz + v1, pal)

	# A profile in the front view (points (v, h)) pushed along the track from u0 to u1: the yellow V, tilted panels.
	func ext_vh(pts: Array, u0: float, u1: float, pal: String) -> void:
		var prof := PackedVector2Array()
		for p in pts:
			prof.append(Vector2(cz + float((p as Vector2).x), y0 + float((p as Vector2).y)))
		var x := _xr(u0, u1)
		zone.merge.extrude(prof, "x", x.x, x.y, pal)

	# A wheel-like disc whose axis runs across the track (z), centre at (u, h) and across-position v.
	func disc_z(u: float, h: float, v: float, r: float, t: float, pal: String, sides: int) -> void:
		var prof := PackedVector2Array()
		for i in sides:
			var a := TAU * float(i) / float(sides)
			prof.append(Vector2(cx + su * u + cos(a) * r, y0 + h + sin(a) * r))
		zone.merge.extrude(prof, "z", cz + v - t / 2.0, cz + v + t / 2.0, pal)

	# A cylinder lying along the track (axis x) from u0 to u1.
	func cyl_x(u0: float, u1: float, v: float, h: float, r: float, pal: String, sides: int) -> void:
		var prof := PackedVector2Array()
		for i in sides:
			var a := TAU * float(i) / float(sides)
			prof.append(Vector2(cz + v + cos(a) * r, y0 + h + sin(a) * r))
		var x := _xr(u0, u1)
		zone.merge.extrude(prof, "x", x.x, x.y, pal)

# A bogie centred on frame f (f.y0 = rail top): two axles, COAL wheels with steel hubs, dark side frames, axle boxes,
# a cross beam and a traction motor on each axle.
static func bogie(f: Fr, b: Dictionary, col: Dictionary) -> void:
	var dark := String(col["dark"])
	var r := float(b["wheelR"]) / 2.0
	var wv := float(b["wheelV"])
	var wt := float(b["wheelT"])
	var sides := int(b["wheelSides"])
	var fv: Array = b["frameV"]
	var bv: Array = b["boxV"]
	var m: Dictionary = b["motor"]
	for a in [-1.0, 1.0]:
		var u: float = a * float(b["axleHalf"])
		for s in [-1.0, 1.0]:
			f.disc_z(u, r, s * wv, r, wt, String(col["black"]), sides)
			f.disc_z(u, r, s * wv, float(b["hubR"]), float(b["hubT"]), dark, sides)
			f.box(u - float(b["boxU"]), u + float(b["boxU"]), s * float(bv[0]), s * float(bv[1]), float(b["boxH"][0]), float(b["boxH"][1]), dark)
		f.box(u - 0.07, u + 0.07, -(wv + 0.1), wv + 0.1, r - 0.07, r + 0.07, dark)
		f.box(u - float(m["u"]), u + float(m["u"]), -float(m["v"]), float(m["v"]), float(m["h"][0]), float(m["h"][1]), dark)
	for s in [-1.0, 1.0]:
		f.box(-float(b["frameU"]), float(b["frameU"]), s * float(fv[0]), s * float(fv[1]), float(b["frameH"][0]), float(b["frameH"][1]), dark)
	var t: Dictionary = b["transom"]
	f.box(-float(t["u"]), float(t["u"]), -float(t["v"]), float(t["v"]), float(t["h"][0]), float(t["h"][1]), dark)

# A lifting jack post at (u, v) of frame g (g.y0 = rail top) holding the body up at height `top` above the rail top:
# a red post from the floor, a dark ram collar and a short arm reaching under the body edge.
static func jack(g: Fr, floor_h: float, top: float, u: float, v: float, r: Dictionary, col: Dictionary) -> void:
	var half := float(r["jackColumn"]) / 2.0
	var bh := float(r["jackBase"][0]) / 2.0
	var bt := float(r["jackBase"][1])
	var s := 1.0 if v > 0.0 else -1.0
	var dark := String(col["dark"])
	g.box(u - bh, u + bh, v - bh, v + bh, floor_h, floor_h + bt, dark)  # wide base plate
	g.box(u - half, u + half, v - half, v + half, floor_h + bt, top - float(r["armT"]), String(col["jack"]))  # square column
	var fv := v - s * half  # the side facing the loco
	g.box(u - 0.06, u + 0.06, fv - 0.04, fv + 0.04, floor_h + bt, top - float(r["armT"]), dark)  # screw / rack strip
	g.box(u - float(r["armU"]), u + float(r["armU"]), s * float(r["armV"][0]), s * float(r["armV"][1]), top - float(r["armT"]), top, dark)  # carrier arm
	g.box(u - 0.2, u + 0.2, minf(v - s * half, s * float(r["armV"][0])), maxf(v - s * half, s * float(r["armV"][0])), top - float(r["armT"]), top, dark)

# The folded pantograph on the roof: four plaster-coloured insulators carrying a flat dark steel frame with the arms folded flat.
static func pantograph(f: Fr, p: Dictionary, roof_h: float, col: Dictionary) -> void:
	var u := float(p["u"])
	var uh := float(p["uHalf"])
	var v := float(p["v"])
	var ih := float(p["insulator"]) / 2.0
	var top := roof_h + float(p["insH"])
	var ft := float(p["frameT"])
	var dark := String(col["dark"])
	for su in [-1.0, 1.0]:
		for sv in [-1.0, 1.0]:
			f.box(u + su * (uh - 0.1) - ih, u + su * (uh - 0.1) + ih, sv * v - ih, sv * v + ih, roof_h, top, String(col["insulator"]))
	for sv in [-1.0, 1.0]:  # two long frame rails
		f.box(u - uh, u + uh, sv * v - 0.06, sv * v + 0.06, top, top + ft, dark)
	for su in [-1.0, 1.0]:  # two cross bars
		f.box(u + su * (uh - 0.1) - 0.06, u + su * (uh - 0.1) + 0.06, -v - 0.06, v + 0.06, top, top + ft, dark)
	for sv in [-1.0, 1.0]:  # arms folded flat
		f.box(u - uh + 0.2, u + uh - 0.2, sv * float(p["arms"]) - 0.04, sv * float(p["arms"]) + 0.04, top + ft, top + ft + 0.07, dark)
	f.box(u - 0.08, u + 0.08, -v - 0.2, v + 0.2, top + ft + 0.07, top + ft + 0.14, dark)  # the pan across the arms

# World-space helpers for the floor props (no frame: they stand beside the track).
static func _wbox(zone: Depot6Zone, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, pal: String) -> void:
	zone.merge.box(minf(x0, x1), maxf(x0, x1), y0, y1, minf(z0, z1), maxf(z0, z1), pal)

# One traction motor lying on a steel stand: a dark steel housing, copper-dark winding ends showing, a terminal box.
static func motor_stand(zone: Depot6Zone, fl: float, m: Dictionary, col: Dictionary) -> void:
	var x := float(m["x"])
	var z := float(m["z"])
	var dark := String(col["dark"])
	var ch := float(m["cradleH"])
	for s in [-1.0, 1.0]:  # two cradle blocks
		_wbox(zone, x + s * float(m["cradleX"]) - float(m["cradleT"]) / 2.0, x + s * float(m["cradleX"]) + float(m["cradleT"]) / 2.0, fl, fl + ch, z - float(m["cradleV"]), z + float(m["cradleV"]), dark)
	_wbox(zone, x - float(m["cradleX"]) - 0.1, x + float(m["cradleX"]) + 0.1, fl, fl + 0.06, z - float(m["cradleV"]) - 0.05, z + float(m["cradleV"]) + 0.05, dark)  # base plate
	var r := float(m["r"])
	var yc := fl + ch + r - 0.05
	var half := float(m["len"]) / 2.0
	var f := Fr.new(zone, x, 1.0, z, fl)
	f.cyl_x(-half, half, 0.0, yc - fl, r, dark, 10)
	for s in [-1.0, 1.0]:  # winding ends
		f.cyl_x(s * half, s * (half + float(m["windLen"])), 0.0, yc - fl, float(m["windR"]), String(col["copperDark"]), 10)
	_wbox(zone, x - 0.15, x + 0.15, yc + r - 0.02, yc + r + 0.12, z - 0.15, z + 0.15, dark)

# Two trestles (sawhorses) and the removed side panels leaning on them: tilted green slabs, foot on the floor, top on the bar.
static func trestles_and_panels(zone: Depot6Zone, fl: float, r: Dictionary, col: Dictionary) -> void:
	var tz := float(r["trestles"]["z"])
	var bar: Array = r["trestles"]["bar"]
	var leg := float(r["trestles"]["leg"])
	var lv := float(r["trestles"]["legV"])
	var wood := String(col["wood"])
	for x in r["trestles"]["x"]:
		var hl := float(bar[0]) / 2.0
		_wbox(zone, x - hl, x + hl, fl + float(r["trestles"]["barH"]), fl + float(r["trestles"]["barH"]) + float(bar[1]), tz - float(bar[1]) / 2.0, tz + float(bar[1]) / 2.0, wood)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_wbox(zone, x + sx * (hl - leg) - leg / 2.0, x + sx * (hl - leg) + leg / 2.0, fl, fl + float(r["trestles"]["barH"]), tz + sz * lv - leg / 2.0, tz + sz * lv + leg / 2.0, wood)
			_wbox(zone, x + sx * (hl - leg) - leg / 2.0, x + sx * (hl - leg) + leg / 2.0, fl + 0.22, fl + 0.3, tz - lv, tz + lv, wood)
	var pn: Dictionary = r["panels"]
	var zb := float(pn["footZ"])
	var lean := float(pn["lean"])
	var ph := float(pn["h"])
	var t := float(pn["t"])
	var g := Fr.new(zone, 0.0, 1.0, 0.0, fl)
	for xr in pn["x"]:
		g.ext_vh([Vector2(zb, 0.0), Vector2(zb + t, 0.0), Vector2(zb + t - lean, ph), Vector2(zb - lean, ph)], float(xr[0]), float(xr[1]), String(col["body"]))
