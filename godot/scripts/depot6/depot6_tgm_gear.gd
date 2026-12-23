# Everything below the footplate of the depot 6 shunter (depot6_tgm.gd): plate frame inside the wheels, spoked wheels with crescent
# counterweights, the jackshaft and the side rods, leaf springs, brakes, sand, fuel, steps and the striped buffer beams.
class_name Depot6TgmGear
extends RefCounted

const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Gear := preload("res://scripts/depot6/depot6_running_gear.gd")
const Kit := preload("res://scripts/depot6/depot6_loco_kit.gd")

const ROD_X := Vector2(0.965, 1.015)   # |x| of the side rods
const EYE := 0.10                      # radius of a rod's round eye

static func add(p: Pen, _a: Pen, c: Dictionary) -> void:
	var r := float(c["wheelR"])
	var axles: Array = c["axles"]
	var js := float(c["jackshaft"])
	for z: float in axles:
		p.paint("steel", Pen.GEAR, 0.35)
		p.tube([Vector3(-0.78, r, z), Vector3(0.78, r, z)], 0.085, 6)
		p.box(Vector3(-0.20, r - 0.26, z - 0.27), Vector3(0.20, r + 0.27, z + 0.27), "Y")   # the axle's gear box
	for s: float in [-1.0, 1.0]:
		_frame(p, s, r, axles)
		var phase := deg_to_rad(float(c["phase"]) + (90.0 if s < 0.0 else 0.0))
		var pin := Vector2(cos(phase), -sin(phase)) * float(c["crank"])   # (z, y) from the axle to the crank pin
		for z: float in axles:
			Kit.wheel(p, s, r, z, r, int(c["wheelSides"]), int(c["spokes"]))
			_crank(p, s, Vector2(z, r), pin, r, true)
			_spring(p, s, z, r)
			_brake(p, s, z, r)
		_crank(p, s, Vector2(js, r), pin, r, false)
		_rods(p, s, [js] + [axles[2], axles[1], axles[0]], r, pin)
		_tanks(p, s, r)
	# the drive under the cab, the sump under the engine
	p.paint("steel", Pen.GEAR, 0.3)
	p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector3.RIGHT, PackedVector2Array([Vector2(-2.75, 0.42), Vector2(-2.45, 0.24), Vector2(-2.10, 0.24), Vector2(-1.85, 0.42), Vector2(-1.55, 0.80), Vector2(-1.55, 1.35), Vector2(-2.95, 1.35), Vector2(-2.95, 0.80)]), [], -0.52, 0.52)
	p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(-0.30, 0.86), Vector2(0.30, 0.86), Vector2(0.42, 1.0), Vector2(0.42, 1.35), Vector2(-0.42, 1.35), Vector2(-0.42, 1.0)]), [], 1.05, 3.05)
	p.tube([Vector3(0, 0.98, 1.05), Vector3(0, 0.92, -1.55)], 0.05, 5)   # cardan shaft
	p.tube([Vector3(-0.60, r, js), Vector3(0.60, r, js)], 0.10, 6)
	for z: float in [-3.45, 3.55]:   # air tanks across the frame
		p.lathe(Vector3(-0.58, 0.98, z), Vector3.RIGHT, Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.18, 0.08), Vector2(0.18, 1.08), Vector2(0.0, 1.16)], 7)
	for e: float in [-1.0, 1.0]:
		_beam(p, e, c)

