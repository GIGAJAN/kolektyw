# What the torches have left of a steam locomotive in the graveyard: bar frames with their windows and horns, five coupled axles with spoked
# wheels and counterweights, a small axle at each end, some of the rods (one has dropped to the ballast), one cylinder of two. Of the boiler
# there is the smokebox without its door, the tube plate with cut-off tubes and the lower half of the barrel; behind it the firebox and the
# frame of the cab. No star, no plate, no words. Everything that stands higher than the frame lies inside the two high colliders (smokebox,
# cab) of places/depot6_old/graveyard.place.json, but for the open trough of the barrel. Numbers: data/depot6/wrecks.json "loco".
# Frame: +z along (the smokebox looks to -z), x across, y from the rail head (m).
class_name Depot6WreckLoco
extends RefCounted

const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Gear := preload("res://scripts/depot6/depot6_running_gear.gd")
const Kit := preload("res://scripts/depot6/depot6_loco_kit.gd")
const Parts := preload("res://scripts/depot6/depot6_wreck_parts.gd")

const FRONT := -8.35       # the buffer beam
const DRIVER := 0.66       # radius of the coupled wheels
const FRAME_X := 0.53      # middle of a frame plate
const AXIS := 2.34         # of the boiler
const R := 0.89
const TUBE_PLATE := -6.95
const CAB := Vector2(5.55, 8.85)
const CAB_X := 1.27
const PIN := 0.30          # crank

static func draw(p: Pen, o: Dictionary, rng: RandomNumberGenerator) -> void:
	_frames(p, o)
	var turn: Array = o["cranks"]
	var axles: Array = o["drivers"]
	for i in axles.size():
		for s: float in [-1.0, 1.0]:   # the cranks of the two sides stand a quarter apart
			_driver(p, s, float(axles[i]), deg_to_rad(float(turn[i]) + (90.0 if s > 0.0 else 0.0)))
		p.paint("steel", Pen.GEAR, 0.3)
		p.tube([Vector3(-0.75, DRIVER, axles[i]), Vector3(0.75, DRIVER, axles[i])], 0.10, 6)
	for z: float in o["small"]:
		Gear.wheelset(p, z)
	_rods(p, o)
	_smokebox(p, o, rng)
	_barrel(p, o, rng)
	_firebox(p, o, rng)
	_cab(p, o, rng)
	_ground(p, o)

