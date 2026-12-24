# One section of the VL10 of depot 6 (depot6_vl10.gd) from the frame up to the eaves: sides with pressed ribs, a recessed cab door, framed
# windows on the corridor side and louvres on the machine side, the bowed cab front, the bellows at the inner end; section A stands with two
# side sheets off and its machines showing. The roof: depot6_vl10_roof.gd. Frame: +z towards the section's cab, x across, y from the rail
# head (m). +x is the machine side. One mesh, two surfaces: photo paint, and glass + copper + insulators (depot6_loco_atlas.gd).
class_name Depot6VL10Body
extends RefCounted

const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Gear := preload("res://scripts/depot6/depot6_running_gear.gd")
const Kit := preload("res://scripts/depot6/depot6_loco_kit.gd")
const Atlas := preload("res://scripts/depot6/depot6_loco_atlas.gd")

const X := 1.53          # the side wall
const EAVE := 3.98
# Half of the front seen from above, from the side wall round the corner to the flat middle: (x, z), and which way each corner looks.
const PLAN := [Vector2(1.53, 7.40), Vector2(1.46, 7.57), Vector2(1.32, 7.69), Vector2(1.14, 7.75)]
const LOOKS := [Vector2(1.0, 0.25), Vector2(0.85, 0.55), Vector2(0.45, 0.9), Vector2(0.0, 1.0)]
# The front seen from the side: upright, then nearly so, then the windscreens lean back. (height, how far back)
const LEAN := [Vector2(1.95, 0.0), Vector2(2.62, 0.09), Vector2(3.98, 0.36)]

static func lean(y: float) -> float:
	if y <= LEAN[0].x:
		return 0.0
	for i in 2:
		if y <= LEAN[i + 1].x:
			return lerpf(LEAN[i].y, LEAN[i + 1].y, (y - LEAN[i].x) / (LEAN[i + 1].x - LEAN[i].x))
	return LEAN[2].y

# A point of the rounded corner of side s: k = which edge, off = m out of the sheet.
static func corner(s: float, k: int, y: float, off := 0.0) -> Vector3:
	return Vector3(s * (PLAN[k].x + LOOKS[k].x * off), y, PLAN[k].y + LOOKS[k].y * off - lean(y))

# {mesh, tris, radius, surfaces}. opened = section A: side sheets and the roof hatch off. steps = the ladder under the cab door is there.
static func model(d: Dictionary, opened: bool, steps: bool) -> Dictionary:
	var p := Pen.new()
	var a := Pen.new()
	_sill(p, d)
	_sides(p, a, d, opened, steps)
	_front(p, a, d, opened)
	_back(p, d, opened)
	Depot6VL10Roof.add(p, a, d, opened)
	return Kit.mesh([[p, Kit.paint_material("vl10", d["look"])], [a, Atlas.material()]])

# ---- the frame: deep side sills wrapped by the red band, the floor above them, cross beams, boxes and tanks between the bogies
static func _sill(p: Pen, d: Dictionary) -> void:
	var s: Dictionary = d["sec"]
	var y0 := float(s["bottom"])
	var back := float(s["bodyBack"])
	var top := float(s["band"][1])
	var off := float(s["bandProud"])
	var prof := [Vector2(0.045, y0), Vector2(0.045, y0 + 0.05), Vector2(off, y0 + 0.065), Vector2(off, top), Vector2(0.0, top + 0.015)]
	for m: float in [-1.0, 1.0]:
		for i in prof.size() - 1:
			var q: Vector2 = prof[i]
			var r: Vector2 = prof[i + 1]
			p.paint("red", Pen.BODY, 0.15 if i == 0 else 0.0, 0.25 if i == 0 else 0.0)
			p.quad(Vector3(m * (X + q.x), q.y, back), corner(m, 0, q.y, q.x), corner(m, 0, r.y, r.x), Vector3(m * (X + r.x), r.y, back), Vector3(m, 0.2, 0))
			for k in 3:
				p.quad(corner(m, k, q.y, q.x), corner(m, k + 1, q.y, q.x), corner(m, k + 1, r.y, r.x), corner(m, k, r.y, r.x), Vector3(m * LOOKS[k + 1].x, 0.2, LOOKS[k + 1].y))
			if m > 0.0:
				p.quad(corner(1, 3, q.y, q.x), corner(-1, 3, q.y, q.x), corner(-1, 3, r.y, r.x), corner(1, 3, r.y, r.x), Vector3(0, 0.2, 1))
		p.paint("steel", Pen.GEAR, 0.25)
		p.quad(Vector3(m * 1.20, y0, back), Vector3(m * (X + 0.045), y0, back), corner(m, 0, y0, 0.045), Vector3(m * 1.20, y0, 7.62), Vector3.DOWN)
		p.quad(Vector3(m * 1.20, y0, back), Vector3(m * 1.20, y0, 7.62), Vector3(m * 1.20, 1.32, 7.62), Vector3(m * 1.20, 1.32, back), Vector3(-m, 0, 0))
	p.paint("black", Pen.GEAR, 0.3)
	p.quad(Vector3(-1.2, 1.32, back), Vector3(1.2, 1.32, back), Vector3(1.2, 1.32, 7.7), Vector3(-1.2, 1.32, 7.7), Vector3.DOWN)
	p.paint("steel", Pen.GEAR, 0.2)
	for zz: Array in [[back, back + 0.12], [-6.85, -6.72], [-4.68, -3.92], [-1.95, -1.83], [-0.06, 0.06], [1.83, 1.95], [3.92, 4.68], [6.72, 6.85], [7.45, 7.62]]:
		p.box(Vector3(-1.2, y0, zz[0]), Vector3(1.2, 1.32, zz[1]), "xXY")
	p.paint("steel", Pen.GEAR, 0.0, 0.5)
	for z: float in [-4.3, 4.3]:   # the pivots
		p.lathe(Vector3(0, 0, z), Vector3.UP, Vector3.BACK, [Vector2(0.0, 0.985), Vector2(0.12, 0.985), Vector2(0.14, y0)], 8)
	# battery boxes with sloping lids, two on each side; between them the main air tanks
	for m: float in [-1.0, 1.0]:
		for zz: Array in [[-1.72, -0.16], [0.16, 1.60]]:
			p.paint("steel", Pen.FRAME, 0.35)
			p.plate(Vector3.ZERO, Vector3(m, 0, 0), Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(0.62, 0.72), Vector2(1.24, 0.72), Vector2(1.27, 0.78), Vector2(1.27, 1.0), Vector2(1.20, y0), Vector2(0.62, y0)]), [], zz[0], zz[1], "fbr")
			p.paint("steel", Pen.GEAR, 0.0, 0.3)
			for z: float in [lerpf(zz[0], zz[1], 0.2), lerpf(zz[0], zz[1], 0.8)]:
				p.box(Vector3(minf(m * 1.265, m * 1.285), 0.74, z - 0.03), Vector3(maxf(m * 1.265, m * 1.285), 1.0, z + 0.03), "x" if m > 0.0 else "X")
		p.paint("black", Pen.GEAR, 0.1)
		p.lathe(Vector3(m * 0.30, 0.90, -1.5), Vector3.BACK, Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.14, 0.04), Vector2(0.19, 0.12), Vector2(0.19, 2.6), Vector2(0.14, 2.68), Vector2(0.0, 2.72)], 8)

