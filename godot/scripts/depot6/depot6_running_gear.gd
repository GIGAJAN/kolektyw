# What every four-axle wagon of depot 6 stands on: 18-100 bogies (wheelsets, cast side frames with spring nests, bolster, brakes),
# side buffers, screw coupling and brake hoses. Real shapes, first used by the covered wagon (depot6_box_wagon.gd); any other vehicle can
# call the same functions with its own pen. passenger_bogie() is the KVZ-TsNII of the coaches (depot6_coach.gd). Frame: +z along the wagon, x across, y from the rail head (m).
class_name Depot6RunningGear
extends RefCounted

const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")

const AXLE := 0.925      # axles before and behind the pivot (wheelbase 1.85)
const WHEEL_R := 0.475
const FLANGE := 0.028    # how much deeper the flange reaches than the tread
const TREAD := Vector2(0.765, 0.89)  # |x| of the tread: on the rail head (0.76..0.84)
const FRAME_X := Vector2(0.95, 1.09) # |x| of the cast side frame
const SIDES := 12        # corners of a wheel
const BUFFER_X := 0.875
const BUFFER_Y := 1.06

# Half of the side frame seen from the side: (m from the pivot, height). Deep in the middle, arms rising over the axle boxes.
const FRAME_TOP := [Vector2(0.0, 0.81), Vector2(0.42, 0.81), Vector2(0.70, 0.725), Vector2(1.12, 0.70), Vector2(1.20, 0.62), Vector2(1.19, 0.37),
	Vector2(0.66, 0.34), Vector2(0.38, 0.165), Vector2(0.0, 0.165)]
const WINDOW := [Vector2(-0.27, 0.265), Vector2(0.27, 0.265), Vector2(0.27, 0.68), Vector2(-0.27, 0.68)]
const ARM_HOLE := [Vector2(0.36, 0.27), Vector2(0.65, 0.45), Vector2(0.65, 0.62), Vector2(0.36, 0.70)]

# One bogie with its pivot at z; `top` = the underside of the body frame it carries.
static func bogie(p: Pen, z: float, top: float) -> void:
	var home := p.xf
	p.xf = home * Transform3D(Basis.IDENTITY, Vector3(0, 0, z))
	for s: float in [-1.0, 1.0]:
		wheelset(p, s * AXLE)
		_brakes(p, s)
	for s: float in [-1.0, 1.0]:
		side_frame(p, s)
	# the bolster: a fish belly across, its ends lie on the springs inside the windows
	p.paint("steel", Pen.GEAR, 0.25)
	p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(-1.10, 0.56), Vector2(-0.80, 0.52), Vector2(-0.45, 0.40), Vector2(0.45, 0.40),
		Vector2(0.80, 0.52), Vector2(1.10, 0.56), Vector2(1.10, 0.665), Vector2(0.55, 0.78), Vector2(-0.55, 0.78), Vector2(-1.10, 0.665)]), [], -0.19, 0.19)
	p.lathe(Vector3(0, 0.77, 0), Vector3.UP, Vector3.BACK, [Vector2(0.21, 0.0), Vector2(0.16, 0.09), Vector2(0.16, top - 0.77)], 8)
	p.xf = home

static func wheelset(p: Pen, z: float) -> void:
	p.paint("steel", Pen.GEAR, 0.35)
	var down := Vector3.DOWN
	p.tube([Vector3(-0.78, WHEEL_R, z), Vector3(0.78, WHEEL_R, z)], 0.085, 4)
	for s: float in [-1.0, 1.0]:
		var at := Vector3(0, WHEEL_R, z)
		var out := Vector3(s, 0, 0)
		p.paint("steel", Pen.GEAR, 0.3)
		p.lathe(at, out, down, [Vector2(0.0, 0.75), Vector2(WHEEL_R + FLANGE, 0.737)], SIDES)            # the back
		p.paint("steel", Pen.GEAR, 0.0, 1.0)  # rolled bright by the rail
		p.lathe(at, out, down, [Vector2(WHEEL_R + FLANGE, 0.737), Vector2(WHEEL_R, TREAD.x), Vector2(WHEEL_R - 0.008, TREAD.y)], SIDES)
		p.paint("steel", Pen.GEAR, 0.1)
		p.lathe(at, out, down, [Vector2(WHEEL_R - 0.008, TREAD.y), Vector2(0.395, 0.888), Vector2(0.0, 0.79)], SIDES)

