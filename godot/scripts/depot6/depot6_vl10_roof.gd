# The roof of one VL10 section (depot6_vl10_body.gd): a round shoulder and a flat arch that dips over the cab into a brow, a walkway of
# planks on brackets, the folded pantograph, the housings of the starting resistors, the bus bar on its insulators, horns, hatches.
# Frame: +z towards the cab, x across, y from the rail head (m).
class_name Depot6VL10Roof
extends RefCounted

const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Kit := preload("res://scripts/depot6/depot6_loco_kit.gd")
const Atlas := preload("res://scripts/depot6/depot6_loco_atlas.gd")

# Half of the roof from the eave up to the middle; the first four x are the corners of the cab front (Depot6VL10Body.PLAN).
const ARC := [Vector2(1.53, 3.98), Vector2(1.46, 4.16), Vector2(1.32, 4.265), Vector2(1.14, 4.325), Vector2(0.90, 4.372), Vector2(0.0, 4.45)]
const BROW := 6.90       # where the arch starts to dip

static func height(x: float) -> float:
	x = absf(x)
	for i in range(ARC.size() - 1, 0, -1):
		if x <= ARC[i - 1].x:
			return lerpf(ARC[i].y, ARC[i - 1].y, (x - ARC[i].x) / (ARC[i - 1].x - ARC[i].x))
	return ARC[0].y

static func add(p: Pen, a: Pen, d: Dictionary, opened: bool) -> void:
	_shell(p, d, opened)
	_hatches(p, d, opened)
	_walkway(p, d, opened)
	_pantograph(p, a, d["roof"]["pantograph"], opened)
	_resistors(p, d["roof"]["resistor"])
	_busbar(p, a, d["roof"]["busbar"])
	# two horns by the lamp
	p.paint("steel", Pen.GEAR, 0.0, 0.4)
	for h: Array in [[0.62, 0.44], [0.78, 0.32]]:
		var y := height(float(h[0])) + 0.10
		p.box(Vector3(float(h[0]) - 0.03, y - 0.13, 6.50), Vector3(float(h[0]) + 0.03, y, 6.58), "yY")
		p.lathe(Vector3(float(h[0]), y, 6.54), Vector3.BACK, Vector3.UP, [Vector2(0.0, -0.08), Vector2(0.04, -0.05), Vector2(0.03, 0.02), Vector2(0.04, float(h[1]) * 0.7), Vector2(0.095, float(h[1])), Vector2(0.0, float(h[1]) - 0.06)], 7)

static func _shell(p: Pen, d: Dictionary, opened: bool) -> void:
	var back := float(d["sec"]["bodyBack"])
	var hole: Dictionary = d["roof"]["hatch"]
	var arc: Array[Vector3] = []   # x, y, metres along the arc
	for i in ARC.size() * 2 - 1:
		var k := i if i < ARC.size() else ARC.size() * 2 - 2 - i
		var q := Vector2(-ARC[k].x if i < ARC.size() else ARC[k].x, ARC[k].y)
		var last: Vector3 = arc[-1] if not arc.is_empty() else Vector3(q.x, q.y, -1.75)
		arc.append(Vector3(q.x, q.y, last.z + Vector2(q.x - last.x, q.y - last.y).length()))
	for i in arc.size() - 1:
		var b := arc[i]
		var c := arc[i + 1]
		var mid := absf(b.x + c.x) * 0.5
		if mid > 1.14:
			p.paint("green", Pen.BODY, 0.05)   # the shoulder belongs to the side
		else:
			p.paint("steel", Pen.ROOF)
		if opened and mid < float(hole["v"]):
			p.facet(b, c, back, float(hole["u"][0]))
			p.facet(b, c, float(hole["u"][1]), BROW)
		else:
			p.facet(b, c, back, BROW)
		# over the cab the arch dips to the lip above the windscreens
		p.paint("green", Pen.BODY, 0.05)
		var rows: Array = []
		for q: Vector3 in [b, c]:
			var zf := _front_z(absf(q.x))
			rows.append([Vector3(q.x, q.y, BROW), Vector3(q.x, 3.98 + (q.y - 3.98) * 0.90, lerpf(BROW, zf, 0.45)), Vector3(q.x, 3.98 + (q.y - 3.98) * 0.58, lerpf(BROW, zf, 0.80)), Vector3(q.x, 3.98, zf)])
		for k in 3:
			p.quad(rows[0][k], rows[1][k], rows[1][k + 1], rows[0][k + 1], Vector3((b.x + c.x) * 0.5, 1.0, 0.6))

