# What the VL10 of depot 6 (depot6_vl10.gd) stands on and what lies round it: its two-axle bogies (outside frame, leaf spring slung under
# every axle box with a coil spring at each end, axle-hung motors with their gear cases), the four screw jacks, the traction motor on its
# cradle, the trestles with the two side sheets taken off. Drawn into one mesh; frame of a bogie: +z along the track, x across, y from
# the rail head (m). No colliders here: depot6_vl10.gd has them, so the pit under the locomotive stays open.
class_name Depot6VL10Gear
extends RefCounted

const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Gear := preload("res://scripts/depot6/depot6_running_gear.gd")
const Kit := preload("res://scripts/depot6/depot6_loco_kit.gd")
const Atlas := preload("res://scripts/depot6/depot6_loco_atlas.gd")

const FRAME_X := Vector2(0.95, 1.07)   # |x| of the side frame
const SPRING := 0.60                   # the coil springs stand so far before and behind an axle
# Half of the side frame seen from the side (m from the pivot, height): deep in the middle, jaws round the axle box at 1.5.
const FRAME_LOW := [Vector2(0.0, 0.60), Vector2(0.50, 0.60), Vector2(0.72, 0.80), Vector2(1.17, 0.80), Vector2(1.22, 0.64), Vector2(1.29, 0.64), Vector2(1.29, 0.88),
	Vector2(1.71, 0.88), Vector2(1.71, 0.64), Vector2(1.78, 0.64), Vector2(1.83, 0.80), Vector2(2.13, 0.80), Vector2(2.13, 0.92), Vector2(2.03, 1.0)]

# ---- a bogie
static func bogie(p: Pen, b: Dictionary, seed_at: int) -> void:
	var r := float(b["wheelR"]) * 0.5
	var ax := float(b["axleHalf"])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_at
	for e: float in [-1.0, 1.0]:
		var z := e * ax
		p.paint("steel", Pen.GEAR, 0.35)
		p.tube([Vector3(-0.78, r, z), Vector3(0.78, r, z)], 0.10, 6)
		for s: float in [-1.0, 1.0]:
			Kit.wheel(p, s, r, z, r, int(b["wheelSides"]), 0)
			_brake(p, s, e, r, ax)
		_motor(p, e, r, ax)
		# the end beam with the brake rigging behind it
		p.paint("steel", Pen.GEAR, 0.15)
		p.plate(Vector3(0, 0, e * 2.03), Vector3.RIGHT, Vector3.UP, Vector3(0, 0, e), PackedVector2Array([Vector2(-0.96, 0.80), Vector2(-0.62, 0.74), Vector2(0.62, 0.74), Vector2(0.96, 0.80), Vector2(0.96, 0.98), Vector2(-0.96, 0.98)]),
			[Kit.round_rect(-0.44, 0.80, -0.18, 0.92, 0.05, 1), Kit.round_rect(0.18, 0.80, 0.44, 0.92, 0.05, 1)], -0.06, 0.06)
		p.tube([Vector3(-0.83, 0.40, e * (ax + r + 0.10)), Vector3(0.83, 0.40, e * (ax + r + 0.10))], 0.028, 4)
	for s: float in [-1.0, 1.0]:
		_side(p, s, r, ax, rng)
	# the middle beam across, a box with sloping ends, and the bowl the body turns in
	p.paint("steel", Pen.GEAR, 0.2)
	p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(-0.96, 0.66), Vector2(-0.55, 0.48), Vector2(0.55, 0.48), Vector2(0.96, 0.66), Vector2(0.96, 0.98), Vector2(-0.96, 0.98)]), [], -0.27, 0.27)
	p.paint("steel", Pen.GEAR, 0.0, 0.4)
	p.lathe(Vector3(0, 0.97, 0), Vector3.UP, Vector3.BACK, [Vector2(0.25, 0.0), Vector2(0.22, 0.065), Vector2(0.15, 0.065), Vector2(0.13, 0.03), Vector2(0.0, 0.03)], 8)
	for s: float in [-1.0, 1.0]:   # rubbing pads the body leans on
		p.box(Vector3(s * 0.66 - 0.11, 0.97, -0.15), Vector3(s * 0.66 + 0.11, 1.035, 0.15), "y")