# ---- the sides
# Trapezoid ribs pressed into a side: s = side, at |x| = x, over the stretches `runs` of z. The top one carries the yellow stripe.
static func ribs(p: Pen, s: float, x: float, runs: Array, sec: Dictionary, dy := 0.0) -> void:
	var r: Dictionary = sec["ribs"]
	var n := int(r["n"])
	var half := float(r["crest"]) * 0.5
	var deep := float(r["deep"])
	var slope := float(r["slope"])
	for k in n:
		var y := lerpf(float(r["h"][0]), float(r["h"][1]), float(k) / (n - 1)) + dy
		for run: Array in runs:
			var z0 := float(run[0])
			var z1 := float(run[1])
			var rows := [[y - half - slope, 0.0], [y - half, deep], [y + half, deep], [y + half + slope, 0.0]]
			for i in 3:
				var q: Array = rows[i]
				var t: Array = rows[i + 1]
				# soot lies on the upper flank and under the crest: the ribs stay readable even when a lamp shines straight at them
				if k == n - 1 and i == 1:
					p.paint("yellow", Pen.BODY)
				else:
					p.paint("green", Pen.BODY, [0.34, 0.0, 0.10][i])
				var e0 := 0.05 if float(q[1]) > 0.0 else 0.0
				var e1 := 0.05 if float(t[1]) > 0.0 else 0.0
				p.quad(Vector3(s * (x + q[1]), q[0], z0 + e0), Vector3(s * (x + q[1]), q[0], z1 - e0), Vector3(s * (x + t[1]), t[0], z1 - e1), Vector3(s * (x + t[1]), t[0], z0 + e1), Vector3(s, [-1.0, 0.0, 1.0][i], 0))
			p.paint("green", Pen.BODY, 0.15)
			for e: Array in [[z0, 0.05, -1.0], [z1, -0.05, 1.0]]:   # the pressed ends run out into the sheet
				var a := Vector3(s * (x + deep), y - half, e[0] + e[1])
				var b := Vector3(s * (x + deep), y + half, e[0] + e[1])
				p.quad(Vector3(s * x, y - half - slope, e[0]), Vector3(s * x, y + half + slope, e[0]), b, a, Vector3(s, 0, e[2]))

