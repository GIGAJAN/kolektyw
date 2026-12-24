# A dead tank wagon of the graveyard on the old short two-axle frame (depot6_wreck_parts.gd): a barrel with dished ends lying in saddles, held by
# steel straps, some of them snapped and hanging; a dome, what is left of the ladder and of the planks round it. One has a piece cut out of its
# side with a torch: black inside, the edge ragged. What is gone where: data/depot6/wrecks.json. The way of depot6_tank_wagon.gd, but its own
# sizes. Frame: +z along, x across, y from the rail head (m).
class_name Depot6WreckTank
extends RefCounted

const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Parts := preload("res://scripts/depot6/depot6_wreck_parts.gd")
const Kit := preload("res://scripts/depot6/depot6_loco_kit.gd")

const END := 4.45
const AXLE := 2.5
const R := 1.19            # the shader has R and AXIS too (rolling_photo.json old_tank)
const AXIS := 2.44
const HEAD_Z := 3.75
const N := 16
const FACET := TAU / N
const STRAPS := [-3.0, -1.0, 1.0, 3.0]
const SEAMS := [-3.75, -1.9, 0.0, 1.9, 3.75]

static func _skin(z: float, a: float, lift := 0.0) -> Vector3:   # a = angle from the belly towards +x
	return Vector3(sin(a) * (R + lift), AXIS - cos(a) * (R + lift), z)

static func draw(p: Pen, o: Dictionary, rng: RandomNumberGenerator) -> void:
	Parts.chassis(p, o, END, AXLE)
	var from := p.v.size()
	_barrel(p, o, rng)
	_dome(p, o, rng)
	if o.has("dent"):   # where a crane or a buffer has hit it: x, y, z of the middle, how wide, how deep
		var d: Array = o["dent"]
		var mid := Vector3(d[0], d[1], d[2])
		Parts.warp(p, from, func(q: Vector3) -> Vector3:
			var k := clampf(1.0 - q.distance_to(mid) / float(d[3]), 0.0, 1.0)
			return q + Vector3(-q.x, (AXIS - q.y) * 0.4, 0.0).normalized() * float(d[4]) * minf(k * 1.6, 1.0))
	for k in STRAPS.size():
		_saddle(p, float(STRAPS[k]), String((o["straps"] as Array)[k]), rng)
	_ladder(p, o)

