# Depot 6 steel hall windows and glass-block bands (#579). Called by Depot6Facade.emit for every window slot that Depot6Walls
# cut out of the wall mesh (the wall COLLIDER stays whole: glass is hard).
#   "steel":   a recessed steel frame (set `recess` m in from the outer face), glazing bars on a pane grid, a sheet-steel sill with a
#              drip lip and a concrete lintel outside, a concrete inner sill inside. Dirty wired glass quads (own mesh per zone, NO shadow,
#              so the moon shines through and the bars draw their shadow on the floor). Per pane, seeded: broken (a hole, sometimes a shard),
#              a boarded cluster, painted over. About a third of the windows have a 3 x 2 pane sash tilted open into the hall.
#   "luksfer": glass blocks (0.19 m on a 0.2 m grid) between thin concrete mortar lines, flush at mid-wall: see-through green-tinted glass (alpha blend, no glow, no gloss), casts no shadow.
# Numbers: shells.json "steelWindow". Colours: logical keys of shells.json "colors". Each window is seeded by its place on the map.
class_name Depot6SteelWindows
extends RefCounted

const META_GLASS := "sw_glass"
const META_BLOCK := "sw_block"
const META_MOON := "sw_moon"

static var patches: Array = []  # one entry per moon patch drawn: {id, side, y, rect (Rect2 in x,z, the bounds of all its polygons), polys}, for the test
static var _moon_mat: StandardMaterial3D

static var _block_mat: StandardMaterial3D

static func _h(a: int, b: int, c: int, seed: int) -> float:
	return float(absi(((a * 73856093) ^ (b * 19349663) ^ (c * 83492791) ^ (seed * 2654435)) * 1274126177 >> 7) % 1000) / 1000.0

# World point at `a` along the wall, `o` out from the outer face (negative = into the wall), height y.
static func _p(s: Dictionary, a: float, o: float, y: float) -> Vector3:
	var u: float = float(s["c"]) + (-1.0 if (s["side"] == "W" or s["side"] == "S") else 1.0) * o
	return Vector3(u, y, a) if s["axis"] == "z" else Vector3(a, y, u)

static func _out_normal(s: Dictionary) -> Vector3:
	var od := -1.0 if (s["side"] == "W" or s["side"] == "S") else 1.0
	return Vector3(od, 0, 0) if s["axis"] == "z" else Vector3(0, 0, od)

static func _bucket(zone: Depot6Zone, meta: String) -> Dictionary:
	if not zone.has_meta(meta):
		zone.set_meta(meta, {"v": [], "n": [], "c": []})  # plain Arrays: Packed arrays inside a Dictionary are copied on every access
	return zone.get_meta(meta)

# Two triangles; the normal is turned to look out of the wall (both sides are drawn, so it only shades).
static func _quad(g: Dictionary, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, out: Vector3, col: Color) -> void:
	var n := (p1 - p0).cross(p2 - p0).normalized()
	if n.dot(out) < 0.0:
		n = -n
	(g["v"] as Array).append_array([p0, p1, p2, p0, p2, p3])
	for j in 6:
		(g["n"] as Array).append(n)
		(g["c"] as Array).append(col)

static func _tri(g: Dictionary, p0: Vector3, p1: Vector3, p2: Vector3, out: Vector3, col: Color) -> void:
	var n := (p1 - p0).cross(p2 - p0).normalized()
	if n.dot(out) < 0.0:
		n = -n
	(g["v"] as Array).append_array([p0, p1, p2])
	for j in 3:
		(g["n"] as Array).append(n)
		(g["c"] as Array).append(col)

static func emit(zone: Depot6Zone, s: Dictionary, w: Dictionary, cfg: Dictionary) -> void:
	if w.get("kind", "") == "luksfer":
		_blocks(zone, s, w, cfg)
	else:
		_steel(zone, s, w, cfg)