static func _sides(p: Pen, a: Pen, d: Dictionary, opened: bool, steps: bool) -> void:
	var c: Dictionary = d["sec"]
	var rep: Dictionary = d["repair"]
	var back := float(c["bodyBack"])
	var top := float(c["band"][1])
	var dz: Array = c["cabDoor"]
	var dh: Array = c["doorH"]
	var door := Kit.rect(dz[0], dh[0], dz[1], dh[1])
	var cw: Array = c["cabWindow"]
	var cab := Kit.round_rect(cw[0], cw[2], cw[1], cw[3], 0.11)
	var st: Array = c["stripe"]
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		var at := Vector3(s * X, 0, 0)
		var holes: Array = [door, cab]
		var runs: Array = []
		var from := back + 0.22
		var openings: Array = []
		for o: Array in rep["openings"] if opened and s > 0.0 else []:
			openings.append(Kit.rect(o[0], rep["openH"][0], o[1], rep["openH"][1]))
			if float(o[0]) - 0.08 - from > 0.25:
				runs.append([from, float(o[0]) - 0.08])
			from = float(o[1]) + 0.08
		runs.append([from, float(dz[0]) - 0.26])
		holes.append_array(openings)
		var w: Dictionary = c["windows"]
		var g: Dictionary = c["louvres"]
		var panes: Array = []
		if s < 0.0:
			for u: float in w["u"]:
				panes.append(Kit.round_rect(u - float(w["size"]) * 0.5, w["h"][0], u + float(w["size"]) * 0.5, w["h"][1], 0.12))
			holes.append_array(panes)
		else:
			for u: float in g["u"]:
				holes.append(Kit.rect(u - float(g["size"]) * 0.5, g["h"][0], u + float(g["size"]) * 0.5, g["h"][1]))
		p.paint("green", Pen.BODY)
		p.plate(at, Vector3.BACK, Vector3.UP, out, Kit.rect(back, top, PLAN[0].y - 0.09, EAVE), holes, 0.0, 0.0, "f")
		p.plate(at, Vector3.BACK, Vector3.UP, out, PackedVector2Array([Vector2(PLAN[0].y - 0.09, top), Vector2(PLAN[0].y, top), Vector2(PLAN[0].y, LEAN[0].x), Vector2(PLAN[0].y - LEAN[1].y, LEAN[1].x), Vector2(PLAN[0].y - 0.09, LEAN[1].x)]), [], 0.0, 0.0, "f")
		ribs(p, s, X, runs, c)
		_stripe(p, s, c, runs, openings, [float(dz[0]) - 0.03, float(dz[1]) + 0.03])
		# rain lip under the shoulder, running on over the front
		p.paint("green", Pen.FRAME, 0.25)
		p.quad(Vector3(s * X, EAVE + 0.02, back), Vector3(s * X, EAVE + 0.02, 7.04), Vector3(s * (X + 0.045), EAVE - 0.02, 7.04), Vector3(s * (X + 0.045), EAVE - 0.02, back), Vector3(s, 2, 0))
		p.quad(Vector3(s * X, EAVE - 0.03, back), Vector3(s * X, EAVE - 0.03, 7.04), Vector3(s * (X + 0.045), EAVE - 0.02, 7.04), Vector3(s * (X + 0.045), EAVE - 0.02, back), Vector3(s, -2, 0))
		for i in panes.size():
			var hole := PackedVector2Array()
			if opened and i == int(w["broken"]):
				for q: Vector2 in [Vector2(-0.30, -0.20), Vector2(-0.05, -0.27), Vector2(0.12, -0.12), Vector2(0.36, -0.22), Vector2(0.30, 0.04), Vector2(0.40, 0.21), Vector2(0.08, 0.17), Vector2(-0.10, 0.27), Vector2(-0.18, 0.08), Vector2(-0.38, 0.13), Vector2(-0.24, -0.04)]:
					hole.append(Vector2(float(w["u"][i]) + q.x, (float(w["h"][0]) + float(w["h"][1])) * 0.5 + q.y))
			p.paint("green", Pen.FRAME, 0.1)
			Kit.window(p, a, at, Vector3.BACK, Vector3.UP, out, panes[i], 0.04, 0.05, 0.02, "glass" if hole.is_empty() else "cracked", hole)
		if s > 0.0:
			for i in (g["u"] as Array).size():
				p.paint("green", Pen.FRAME, 0.1)
				Kit.grille(p, Vector3(s * X, (float(g["h"][0]) + float(g["h"][1])) * 0.5, float(g["u"][i])), Vector3.BACK, Vector3.UP, out, g["size"], float(g["h"][1]) - float(g["h"][0]), int(g["slats"]), 0.075, 0.03, 0.018, 3 if i == int(g["lost"]) and opened else -1)
		for o in openings:
			_opening(p, o, rep)
		if not openings.is_empty():
			_machines(p, a, rep["openings"], rep["openH"])
		_cab_side(p, a, s, c, door, cab, steps)

# The faded yellow stripe where there are no ribs, and its swing down over the corner into the V of the front.
static func _stripe(p: Pen, s: float, c: Dictionary, runs: Array, openings: Array, door: Array) -> void:
	var y0 := float(c["stripe"][0])
	var y1 := float(c["stripe"][1])
	var bends := float(c["stripeBend"])
	var x := s * (X + 0.004)
	p.paint("yellow", Pen.BODY)
	var from := float(c["bodyBack"])
	var gaps: Array = []
	for run: Array in runs:
		gaps.append([from, float(run[0]) + 0.05])
		from = float(run[1]) - 0.05
	gaps.append([from, bends])
	var cuts: Array = [door]
	for o: PackedVector2Array in openings:
		cuts.append([o[0].x, o[1].x])
	for gap: Array in gaps:
		var bits: Array = [gap]
		for cut: Array in cuts:
			var next: Array = []
			for b: Array in bits:
				if float(cut[1]) <= float(b[0]) or float(cut[0]) >= float(b[1]):
					next.append(b)
					continue
				if float(b[0]) < float(cut[0]):
					next.append([b[0], cut[0]])
				if float(b[1]) > float(cut[1]):
					next.append([cut[1], b[1]])
			bits = next
		for b: Array in bits:
			p.quad(Vector3(x, y0, b[0]), Vector3(x, y0, b[1]), Vector3(x, y1, b[1]), Vector3(x, y1, b[0]), Vector3(s, 0, 0))
	# down to the front: along the wall, then over the three facets of the corner
	var v: Dictionary = c["vee"]
	var low := float(v["foot"]) + PLAN[3].x * float(v["slope"])
	var edge: Array = [low]
	for k in [2, 1, 0]:
		edge.append(float(edge[-1]) + PLAN[k].distance_to(PLAN[k + 1]) * float(v["slope"]))
	edge.reverse()   # the lower edge at corner 0, 1, 2, 3
	var wide := float(v["wide"])
	var o := float(v["proud"])
	p.quad(Vector3(x, y0, bends), corner(s, 0, edge[0], 0.004), corner(s, 0, edge[0] + wide, 0.004), Vector3(x, y1, bends), Vector3(s, 0, 0))
	for k in 3:
		p.quad(corner(s, k, edge[k], o), corner(s, k + 1, edge[k + 1], o), corner(s, k + 1, edge[k + 1] + wide, o), corner(s, k, edge[k] + wide, o), Vector3(s * LOOKS[k + 1].x + s * 0.2, 0, LOOKS[k + 1].y))