# ---- bar frames, beams, cylinder
static func _frames(p: Pen, o: Dictionary) -> void:
	var axles: Array = o["drivers"]
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		var outline := PackedVector2Array([Vector2(FRONT, 0.88), Vector2(-5.2, 0.88), Vector2(float(axles[0]) - 0.45, 0.72)])
		var holes: Array = []
		for i in axles.size():   # the horns: open below, the axle box is still in its slot
			var z := float(axles[i])
			outline.append_array([Vector2(z - 0.27, 0.42), Vector2(z - 0.15, 0.42), Vector2(z - 0.15, 0.80), Vector2(z + 0.15, 0.80), Vector2(z + 0.15, 0.42), Vector2(z + 0.27, 0.42)])
			if i < axles.size() - 1:
				var mid := (z + float(axles[i + 1])) * 0.5
				outline.append_array([Vector2(mid - 0.28, 0.68), Vector2(mid + 0.28, 0.68)])
				holes.append(Kit.rect(mid - 0.38, 0.84, mid + 0.38, 1.12))
		outline.append_array([Vector2(float(axles[-1]) + 0.6, 0.78), Vector2(8.7, 0.92), Vector2(8.7, 1.28), Vector2(FRONT, 1.28)])
		holes.append(Kit.rect(-7.9, 0.98, -7.4, 1.18))
		holes.append(Kit.rect(4.4, 0.98, 5.6, 1.16))
		p.paint("red", Pen.GEAR, 0.05)
		p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, out, outline, holes, FRAME_X - 0.05, FRAME_X + 0.05)
		p.paint("steel", Pen.GEAR, 0.2)
		for i in axles.size():
			var z := float(axles[i])
			p.box(Vector3(minf(s * 0.42, s * 0.64), 0.50, z - 0.145), Vector3(maxf(s * 0.42, s * 0.64), 0.79, z + 0.145), "x" if s > 0.0 else "X")
			if not (o.get("springs", []) as Array).has(float(i * 2 + (0 if s < 0.0 else 1))):   # those still there, over the frame
				Kit.leaf_spring(p, Vector3(s * FRAME_X, 1.40, z), Vector3.BACK, Vector3.UP, out, 0.52, 2, 0.045, 0.09, -0.05)
				p.box(Vector3(s * FRAME_X - 0.055, 1.27, z - 0.05), Vector3(s * FRAME_X + 0.055, 1.43, z + 0.05), "yY")
	p.paint("steel", Pen.GEAR, 0.15)
	for z: float in [-5.6, -1.7, 1.55, 4.0, 8.4]:
		p.box(Vector3(-FRAME_X + 0.04, 0.95, z - 0.05), Vector3(FRAME_X - 0.04, 1.26, z + 0.05), "xX")
	# the buffer beam with one buffer, the other torn out; a drawbar behind that ends in nothing
	p.paint("red", Pen.GEAR, 0.0)
	p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.FORWARD, PackedVector2Array([Vector2(-1.28, 0.92), Vector2(-1.1, 0.80), Vector2(1.1, 0.80), Vector2(1.28, 0.92), Vector2(1.28, 1.30), Vector2(-1.28, 1.30)]), [Kit.circle(Vector2(Gear.BUFFER_X, Gear.BUFFER_Y), 0.13, 7)], -FRONT, -FRONT + 0.05)
	Gear.buffer(p, -Gear.BUFFER_X, -FRONT + 0.05, 9.0, -1.0, true)
	p.paint("red", Pen.GEAR, 0.1)
	p.box(Vector3(-1.2, 0.9, 8.62), Vector3(1.2, 1.28, 8.74))
	p.paint("steel", Pen.GEAR, 0.0, 0.3)
	Parts.plank(p, Vector3(0, 1.05, 8.7), Vector3(0.05, 0.92, 9.0), 0.16, 0.07)
	# the cylinder on one side: block, covers, the steam chest above it; on the other only the bolted face is left
	var x := -0.98
	p.paint("black", Pen.GEAR, 0.0)
	p.lathe(Vector3(x, 0.78, -7.2), Vector3.BACK, Vector3.UP, [Vector2(0.0, -0.60), Vector2(0.22, -0.58), Vector2(0.36, -0.52), Vector2(0.36, -0.46), Vector2(0.31, -0.46), Vector2(0.31, 0.46), Vector2(0.36, 0.46), Vector2(0.36, 0.52), Vector2(0.10, 0.55), Vector2(0.10, 0.70), Vector2(0.0, 0.70)], 9)
	p.lathe(Vector3(x, 1.26, -7.2), Vector3.BACK, Vector3.UP, [Vector2(0.0, -0.62), Vector2(0.19, -0.60), Vector2(0.19, 0.60), Vector2(0.0, 0.62)], 8)
	p.box(Vector3(-0.95, 0.85, -7.62), Vector3(-0.5, 1.32, -6.78), "xX")
	p.paint("steel", Pen.GEAR, 0.0, 0.4)
	p.plate(Vector3(0, 0, -7.2), Vector3.BACK, Vector3.UP, Vector3.RIGHT, Kit.rect(-0.42, 0.72, 0.42, 1.34), [Kit.circle(Vector2(0.0, 1.14), 0.12, 7)], 0.58, 0.63)