# Cast side frame of side s with its spring nest and the two axle boxes.
static func side_frame(p: Pen, s: float) -> void:
	var outline := PackedVector2Array(FRAME_TOP)
	for i in range(FRAME_TOP.size() - 2, 0, -1):
		outline.append(Vector2(-FRAME_TOP[i].x, FRAME_TOP[i].y))
	var other := PackedVector2Array()
	for q: Vector2 in ARM_HOLE:
		other.append(Vector2(-q.x, q.y))
	var out := Vector3(s, 0, 0)
	p.paint("steel", Pen.GEAR)
	p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, out, outline, [PackedVector2Array(WINDOW), PackedVector2Array(ARM_HOLE), other], FRAME_X.x, FRAME_X.y)
	p.paint("steel", Pen.GEAR)
	for z: float in [-0.175, 0.0, 0.175]:
		_spring(p, Vector3(s * 1.02, 0.265, z), out, 0.082, 0.295, 3)
	for z: float in [-AXLE, AXLE]:
		p.paint("steel", Pen.GEAR)
		p.box(Vector3(minf(s * 0.94, s * 1.115), 0.315, z - 0.155), Vector3(maxf(s * 0.94, s * 1.115), 0.605, z + 0.155), "X" if s < 0.0 else "x")
		p.paint("black", Pen.ROUND)
		p.lathe(Vector3(0, WHEEL_R, z), out, Vector3.UP, [Vector2(0.135, 1.115), Vector2(0.115, 1.185), Vector2(0.0, 1.185)], 8, true)

# A coil spring as seen from outside: the front half of a zigzag tube whose turns climb round it, closed at the back.
static func _spring(p: Pen, foot: Vector3, out: Vector3, r: float, h: float, turns: int) -> void:
	var facets := 2
	var steps := turns * 2
	var side := Vector3.UP.cross(out)
	var pts: Array = []
	for k in steps + 1:
		var row: Array[Vector3] = []
		for j in facets + 1:
			var a := -PI * 0.5 + PI * j / facets
			var y := clampf(h * (k - 0.5 + float(j) / facets) / steps, 0.0, h)
			var rr := r if k % 2 == 1 else r * 0.62
			row.append(foot + (out * cos(a) + side * sin(a)) * rr + Vector3.UP * y)
		pts.append(row)
	for k in steps:
		for j in facets:
			var a := -PI * 0.5 + PI * (j + 0.5) / facets
			var o := out * cos(a) + side * sin(a)
			p.quad(pts[k][j], pts[k][j + 1], pts[k + 1][j + 1], pts[k + 1][j], o)
	p.quad(foot - side * r, foot + side * r, foot + side * r + Vector3.UP * h, foot - side * r + Vector3.UP * h, -out)

# ---- KVZ-TsNII passenger bogie: a long shallow frame, a coil spring on each side of every axle box, big cradle springs in the middle
const P_AXLE := 1.2      # wheelbase 2.4
const P_FRAME_X := Vector2(0.95, 1.07)
# Half of the side beam seen from the side; the thick places carry the swing links.
const P_FRAME := [Vector2(0.0, 0.87), Vector2(1.36, 0.87), Vector2(1.64, 0.79), Vector2(1.64, 0.71), Vector2(0.90, 0.71), Vector2(0.80, 0.61), Vector2(0.56, 0.61), Vector2(0.48, 0.71), Vector2(0.0, 0.71)]