# The door of the cab set 4 cm in, its window, rails, sill and ladder; the side window of the cab.
static func _cab_side(p: Pen, a: Pen, s: float, c: Dictionary, door: PackedVector2Array, cab: PackedVector2Array, steps: bool) -> void:
	var out := Vector3(s, 0, 0)
	var at := Vector3(s * X, 0, 0)
	var z0 := float(c["cabDoor"][0])
	var z1 := float(c["cabDoor"][1])
	var y0 := float(c["doorH"][0])
	var y1 := float(c["doorH"][1])
	var inset := at - out * 0.04
	p.paint("green", Pen.FRAME, 0.05)
	Kit.frame(p, at, Vector3.BACK, Vector3.UP, out, door, 0.03, 0.04, 0.014)
	var wh: Array = c["doorWindow"]
	var pane := Kit.round_rect(z0 + 0.13, wh[0], z1 - 0.13, wh[1], 0.08)
	p.paint("green", Pen.BODY, 0.06)
	p.plate(inset, Vector3.BACK, Vector3.UP, out, door, [pane], 0.0, 0.0, "f")
	p.paint("black", Pen.FRAME)
	Kit.window(p, a, inset, Vector3.BACK, Vector3.UP, out, pane, 0.03, 0.035, 0.012)
	p.paint("green", Pen.FRAME, 0.15)
	p.hat(inset + Vector3(0, y0 + 0.22, z0 + 0.12), inset + Vector3(0, y0 + 0.22, z1 - 0.12), out, 0.045, 0.014, 0.0)
	p.hat(inset + Vector3(0, y0 + 0.62, z0 + 0.12), inset + Vector3(0, y0 + 0.62, z1 - 0.12), out, 0.045, 0.014, 0.0)
	p.paint("yellow", Pen.BODY)
	p.quad(inset + Vector3(s * 0.004, c["stripe"][0], z0), inset + Vector3(s * 0.004, c["stripe"][0], z1), inset + Vector3(s * 0.004, c["stripe"][1], z1), inset + Vector3(s * 0.004, c["stripe"][1], z0), out)
	p.paint("steel", Pen.GEAR, 0.0, 1.0)
	p.tube([inset + Vector3(0, 2.44, z0 + 0.09), inset + Vector3(s * 0.05, 2.44, z0 + 0.09), inset + Vector3(s * 0.05, 2.425, z0 + 0.23)], 0.013, 4, true)
	p.paint("steel", Pen.FRAME, 0.1, 0.5)
	p.box(Vector3(minf(s * 1.48, s * 1.575), y0 - 0.035, z0 - 0.02), Vector3(maxf(s * 1.48, s * 1.575), y0, z1 + 0.02), "x" if s > 0.0 else "X")   # sill
	# grab rails; one was bent by somebody's shoulder
	for z: float in [z0 - 0.10, z1 + 0.10]:
		var k := 0.03 if z < z0 and s > 0.0 else 0.0
		p.paint("yellow", Pen.FRAME, 0.15, 0.3)
		p.tube([at + Vector3(0, y0 + 0.06, z), at + Vector3(s * 0.033, y0 + 0.09, z), at + Vector3(s * 0.031, y0 + 0.8, z + k), at + Vector3(s * 0.033, y0 + 1.62, z), at + Vector3(0, y0 + 1.65, z)], 0.015, 4)
	if steps:
		Kit.steps(p, s, 1.24, 1.545, z0 + 0.06, z1 - 0.06, [0.42, 0.74], 1.05, 0.09 if s > 0.0 else 0.0)
	# two footholds cut through the red band
	p.paint("steel", Pen.GEAR, 0.0, 0.6)
	p.box(Vector3(minf(s * 1.55, s * 1.575), 1.22, z0 + 0.12), Vector3(maxf(s * 1.55, s * 1.575), 1.25, z1 - 0.12), "x" if s > 0.0 else "X")
	# the side window: two panes that slide past each other
	p.paint("black", Pen.FRAME)
	Kit.window(p, a, at, Vector3.BACK, Vector3.UP, out, cab, 0.045, 0.05, 0.02, "wiped" if s > 0.0 else "glass")
	p.paint("green", Pen.FRAME, 0.1)
	var zm := lerpf(c["cabWindow"][0], c["cabWindow"][1], 0.46)
	p.box(Vector3(minf(s * 1.485, s * 1.515), c["cabWindow"][2], zm - 0.025), Vector3(maxf(s * 1.485, s * 1.515), c["cabWindow"][3], zm + 0.025), "yY" + ("x" if s > 0.0 else "X"))