static func _front_z(x: float) -> float:
	for q: Vector2 in Depot6VL10Body.PLAN:
		if absf(q.x - x) < 0.001:
			return q.y - Depot6VL10Body.LEAN[2].y
	return Depot6VL10Body.PLAN[3].y - Depot6VL10Body.LEAN[2].y

# The big hatch over the machines (its lid lies beside the hole in A), a small one behind it.
static func _hatches(p: Pen, d: Dictionary, opened: bool) -> void:
	var h: Dictionary = d["roof"]["hatch"]
	var z0 := float(h["u"][0])
	var z1 := float(h["u"][1])
	var v := float(h["v"])
	var y := height(v)
	var top := 4.50
	p.paint("steel", Pen.FRAME, 0.1)
	if opened:
		var foot := float(h["floor"])
		for s: float in [-1.0, 1.0]:   # the coaming round the hole, and the shaft below it
			p.box(Vector3(minf(s * v, s * (v + 0.03)), y - 0.05, z0 - 0.03), Vector3(maxf(s * v, s * (v + 0.03)), top, z1 + 0.03), "y")
			p.quad(Vector3(s * v, foot, z0), Vector3(s * v, foot, z1), Vector3(s * v, y, z1), Vector3(s * v, y, z0), Vector3(-s, 0, 0))
		for e: Array in [[z0, 1.0], [z1, -1.0]]:
			var z := float(e[0])
			p.plate(Vector3(0, 0, z), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, -e[1]), PackedVector2Array([Vector2(-v, y - 0.02), Vector2(0, 4.42), Vector2(v, y - 0.02), Vector2(v, top), Vector2(-v, top)]), [], 0.0, 0.03)
			p.quad(Vector3(-v, foot, z), Vector3(v, foot, z), Vector3(v, top, z), Vector3(-v, top, z), Vector3(0, 0, e[1]))
		p.paint("black", Pen.HOLE)
		p.quad(Vector3(-v, foot, z0), Vector3(v, foot, z0), Vector3(v, foot, z1), Vector3(-v, foot, z1), Vector3.UP)
		p.paint("steel", Pen.GEAR, 0.15)   # what is down there: the shell of a fan and two beams
		p.lathe(Vector3(0.18, foot, lerpf(z0, z1, 0.5)), Vector3.UP, Vector3.BACK, [Vector2(0.46, 0.0), Vector2(0.44, 0.24), Vector2(0.39, 0.24), Vector2(0.39, 0.0)], 10)
		p.box(Vector3(-0.70, foot, z0), Vector3(-0.60, foot + 0.12, z1), "yzZ")
		var home := p.xf
		var lid := Vector3((float(h["plateV"][0]) + float(h["plateV"][1])) * 0.5, top + 0.075, (float(h["plateU"][0]) + float(h["plateU"][1])) * 0.5)
		p.xf = home * Transform3D(Basis(Vector3.UP, 0.09) * Basis(Vector3.BACK, 0.035), lid)
		_lid(p, float(h["plateV"][1]) - float(h["plateV"][0]), float(h["plateU"][1]) - float(h["plateU"][0]))
		p.xf = home
	else:
		var home := p.xf
		p.xf = home * Transform3D(Basis.IDENTITY, Vector3(0, top - 0.02, (z0 + z1) * 0.5))
		_lid(p, v * 2.0 + 0.10, z1 - z0 + 0.10)
		p.xf = home
	var small := p.xf
	p.xf = small * Transform3D(Basis(Vector3.BACK, 0.09), Vector3(-0.78, height(0.78) + 0.02, 5.6))
	_lid(p, 0.62, 0.80)
	p.xf = small