static func passenger_bogie(p: Pen, z: float, top: float) -> void:
	var home := p.xf
	p.xf = home * Transform3D(Basis.IDENTITY, Vector3(0, 0, z))
	for s: float in [-1.0, 1.0]:
		wheelset(p, s * P_AXLE)
		_brakes(p, s, P_AXLE)
		p.paint("steel", Pen.GEAR, 0.2)
		p.box(Vector3(-0.96, 0.66, s * 0.52 - 0.07), Vector3(0.96, 0.82, s * 0.52 + 0.07), "xX")   # the cross beams of the H
	for s: float in [-1.0, 1.0]:
		_passenger_side(p, s)
	# the spring plank low down between the links, the bolster on the big springs
	p.paint("steel", Pen.GEAR, 0.2)
	p.box(Vector3(-1.10, 0.17, -0.30), Vector3(1.10, 0.225, 0.30))
	p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(-1.13, 0.575), Vector2(-0.55, 0.50), Vector2(0.55, 0.50), Vector2(1.13, 0.575),
		Vector2(1.13, 0.67), Vector2(0.5, 0.80), Vector2(-0.5, 0.80), Vector2(-1.13, 0.67)]), [], -0.20, 0.20)
	p.box(Vector3(-0.19, 0.79, -0.19), Vector3(0.19, top, 0.19), "yY")
	p.xf = home

static func _passenger_side(p: Pen, s: float) -> void:
	var out := Vector3(s, 0, 0)
	var outline := PackedVector2Array(P_FRAME)
	for i in range(P_FRAME.size() - 2, 0, -1):
		outline.append(Vector2(-P_FRAME[i].x, P_FRAME[i].y))
	p.paint("steel", Pen.GEAR)
	p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, out, outline, [], P_FRAME_X.x, P_FRAME_X.y, "fr")
	for h: float in [-1.0, 1.0]:
		p.paint("steel", Pen.GEAR)
		_spring(p, Vector3(s * 1.0, 0.225, h * 0.155), out, 0.135, 0.36, 3)
		var z := h * P_AXLE
		for k: float in [-0.265, 0.265]:
			_spring(p, Vector3(s * 1.01, 0.335, z + k), out, 0.088, 0.38, 3)
		# the axle box with its two shoulders the springs stand on, and the round cover
		p.box(Vector3(minf(s * 0.93, s * 1.10), 0.33, z - 0.15), Vector3(maxf(s * 0.93, s * 1.10), 0.625, z + 0.15), "X" if s < 0.0 else "x")
		p.box(Vector3(minf(s * 0.93, s * 1.09), 0.285, z - 0.37), Vector3(maxf(s * 0.93, s * 1.09), 0.335, z + 0.37), "X" if s < 0.0 else "x")
		p.paint("black", Pen.ROUND)
		p.lathe(Vector3(0, WHEEL_R, z), out, Vector3.UP, [Vector2(0.135, 1.10), Vector2(0.12, 1.16), Vector2(0.0, 1.16)], 8, true)
		# the long links the spring plank swings on
		p.paint("steel", Pen.GEAR, 0.0, 0.3)
		p.tube([Vector3(s * 1.09, 0.72, h * 0.66), Vector3(s * 1.09, 0.17, h * 0.33)], 0.027, 4)
	# the damper beside the springs: a thick tube in a thinner one
	p.paint("black", Pen.GEAR)
	p.tube([Vector3(s * 1.15, 0.22, -0.02), Vector3(s * 1.15, 0.46, 0.0)], 0.045, 5)
	p.paint("steel", Pen.GEAR, 0.0, 0.5)
	p.tube([Vector3(s * 1.15, 0.46, 0.0), Vector3(s * 1.15, 0.80, 0.02)], 0.028, 4)

# Shoes on the inner side of the wheels of axle s, and the beam between them.
static func _brakes(p: Pen, s: float, axle := AXLE) -> void:
	var z := s * axle
	for x: float in [-0.825, 0.825]:
		var shoe := PackedVector2Array()
		for ring: Array in [[WHEEL_R + 0.012, 1.0], [WHEEL_R + 0.075, -1.0]]:
			for i: float in [-1.0, 1.0]:
				var a: float = 0.12 + 0.40 * i * float(ring[1])
				shoe.append(Vector2(-cos(a) * float(ring[0]), WHEEL_R - sin(a) * float(ring[0])))
		p.paint("red", Pen.GEAR, 0.1)
		p.plate(Vector3(x, 0, z), Vector3(0, 0, s), Vector3.UP, Vector3.RIGHT, shoe, [], -0.045, 0.045)
	p.paint("steel", Pen.GEAR, 0.2)
	var beam := z - s * 0.56
	p.tube([Vector3(-0.83, 0.42, beam), Vector3(0.83, 0.42, beam)], 0.03, 4)