# The plate frame of side s with horns down to the axle boxes and lightening holes between the wheels.
static func _frame(p: Pen, s: float, r: float, axles: Array) -> void:
	var low := PackedVector2Array([Vector2(-4.24, 0.95), Vector2(-3.95, 0.72), Vector2(-3.0, 0.70), Vector2(-2.62, 0.42), Vector2(-1.98, 0.42)])
	for i in range(axles.size() - 1, -1, -1):
		var z := float(axles[i])
		low.append_array([Vector2(z - 0.40, 0.68), Vector2(z - 0.22, 0.27), Vector2(z + 0.22, 0.27), Vector2(z + 0.40, 0.68)])
	low.append_array([Vector2(3.95, 0.72), Vector2(4.24, 0.95), Vector2(4.24, 1.36), Vector2(-4.24, 1.36)])
	var holes: Array = []
	for i in axles.size() - 1:
		holes.append(Kit.round_rect((float(axles[i]) + float(axles[i + 1])) * 0.5 - 0.17, 0.80, (float(axles[i]) + float(axles[i + 1])) * 0.5 + 0.17, 1.12, 0.12, 1))
	holes.append(Kit.circle(Vector2(3.10, 1.0), 0.15, 6, 0.39))
	p.paint("red", Pen.GEAR, 0.25)
	p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector3(s, 0, 0), low, holes, 0.665, 0.70)
	for z: float in axles:
		p.paint("steel", Pen.GEAR, 0.2)
		p.box(Vector3(minf(s * 0.62, s * 0.725), r - 0.17, z - 0.17), Vector3(maxf(s * 0.62, s * 0.725), r + 0.19, z + 0.17), "xY" if s > 0.0 else "XY")

# The crank on the outer end of an axle; a wheel also carries the crescent that balances the rods, the jackshaft a round web.
static func _crank(p: Pen, s: float, at: Vector2, pin: Vector2, r: float, wheel: bool) -> void:
	var o := Vector3(0, at.y, at.x)
	var out := Vector3(s, 0, 0)
	var a := pin.angle() + PI   # opposite the pin
	if wheel:
		p.paint("steel", Pen.GEAR, 0.05)
		p.plate(o, Vector3.BACK, Vector3.UP, out, Kit.pear(Vector2.ZERO, 0.135, pin, 0.085, 8), [], 0.85, 0.925, "fr")
		p.paint("red", Pen.GEAR, 0.1)
		var moon := PackedVector2Array()
		for i in 7:
			moon.append(Vector2.from_angle(a - 0.95 + 1.9 * i / 6.0) * (r - 0.09))
		for i in [1, 0, -1]:
			moon.append(Vector2.from_angle(a + 0.62 * i) * (r - (0.24 if i == 0 else 0.215)))
		p.plate(o, Vector3.BACK, Vector3.UP, out, moon, [], 0.84, 0.905, "fr")
	else:
		p.paint("steel", Pen.GEAR, 0.2)
		p.lathe(o, out, Vector3.UP, [Vector2(0.24, 0.70), Vector2(0.22, 0.80), Vector2(0.15, 0.82)], 10)
		p.paint("red", Pen.GEAR, 0.1)
		var web := Kit.pear(pin, 0.09, Vector2.ZERO, 0.15, 8)
		p.plate(o, Vector3.BACK, Vector3.UP, out, web, [], 0.84, 0.93, "fr")
		var fan := PackedVector2Array([Vector2.from_angle(a + 1.35) * 0.14])
		for i in 6:
			fan.append(Vector2.from_angle(a + 1.0 - 2.0 * i / 5.0) * 0.38)
		fan.append(Vector2.from_angle(a - 1.35) * 0.14)
		p.plate(o, Vector3.BACK, Vector3.UP, out, fan, [], 0.835, 0.915, "fr")
	p.paint("steel", Pen.GEAR, 0.0, 0.9)
	p.lathe(o + Vector3(0, pin.y, pin.x), out, Vector3.UP, [Vector2(0.05, 0.92), Vector2(0.05, 1.045), Vector2(0.0, 1.05)], 6)