static func _steel(zone: Depot6Zone, s: Dictionary, w: Dictionary, cfg: Dictionary) -> void:
	var SW: Dictionary = (cfg["steelWindow"] as Dictionary).merged(w.get("style", {}), true)  # a windowRows building may have its own look
	var a0: float = w["a0"]
	var a1: float = w["a1"]
	var y0: float = w["y0"]
	var y1: float = w["y1"]
	var id := String(s["r"]["id"])
	var seed := int(SW["seed"])
	var wid := roundi(float(s["c"]) * 10.0) * 131 + roundi(a0 * 10.0) * 7 + roundi(y0 * 10.0)
	var rc := float(SW["recess"])
	var fw := float(SW["frameW"])
	var fd := float(SW["frameD"])
	var bw := float(SW["barW"])
	var bd := float(SW["barD"])
	var nc := maxi(1, roundi((a1 - a0) / float(SW["paneW"])))
	var nr := maxi(1, roundi((y1 - y0) / float(SW["paneH"])))
	var pw := (a1 - a0) / nc
	var ph := (y1 - y0) / nr
	var oc := -(rc + fd * 0.5)  # glass plane: middle of the frame depth
	var bo0 := -(rc + (fd - bd) * 0.5)
	var bo1 := bo0 - bd
	var out := _out_normal(s)
	# the tilted sash: a block of sashCols x sashRows panes
	var sc := int(SW["sashCols"])
	var sr := int(SW["sashRows"])
	var tilted: bool = nc >= sc + 2 and nr >= sr + 2 and _h(wid, 1, 0, seed) < float(SW["sashShare"])
	var k0 := 1 + int(_h(wid, 2, 0, seed) * float(nc - sc - 1))
	var r0 := clampi(roundi(nr * 0.5), 1, nr - sr - 1)
	var deg := lerpf(float(SW["sashMinDeg"]), float(SW["sashMaxDeg"]), _h(wid, 3, 0, seed))
	var sa0 := a0 + k0 * pw
	var sa1 := sa0 + sc * pw
	var sy0 := y0 + r0 * ph
	var sy1 := sy0 + sr * ph
	# a boarded cluster (outside, opaque): boardMin..boardMax panes square
	var board := Rect2i(0, 0, 0, 0)
	if _h(wid, 4, 0, seed) < float(SW["boardWindowShare"]):
		var span := int(SW["boardMax"]) - int(SW["boardMin"]) + 1
		var cw := mini(int(SW["boardMin"]) + int(_h(wid, 5, 0, seed) * span), nc)
		var ch := mini(int(SW["boardMin"]) + int(_h(wid, 6, 0, seed) * span), nr)
		var bi := int(_h(wid, 7, 0, seed) * float(nc - cw + 1))
		var bj := int(_h(wid, 8, 0, seed) * float(nr - ch + 1))
		board = Rect2i(bi, bj, cw, ch)
		if tilted and Rect2i(k0, r0, sc, sr).grow(0).intersects(board):
			board = Rect2i(0, 0, 0, 0)
	var steel := String(SW.get("frameColor", "steel"))
	# ---- frame and glazing bars (steel) ----
	Depot6Facade._b(zone, s, a0, a0 + fw, y0, y1, -rc, -rc - fd, steel)
	Depot6Facade._b(zone, s, a1 - fw, a1, y0, y1, -rc, -rc - fd, steel)
	Depot6Facade._b(zone, s, a0 + fw, a1 - fw, y0, y0 + fw, -rc, -rc - fd, steel)
	Depot6Facade._b(zone, s, a0 + fw, a1 - fw, y1 - fw, y1, -rc, -rc - fd, steel)
	for i in range(1, nc):
		var x := a0 + i * pw
		if tilted and i > k0 and i < k0 + sc:  # the open sash replaces these bars
			Depot6Facade._b(zone, s, x - bw * 0.5, x + bw * 0.5, y0 + fw, sy0, bo0, bo1, steel)
			Depot6Facade._b(zone, s, x - bw * 0.5, x + bw * 0.5, sy1, y1 - fw, bo0, bo1, steel)
		else:
			Depot6Facade._b(zone, s, x - bw * 0.5, x + bw * 0.5, y0 + fw, y1 - fw, bo0, bo1, steel)
	for j in range(1, nr):
		var y := y0 + j * ph
		if tilted and j > r0 and j < r0 + sr:
			Depot6Facade._b(zone, s, a0 + fw, sa0, y - bw * 0.5, y + bw * 0.5, bo0, bo1, steel)
			Depot6Facade._b(zone, s, sa1, a1 - fw, y - bw * 0.5, y + bw * 0.5, bo0, bo1, steel)
		else:
			Depot6Facade._b(zone, s, a0 + fw, a1 - fw, y - bw * 0.5, y + bw * 0.5, bo0, bo1, steel)
	if tilted:
		_sash(zone, s, SW, sa0, sa1, sy0, sy1, deg, rc + fd * 0.5, out, wid)
	# ---- outside: sheet-steel sill with a drip lip, concrete lintel; inside: concrete sill ----
	var sill_col := "rust" if Depot6Facade.building_roll(id, "sill") < float(SW["sillRustShare"]) else "steel"
	var so := float(SW["sillOut"])
	var st := float(SW["sillT"])
	Depot6Facade._b(zone, s, a0 - 0.04, a1 + 0.04, y0, y0 + st, -rc, so, sill_col)
	Depot6Facade._b(zone, s, a0 - 0.04, a1 + 0.04, y0 - 0.03, y0 + st, so - 0.02, so, sill_col)
	Depot6Facade._b(zone, s, a0 - 0.15, a1 + 0.15, y1, y1 + float(SW["lintelH"]), 0.0, float(SW["lintelOut"]), "concrete")
	Depot6Facade._b(zone, s, a0, a1, y0, y0 + float(SW["innerSillH"]), -(rc + fd), -(float(s["T"]) + float(SW["innerSillOut"])), "concrete")
	# ---- panes ----
	var g := _bucket(zone, META_GLASS)
	var gcol: Color = Palette.GLASS_DIRTY
	var moon_cells: Array = []  # [pa, pb, ya, yb, strength] of panes the moon shines through
	var MO: Dictionary = SW["moon"]
	for j in nr:
		for i in nc:
			var in_sash := tilted and i >= k0 and i < k0 + sc and j >= r0 and j < r0 + sr
			var cell := [a0 + i * pw + (fw if i == 0 else bw * 0.5), a0 + (i + 1) * pw - (fw if i == nc - 1 else bw * 0.5), y0 + j * ph + (fw if j == 0 else bw * 0.5), y0 + (j + 1) * ph - (fw if j == nr - 1 else bw * 0.5), 0.55 + 0.45 * float(j) / float(maxi(1, nr - 1))]
			if in_sash:
				moon_cells.append(cell)  # an open sash lets the light through, a little more
				continue
			var pa := a0 + i * pw
			var pb := pa + pw
			var pya := y0 + j * ph
			var pyb := pya + ph
			if board.size.x > 0 and board.has_point(Vector2i(i, j)):
				continue
			var hv := _h(wid, i * 31 + j, 11, seed)
			if hv < float(SW["brokenShare"]):  # a hole; sometimes a shard stays in a corner
				if _h(wid, i * 31 + j, 12, seed) < float(SW["shardShare"]):
					var ca := _h(wid, i * 31 + j, 13, seed) < 0.5
					var cb := _h(wid, i * 31 + j, 14, seed) < 0.5
					var pa0 := pa if ca else pb
					var pb0 := pya if cb else pyb
					var da := (1.0 if ca else -1.0) * pw * 0.6
					var db := (1.0 if cb else -1.0) * ph * 0.5
					var sc2 := gcol
					sc2.a = float(SW["glassAlphaLow"])
					_tri(g, _p(s, pa0, oc, pb0), _p(s, pa0 + da, oc, pb0), _p(s, pa0, oc, pb0 + db), out, sc2)
				cell[4] = float(MO["brokenBoost"])  # no glass at all: brighter than a pane
				moon_cells.append(cell)
				continue
			if hv < float(SW["brokenShare"]) + float(SW["paintShare"]):  # painted over: opaque, flat colour
				var pcol := "plaster" if _h(wid, i * 31 + j, 15, seed) < float(SW["paintPlasterShare"]) else "paintGreen"
				Depot6Facade._b(zone, s, pa, pb, pya, pyb, oc + 0.005, oc - 0.005, pcol)
				continue
			_glass_pane(g, s, SW, gcol, wid, i, j, nr, pa, pb, pya, pyb, oc, out, seed)
			moon_cells.append(cell)
	if (s["side"] == "N" or s["side"] == "W") and not (w.has("room") and (w["room"] as Dictionary).is_empty()):
		_moon_patch(zone, s, w, SW, oc, moon_cells)
	if board.size.x > 0:
		var bcol := "rust" if _h(wid, 9, 0, seed) < float(SW["boardRustShare"]) else "wood"
		var bt := float(SW["boardT"])
		Depot6Facade._b(zone, s, a0 + board.position.x * pw, a0 + board.end.x * pw, y0 + board.position.y * ph, y0 + board.end.y * ph, -rc, -rc + bt, bcol)