# A coupled wheel: tyre, rim, eight spokes, hub and crank pin, the crescent of the counterweight across from it. `crank` = where the pin points.
static func _driver(p: Pen, s: float, z: float, crank: float) -> void:
	var at := Vector3(0, DRIVER, z)
	var out := Vector3(s, 0, 0)
	var sides := 12
	p.paint("steel", Pen.GEAR, 0.0, 0.7)
	p.lathe(at, out, Vector3.DOWN, [Vector2(DRIVER + 0.028, 0.737), Vector2(DRIVER - 0.008, 0.89), Vector2(DRIVER - 0.085, 0.88), Vector2(DRIVER - 0.09, 0.79)], sides)
	p.paint("steel", Pen.GEAR, 0.3)
	p.lathe(at, out, Vector3.DOWN, [Vector2(DRIVER - 0.09, 0.75), Vector2(DRIVER + 0.028, 0.737)], sides)
	p.paint("red", Pen.GEAR, 0.05)
	for i in 8:
		var a := crank + TAU * (i + 0.5) / 8.0
		var way := Vector3(0, sin(a), cos(a))
		var side := Vector3(0, cos(a), -sin(a))
		var r0 := 0.12
		var r1 := DRIVER - 0.08
		var x0 := out * 0.775
		var x1 := out * 0.845
		p.quad(at + x1 + way * r0 - side * 0.055, at + x1 + way * r0 + side * 0.055, at + x1 + way * r1 + side * 0.038, at + x1 + way * r1 - side * 0.038, out)
		p.quad(at + x0 + way * r0 - side * 0.055, at + x0 + way * r0 + side * 0.055, at + x0 + way * r1 + side * 0.038, at + x0 + way * r1 - side * 0.038, -out)
		for e: float in [-1.0, 1.0]:
			p.quad(at + x0 + way * r0 + side * 0.055 * e, at + x1 + way * r0 + side * 0.055 * e, at + x1 + way * r1 + side * 0.038 * e, at + x0 + way * r1 + side * 0.038 * e, side * e)
	p.lathe(at, out, Vector3.DOWN, [Vector2(0.17, 0.75), Vector2(0.17, 0.90), Vector2(0.0, 0.91)], 6)
	var pin := Vector3(0, sin(crank), cos(crank)) * PIN
	p.plate(at, Vector3.BACK, Vector3.UP, out, Kit.pear(Vector2.ZERO, 0.17, Vector2(cos(crank), sin(crank)) * PIN, 0.11, 5), [], 0.80, 0.90, "fr")
	p.paint("steel", Pen.GEAR, 0.0, 0.8)
	p.lathe(at + pin, out, Vector3.DOWN, [Vector2(0.055, 0.88), Vector2(0.055, 1.02), Vector2(0.0, 1.02)], 5)
	p.paint("red", Pen.GEAR, 0.15)
	var moon := PackedVector2Array()
	for i in 6:
		moon.append(Vector2.from_angle(crank + PI + lerpf(-0.85, 0.85, i / 5.0)) * (DRIVER - 0.085))
	moon.append(Vector2.from_angle(crank + PI + 0.42) * 0.37)
	moon.append(Vector2.from_angle(crank + PI - 0.42) * 0.37)
	p.plate(at, Vector3.BACK, Vector3.UP, out, moon, [], 0.77, 0.87, "fr")

# Rods between crank pins. o["rods"] = [side, from axle, to axle]; the last word is the connecting rod, its front end on the ground.
static func _rods(p: Pen, o: Dictionary) -> void:
	var axles: Array = o["drivers"]
	for r: Array in o["rods"]:
		var s := float(r[0])
		var ends: Array[Vector3] = []
		for k: int in [int(r[1]), int(r[2])]:
			var a := deg_to_rad(float(o["cranks"][k]) + (90.0 if s > 0.0 else 0.0))
			ends.append(Vector3(s * 0.95, DRIVER + sin(a) * PIN, float(axles[k]) + cos(a) * PIN))
		_rod(p, ends[0], ends[1], s)
	var c: Array = o["fallenRod"]   # side, axle, z of its other end on the ground
	var a := deg_to_rad(float(o["cranks"][int(c[1])]) + (90.0 if float(c[0]) > 0.0 else 0.0))
	_rod(p, Vector3(float(c[0]) * 0.99, DRIVER + sin(a) * PIN, float(axles[int(c[1])]) + cos(a) * PIN), Vector3(float(c[0]) * 1.12, -0.12, c[2]), float(c[0]))

static func _rod(p: Pen, a: Vector3, b: Vector3, s: float) -> void:
	var out := Vector3(s, 0, 0)
	var home := p.xf
	var way := (b - a).normalized()
	var side := Vector3.UP.cross(way).normalized()
	p.xf = home * Transform3D(Basis(side, way.cross(side), way), a)
	var far := a.distance_to(b)
	p.paint("steel", Pen.GEAR, 0.0, 0.35)
	p.box(Vector3(-0.025, -0.05, 0.08), Vector3(0.025, 0.05, far - 0.08), "zZ")
	for z: float in [0.0, far]:
		p.plate(Vector3(0, 0, z), Vector3.BACK, Vector3.UP, Vector3(signf(s) * signf(side.x * s), 0, 0), Kit.circle(Vector2.ZERO, 0.12, 7), [], -0.04, 0.045)
	p.xf = home

# ---- boiler
static func _ring(z: float, r: float, from: float, to: float, n: int) -> Array:   # points round the axis, from the belly
	var out: Array = []
	for k in n + 1:
		var a := lerpf(from, to, float(k) / n)
		out.append(Vector3(sin(a) * r, AXIS - cos(a) * r, z))
	return out