static func _side(p: Pen, s: float, r: float, ax: float, rng: RandomNumberGenerator) -> void:
	var out := Vector3(s, 0, 0)
	var outline := PackedVector2Array(FRAME_LOW)
	for i in range(FRAME_LOW.size() - 1, 0, -1):
		outline.append(Vector2(-FRAME_LOW[i].x, FRAME_LOW[i].y))
	p.paint("steel", Pen.GEAR)
	p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, out, outline, [Kit.round_rect(-0.92, 0.84, -0.58, 0.94, 0.045, 1), Kit.round_rect(0.58, 0.84, 0.92, 0.94, 0.045, 1)], FRAME_X.x, FRAME_X.y)
	p.box(Vector3(minf(s * 0.92, s * 1.11), 0.995, -2.02), Vector3(maxf(s * 0.92, s * 1.11), 1.02, 2.02))   # its top flange
	p.box(Vector3(minf(s * 1.07, s * 1.11), 0.60, -0.50), Vector3(maxf(s * 1.07, s * 1.11), 0.63, 0.50), "x" if s > 0.0 else "X")
	for e: float in [-1.0, 1.0]:
		var z := e * ax
		p.paint("steel", Pen.GEAR, 0.05)
		# the axle box: a casting with cut corners, ears for the links, a round cover
		p.plate(Vector3(0, r, z), Vector3.BACK, Vector3.UP, out, PackedVector2Array([Vector2(-0.19, -0.14), Vector2(-0.12, -0.21), Vector2(0.12, -0.21), Vector2(0.19, -0.14), Vector2(0.19, 0.15), Vector2(0.12, 0.215), Vector2(-0.12, 0.215), Vector2(-0.19, 0.15)]), [], 0.90, 1.12, "fr")
		p.paint("black", Pen.ROUND)
		p.lathe(Vector3(0, r, z), out, Vector3.UP, [Vector2(0.155, 1.12), Vector2(0.14, 1.175), Vector2(0.0, 1.185)], 9, true)
		p.paint("steel", Pen.GEAR, 0.0, 0.2)
		p.tube([Vector3(s * 1.09, r + 0.13, z - e * 0.18), Vector3(s * 1.09, r + 0.20, z - e * 0.48)], 0.032, 4, true)   # the link that holds it to the frame
		# the leaf spring slung under it, its ends carrying the frame through two coil springs
		p.paint("steel", Pen.GEAR, 0.05)
		var sag := rng.randf_range(-0.008, 0.012)
		Kit.leaf_spring(p, Vector3(s * 1.02, 0.225 - sag, z), Vector3.BACK, Vector3.UP, out, SPRING + 0.07, 4, 0.032, 0.11, 0.055)
		p.box(Vector3(minf(s * 0.945, s * 1.095), 0.205 - sag, z - 0.065), Vector3(maxf(s * 0.945, s * 1.095), r - 0.20, z + 0.065))   # its buckle
		for k: float in [-SPRING, SPRING]:
			p.paint("steel", Pen.GEAR)
			Gear._spring(p, Vector3(s * 1.01, 0.41, z + k), out, 0.085, 0.36, 3)
			p.box(Vector3(minf(s * 0.92, s * 1.10), 0.765, z + k - 0.10), Vector3(maxf(s * 0.92, s * 1.10), 0.80, z + k + 0.10))
	# the brake cylinder low on the frame, its rod to the rigging; the pipe that feeds it
	p.paint("black", Pen.GEAR, 0.05)
	p.lathe(Vector3(s * 1.13, 0.77, -0.24), Vector3.BACK, Vector3.UP, [Vector2(0.0, -0.01), Vector2(0.125, 0.03), Vector2(0.125, 0.30), Vector2(0.145, 0.30), Vector2(0.145, 0.335), Vector2(0.0, 0.37)], 8)
	p.paint("steel", Pen.GEAR, 0.0, 0.6)
	p.tube([Vector3(s * 1.13, 0.77, 0.12), Vector3(s * 1.12, 0.75, 0.45)], 0.022, 4)
	p.paint("steel", Pen.GEAR, 0.1)
	p.plate(Vector3(0, 0, 0.45), Vector3.BACK, Vector3.UP, out, PackedVector2Array([Vector2(-0.03, 0.80), Vector2(-0.045, 0.40), Vector2(0.0, 0.36), Vector2(0.045, 0.40), Vector2(0.03, 0.80)]), [], 1.10, 1.135)
	p.tube([Vector3(s * 1.12, 0.89, -0.20), Vector3(s * 1.12, 0.96, -0.32), Vector3(s * 1.12, 0.96, -0.98), Vector3(s * 1.05, 1.03, -1.06)], 0.014, 3)