# Painted moonlight (#579): each lit pane (the bars and frame stay dark gaps) is projected along the moon direction from the glass
# plane onto the hall floor and clipped to the hall interior. A flat unshaded additive mesh (#619: tuned to match the real moon strips of the saw roof), no real light: stealth light is untouched.
static func _moon_patch(zone: Depot6Zone, s: Dictionary, w: Dictionary, SW: Dictionary, oc: float, cells: Array) -> void:
	var MO: Dictionary = SW["moon"]
	var d := Depot6Moon.travel()
	if d.y > -0.05:
		return
	var room: Dictionary = w.get("room", {})  # the light stays on the floor of the room behind the window, not on the ground floor
	var yf := float(room["y"]) + 0.03 if not room.is_empty() and float(room["y"]) > 0.0 else float(zone.cfg["floorH"]) + float(MO["lift"])
	var r: Dictionary = s["r"]
	var T := float(s["T"])
	var rect := Rect2(float(r["x0"]) + T, float(r["z0"]) + T, float(r["x1"]) - float(r["x0"]) - 2.0 * T, float(r["z1"]) - float(r["z0"]) - 2.0 * T)
	if not room.is_empty():
		rect = room["rect"]
	var col: Color = (Palette.new().get_script() as GDScript).get_script_constant_map()[String(MO["color"])]
	var g := _bucket(zone, META_MOON)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var n := 0
	for c in cells:
		var poly := PackedVector2Array()
		for q in [[c[0], c[2]], [c[1], c[2]], [c[1], c[3]], [c[0], c[3]]]:
			var p := _p(s, q[0], oc, q[1])
			var t := (p.y - yf) / -d.y
			poly.append(Vector2(p.x + d.x * t, p.z + d.z * t))
		poly = _clip(poly, rect)
		if poly.size() < 3:
			continue
		# ADDITIVE like real light: it brightens the floor and keeps its texture. The strength is folded into RGB
		# (linear), alpha stays 1: an 8-bit vertex alpha this small would band in coarse steps (#619).
		var lin := col.srgb_to_linear() * (float(MO["gain"]) * float(c[4]))
		var cc := Color(lin.r, lin.g, lin.b, 1.0).linear_to_srgb()
		for k in range(1, poly.size() - 1):
			for pt in [poly[0], poly[k], poly[k + 1]]:
				(g["v"] as Array).append(Vector3(pt.x, yf, pt.y))
				(g["n"] as Array).append(Vector3.UP)
				(g["c"] as Array).append(cc)
		for pt in poly:
			lo = lo.min(pt)
			hi = hi.max(pt)
		n += 1
	if n > 0:
		patches.append({"id": String(r["id"]), "side": String(s["side"]), "y": yf, "rect": Rect2(lo, hi - lo), "cells": n})