# A pressed lid: a low pyramid with a flat top and an upright rim, two grips.
static func _lid(p: Pen, w: float, l: float) -> void:
	var low := [Vector3(-w * 0.5, 0, -l * 0.5), Vector3(w * 0.5, 0, -l * 0.5), Vector3(w * 0.5, 0, l * 0.5), Vector3(-w * 0.5, 0, l * 0.5)]
	var mid: Array = []
	var top: Array = []
	for q: Vector3 in low:
		mid.append(q + Vector3(0, 0.045, 0))
		top.append(Vector3(q.x - signf(q.x) * 0.10, 0.075, q.z - signf(q.z) * 0.10))
	p.paint("green", Pen.FRAME, 0.05, 0.2)
	Kit.skin(p, low, mid, Vector3.ZERO, true)
	p.paint("steel", Pen.BODY)
	Kit.skin(p, mid, top, Vector3(0, -0.3, 0), true)
	p.quad(top[0], top[1], top[2], top[3], Vector3.UP)
	p.paint("steel", Pen.GEAR, 0.0, 0.5)
	for s: float in [-1.0, 1.0]:
		p.tube([Vector3(-0.08, 0.07, s * l * 0.34), Vector3(-0.07, 0.11, s * l * 0.34), Vector3(0.07, 0.11, s * l * 0.34), Vector3(0.08, 0.07, s * l * 0.34)], 0.010, 3)

# Three planks on steel brackets; the hatch interrupts them in A, one has slid out of line.
static func _walkway(p: Pen, d: Dictionary, opened: bool) -> void:
	var w: Dictionary = d["roof"]["walkway"]
	var h: Dictionary = d["roof"]["hatch"]
	var y := 4.45 + float(w["lift"])
	var v := float(w["v"])
	var runs: Array = [[float(w["u"][0]), float(h["u"][0]) - 0.14], [float(h["u"][1]) + 0.14, float(w["u"][1])]]
	var plank := v * 2.0 / 3.0
	for r in 2:
		var z0 := float(runs[r][0])
		var z1 := float(runs[r][1])
		p.paint("boards", Pen.PLANK)
		for k in 3:
			var x := -v + plank * k
			var slip := 0.13 if r == 1 and k == 0 else 0.03 * k
			p.box(Vector3(x + 0.008, y - 0.035, z0 + slip), Vector3(x + plank - 0.008, y, z1 - 0.05 + slip * 0.5), "y")
		p.paint("steel", Pen.GEAR, 0.1)
		var n := int(ceil((z1 - z0) / 1.3))
		for i in n + 1:
			var z := lerpf(z0 + 0.12, z1 - 0.15, float(i) / n)
			p.plate(Vector3(0, 0, z), Vector3.RIGHT, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(-v - 0.02, height(v)), Vector2(-v + 0.05, y - 0.075), Vector2(v - 0.05, y - 0.075), Vector2(v + 0.02, height(v)), Vector2(v + 0.02, y - 0.035), Vector2(-v - 0.02, y - 0.035)]), [], -0.02, 0.02, "fb")