# Shoes on both sides of a wheel, on hangers, and the sand pipe before the outer wheel.
static func _brake(p: Pen, s: float, e: float, r: float, ax: float) -> void:
	for k: float in [-1.0, 1.0]:   # k = +1: the shoe on the outer side of the bogie
		var shoe := PackedVector2Array()
		for ring: Array in [[r + 0.012, 1.0], [r + 0.075, -1.0]]:
			for i: float in [-1.0, 1.0]:
				var a: float = 0.10 + 0.36 * i * float(ring[1])
				shoe.append(Vector2(cos(a) * float(ring[0]), r - sin(a) * float(ring[0])))
		p.paint("red", Pen.GEAR, 0.1)
		p.plate(Vector3(s * 0.825, 0, e * ax), Vector3(0, 0, e * k), Vector3.UP, Vector3.RIGHT, shoe, [], -0.045, 0.045)
		p.paint("steel", Pen.GEAR, 0.1)
		p.tube([Vector3(s * 0.825, 0.97, e * (ax + k * (r - 0.02))), Vector3(s * 0.825, 0.56, e * (ax + k * (r + 0.09)))], 0.022, 3)
	p.paint("steel", Pen.GEAR, 0.0, 0.2)
	p.tube([Vector3(s * 0.93, 0.90, e * 2.14), Vector3(s * 0.90, 0.50, e * 2.26), Vector3(s * 0.83, 0.12, e * 2.10)], 0.02, 3)

# The motor hangs on the axle and on the middle beam; its gears run in a case beside each wheel.
static func _motor(p: Pen, e: float, r: float, ax: float) -> void:
	var z := e * (ax - 0.62)
	p.paint("steel", Pen.GEAR, 0.1)
	p.lathe(Vector3(-0.50, 0.64, z), Vector3.RIGHT, Vector3.UP, [Vector2(0.27, 0.0), Vector2(0.33, 0.05), Vector2(0.43, 0.06), Vector2(0.43, 0.94), Vector2(0.33, 0.95), Vector2(0.27, 1.0)], 8, true)   # its ends are inside the gear cases
	p.box(Vector3(-0.42, 0.52, minf(z + e * 0.3, e * ax + e * 0.15)), Vector3(0.42, 0.74, maxf(z + e * 0.3, e * ax + e * 0.15)))   # the caps that hold the axle
	p.box(Vector3(-0.24, 0.60, minf(e * 0.26, z)), Vector3(0.24, 0.70, maxf(e * 0.26, z)))   # the nose on the middle beam
	p.paint("black", Pen.GEAR, 0.0)
	for s: float in [-1.0, 1.0]:
		p.plate(Vector3(0, 0, 0), Vector3(0, 0, e), Vector3.UP, Vector3(s, 0, 0), Kit.pear(Vector2(ax, r), 0.42, Vector2(ax - 0.62, 0.64), 0.22, 10), [], 0.56, 0.715)