# Sutherland-Hodgman: a polygon clipped to an axis-aligned rectangle.
static func _clip(poly: PackedVector2Array, rect: Rect2) -> PackedVector2Array:
	var edges := [[0, rect.position.x, true], [0, rect.end.x, false], [1, rect.position.y, true], [1, rect.end.y, false]]
	for e in edges:
		var out := PackedVector2Array()
		var ax: int = e[0]
		var lim: float = e[1]
		var keep_greater: bool = e[2]
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			var ina: bool = (a[ax] >= lim) == keep_greater
			var inb: bool = (b[ax] >= lim) == keep_greater
			if ina:
				out.append(a)
			if ina != inb:
				var tt := (lim - a[ax]) / (b[ax] - a[ax])
				out.append(a + (b - a) * tt)
		poly = out
		if poly.is_empty():
			break
	return poly

# Dirty glass pane: the lower rows dirtier (rain runs down), per-pane tone, a dark smear running down from the top on some.
static func _glass_pane(g: Dictionary, s: Dictionary, SW: Dictionary, gcol: Color, wid: int, i: int, j: int, nr: int, pa: float, pb: float, pya: float, pyb: float, oc: float, out: Vector3, seed: int) -> void:
	var tone := 0.85 + 0.25 * _h(wid, i * 31 + j, 21, seed)
	var rowf := float(j) / float(maxi(1, nr - 1))  # 0 bottom .. 1 top
	var c := gcol * (0.8 + 0.2 * rowf) * tone
	c.a = clampf(lerpf(float(SW["glassAlphaLow"]), float(SW["glassAlpha"]), rowf) * (0.9 + 0.2 * _h(wid, i * 31 + j, 22, seed)), 0.0, 0.95)
	_quad(g, _p(s, pa, oc, pya), _p(s, pb, oc, pya), _p(s, pb, oc, pyb), _p(s, pa, oc, pyb), out, c)
	if _h(wid, i * 31 + j, 23, seed) < float(SW["smearShare"]):
		var sx := snappedf(pa + (pb - pa) * 0.6 * _h(wid, i * 31 + j, 24, seed), 0.025)
		var sl := snappedf((pyb - pya) * (0.4 + 0.5 * _h(wid, i * 31 + j, 25, seed)), 0.025)
		var sc := gcol * 0.5
		sc.a = 0.5
		_quad(g, _p(s, sx, oc - 0.008, pyb - sl), _p(s, minf(sx + 0.12, pb), oc - 0.008, pyb - sl), _p(s, minf(sx + 0.12, pb), oc - 0.008, pyb), _p(s, sx, oc - 0.008, pyb), out, sc)