# A bay with its sheet off: the frame it was bolted to, floor, ceiling and the uprights left and right.
static func _opening(p: Pen, o: PackedVector2Array, rep: Dictionary) -> void:
	var z0 := o[0].x
	var z1 := o[1].x
	var y0 := o[0].y
	var y1 := o[2].y
	var deep := X - float(rep["inside"])
	p.paint("steel", Pen.FRAME, 0.0, 0.4)
	Kit.frame(p, Vector3(X, 0, 0), Vector3.BACK, Vector3.UP, Vector3.RIGHT, o, 0.045, 0.06, 0.006)
	p.paint("steel", Pen.GEAR, 0.25)
	p.quad(Vector3(X - deep, y0, z0), Vector3(X, y0, z0), Vector3(X, y0, z1), Vector3(X - deep, y0, z1), Vector3.UP)
	p.quad(Vector3(X - deep, y1, z0), Vector3(X, y1, z0), Vector3(X, y1, z1), Vector3(X - deep, y1, z1), Vector3.DOWN)
	p.quad(Vector3(X - deep, y0, z0), Vector3(X, y0, z0), Vector3(X, y1, z0), Vector3(X - deep, y1, z0), Vector3.BACK)
	p.quad(Vector3(X - deep, y0, z1), Vector3(X, y0, z1), Vector3(X, y1, z1), Vector3(X - deep, y1, z1), Vector3.FORWARD)
	p.paint("black", Pen.HOLE)
	p.quad(Vector3(X - deep, y0, z0), Vector3(X - deep, y0, z1), Vector3(X - deep, y1, z1), Vector3(X - deep, y1, z0), Vector3.RIGHT)
	p.paint("green", Pen.FRAME, 0.3)   # a stiffener across, bent where they pulled something out
	var ym := lerpf(y0, y1, 0.62)
	p.tube([Vector3(X - 0.09, ym, z0), Vector3(X - 0.09, ym, lerpf(z0, z1, 0.55)), Vector3(X - 0.14, ym - 0.05, lerpf(z0, z1, 0.7)), Vector3(X - 0.09, ym, z1)], 0.022, 4)

# First bay: the motor compressor. Second: the contactor rack with its copper, half of it already gone.
static func _machines(p: Pen, a: Pen, bays: Array, oh: Array) -> void:
	var y0 := float(oh[0])
	var z := float(bays[0][0])
	p.paint("steel", Pen.FRAME, 0.2)
	for k: float in [0.18, 1.42]:   # its two beams
		p.box(Vector3(0.88, y0, z + k), Vector3(1.40, y0 + 0.10, z + k + 0.09), "y")
	p.paint("green", Pen.FRAME, 0.25)
	p.lathe(Vector3(1.12, y0 + 0.42, z + 0.14), Vector3.BACK, Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.28, 0.05), Vector2(0.28, 0.74), Vector2(0.20, 0.80), Vector2(0.09, 0.80), Vector2(0.09, 0.92)], 10)
	p.box(Vector3(0.94, y0 + 0.10, z + 1.04), Vector3(1.32, y0 + 0.62, z + 1.56))
	p.paint("black", Pen.GEAR, 0.05)
	for k in 2:   # two cylinders with cooling fins
		var foot := Vector3(1.13, y0 + 0.60, z + 1.18 + 0.25 * k)
		var fins: Array = [Vector2(0.09, 0.0)]
		for i in 4:
			fins.append_array([Vector2(0.115, 0.05 + 0.07 * i), Vector2(0.115, 0.08 + 0.07 * i), Vector2(0.08, 0.085 + 0.07 * i)])
		fins.append_array([Vector2(0.09, 0.38), Vector2(0.0, 0.40)])
		p.lathe(foot, Vector3(0.25, 1.0, 0).normalized(), Vector3.BACK, fins, 7)
	p.paint("steel", Pen.GEAR, 0.0, 0.3)
	p.tube([Vector3(1.24, y0 + 0.98, z + 1.18), Vector3(1.26, y0 + 1.12, z + 1.12), Vector3(1.20, y0 + 1.18, z + 0.8), Vector3(1.20, y0 + 1.60, z + 0.72)], 0.028, 5)
	var from := a.v.size()   # a coil on the shelf above
	for i in 3:
		a.lathe(Vector3(1.10, y0 + 1.26 + 0.0 * i, z + 0.20 + 0.17 * i), Vector3.BACK, Vector3.UP, [Vector2(0.06, 0.0), Vector2(0.115, 0.01), Vector2(0.115, 0.12), Vector2(0.06, 0.13)], 9)
	Atlas.stamp(a, from, "coil", Vector3.RIGHT, Vector3.BACK)
	p.paint("steel", Pen.FRAME, 0.3)
	p.box(Vector3(0.86, y0 + 1.10, z + 0.06), Vector3(1.30, y0 + 1.135, z + 0.72))
	# the rack
	z = float(bays[1][0])
	p.paint("steel", Pen.FRAME, 0.15)
	for k: float in [0.12, 0.82, 1.52]:
		p.box(Vector3(1.02, y0, z + k), Vector3(1.08, y0 + 1.60, z + k + 0.05), "yY")
	for row in 3:
		var y := y0 + 0.30 + 0.45 * row
		p.paint("steel", Pen.FRAME, 0.15)
		p.box(Vector3(1.0, y - 0.03, z + 0.12), Vector3(1.10, y, z + 1.57), "xzZ")
		for k in 4:
			if row == 1 and k == 2 or row == 0 and k == 3:   # taken out, only its cable left
				p.paint("black", Pen.GEAR)
				p.tube([Vector3(1.06, y + 0.30, z + 0.30 + 0.35 * k), Vector3(1.20, y + 0.12, z + 0.32 + 0.35 * k), Vector3(1.22, y - 0.16, z + 0.27 + 0.35 * k)], 0.014, 3)
				continue
			var q := Vector3(1.10, y, z + 0.20 + 0.35 * k)
			p.paint("black", Pen.FRAME, 0.1)
			p.plate(q, Vector3.RIGHT, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(-0.04, 0.0), Vector2(0.10, 0.0), Vector2(0.16, 0.09), Vector2(0.16, 0.20), Vector2(0.08, 0.28), Vector2(-0.04, 0.28)]), [], 0.0, 0.17, "fbr")
			from = a.v.size()
			a.box(q + Vector3(0.155, 0.10, 0.04), q + Vector3(0.20, 0.135, 0.13), "x")
			a.box(q + Vector3(0.085, 0.23, 0.07), q + Vector3(0.14, 0.34, 0.10), "y")
			Atlas.stamp(a, from, "bar", Vector3.BACK, Vector3.UP)
	from = a.v.size()   # a bus bar along the top
	a.box(Vector3(1.10, y0 + 1.52, z + 0.05), Vector3(1.125, y0 + 1.57, z + 1.20))
	Atlas.stamp(a, from, "bar", Vector3.BACK, Vector3.UP)
	p.paint("black", Pen.GEAR, 0.0)
	p.tube([Vector3(1.24, y0 + 1.60, z + 1.35), Vector3(1.27, y0 + 0.9, z + 1.30), Vector3(1.32, y0 + 0.25, z + 1.36), Vector3(1.38, y0 + 0.02, z + 1.15), Vector3(1.40, y0 + 0.02, z + 0.75)], 0.022, 4)