# ---- a screw jack at (x, z), s = the side it stands on; `floor_h` and `top` above the rail head. Its arm reaches under the body's edge.
static func jack(p: Pen, x: float, z: float, floor_h: float, top: float, r: Dictionary, turn: float) -> void:
	var s := signf(x)
	var home := p.xf
	p.xf = home * Transform3D(Basis(Vector3(s, 0, 0), Vector3.UP, Vector3(0, 0, s)), Vector3(x, floor_h, z))   # own frame: -x towards the locomotive
	var bh := float(r["jackBase"][0]) * 0.5
	var bt := float(r["jackBase"][1])
	var h := top - floor_h            # the arm's top
	var tall := h + float(r["jackTall"])
	var arm := float(r["armT"])
	# base: a plate on two skids, ribs up to the column
	p.paint("steel", Pen.FRAME, 0.25)
	p.box(Vector3(-bh, bt - 0.03, -bh), Vector3(bh, bt, bh))
	for k: float in [-0.36, 0.36]:
		p.box(Vector3(-bh, 0.0, k - 0.06), Vector3(bh, bt - 0.03, k + 0.06), "yY")
	p.paint("red", Pen.FRAME, 0.1)
	for k: float in [-1.0, 1.0]:
		p.plate(Vector3(0.02, bt, k * 0.24), Vector3(0, 0, k), Vector3.UP, Vector3.RIGHT, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.24, 0.0), Vector2(0.24, 0.05), Vector2(0.05, 0.42), Vector2(0.0, 0.42)]), [], -0.015, 0.015)
	p.plate(Vector3(0.22, bt, 0), Vector3.RIGHT, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.26, 0.0), Vector2(0.26, 0.05), Vector2(0.05, 0.50), Vector2(0.0, 0.50)]), [], -0.015, 0.015)
	# column: a deep channel open towards the locomotive, a cap plate, the screw standing in it
	for k: float in [-1.0, 1.0]:
		p.box(Vector3(-0.16, bt, minf(k * 0.19, k * 0.24)), Vector3(0.22, tall, maxf(k * 0.19, k * 0.24)), "yY")
		p.box(Vector3(-0.16, bt, minf(k * 0.12, k * 0.19)), Vector3(-0.12, tall, maxf(k * 0.12, k * 0.19)), "yY" + ("Z" if k > 0.0 else "z"))
	var mid := bt + 0.62   # its back is cut open twice to save weight: the screw shows through
	p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector3.RIGHT, Kit.rect(-0.19, bt, 0.19, tall), [Kit.rect(-0.11, mid, 0.11, mid + 0.46), Kit.rect(-0.11, mid + 0.58, 0.11, tall - 0.16)], 0.17, 0.195, "fbh")
	p.paint("steel", Pen.FRAME, 0.1)
	p.box(Vector3(-0.20, tall, -0.27), Vector3(0.25, tall + 0.035, 0.27))
	p.paint("steel", Pen.GEAR, 0.1, 0.55)
	var thread: Array = []
	var n := 9
	for i in n + 1:
		var y := lerpf(bt + 0.02, tall, float(i) / n)
		thread.append(Vector2(0.042 if i % 2 == 0 else 0.056, y))
	p.lathe(Vector3(0.0, 0, 0), Vector3.UP, Vector3.BACK, thread, 5)
	# the gear box with its crank
	p.paint("red", Pen.FRAME, 0.0)
	p.lathe(Vector3(0.0, tall + 0.035, 0), Vector3.UP, Vector3.BACK, [Vector2(0.17, 0.0), Vector2(0.17, 0.12), Vector2(0.10, 0.17), Vector2(0.0, 0.17)], 8, true)
	p.paint("steel", Pen.GEAR, 0.0, 0.5)
	var c := Vector3(0.0, tall + 0.10, 0.16)
	var way := Vector3(cos(turn), sin(turn), 0.0)
	p.tube([c, c + Vector3(0, 0, 0.13)], 0.022, 4)
	p.tube([c + Vector3(0, 0, 0.12), c + Vector3(0, 0, 0.12) + way * 0.27], 0.016, 4, true)
	p.tube([c + Vector3(0, 0, 0.12) + way * 0.25, c + Vector3(0, 0, 0.26) + way * 0.25], 0.02, 5, true)
	# the carriage in the channel and its arm; a block of oak between steel and steel
	p.paint("steel", Pen.FRAME, 0.05)
	p.box(Vector3(-0.11, h - 0.46, -0.105), Vector3(0.15, h + 0.06, 0.105))
	var reach := absf(x) - float(r["armV"][0])
	p.plate(Vector3(0, h, 0), Vector3.LEFT, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(0.09, -0.44), Vector2(reach, -arm * 0.75), Vector2(reach, -0.045), Vector2(0.09, -0.045)]), [], -0.105, 0.105)
	p.box(Vector3(-reach, h - 0.075, -float(r["armU"])), Vector3(-0.36, h - 0.045, float(r["armU"])))
	p.paint("boards", Pen.PLANK)
	p.box(Vector3(-reach + 0.02, h - 0.045, -float(r["armU"]) + 0.03), Vector3(-0.40, h, float(r["armU"]) - 0.05))
	p.xf = home