# The tilted sash: hinged at its bottom edge (depth `od` into the wall), its top swings into the hall by `deg`.
# Bars are extruded parallelograms along the wall; glass is tilted quads.
static func _sash(zone: Depot6Zone, s: Dictionary, SW: Dictionary, sa0: float, sa1: float, sy0: float, sy1: float, deg: float, od: float, out: Vector3, wid: int) -> void:
	var th := deg_to_rad(deg)
	var sh := sy1 - sy0
	var cols := int(SW["sashCols"])
	var rows := int(SW["sashRows"])
	var pw := (sa1 - sa0) / cols
	var ph := sh / rows
	var seed := int(SW["seed"])
	var sb := float(SW["sashBar"])
	var hd := float(SW["barD"]) * 0.5
	# local frame in the (o, y) plane: up along the sash = (-sin, cos), towards outside = (cos, sin); hinge at (-od, sy0)
	var up := Vector2(-sin(th), cos(th))
	var perp := Vector2(cos(th), sin(th))
	var piv := Vector2(-od, sy0)
	var odir := -1.0 if (s["side"] == "W" or s["side"] == "S") else 1.0
	var fcol := "steel"
	# horizontal bars: rows + 1 lines
	for k in range(rows + 1):
		var cp := piv + up * (k * ph)
		_para(zone, s, cp, up, perp, sb * 0.5, hd, sa0, sa1, odir, fcol)
	# vertical bars: cols + 1 lines, full height of the sash
	for k in range(cols + 1):
		var x := sa0 + k * pw
		var xa := maxf(sa0, x - sb * 0.5)
		var xb := minf(sa1, x + sb * 0.5)
		_para(zone, s, piv + up * (sh * 0.5), up, perp, sh * 0.5, hd, xa, xb, odir, fcol)
	var g := _bucket(zone, META_GLASS)
	var gcol: Color = Palette.GLASS_DIRTY
	for j in rows:
		for i in cols:
			if _h(wid, i * 17 + j, 31, seed) < float(SW["brokenShare"]):
				continue
			var a := sa0 + i * pw
			var q0 := piv + up * (j * ph)
			var q1 := piv + up * ((j + 1) * ph)
			var c := gcol * (0.9 + 0.2 * _h(wid, i * 17 + j, 32, seed))
			c.a = float(SW["glassAlpha"])
			_quad(g, _p(s, a, q0.x, q0.y), _p(s, a + pw, q0.x, q0.y), _p(s, a + pw, q1.x, q1.y), _p(s, a, q1.x, q1.y), out, c)