# ---- the front of the cab
static func _front(p: Pen, a: Pen, d: Dictionary, opened: bool) -> void:
	var c: Dictionary = d["sec"]
	var top := float(c["band"][1]) + 0.0
	var R := Vector3.RIGHT
	var B := Vector3.BACK
	var flat := PLAN[3].x
	var zf := PLAN[3].y
	var levels := [top, LEAN[0].x, LEAN[1].x, LEAN[2].x]
	p.paint("green", Pen.BODY)
	for s: float in [-1.0, 1.0]:
		for i in 3:
			for k in 3:
				p.quad(corner(s, k, levels[i]), corner(s, k + 1, levels[i]), corner(s, k + 1, levels[i + 1]), corner(s, k, levels[i + 1]), Vector3(s * LOOKS[k + 1].x + s * 0.2, 0, LOOKS[k + 1].y))
	p.quad(Vector3(-flat, top, zf), Vector3(flat, top, zf), Vector3(flat, LEAN[0].x, zf), Vector3(-flat, LEAN[0].x, zf), B)
	p.quad(Vector3(-flat, LEAN[0].x, zf), Vector3(flat, LEAN[0].x, zf), Vector3(flat, LEAN[1].x, zf - LEAN[1].y), Vector3(-flat, LEAN[1].x, zf - LEAN[1].y), B)
	# the leaning part with the two windscreens
	var foot := Vector3(0, LEAN[1].x, zf - LEAN[1].y)
	var rise := Vector3(0, LEAN[2].x - LEAN[1].x, LEAN[1].y - LEAN[2].y)
	var up := rise.normalized()
	var out := up.cross(R) * -1.0
	var g: Dictionary = c["glass"]
	var pane := Kit.round_rect(g["v"][0], g["h"][0], g["v"][1], g["h"][1], 0.12)
	p.plate(foot, R, up, out, Kit.rect(-flat, 0.0, flat, rise.length()), [pane, Kit.flip(pane)], 0.0, 0.0, "f")
	for m: float in [-1.0, 1.0]:
		p.paint("black", Pen.FRAME)
		var broken := opened and m > 0.0
		Kit.window(p, a, foot, R, up, out, pane if m > 0.0 else Kit.flip(pane), 0.05, 0.055, 0.022, "cracked" if broken else "wiped")
		# wiper: an arm and its blade, stopped where the current went off
		p.paint("steel", Pen.GEAR, 0.0, 0.3)
		var h := foot + R * m * 0.80 + up * (float(g["h"][0]) - 0.045)
		var tip := h - R * m * (0.30 if m > 0.0 else 0.14) + up * 0.42
		p.tube([h - out * 0.02, h + out * 0.045, tip + out * 0.005], 0.010, 3)
		var way := (tip - h).normalized()
		p.tube([tip - way * 0.22 - out * 0.022, tip + way * 0.24 - out * 0.022], 0.012, 3)
	# rain lip over the windscreens
	p.paint("green", Pen.FRAME, 0.25)
	for s: float in [-1.0, 1.0]:
		for k in 3:
			p.quad(corner(s, k, EAVE + 0.02), corner(s, k + 1, EAVE + 0.02), corner(s, k + 1, EAVE - 0.02, 0.05), corner(s, k, EAVE - 0.02, 0.05), Vector3(0, 2, 1))
			p.quad(corner(s, k, EAVE - 0.03), corner(s, k + 1, EAVE - 0.03), corner(s, k + 1, EAVE - 0.02, 0.05), corner(s, k, EAVE - 0.02, 0.05), Vector3(0, -2, 1))
	p.quad(corner(-1, 3, EAVE + 0.02), corner(1, 3, EAVE + 0.02), corner(1, 3, EAVE - 0.02, 0.05), corner(-1, 3, EAVE - 0.02, 0.05), Vector3(0, 2, 1))
	p.quad(corner(-1, 3, EAVE - 0.03), corner(1, 3, EAVE - 0.03), corner(1, 3, EAVE - 0.02, 0.05), corner(-1, 3, EAVE - 0.02, 0.05), Vector3(0, -2, 1))
	# the V in thin relief: it runs round the corners into the stripes of the sides
	var v: Dictionary = c["vee"]
	var y := float(v["foot"])
	var k0 := float(v["slope"]) * flat
	var wide := float(v["wide"])
	p.paint("yellow", Pen.BODY)
	p.plate(Vector3(0, 0, zf), R, Vector3.UP, B, PackedVector2Array([Vector2(0, y), Vector2(flat, y + k0), Vector2(flat, y + k0 + wide), Vector2(0, y + wide), Vector2(-flat, y + k0 + wide), Vector2(-flat, y + k0)]), [], 0.0, float(v["proud"]), "fr")
	# the number's plate, upright on four stubs, the figures are a Label3D of the builder
	var pl: Dictionary = c["plate"]
	p.paint("steel", Pen.FRAME, 0.15)
	p.box(Vector3(-float(pl["v"]), float(pl["h"][0]) + 0.01, zf - 0.09), Vector3(float(pl["v"]), float(pl["h"][1]) - 0.01, float(pl["face"])), "z")
	# lamps: the big one in its drum on the brow, two small ones low
	var hl: Dictionary = c["headlamp"]
	p.paint("steel", Pen.FRAME, 0.05)
	Kit.lamp(p, a, Vector3(0, (float(hl["h"][0]) + float(hl["h"][1])) * 0.5 + 0.03, float(hl["u"]) + 0.03), B, Vector3.UP, float(hl["r"]), 0.40, 12, 0.06)
	var ll: Dictionary = c["lowLamp"]
	for s: float in [-1.0, 1.0]:
		# big dark drums, both with the same pale dead glass; a flange behind, so the V stops at a dark ring instead of running into the glass
		var at := Vector3(s * float(ll["v"]), ll["h"], zf + float(ll["proud"]))
		var r := float(ll["r"])
		p.paint("black", Pen.GEAR)
		Kit.lamp(p, a, at, B, Vector3.UP, r, float(ll["proud"]) + 0.12, 12, 0.03)
		p.lathe(at, B, Vector3.UP, [Vector2(r * 1.09, -float(ll["proud"]) - 0.10), Vector2(r * 1.09, 0.035 - float(ll["proud"])), Vector2(r * 0.9, 0.035 - float(ll["proud"]))], 12, true)
	# handrail under the windscreens, pulled down a little at one end; two upright ones at the corners
	p.paint("yellow", Pen.FRAME, 0.2, 0.3)
	var ry := 2.625
	var rz := zf - lean(ry)
	p.tube([Vector3(-1.04, ry, rz), Vector3(-1.02, ry, rz + 0.07), Vector3(0.35, ry - 0.005, rz + 0.07), Vector3(1.02, ry - 0.045, rz + 0.075), Vector3(1.04, ry - 0.045, rz)], 0.015, 4)
	p.tube([Vector3(0, ry, rz + 0.07), Vector3(0, ry, rz)], 0.012, 3)
	for s: float in [-1.0, 1.0]:
		p.tube([corner(s, 1, 1.56), corner(s, 1, 1.59, 0.06), corner(s, 1, 2.42, 0.06), corner(s, 1, 2.45)], 0.014, 4)
	# below: the buffer beam with cut corners, buffers, coupling, hoses
	p.paint("black", Pen.FRAME, 0.1)
	p.plate(Vector3(0, 0, zf), R, Vector3.UP, B, PackedVector2Array([Vector2(-1.44, 1.07), Vector2(-1.44, 1.0), Vector2(-1.18, 0.82), Vector2(1.18, 0.82), Vector2(1.44, 1.0), Vector2(1.44, 1.07)]), [], -0.12, 0.012)
	for bx: float in [-Gear.BUFFER_X, Gear.BUFFER_X]:
		Gear.buffer(p, bx, zf + 0.01, float(c["buffer"]["tip"]), 1.0, bx > 0.0)
	Gear.coupling(p, zf + 0.01, 1.0, 0.05 if opened else -0.06)
	# the rail guard: two sheets meeting in a blunt nose, each with a stiffened foot, hung from the beam
	for s: float in [-1.0, 1.0]:
		var p0 := Vector3(0, 0, zf - 0.02)
		var p1 := Vector3(s * 1.30, 0, zf - 0.34)
		var bent := 0.05 if s > 0.0 and opened else 0.0
		var way := (p1 - p0).normalized()
		var face := Vector3(-way.z * s, 0, way.x * s)
		p.paint("red", Pen.FRAME, 0.2)
		p.plate(p0, way, Vector3.UP, face, PackedVector2Array([Vector2(0, 0.17), Vector2(1.02, 0.17 + bent), Vector2(1.33, 0.30 + bent), Vector2(1.33, 0.60), Vector2(1.20, 0.68), Vector2(0, 0.68)]), [], -0.012, 0.0)
		p.paint("yellow", Pen.FRAME, 0.15)
		p.plate(p0, way, Vector3.UP, face, PackedVector2Array([Vector2(0, 0.17), Vector2(1.02, 0.17 + bent), Vector2(1.06, 0.24 + bent), Vector2(0, 0.24)]), [], 0.0, 0.03, "frb")
		p.paint("steel", Pen.GEAR, 0.1)
		for w: float in [0.28, 1.02]:
			var q := p0 + way * w - face * 0.03
			p.tube([q + Vector3(0, 0.30, 0), q + Vector3(0, 0.66, 0), Vector3(q.x, 1.06, zf - 0.20 if w < 0.5 else q.z - 0.06)], 0.03, 4)