# The side rods over all cranks: round eyes with an oil cup on top, between them fluted bars (two flanges and a sunk web).
static func _rods(p: Pen, s: float, at: Array, r: float, pin: Vector2) -> void:
	var out := Vector3(s, 0, 0)
	var y := r + pin.y
	for i in at.size():
		var z := float(at[i]) + pin.x
		p.paint("steel", Pen.GEAR, 0.0, 0.55)
		p.lathe(Vector3(0, y, z), out, Vector3.UP, [Vector2(EYE, 0.945), Vector2(EYE, 1.035), Vector2(0.05, 1.035)], 9)
		p.paint("black", Pen.GEAR, 0.2)
		p.lathe(Vector3(s * 0.99, y + EYE - 0.01, z), Vector3.UP, Vector3.BACK, [Vector2(0.028, 0.0), Vector2(0.028, 0.055), Vector2(0.0, 0.065)], 4)
		if i == at.size() - 1:
			break
		var z0 := z + EYE * 0.9
		var z1 := float(at[i + 1]) + pin.x - EYE * 0.9
		p.paint("steel", Pen.GEAR, 0.0, 0.5)
		for f: float in [-1.0, 1.0]:
			p.box(Vector3(minf(s * ROD_X.x, s * ROD_X.y), y + f * 0.045 - 0.014, z0), Vector3(maxf(s * ROD_X.x, s * ROD_X.y), y + f * 0.045 + 0.014, z1), "zZ")
		p.paint("steel", Pen.GEAR, 0.45)
		for x: Array in [[ROD_X.y - 0.022, s], [ROD_X.x + 0.012, -s]]:
			p.quad(Vector3(s * float(x[0]), y - 0.035, z0), Vector3(s * float(x[0]), y - 0.035, z1), Vector3(s * float(x[0]), y + 0.035, z1), Vector3(s * float(x[0]), y + 0.035, z0), Vector3(float(x[1]), 0, 0))
		if i == 1:   # the knuckle joint behind the second eye: the rod is made of pieces
			p.paint("steel", Pen.GEAR, 0.0, 0.4)
			p.lathe(Vector3(0, y, z + 0.27), out, Vector3.UP, [Vector2(0.075, 0.955), Vector2(0.075, 1.027), Vector2(0.0, 1.03)], 8)

static func _spring(p: Pen, s: float, z: float, r: float) -> void:
	p.paint("steel", Pen.GEAR, 0.05)
	Kit.leaf_spring(p, Vector3(s * 0.80, r + 0.59, z), Vector3.BACK, Vector3.UP, Vector3(s, 0, 0), 0.50, 3, 0.029, 0.085, 0.045)
	p.box(Vector3(minf(s * 0.75, s * 0.85), r + 0.575, z - 0.05), Vector3(maxf(s * 0.75, s * 0.85), r + 0.70, z + 0.05))   # its buckle
	for h: float in [-0.48, 0.48]:
		p.box(Vector3(minf(s * 0.77, s * 0.83), r + 0.65, z + h - 0.018), Vector3(maxf(s * 0.77, s * 0.83), 1.37, z + h + 0.018), "Yx" if s > 0.0 else "YX")

# The brake shoe on the cab side of a wheel, on its hanger; one beam across per axle.
static func _brake(p: Pen, s: float, z: float, r: float) -> void:
	var shoe := PackedVector2Array()
	for i in 4:
		shoe.append(Vector2.from_angle(PI + 0.42 - 0.84 * i / 3.0) * (r + 0.012))
	for i in 4:
		shoe.append(Vector2.from_angle(PI - 0.42 + 0.84 * i / 3.0) * (r + 0.07))
	p.paint("red", Pen.GEAR, 0.15)
	p.plate(Vector3(s * 0.825, r, z), Vector3.BACK, Vector3.UP, Vector3(s, 0, 0), shoe, [], -0.045, 0.045)
	p.paint("steel", Pen.GEAR, 0.1)
	p.tube([Vector3(s * 0.825, 1.36, z - 0.66), Vector3(s * 0.825, r, z - r - 0.085), Vector3(s * 0.825, r - 0.22, z - r - 0.05)], 0.024, 3)
	if s > 0.0:
		p.tube([Vector3(-0.83, r - 0.20, z - r - 0.055), Vector3(0.83, r - 0.20, z - r - 0.055)], 0.028, 4)