# A side buffer: from the beam at z (its face looks along sz) to the plate at `face`. domed = the arched one of a pair.
static func buffer(p: Pen, x: float, z: float, face: float, sz: float, domed: bool) -> void:
	var at := Vector3(x, BUFFER_Y, 0)
	var out := Vector3(0, 0, sz)
	p.paint("red", Pen.GEAR, 0.1)
	p.box(Vector3(x - 0.17, BUFFER_Y - 0.15, minf(sz * z, sz * (z + 0.025))), Vector3(x + 0.17, BUFFER_Y + 0.15, maxf(sz * z, sz * (z + 0.025))), "z" if sz > 0.0 else "Z")
	p.lathe(at, out, Vector3.UP, [Vector2(0.125, z + 0.02), Vector2(0.105, z + 0.27), Vector2(0.075, z + 0.27), Vector2(0.075, face - 0.05)], 6)
	p.lathe(at, out, Vector3.UP, [Vector2(0.075, face - 0.05), Vector2(0.21, face - 0.055), Vector2(0.21, face - (0.03 if domed else 0.0))], 12)
	p.paint("steel", Pen.ROUND)
	p.lathe(at, out, Vector3.UP, [Vector2(0.21, face - 0.03), Vector2(0.0, face)] if domed else [Vector2(0.21, face), Vector2(0.0, face)], 12)

# Drawbar, hook, a screw link hanging from it and two brake hoses. z = the beam's face, lean = how far the hoses hang aside (m).
static func coupling(p: Pen, z: float, sz: float, lean: float) -> void:
	var out := Vector3(0, 0, sz)
	p.paint("steel", Pen.GEAR, 0.1)
	p.box(Vector3(-0.13, BUFFER_Y - 0.11, minf(sz * z, sz * (z + 0.03))), Vector3(0.13, BUFFER_Y + 0.11, maxf(sz * z, sz * (z + 0.03))), "z" if sz > 0.0 else "Z")
	p.paint("steel", Pen.GEAR, 0.0, 0.5)
	p.plate(Vector3(0, BUFFER_Y, sz * z), out, Vector3.UP, Vector3.RIGHT, PackedVector2Array([Vector2(0.02, -0.05), Vector2(0.24, -0.06), Vector2(0.36, -0.02), Vector2(0.385, 0.08),
		Vector2(0.33, 0.13), Vector2(0.30, 0.05), Vector2(0.22, 0.03), Vector2(0.19, 0.05), Vector2(0.02, 0.05)]), [], -0.03, 0.03)
	# the link: two bars down from the hook, the screw between them, the bow at the bottom
	p.paint("red", Pen.GEAR, 0.1)
	var top := Vector3(0, BUFFER_Y + 0.04, sz * (z + 0.26))
	p.tube([top + Vector3(-0.07, 0, 0), top + Vector3(-0.06, -0.52, sz * 0.01), top + Vector3(0.06, -0.52, sz * 0.01), top + Vector3(0.07, 0, 0), top + Vector3(-0.07, 0, 0)], 0.018, 4)
	p.tube([top + Vector3(-0.13, -0.30, sz * 0.02), top + Vector3(0.13, -0.30, sz * 0.02)], 0.028, 4, true)
	for s: float in [-1.0, 1.0]:
		var x := s * 0.38
		p.paint("black", Pen.GEAR, 0.0)
		p.tube([Vector3(x, 0.97, sz * (z - 0.02)), Vector3(x + lean * 0.2, 0.93, sz * (z + 0.17)), Vector3(x + lean, 0.70, sz * (z + 0.24)),
			Vector3(x + lean * 1.2, 0.52, sz * (z + 0.17))], 0.026, 4)
		p.paint("red", Pen.GEAR, 0.0, 0.3)
		p.tube([Vector3(x + lean * 1.15, 0.55, sz * (z + 0.185)), Vector3(x + lean * 1.25, 0.46, sz * (z + 0.14))], 0.042, 4)