# The folded pantograph: a base frame of angle iron on four ribbed insulators, two shafts with the lower arms spread flat to the knees,
# the upper arms coming back to the pan with its two copper strips and bent horns, the lifting springs lying along the frame.
static func _pantograph(p: Pen, a: Pen, c: Dictionary, opened: bool) -> void:
	var zc := float(c["u"])
	var hz := float(c["uHalf"]) - 0.12
	var x := float(c["v"])
	var home := p.xf
	var home_a := a.xf
	var foot := height(x) + 0.05
	var y := foot + float(c["insH"])
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			p.paint("steel", Pen.GEAR, 0.1)
			p.box(Vector3(sx * x - 0.10, foot - 0.09, zc + sz * hz - 0.10), Vector3(sx * x + 0.10, foot, zc + sz * hz + 0.10), "y")
			Kit.insulator(a, Vector3(sx * x, foot, zc + sz * hz), 0.10, float(c["insH"]), 3, 8)
	p.xf = home * Transform3D(Basis(Vector3.UP, 0.012 if opened else 0.0), Vector3(0, y, zc))
	a.xf = home_a * Transform3D(Basis(Vector3.UP, 0.012 if opened else 0.0), Vector3(0, y, zc))
	p.paint("red", Pen.GEAR, 0.1)
	for s: float in [-1.0, 1.0]:
		p.box(Vector3(s * x - 0.035, 0.0, -hz - 0.08), Vector3(s * x + 0.035, 0.07, hz + 0.08))
		p.box(Vector3(-x + 0.035, 0.0, s * hz - 0.035), Vector3(x - 0.035, 0.06, s * hz + 0.035), "xX")
		p.box(Vector3(-x + 0.035, 0.005, s * 0.42 - 0.03), Vector3(x - 0.035, 0.055, s * 0.42 + 0.03), "xX")
	var knee := float(c["knee"])
	var pan := 0.30
	for s: float in [-1.0, 1.0]:
		p.paint("steel", Pen.GEAR, 0.0, 0.25)
		p.tube([Vector3(-x + 0.04, 0.11, s * 0.42), Vector3(x - 0.04, 0.11, s * 0.42)], 0.04, 6, true)   # the main shaft
		for m: float in [-1.0, 1.0]:
			p.tube([Vector3(m * 0.62, 0.11, s * 0.42), Vector3(m * 0.50, 0.17, s * knee)], 0.032, 5)          # lower arm, thick
			p.tube([Vector3(m * 0.50, 0.17, s * knee), Vector3(m * 0.40, 0.25, s * 0.06)], 0.019, 4)         # upper arm, thin
		p.tube([Vector3(-0.54, 0.17, s * knee), Vector3(0.54, 0.17, s * knee)], 0.026, 5, true)             # the knee
		p.tube([Vector3(-0.50, 0.175, s * knee), Vector3(0.42, 0.24, s * 0.12)], 0.013, 3)                   # the brace across the upper frame
		# lifting spring with its rods
		p.paint("black", Pen.GEAR)
		p.lathe(Vector3(s * 0.22, 0.10, -0.30), Vector3.BACK, Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.05, 0.0), Vector2(0.038, 0.06), Vector2(0.05, 0.12), Vector2(0.038, 0.18), Vector2(0.05, 0.24), Vector2(0.038, 0.30), Vector2(0.05, 0.36), Vector2(0.038, 0.42), Vector2(0.05, 0.48), Vector2(0.038, 0.54), Vector2(0.05, 0.60), Vector2(0.0, 0.60)], 6)
	# the pan: two bows side by side, their ends bent down; the contact strips on top
	p.paint("steel", Pen.GEAR, 0.0, 0.2)
	p.tube([Vector3(-0.44, 0.255, 0), Vector3(0.44, 0.255, 0)], 0.03, 5, true)
	for s: float in [-1.0, 1.0]:
		var zz := s * 0.15
		p.paint("steel", Pen.GEAR, 0.05, 0.2)
		p.tube([Vector3(-1.06, pan - 0.20, zz), Vector3(-0.98, pan - 0.08, zz), Vector3(-0.84, pan, zz), Vector3(0.84, pan, zz), Vector3(0.98, pan - 0.08, zz), Vector3(1.06, pan - (0.20 if s > 0.0 or not opened else 0.10), zz)], 0.024, 5, true)
		for m: float in [-1.0, 1.0]:
			p.tube([Vector3(m * 0.38, 0.255, 0), Vector3(m * 0.38, pan, zz)], 0.016, 3)
		var from := a.v.size()
		a.box(Vector3(-0.60, pan + 0.018, zz - 0.022), Vector3(0.60, pan + 0.036, zz + 0.022), "y")
		Atlas.stamp(a, from, "bar", Vector3.RIGHT, Vector3.BACK)
	p.xf = home
	a.xf = home_a