# A strip of sheet between two rings, seen from both sides.
static func _sheet(p: Pen, a: Array, b: Array, family: String, dirt: float) -> void:
	for f in 2:
		p.paint(family, Pen.SCRAP, dirt if f == 0 else 0.55)
		for i in a.size() - 1:
			var mid: Vector3 = (a[i] + a[i + 1]) * 0.5
			var out := Vector3(mid.x, mid.y - AXIS, 0) * (1.0 if f == 0 else -1.0)
			var d := out.normalized() * (0.0 if f == 0 else 0.018)
			p.quad(a[i] + d, a[i + 1] + d, b[i + 1] + d, b[i] + d, out)

static func _smokebox(p: Pen, _o: Dictionary, _rng: RandomNumberGenerator) -> void:
	# the saddle it stands on
	p.paint("black", Pen.GEAR, 0.1)
	p.plate(Vector3(0, 0, -7.75), Vector3.RIGHT, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(-0.62, 1.26), Vector2(0.62, 1.26), Vector2(0.66, 1.76), Vector2(0.36, 1.53), Vector2(0.0, 1.46), Vector2(-0.36, 1.53), Vector2(-0.66, 1.76)]), [], -0.42, 0.42)
	# front ring with the empty hole of the door, its hinge lugs and clamps
	p.paint("black", Pen.SCRAP, 0.2)
	p.lathe(Vector3(0, AXIS, 0), Vector3.FORWARD, Vector3.DOWN, [Vector2(R, 8.72), Vector2(R + 0.02, 8.72), Vector2(R + 0.02, 8.80), Vector2(0.68, 8.82), Vector2(0.66, 8.78), Vector2(R, 8.74)], 16)
	for k in 5:
		var a := 0.3 + TAU * k / 5.0
		var d := Vector3(sin(a), -cos(a), 0)
		p.box(Vector3(0, AXIS, -8.86) + d * 0.76 - Vector3(0.04, 0.04, 0.0), Vector3(0, AXIS, -8.80) + d * 0.76 + Vector3(0.04, 0.04, 0.0), "Z")
	_sheet(p, _ring(-8.74, R, 0, TAU, 16), _ring(TUBE_PLATE - 0.02, R, 0, TAU, 16), "black", 0.1)
	# the hole where the chimney stood: its flange on the crown
	p.paint("steel", Pen.SCRAP, 0.0)
	p.lathe(Vector3(0, 0, -7.9), Vector3.UP, Vector3.BACK, [Vector2(0.34, AXIS + R - 0.09), Vector2(0.34, AXIS + R + 0.03), Vector2(0.22, AXIS + R + 0.05)], 8)
	p.paint("black", Pen.HOLE)
	p.lathe(Vector3(0, 0, -7.9), Vector3.UP, Vector3.BACK, [Vector2(0.22, AXIS + R + 0.045), Vector2(0.0, AXIS + R + 0.04)], 8)