# ---- the traction motor on its cradle: eight-sided housing, the paws that held the axle, two hatches open on the commutator
static func motor_stand(p: Pen, a: Pen, m: Dictionary) -> void:
	var r := float(m["r"])
	var half := float(m["len"]) * 0.5
	var y := float(m["cradleH"]) + r - 0.05
	var cv := float(m["cradleV"])
	p.paint("steel", Pen.FRAME, 0.2)
	for k: float in [-0.28, 0.28]:   # two long skids
		p.box(Vector3(k - 0.05, 0.0, -0.62), Vector3(k + 0.05, 0.08, 0.62), "y")
	p.paint("boards", Pen.PLANK)
	for e: float in [-1.0, 1.0]:   # cradle blocks cut to the shape of the motor
		var bed := PackedVector2Array([Vector2(-cv, 0.08), Vector2(cv, 0.08), Vector2(cv, 0.40), Vector2(0.37, 0.52), Vector2(0.17, y - r + 0.01), Vector2(-0.17, y - r + 0.01), Vector2(-0.37, 0.52), Vector2(-cv, 0.40)])
		p.plate(Vector3(0, 0, e * float(m["cradleX"])), Vector3.RIGHT, Vector3.UP, Vector3.BACK, bed, [], -float(m["cradleT"]) * 0.5, float(m["cradleT"]) * 0.5)
	var at := Vector3(0, y, 0)
	var R := r / cos(PI / 8.0)
	# the housing as flat faces, so the hatches can be cut into two of them (at the commutator end)
	var open := {1: true, 7: true}
	for i in 8:
		var a0 := TAU * i / 8.0
		var d := Vector3(sin(a0), cos(a0), 0)
		var side := Vector3(cos(a0), -sin(a0), 0)
		var w := R * sin(PI / 8.0)
		var hatch := Kit.round_rect(-0.105, 0.14, 0.105, 0.42, 0.03, 1)
		p.paint("green" if i in [0, 1, 2, 6, 7] else "steel", Pen.FRAME, 0.15)
		p.plate(at, side, Vector3.BACK, d, Kit.rect(-w, -half, w, half), [hatch] if open.has(i) else [], r, r, "f")
		if open.has(i):
			Kit.frame(p, at + d * r, side, Vector3.BACK, d, hatch, 0.02, 0.05, 0.015)
	# what shows in them: the commutator, bars of copper; and black behind
	p.paint("black", Pen.HOLE)
	p.lathe(at, Vector3.BACK, Vector3.UP, [Vector2(R - 0.07, half - 0.44), Vector2(R - 0.07, half - 0.12)], 8, true)
	var from := a.v.size()
	a.lathe(at + Vector3(0, 0, 0.0), Vector3.BACK, Vector3.UP, [Vector2(R - 0.06, 0.17), Vector2(R - 0.06, 0.40)], 12)
	Atlas.stamp(a, from, "bar", Vector3.RIGHT, Vector3.BACK)
	# end shields, the shaft with its pinion
	p.paint("steel", Pen.FRAME, 0.1)
	p.lathe(at, Vector3.BACK, Vector3.UP, [Vector2(0.0, -half - 0.10), Vector2(0.15, -half - 0.10), Vector2(0.17, -half - 0.05), Vector2(0.30, -half - 0.035), Vector2(R, -half)], 8, true)
	p.lathe(at, Vector3.BACK, Vector3.UP, [Vector2(R, half), Vector2(0.30, half + 0.035), Vector2(0.17, half + 0.05), Vector2(0.15, half + 0.09), Vector2(0.0, half + 0.09)], 8, true)
	p.paint("steel", Pen.GEAR, 0.0, 0.9)
	p.lathe(at, Vector3.FORWARD, Vector3.UP, [Vector2(0.05, half + 0.09), Vector2(0.05, half + 0.13), Vector2(0.0, half + 0.13)], 7)
	# the paws for the axle on one side, the nose on the other, two lifting lugs, the cable box with stubs
	p.paint("steel", Pen.GEAR, 0.1)
	for e: float in [-1.0, 1.0]:
		var paw := PackedVector2Array([Vector2(r - 0.03, -0.17), Vector2(r + 0.10, -0.17), Vector2(r + 0.17, -0.12), Vector2(r + 0.09, -0.05), Vector2(r + 0.09, 0.05), Vector2(r + 0.17, 0.12), Vector2(r + 0.10, 0.17), Vector2(r - 0.03, 0.17)])
		p.plate(at, Vector3.RIGHT, Vector3.UP, Vector3.BACK, paw, [], e * 0.40 - 0.09, e * 0.40 + 0.09)
		p.plate(at + Vector3(0, r, e * 0.36), Vector3.RIGHT, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(-0.075, -0.01), Vector2(0.075, -0.01), Vector2(0.05, 0.10), Vector2(-0.05, 0.10)]), [Kit.circle(Vector2(0, 0.05), 0.024, 6)], -0.02, 0.02)
	p.box(at + Vector3(-r - 0.09, -0.07, -0.20), at + Vector3(-r + 0.02, 0.07, 0.20), "X")
	p.paint("black", Pen.GEAR, 0.1)
	p.box(at + Vector3(-0.13, r - 0.01, -0.16), at + Vector3(0.11, r + 0.09, 0.12), "y")
	for k in 3:
		p.tube([at + Vector3(-0.07 + 0.07 * k, r + 0.05, 0.12), at + Vector3(-0.08 + 0.08 * k, r + 0.03, 0.26 + 0.03 * k), at + Vector3(-0.12 + 0.12 * k, r - 0.07, 0.34 + 0.05 * k)], 0.018, 4, true)