static func _barrel(p: Pen, o: Dictionary, rng: RandomNumberGenerator) -> void:
	var family := String(o["paint"])
	var hole: Array = o.get("cut", [])   # [first facet, last facet, z from, z to]: facets count from the belly towards +x
	var left: Array[float] = []
	var right: Array[float] = []
	if not hole.is_empty():
		for k in range(int(hole[0]), int(hole[1]) + 2):
			left.append(float(hole[2]) + rng.randf_range(-0.2, 0.12))
			right.append(float(hole[3]) + rng.randf_range(-0.12, 0.2))
	for i in SEAMS.size() - 1:
		var z0 := float(SEAMS[i])
		var z1 := float(SEAMS[i + 1])
		var lift := 0.0 if i % 2 == 0 else -0.012   # every other ring of sheet slips under its neighbours
		for f in N:
			var a := (f + 0.5) * FACET
			var b := a + FACET
			var out := Vector3(sin(a + FACET * 0.5), -cos(a + FACET * 0.5), 0)
			var q0 := z0
			var strips: Array = [[z0, z0, z1, z1]]   # z at (a, b) where it starts and ends
			if not hole.is_empty() and f >= int(hole[0]) and f <= int(hole[1]):
				var j := f - int(hole[0])
				strips = []
				if left[j] > z0 and left[j + 1] > z0:
					strips.append([z0, z0, minf(left[j], z1), minf(left[j + 1], z1)])
				if right[j] < z1 and right[j + 1] < z1:
					strips.append([maxf(right[j], q0), maxf(right[j + 1], q0), z1, z1])
			for t: Array in strips:
				p.paint(family, Pen.BODY, 0.0)
				p.quad(_skin(t[0], a, lift), _skin(t[1], b, lift), _skin(t[3], b, lift), _skin(t[2], a, lift), out)
				p.paint("black", Pen.HOLE)
				p.quad(_skin(t[0], a, -0.03), _skin(t[1], b, -0.03), _skin(t[3], b, -0.03), _skin(t[2], a, -0.03), -out)
		if i > 0:
			p.paint(family, Pen.BODY, 0.35)
			p.lathe(Vector3(0, AXIS, z0), Vector3.BACK, Vector3.DOWN, [Vector2(R - 0.012, -0.03), Vector2(R + 0.006, -0.03), Vector2(R + 0.006, 0.03), Vector2(R - 0.012, 0.03)], N, true)
	if not hole.is_empty():   # the cut edge, burnt bright once, rusty now
		p.paint("steel", Pen.SCRAP, 0.0)
		for j in left.size() - 1:
			var a := (int(hole[0]) + j + 0.5) * FACET
			for e: Array in [[left, 1.0], [right, -1.0]]:
				var zs: Array[float] = e[0]
				p.quad(_skin(zs[j], a), _skin(zs[j + 1], a + FACET), _skin(zs[j + 1], a + FACET, -0.03), _skin(zs[j], a, -0.03), Vector3(0, 0, e[1]))
		for e: Array in [[int(hole[0]), 0, 1.0], [int(hole[1]) + 1, left.size() - 1, -1.0]]:
			var a := (float(e[0]) + 0.5) * FACET
			var j: int = e[1]
			p.quad(_skin(left[j], a), _skin(right[j], a), _skin(right[j], a, -0.03), _skin(left[j], a, -0.03), Vector3(cos(a), sin(a), 0) * float(e[2]))
	for sz: float in [-1.0, 1.0]:
		p.paint(family, Pen.BODY, 0.1)
		p.lathe(Vector3(0, AXIS, 0), Vector3(0, 0, sz), Vector3.DOWN, [Vector2(R, HEAD_Z), Vector2(R * 0.93, HEAD_Z + 0.10), Vector2(R * 0.62, HEAD_Z + 0.21), Vector2(0.0, HEAD_Z + 0.26)], N, true)

static func _dome(p: Pen, o: Dictionary, rng: RandomNumberGenerator) -> void:
	var family := String(o["paint"])
	var top := AXIS + R + 0.42
	p.paint(family, Pen.FRAME, 0.35)
	p.lathe(Vector3.ZERO, Vector3.UP, Vector3.BACK, [Vector2(0.62, AXIS + R - 0.22), Vector2(0.62, AXIS + R - 0.04), Vector2(0.52, AXIS + R - 0.02), Vector2(0.52, top - 0.06), Vector2(0.44, top), Vector2(0.27, top + 0.02)], 10, true)
	p.paint("black", Pen.HOLE)
	p.lathe(Vector3.ZERO, Vector3.UP, Vector3.BACK, [Vector2(0.27, top + 0.02), Vector2(0.0, top - 0.02)], 10, true)
	if String(o["lid"]) == "open":   # thrown back on its hinge
		p.paint("black", Pen.FRAME, 0.2)
		var home := p.xf
		p.xf = home * Transform3D(Basis(Vector3.BACK, 2.95), Vector3(-0.30, top + 0.03, 0))
		p.lathe(Vector3(0.30, 0, 0), Vector3.UP, Vector3.BACK, [Vector2(0.0, 0.0), Vector2(0.31, 0.0), Vector2(0.31, 0.03), Vector2(0.0, 0.06)], 10, true)
		p.xf = home
	# the walk along the crown: iron brackets, and the planks nobody has stolen yet
	for z: float in [-1.7, -0.75, 0.75, 1.7]:
		p.paint("steel", Pen.GEAR, 0.1)
		p.box(Vector3(-0.55, AXIS + R - 0.06, z - 0.025), Vector3(0.55, AXIS + R + 0.05, z + 0.025), "y")
	for q: Array in o["walk"]:   # x, z from, z to, m its far end has slipped
		p.paint("boards", Pen.PLANK, rng.randf_range(0.0, 0.3))
		Parts.plank(p, Vector3(q[0], AXIS + R + 0.07, q[1]), Vector3(float(q[0]) + float(q[3]), AXIS + R + 0.07 - absf(float(q[3])) * 0.25, q[2]), 0.2, 0.04)