static func _barrel(p: Pen, o: Dictionary, rng: RandomNumberGenerator) -> void:
	# the tube plate, seen through the door hole and from behind, with what the torch has left of the tubes
	p.paint("steel", Pen.SCRAP, 0.1)
	p.lathe(Vector3(0, AXIS, 0), Vector3.FORWARD, Vector3.DOWN, [Vector2(R - 0.01, -TUBE_PLATE), Vector2(0.0, -TUBE_PLATE)], 16)
	p.lathe(Vector3(0, AXIS, 0), Vector3.BACK, Vector3.DOWN, [Vector2(R - 0.01, TUBE_PLATE + 0.03), Vector2(0.0, TUBE_PLATE + 0.03)], 16)
	for row in 5:
		for k in 7:
			var x := (k - 3) * 0.23 + (0.115 if row % 2 == 1 else 0.0)
			var y := AXIS - 0.60 + row * 0.24
			if Vector2(x, y - AXIS).length() > R - 0.13:
				continue
			p.paint("black", Pen.HOLE)
			p.plate(Vector3(x, y, TUBE_PLATE), Vector3.RIGHT, Vector3.UP, Vector3.FORWARD, Kit.circle(Vector2.ZERO, 0.055, 5), [], 0.0, 0.004, "f")
			var l := rng.randf_range(0.10, 0.75) if rng.randf() < 0.75 else rng.randf_range(1.2, 3.2)
			if y > AXIS + 0.05 and l > 1.0:
				l = 0.3   # the upper ones had to go to get the crown off
			var sag := l * l * 0.03
			p.paint("steel", Pen.SCRAP, rng.randf_range(0.0, 0.3))
			p.tube([Vector3(x, y, TUBE_PLATE + 0.03), Vector3(x + rng.randf_range(-0.05, 0.05) * l, y - sag, TUBE_PLATE + 0.03 + l)], 0.048, 4)
			p.paint("black", Pen.HOLE)
			p.plate(Vector3(x, y - sag, TUBE_PLATE + 0.035 + l), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Kit.circle(Vector2.ZERO, 0.046, 4), [], 0.0, 0.0, "f")
	# the shell: whole for a hand's breadth behind the plate, then only the trough, its edge as the torch went
	var cuts: Array = o["barrel"]   # [z, half angle of what is left on -x, on +x] in degrees from the belly
	for i in cuts.size() - 1:
		var a: Array = cuts[i]
		var b: Array = cuts[i + 1]
		_sheet(p, _ring(a[0], R, -deg_to_rad(float(a[1])), deg_to_rad(float(a[2])), 7), _ring(b[0], R, -deg_to_rad(float(b[1])), deg_to_rad(float(b[2])), 7), "red", 0.05)
	p.paint("red", Pen.SCRAP, 0.35)   # the riveted laps between the rings of sheet
	for z: float in o["laps"]:
		var arc := _ring(z, R + 0.012, -1.0, 1.0, 6)
		for k in 6:
			var wide := Vector3(0, 0, 0.07)
			var mid: Vector3 = (arc[k] + arc[k + 1]) * 0.5
			p.quad(arc[k] - wide, arc[k + 1] - wide, arc[k + 1] + wide, arc[k] + wide, Vector3(mid.x, mid.y - AXIS, 0))
	p.paint("black", Pen.GEAR, 0.1)   # what carries it on the frame
	for z: float in [-4.6, -1.9, 0.8]:
		p.plate(Vector3(0, 0, z), Vector3.RIGHT, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(-0.58, 1.26), Vector2(0.58, 1.26), Vector2(0.50, 1.61), Vector2(0.0, 1.46), Vector2(-0.50, 1.61)]), [], -0.02, 0.02)

# The firebox: wrapper sheets with the stubs of the stay bolts, and the back plate with the fire hole, standing in the cab.
static func _firebox(p: Pen, o: Dictionary, rng: RandomNumberGenerator) -> void:
	var z0 := 3.3
	var z1 := 5.95
	for s: float in [-1.0, 1.0]:
		var top: Array = o["firebox"][0 if s < 0.0 else 1]   # heights along the ragged upper edge
		var sheet := PackedVector2Array([Vector2(z0, 1.05), Vector2(z1, 1.05)])
		for k in range(top.size() - 1, -1, -1):
			sheet.append(Vector2(lerpf(z0, z1, float(k) / (top.size() - 1)), top[k]))
		p.paint("red", Pen.SCRAP, 0.1)
		p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector3(s, 0, 0), sheet, [], 0.80, 0.82, "fr")
		p.paint("red", Pen.GEAR, 0.45)
		p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector3(s, 0, 0), sheet, [], 0.80, 0.82, "b")
		p.paint("steel", Pen.GEAR, 0.0, 0.3)
		for k in 4:   # stay bolts
			var z := z0 + 0.35 + k * 0.6
			var y := 1.24 + (k % 2) * 0.22
			p.box(Vector3(minf(s * 0.68, s * 0.80), y - 0.018, z - 0.018), Vector3(maxf(s * 0.68, s * 0.80), y + 0.018, z + 0.018), "x" if s > 0.0 else "X")
	p.paint("steel", Pen.GEAR, 0.2)
	p.box(Vector3(-0.80, 0.98, z0), Vector3(0.80, 1.06, z0 + 0.10))
	var plate := PackedVector2Array([Vector2(-0.80, 1.05), Vector2(0.80, 1.05), Vector2(0.86, 2.2)])
	for k in 7:
		plate.append(Vector2(0, 2.25) + Vector2.from_angle(PI * (k + 0.4) / 6.8) * Vector2(0.86, 0.80))
	plate.append(Vector2(-0.86, 2.2))
	var holes: Array = [Kit.round_rect(-0.24, 1.42, 0.24, 1.76, 0.10, 1), Kit.circle(Vector2(-0.42, 2.36), 0.07, 6), Kit.circle(Vector2(0.38, 2.55), 0.09, 6)]
	p.paint("black", Pen.SCRAP, 0.1)
	p.plate(Vector3(0, 0, z1), Vector3.RIGHT, Vector3.UP, Vector3.BACK, plate, holes, -0.02, 0.01)
	p.paint("steel", Pen.GEAR, 0.0, 0.4)
	Kit.frame(p, Vector3(0, 0, z1 + 0.01), Vector3.RIGHT, Vector3.UP, Vector3.BACK, holes[0], 0.05, 0.05, 0.03)
	for q: Array in [[-0.42, 2.36, 0.35], [0.38, 2.55, -0.5], [0.62, 1.9, 0.2]]:   # cut pipes that still stick out of it
		p.tube([Vector3(q[0], q[1], z1), Vector3(q[0], q[1], z1 + 0.16), Vector3(q[0], float(q[1]) + float(q[2]), z1 + 0.22 + rng.randf_range(0.0, 0.08))], 0.024, 4, true)