# ---- two sawhorses and the side sheets leaning on them, ribs and yellow stripe included. Frame: +z along the track, x across, floor = 0.
static func trestles(p: Pen, r: Dictionary) -> void:
	var t: Dictionary = r["trestles"]
	var bar: Array = t["bar"]
	var bh := float(t["barH"])
	var hl := float(bar[0]) * 0.5
	var lv := float(t["legV"])
	var leg := float(t["leg"]) * 0.42
	p.paint("boards", Pen.PLANK)
	for k in 2:
		var z := (float(t["x"][k]) - float(t["x"][0]))
		var home := p.xf
		p.xf = home * Transform3D(Basis(Vector3.UP, 0.03 - 0.05 * k), Vector3(0, 0, z))
		p.box(Vector3(-float(bar[1]) * 0.5, bh, -hl), Vector3(float(bar[1]) * 0.5, bh + float(bar[1]), hl))
		for e: float in [-1.0, 1.0]:
			for s: float in [-1.0, 1.0]:   # splayed legs of sawn timber
				var foot := Vector3(s * lv, 0.0, e * (hl - 0.06))
				var head := Vector3(s * 0.05, bh + 0.04, e * (hl - 0.18))
				for o: Array in [[Vector3(1, 0, 0), Vector3(0, 0, 1)], [Vector3(0, 0, 1), Vector3(1, 0, 0)]]:
					var u: Vector3 = o[0] * leg
					var w: Vector3 = o[1] * leg
					for f: float in [-1.0, 1.0]:
						p.quad(foot + u * f - w, foot + u * f + w, head + u * f + w, head + u * f - w, u * f)
			p.box(Vector3(-lv, 0.24, e * (hl - 0.09) - 0.015), Vector3(lv, 0.33, e * (hl - 0.09) + 0.015))
		p.xf = home

# A side sheet as it came off: `w` long, its foot at the origin, leaning. +x = its painted face. y_low = where its foot sat on the locomotive.
static func sheet(p: Pen, w: float, r: Dictionary, sec: Dictionary) -> void:
	var pn: Dictionary = r["panels"]
	var h := float(pn["h"])
	p.paint("green", Pen.BODY)
	p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector3.RIGHT, Kit.rect(0.0, 0.0, w, h), [], 0.0, 0.0, "f")
	Depot6VL10Body.ribs(p, 1.0, 0.0, [[0.06, w - 0.06]], sec, -float(r["openH"][0]))
	p.paint("steel", Pen.FRAME, 0.35)
	p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector3.RIGHT, Kit.rect(0.0, 0.0, w, h), [], -0.004, -0.004, "b")
	for z: Array in [[0.0, 0.035], [w - 0.035, w], [w * 0.5 - 0.03, w * 0.5 + 0.03]]:   # the angle irons on its back
		p.box(Vector3(-0.055, 0.0, z[0]), Vector3(-0.002, h, z[1]), "X")
	for y: Array in [[0.0, 0.035], [h - 0.035, h]]:
		p.box(Vector3(-0.055, y[0], 0.035), Vector3(-0.002, y[1], w - 0.035), "X")