# Two sheet-metal housings with louvred sides and a ridge on top, on short feet along one side of the roof.
static func _resistors(p: Pen, r: Dictionary) -> void:
	var z0 := float(r["u"][0])
	var z1 := float(r["u"][1])
	var x0 := float(r["v"][0])
	var x1 := float(r["v"][1])
	var n := int(r["boxes"])
	var foot := 4.45
	var top := 4.45 + float(r["h"]) - 0.08
	var one := (z1 - z0) / n
	for k in n:
		var a0 := z0 + one * k + 0.05
		var a1 := z0 + one * (k + 1) - 0.05
		var zm := (a0 + a1) * 0.5
		p.paint("steel", Pen.GEAR, 0.2)
		for z: float in [a0 + 0.12, a1 - 0.12]:
			for x: float in [x0 + 0.05, x1 - 0.05]:
				p.box(Vector3(x - 0.03, height(x) - 0.01, z - 0.04), Vector3(x + 0.03, foot, z + 0.04), "yY")
		var gw := a1 - a0 - 0.24
		var gh := top - foot - 0.12
		for s: Array in [[x1, 1.0], [x0, -1.0]]:
			var out := Vector3(s[1], 0, 0)
			p.paint("green" if k == 0 else "steel", Pen.FRAME, 0.12)
			p.plate(Vector3(s[0], 0, 0), Vector3.BACK, Vector3.UP, out, Kit.rect(a0, foot, a1, top), [Kit.rect(zm - gw * 0.5, foot + 0.06, zm + gw * 0.5, top - 0.06)], 0.0, 0.0, "f")
			Kit.grille(p, Vector3(s[0], (foot + top) * 0.5, zm), Vector3.BACK, Vector3.UP, out, gw, gh, 5, 0.06, 0.02, 0.012)
		p.paint("green" if k == 0 else "steel", Pen.FRAME, 0.12)
		var end := PackedVector2Array([Vector2(x0, foot), Vector2(x1, foot), Vector2(x1, top), Vector2((x0 + x1) * 0.5, top + 0.08), Vector2(x0, top)])
		p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK, end, [], a0, a1, "fb")
		p.paint("steel", Pen.BODY)
		for s: Array in [[x0 - 0.03, 1.0], [x1 + 0.03, -1.0]]:   # the lid with a small overhang
			var lo := Vector3(s[0], top - 0.012, 0)
			var hi := Vector3((x0 + x1) * 0.5, top + 0.085, 0)
			p.quad(lo + Vector3(0, 0, a0 - 0.03), lo + Vector3(0, 0, a1 + 0.03), hi + Vector3(0, 0, a1 + 0.03), hi + Vector3(0, 0, a0 - 0.03), Vector3(-s[1] * 0.3, 1, 0))
			p.quad(lo + Vector3(0, 0, a0 - 0.03), lo + Vector3(0, 0, a1 + 0.03), lo + Vector3(0, -0.03, a1 + 0.03), lo + Vector3(0, -0.03, a0 - 0.03), Vector3(-s[1], 0, 0))

# The bar that takes the current from the pantograph forward, on small insulators, ending in a bushing through the roof.
static func _busbar(p: Pen, a: Pen, b: Dictionary) -> void:
	var x := float(b["v"])
	var y := height(x)
	var h := float(b["insH"])
	var z0 := float(b["u"][0])
	var z1 := float(b["u"][1])
	var n := int(b["posts"])
	for i in n:
		Kit.insulator(a, Vector3(x, y - 0.01, lerpf(z0 + 0.1, z1 - 0.1, float(i) / (n - 1))), 0.055, h, 2, 6)
	var from := a.v.size()
	a.box(Vector3(x - 0.03, y + h - 0.01, z0), Vector3(x + 0.03, y + h + 0.012, z1), "y")
	a.tube([Vector3(x, y + h, z0 + 0.03), Vector3(x, y + h + 0.10, z0 - 0.25), Vector3(x + signf(x) * 0.02, y + h + 0.13, z0 - 0.55)], 0.012, 3)
	Atlas.stamp(a, from, "bar", Vector3.BACK, Vector3.UP)
	# the arrester beside its far end and the bushing
	p.paint("steel", Pen.GEAR, 0.1)
	p.lathe(Vector3(x, y - 0.01, z1 + 0.22), Vector3.UP, Vector3.BACK, [Vector2(0.15, 0.0), Vector2(0.15, 0.05), Vector2(0.0, 0.05)], 8)
	Kit.insulator(a, Vector3(x, y + 0.04, z1 + 0.22), 0.095, 0.34, 4, 8)
	p.lathe(Vector3(x, y + 0.38, z1 + 0.22), Vector3.UP, Vector3.BACK, [Vector2(0.06, 0.0), Vector2(0.05, 0.05), Vector2(0.0, 0.06)], 7)