# ---- the inner end. The sections are uncoupled, as they must be before one is lifted: A kept its bellows, B's were taken off and show the
# bare gangway door in its steel frame. Between them only air: loose cables and brake hoses hang from both walls.
static func _back(p: Pen, d: Dictionary, bellows: bool) -> void:
	var c: Dictionary = d["sec"]
	var z := float(c["bodyBack"])
	var wall := PackedVector2Array([Vector2(-X, 1.05), Vector2(X, 1.05)])
	for q: Vector2 in Depot6VL10Roof.ARC:
		wall.append(q)
	for i in range(Depot6VL10Roof.ARC.size() - 2, -1, -1):
		wall.append(Vector2(-Depot6VL10Roof.ARC[i].x, Depot6VL10Roof.ARC[i].y))
	var door := Kit.rect(-0.45, 1.55, 0.45, 3.55)
	p.paint("green", Pen.BODY, 0.1)
	p.plate(Vector3(0, 0, z), Vector3.RIGHT, Vector3.UP, Vector3.FORWARD, wall, [door], 0.0, 0.0, "f")
	p.paint("black", Pen.HOLE)  # the dark way through, 40 cm deep
	p.plate(Vector3(0, 0, z), Vector3.RIGHT, Vector3.UP, Vector3.FORWARD, wall, [door], -0.4, 0.0, "h")
	p.quad(Vector3(-0.45, 1.55, z + 0.4), Vector3(0.45, 1.55, z + 0.4), Vector3(0.45, 3.55, z + 0.4), Vector3(-0.45, 3.55, z + 0.4), Vector3.FORWARD)
	var w := float(c["bellowsHalf"])
	var y0 := float(c["bellowsH"][0])
	var y1 := float(c["bellowsH"][1])
	if bellows:
		_bellows(p, z, w, y0, y1, float(c["bellowsBack"]) + z)
	else:
		p.paint("steel", Pen.FRAME, 0.3)  # the flange the bellows were bolted to, and the door's own frame
		p.plate(Vector3(0, 0, z), Vector3.RIGHT, Vector3.UP, Vector3.FORWARD, Kit.round_rect(-w, y0, w, y1, 0.24, 2), [Kit.round_rect(-w + 0.09, y0 + 0.09, w - 0.09, y1 - 0.09, 0.18, 2)], 0.0, 0.05)
		p.plate(Vector3(0, 0, z), Vector3.RIGHT, Vector3.UP, Vector3.FORWARD, Kit.rect(-0.54, 1.46, 0.54, 3.64), [door], 0.0, 0.035)
		p.box(Vector3(-0.42, 1.47, z - 0.26), Vector3(0.42, 1.51, z))  # the footplate, folded out
		p.paint("black", Pen.FRAME, 0.2)  # a torn strip of rubber left on two bolts
		var top := y1 - 0.05
		for k in 3:
			var x := -w + 0.10 + 0.13 * k
			var foot := top - 1.25 + 0.42 * k
			p.quad(Vector3(x, top, z - 0.06), Vector3(x + 0.13, top, z - 0.06), Vector3(x + 0.15, foot + 0.34, z - 0.13), Vector3(x + 0.02, foot, z - 0.11), Vector3.FORWARD)
	# what hung between the sections: plugged off and left. [x, y it comes out at, how low it hangs, m it is pulled aside]
	p.paint("black", Pen.FRAME, 0.25)
	var ends: Array = [[-1.12, 1.16, 0.62, 0.10], [-0.80, 1.16, 0.80, -0.06], [0.84, 1.16, 0.56, 0.05]] if bellows else [[-1.05, 1.18, 0.40, -0.08], [-0.76, 1.18, 0.66, 0.09], [0.72, 1.18, 0.34, 0.04], [1.02, 1.18, 0.58, -0.10]]
	for e: Array in ends:
		var x := float(e[0])
		var low := float(e[2])
		p.tube([Vector3(x, e[1], z + 0.02), Vector3(x, float(e[1]) - 0.03, z - 0.11), Vector3(x + float(e[3]) * 0.6, (float(e[1]) + low) * 0.5, z - 0.17), Vector3(x + float(e[3]), low, z - 0.13)], 0.028, 5, true)
		p.box(Vector3(x + float(e[3]) - 0.045, low - 0.10, z - 0.175), Vector3(x + float(e[3]) + 0.045, low + 0.01, z - 0.085))  # its plug
	p.paint("steel", Pen.FRAME, 0.35)  # the eye of the drawbar, its pin pulled out
	p.box(Vector3(-0.15, 0.97, z - 0.16), Vector3(0.15, 1.13, z + 0.1))
	p.lathe(Vector3(0, 0.98, z - 0.17), Vector3.UP, Vector3.FORWARD, [Vector2(0.06, 0.0), Vector2(0.115, 0.0), Vector2(0.115, 0.14), Vector2(0.06, 0.14), Vector2(0.06, 0.0)], 8)