# Fuel under the cab, sand at both ends with a pipe to the rail, the steps at the corners.
static func _tanks(p: Pen, s: float, r: float) -> void:
	p.paint("black", Pen.GEAR, 0.05)
	var tank := Kit.round_rect(0.76, 0.56, 1.33, 1.24, 0.13, 2)
	p.plate(Vector3.ZERO, Vector3(s, 0, 0), Vector3.UP, Vector3.BACK, tank, [], -3.38, -2.78)
	p.paint("steel", Pen.GEAR, 0.1)
	for z: float in [-3.26, -2.90]:
		p.plate(Vector3.ZERO, Vector3(s, 0, 0), Vector3.UP, Vector3.BACK, Kit.round_rect(0.75, 0.55, 1.34, 1.25, 0.13, 2), [], z - 0.025, z + 0.025, "r")
	p.lathe(Vector3(s * 1.27, 1.10, -3.08), Vector3(s, 0.6, 0).normalized(), Vector3.BACK, [Vector2(0.05, 0.0), Vector2(0.05, 0.09), Vector2(0.0, 0.10)], 6)
	for e: Array in [[3.12, 1.0, 2.2 + 0.60], [-1.50, -1.0, -0.8 - 0.60]]:   # the sand box and its pipe to where the wheel meets the rail
		var z := float(e[0])
		if float(e[1]) > 0.0:
			p.paint("green", Pen.GEAR, 0.1)
			p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector3(s, 0, 0), PackedVector2Array([Vector2(z - 0.10, 0.80), Vector2(z + 0.02, 0.74), Vector2(z + 0.20, 0.96), Vector2(z + 0.20, 1.30), Vector2(z - 0.20, 1.30), Vector2(z - 0.20, 0.96)]), [], 0.98, 1.34)
			p.lathe(Vector3(s * 1.34, 1.17, z), Vector3(s, 0.5, 0).normalized(), Vector3.BACK, [Vector2(0.075, -0.03), Vector2(0.075, 0.03), Vector2(0.0, 0.035)], 7)
		p.paint("steel", Pen.GEAR, 0.0, 0.2)
		if float(e[1]) > 0.0:
			p.tube([Vector3(s * 1.12, 0.78, z - 0.04), Vector3(s * 1.0, 0.50, z - 0.12), Vector3(s * 0.85, 0.16, float(e[2]) - 0.05)], 0.02, 4)
	Kit.steps(p, s, 1.20, 1.50, 3.74, 4.22, [0.40, 0.73, 1.07], DECK_LOW, 0.10 if s > 0.0 else 0.0)
	Kit.steps(p, s, 1.20, 1.50, -4.10, -3.54, [0.40, 0.73, 1.07], DECK_LOW, 0.0 if s > 0.0 else -0.08)

const DECK_LOW := 1.36

# A buffer beam: a thick plate with cut corners, slanting black and yellow stripes laid out over its whole width, buffers, coupling, hoses.
static func _beam(p: Pen, sz: float, c: Dictionary) -> void:
	var z := float(c["beam"])
	var out := Vector3(0, 0, sz)
	var face := PackedVector2Array([Vector2(-1.46, 1.02), Vector2(-1.26, 0.84), Vector2(1.26, 0.84), Vector2(1.46, 1.02), Vector2(1.46, 1.37), Vector2(-1.46, 1.37)])
	p.paint("black", Pen.FRAME)
	p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, out, face, [], z - 0.16, z, "rb")
	var k := 0
	var x := -2.0
	while x < 1.6:
		var band := PackedVector2Array([Vector2(x, 0.8), Vector2(x + 0.24, 0.8), Vector2(x + 0.24 + 0.40, 1.4), Vector2(x + 0.40, 1.4)])
		p.paint("yellow" if k % 2 == 0 else "black", Pen.BODY)   # not FRAME: that rusts whatever hangs below the footplate
		for piece in Geometry2D.intersect_polygons(face, band):
			p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, out, piece, [], 0.0, z, "f")
		x += 0.24
		k += 1
	for bx: float in [-Gear.BUFFER_X, Gear.BUFFER_X]:
		Gear.buffer(p, bx, z, float(c["bufferFace"]), sz, bx * sz > 0.0)
	Gear.coupling(p, z, sz, float(c["hoseLean"]) * sz)