# ---- the cab: posts, arches and the sheets nobody has cut away yet
static func _cab(p: Pen, o: Dictionary, rng: RandomNumberGenerator) -> void:
	var z0 := CAB.x
	var z1 := CAB.y
	p.paint("boards", Pen.PLANK, 0.2)   # the footplate, planks missing
	for k in 7:
		if k == 4:
			continue
		p.box(Vector3(-CAB_X + 0.03 + k * 0.36, 1.33, 6.25 + (0.4 if k == 2 else 0.0)), Vector3(-CAB_X + 0.35 + k * 0.36, 1.38, z1 - rng.randf_range(0.02, 0.35)))
	p.paint("steel", Pen.GEAR, 0.1)
	for z: float in [z0 + 0.3, 7.2, z1 - 0.08]:
		p.box(Vector3(-CAB_X, 1.20, z - 0.05), Vector3(CAB_X, 1.33, z + 0.05))
	var spring := 3.42          # where the arches of the roof start
	for s: float in [-1.0, 1.0]:
		var stump: bool = s > 0.0
		p.paint("red", Pen.FRAME, 0.05)
		for k in 4:
			var z: float = [z0, 6.75, 8.0, z1][k]
			var top := spring
			if stump and k in [1, 2]:   # cut off on this side
				top = [0.0, 2.15, 1.75, 0.0][k]
			p.box(Vector3(minf(s * (CAB_X - 0.06), s * CAB_X), 1.2, z - 0.04), Vector3(maxf(s * (CAB_X - 0.06), s * CAB_X), top, z + 0.04), "y")
		p.box(Vector3(minf(s * (CAB_X - 0.06), s * CAB_X), spring - 0.07, z0), Vector3(maxf(s * (CAB_X - 0.06), s * CAB_X), spring, z1))
		var side: PackedVector2Array
		if stump:
			side = PackedVector2Array([Vector2(z0, 1.2), Vector2(z1 - 0.9, 1.2), Vector2(z1 - 1.0, 1.62), Vector2(7.2, 1.78), Vector2(6.7, 2.12), Vector2(6.3, 1.95), Vector2(z0, 2.2)])
		else:
			side = PackedVector2Array([Vector2(z0, 1.2), Vector2(z1, 1.2), Vector2(z1, 2.25), Vector2(8.0, 2.25), Vector2(8.0, spring - 0.1), Vector2(6.75, spring - 0.1), Vector2(6.75, 2.25), Vector2(z0, 2.25)])
		var holes: Array = [] if stump else [Kit.rect(6.95, 2.40, 7.8, 3.10), Parts.ragged(6.1, 1.62, 0.5, 0.35, 8, rng)]
		p.paint("green", Pen.BODY, 0.0)
		p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector3(s, 0, 0), side, holes, CAB_X - 0.012, CAB_X + 0.002, "frh")
		p.paint("steel", Pen.BODY, 0.35)
		p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector3(s, 0, 0), side, holes, CAB_X - 0.012, CAB_X, "b")
	# the front wall round the boiler: one window frame each side, the sheet between them gone
	p.paint("green", Pen.BODY, 0.1)
	p.plate(Vector3(0, 0, z0), Vector3.RIGHT, Vector3.UP, Vector3.FORWARD, PackedVector2Array([Vector2(-CAB_X, 1.35), Vector2(-0.92, 1.35), Vector2(-0.90, 2.9), Vector2(-0.70, 3.25), Vector2(-0.72, 3.55), Vector2(-CAB_X, spring)]), [Kit.rect(-1.20, 2.35, -0.97, 3.05)], -0.006, 0.006)
	# arches over the roof, one bent down; a last sheet on two of them
	var arcs := [Vector2(-CAB_X, spring), Vector2(-0.85, 3.66), Vector2(-0.3, 3.80), Vector2(0.3, 3.80), Vector2(0.85, 3.66), Vector2(CAB_X, spring)]
	for k in 4:
		var z: float = lerpf(z0, z1, k / 3.0)
		var path: Array = arcs.map(func(q: Vector2) -> Vector3: return Vector3(q.x, q.y, z))
		if k == 2:   # hangs from one side
			path = [path[0], path[1], path[2] + Vector3(0, -0.15, 0.05), Vector3(0.25, 3.22, z + 0.12), Vector3(0.45, 2.85, z + 0.2)]
		p.paint("red", Pen.FRAME, 0.15)
		p.tube(path, 0.032, 4, true)
	for k in 3:
		if k == 1:
			p.paint("steel", Pen.ROOF, 0.2)
			_roof_sheet(p, arcs[k], arcs[k + 1], z0, z0 + 0.95)
			continue
		p.paint("steel", Pen.ROOF, 0.1)
		_roof_sheet(p, arcs[k], arcs[k + 1], z0 - 0.05, z0 + (1.3 if k == 0 else 0.6))
	# two pipes that went through the roof
	p.paint("steel", Pen.GEAR, 0.0, 0.3)
	p.tube([Vector3(-0.95, 1.38, 6.2), Vector3(-0.95, 2.7, 6.18), Vector3(-0.90, 3.3, 6.35)], 0.03, 4, true)
	p.tube([Vector3(0.98, 1.38, 6.1), Vector3(1.0, 2.5, 6.12), Vector3(1.08, 2.85, 6.4)], 0.022, 4, true)
	p.lathe(Vector3(-1.02, 0, 8.55), Vector3.UP, Vector3.BACK, [Vector2(0.17, 1.38), Vector2(0.17, 1.82), Vector2(0.0, 1.84)], 7)   # the seat's drum