# A bar whose cross-section is a parallelogram (rotated rectangle) in the (o, y) plane, pushed along the wall from a_from to a_to.
static func _para(zone: Depot6Zone, s: Dictionary, centre: Vector2, up: Vector2, perp: Vector2, half_len: float, half_d: float, a_from: float, a_to: float, odir: float, col: String) -> void:
	var pts := PackedVector2Array()
	for sg in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
		var q: Vector2 = centre + up * (half_len * sg[0]) + perp * (half_d * sg[1])
		pts.append(Vector2(float(s["c"]) + odir * q.x, q.y))
	zone.merge.extrude(pts, String(s["axis"]), a_from, a_to, zone.palette_name(col))

# ---- glass blocks (luksfer) ----
static func _blocks(zone: Depot6Zone, s: Dictionary, w: Dictionary, cfg: Dictionary) -> void:
	var SW: Dictionary = cfg["steelWindow"]
	var B: Dictionary = SW["block"]
	var a0: float = w["a0"]
	var a1: float = w["a1"]
	var y0: float = w["y0"]
	var y1: float = w["y1"]
	var grid := float(B["grid"])
	var size := float(B["size"])
	var nc := maxi(1, roundi((a1 - a0) / grid))
	var nr := maxi(1, roundi((y1 - y0) / grid))
	var seed := int(SW["seed"]) + 7
	var wid := roundi(float(s["c"]) * 10.0) * 131 + roundi(a0 * 10.0) * 7 + roundi(y0 * 10.0)
	var rc := float(SW["recess"])
	var m0 := -(rc + float(B["mortarFront"]))  # mortar front face
	var m1 := m0 - float(B["mortarD"])
	var ml := (grid - size)  # mortar line width
	var out := _out_normal(s)
	# mortar: thin boxes on every grid line (they cast the shadow grid); blocks fill the gaps without casting shadow
	for i in nc + 1:
		var x := a0 + i * grid
		Depot6Facade._b(zone, s, maxf(a0, x - ml * 0.5), minf(a1, x + ml * 0.5), y0, y1, m0, m1, "concrete")
	for j in nr + 1:
		var y := y0 + j * grid
		Depot6Facade._b(zone, s, a0, a1, maxf(y0, y - ml * 0.5), minf(y1, y + ml * 0.5), m0, m1, "concrete")
	Depot6Facade._b(zone, s, a0 - 0.05, a1 + 0.05, y0 - 0.04, y0, -rc, float(B["sillOut"]), "concrete")
	Depot6Facade._b(zone, s, a0 - 0.1, a1 + 0.1, y1, y1 + float(B["lintelH"]), 0.0, float(SW["lintelOut"]), "concrete")
	var g := _bucket(zone, META_BLOCK)
	var base: Color = Palette.GLASS_BLOCK
	var facet := float(B["facet"])
	var oq := m0 - 0.02  # block plane, just behind the mortar front
	for j in nr:
		for i in nc:
			var tone := 1.0 + float(B["toneVar"]) * (2.0 * _h(wid, i * 41 + j, 1, seed) - 1.0)
			var pa := a0 + i * grid + (grid - size) * 0.5
			var pb := pa + size
			var pya := y0 + j * grid + (grid - size) * 0.5
			var pyb := pya + size
			var edge := base * (tone * float(B["edgeTone"]))
			edge.a = float(B["alpha"])
			_quad(g, _p(s, pa, oq, pya), _p(s, pb, oq, pya), _p(s, pb, oq, pyb), _p(s, pa, oq, pyb), out, edge)
			var mid := base * (tone * float(B["facetTone"]))
			mid.a = float(B["facetAlpha"])  # the facet is denser: the block looks thick, not flat
			var fa := (pa + pb) * 0.5 - facet * 0.5
			var fy := (pya + pyb) * 0.5 - facet * 0.5
			for side in [1.0, -1.0]:  # a lighter centre facet on both faces
				var o2: float = oq + 0.004 * float(side)
				_quad(g, _p(s, fa, o2, fy), _p(s, fa + facet, o2, fy), _p(s, fa + facet, o2, fy + facet), _p(s, fa, o2, fy + facet), out * float(side), mid)