# A saddle on the frame and the strap over the barrel: tight, gone, or snapped ("left" / "right": the side it hangs down on).
static func _saddle(p: Pen, z: float, strap: String, rng: RandomNumberGenerator) -> void:
	p.paint("black", Pen.FRAME, 0.2)
	var shape := PackedVector2Array([Vector2(-1.08, 1.14), Vector2(1.08, 1.14)])
	for k in range(3, -4, -1):
		var a := k * 0.27
		shape.append(Vector2(sin(a) * (R - 0.01), AXIS - cos(a) * (R - 0.01)))
	p.plate(Vector3(0, 0, z), Vector3.RIGHT, Vector3.UP, Vector3.BACK, shape, [], -0.09, 0.09)
	if strap == "gone":
		return
	var path: Array[Vector3] = []
	var steps := 14
	for k in steps + 1:
		var a := lerpf(0.75, TAU - 0.75, float(k) / steps)
		path.append(_skin(z, a, 0.014))
	if strap != "tight":   # it has snapped low on one side, sprung off the barrel and hangs from the crown
		var way := 1.0 if strap == "right" else -1.0
		if way > 0.0:
			path.reverse()
		path = path.slice(0, 10)
		var from := path[-1]
		var drift := rng.randf_range(0.18, 0.30) * (1.0 if rng.randf() < 0.5 else -1.0)
		path.append_array([from + Vector3(way * 0.42, -0.14, drift * 0.3), from + Vector3(way * 0.62, -0.50, drift * 0.7), from + Vector3(way * 0.60, -1.10, drift * 1.3), from + Vector3(way * 0.49, -1.52, drift * 2.0)])
	p.paint("steel", Pen.SCRAP, 0.1)
	var wide := Vector3(0, 0, 0.045)
	for k in path.size() - 1:
		var a := path[k]
		var b := path[k + 1]
		var mid := (a + b) * 0.5 - Vector3(0, AXIS, z)
		var out := Vector3(mid.x, mid.y, 0).normalized()
		p.quad(a - wide, a + wide, b + wide, b - wide, out)
		if strap != "tight" and k > 7:
			p.quad(a - wide - out * 0.008, a + wide - out * 0.008, b + wide - out * 0.008, b - wide - out * 0.008, -out)
		for s: float in [-1.0, 1.0]:
			p.quad(a + wide * s, b + wide * s, b + wide * s - out * 0.02, a + wide * s - out * 0.02, Vector3(0, 0, s))
	for s: float in [-1.0, 1.0]:   # the tension bolts
		p.tube([Vector3(s * 0.84, 1.62, z), Vector3(s * 1.0, 1.12, z)], 0.02, 3)

static func _ladder(p: Pen, o: Dictionary) -> void:
	for s: float in o["ladders"]:
		p.paint("steel", Pen.GEAR, 0.0, 0.4)
		for z: float in [-0.19, 0.19]:
			p.tube([Vector3(s * 1.32, 1.16, z), Vector3(s * 1.33, 2.55, z), Vector3(s * 0.95, 3.42, z), Vector3(s * 0.55, AXIS + R + 0.04, z)], 0.02, 3)
		for k in 7:
			if k == int(o.get("lostRung", -1)):
				continue
			var y := 1.38 + k * 0.29
			var x := 1.33 if y < 2.55 else 1.33 - (y - 2.55) * 0.437
			p.tube([Vector3(s * x, y, -0.19), Vector3(s * x, y - (0.05 if k == 3 else 0.0), 0.19)], 0.016, 3)