static func _roof_sheet(p: Pen, a: Vector2, b: Vector2, z0: float, z1: float) -> void:
	p.facet(Vector3(a.x, a.y + 0.035, a.x), Vector3(b.x, b.y + 0.035, b.x), z0, z1, Vector4(0, 0, 0, 0.05))
	p.facet(Vector3(b.x, b.y + 0.028, b.x), Vector3(a.x, a.y + 0.028, a.x), z0, z1, Vector4(0, 0, 0.05, 0))

# What lies in the grass round it, low enough to step over: [family, x, z, length, width, thickness, degrees].
static func _ground(p: Pen, o: Dictionary) -> void:
	var home := p.xf
	for q: Array in o["ground"]:
		p.paint(String(q[0]), Pen.SCRAP, 0.1)
		var l := float(q[3]) * 0.5
		var w := float(q[4]) * 0.5
		p.xf = home * Transform3D(Basis(Vector3.UP, deg_to_rad(float(q[6]))) * Basis(Vector3.BACK, 0.04), Vector3(q[1], -0.26 + float(q[5]) * 0.5 + 0.02, q[2]))
		if float(q[5]) > 0.12:   # a pipe
			p.tube([Vector3(0, 0, -l), Vector3(0, 0, l)], float(q[5]) * 0.5, 7)
			p.paint("black", Pen.HOLE)
			for e: float in [-1.0, 1.0]:
				p.lathe(Vector3.ZERO, Vector3(0, 0, e), Vector3.UP, [Vector2(float(q[5]) * 0.44, l - 0.01), Vector2(0.0, l - 0.01)], 7)
		else:   # a cut sheet or a bar: never a clean rectangle
			p.plate(Vector3.ZERO, Vector3.BACK, Vector3.RIGHT, Vector3.UP, PackedVector2Array([Vector2(-l, -w), Vector2(l * 0.8, -w), Vector2(l, -w * 0.3), Vector2(l * 0.9, w), Vector2(-l * 0.7, w * 0.92)]), [], -float(q[5]) * 0.5, float(q[5]) * 0.5, "fr")
		p.xf = home