# Turns what the windows of a zone collected into one glass mesh and one block mesh (no shadows: the moon shines through).
static func flush(zone: Depot6Zone) -> void:
	for meta in [META_GLASS, META_BLOCK, META_MOON]:
		if not zone.has_meta(meta):
			continue
		var g: Dictionary = zone.get_meta(meta)
		zone.remove_meta(meta)
		var gv := PackedVector3Array(g["v"])
		if gv.is_empty():
			continue
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		for p in gv:
			lo = lo.min(p)
			hi = hi.max(p)
		var centre := (lo + hi) * 0.5
		for j in gv.size():
			gv[j] -= centre
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = gv
		arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(g["n"])
		arrays[Mesh.ARRAY_COLOR] = PackedColorArray(g["c"])
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat: Material = Depot6Roofs.glass_material() if meta == META_GLASS else (moon_material() if meta == META_MOON else block_material())
		mesh.surface_set_material(0, mat)
		var mname: String = "WindowGlass_%d_%d" if meta == META_GLASS else ("MoonPatch_%d_%d" if meta == META_MOON else "GlassBlocks_%d_%d")
		zone.custom_meshes.append({"mesh": mesh, "pos": centre, "radius": (hi - lo).length() * 0.5, "tris": gv.size() / 3, "shadow": false, "name": mname % [roundi(centre.x), roundi(centre.z)]})

# Painted moonlight: unshaded, additive, never casts a shadow and gives no light.
static func moon_material() -> StandardMaterial3D:
	if _moon_mat == null:
		_moon_mat = StandardMaterial3D.new()
		_moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_moon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_moon_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_moon_mat.no_depth_test = false
		_moon_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_moon_mat.vertex_color_use_as_albedo = true
		_moon_mat.vertex_color_is_srgb = true
	return _moon_mat

# Glass blocks: alpha blended (alpha is in the vertex colour, so the mortar meshes stay opaque), no glow, no gloss.
static func block_material() -> StandardMaterial3D:
	if _block_mat == null:
		_block_mat = StandardMaterial3D.new()
		_block_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_block_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_block_mat.vertex_color_use_as_albedo = true
		_block_mat.vertex_color_is_srgb = true
		_block_mat.roughness = 1.0
		_block_mat.metallic = 0.0
		_block_mat.metallic_specular = 0.0
	return _block_mat