# Rubber folds with a steel end frame; the free end hangs a little, nothing holds it any more.
static func _bellows(p: Pen, z: float, w: float, y0: float, y1: float, deep: float) -> void:
	var folds := 4
	var last: Array = []
	for i in folds * 2 + 1:
		var in_by := 0.09 if i % 2 == 0 else 0.0
		var sag := 0.07 * pow(float(i) / (folds * 2.0), 2.0)
		var ring: Array = []
		for q: Vector2 in Kit.round_rect(-w + in_by, y0 + in_by, w - in_by, y1 - in_by, 0.24, 2):
			ring.append(Vector3(q.x, q.y - sag, z - deep * i / (folds * 2.0)))
		if not last.is_empty():
			p.paint("black", Pen.FRAME, 0.0 if i % 2 == 0 else 0.3)
			Kit.skin(p, last, ring, Vector3(0, (y0 + y1) * 0.5, z - deep * 0.5), true)
		last = ring
	var rim := Kit.round_rect(-w + 0.06, y0 + 0.06, w - 0.06, y1 - 0.06, 0.24, 2)
	var hole := Kit.rect(-0.45, 1.62, 0.45, 3.55)
	p.paint("steel", Pen.FRAME, 0.25)
	p.plate(Vector3(0, -0.07, z - deep), Vector3.RIGHT, Vector3.UP, Vector3.FORWARD, rim, [hole], 0.0, 0.0, "f")
	p.paint("black", Pen.HOLE)
	p.plate(Vector3(0, -0.07, z - deep), Vector3.RIGHT, Vector3.UP, Vector3.FORWARD, rim, [hole], -deep, 0.0, "h")
