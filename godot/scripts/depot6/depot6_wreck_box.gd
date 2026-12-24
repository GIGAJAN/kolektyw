# A dead covered wagon of the graveyard: the short two-axle kind of before the war. Boards behind a frame of posts and braces, many of them lost
# (one sees the far wall and the ground through the holes), doors torn off, hanging or fallen inside, a sheet roof on bare ribs with holes, or
# one half of it fallen in on its eave. What is gone where: data/depot6/wrecks.json. Frame: +z along, x across, y from the rail head (m).
class_name Depot6WreckBox
extends RefCounted

const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Parts := preload("res://scripts/depot6/depot6_wreck_parts.gd")

const END := 4.45
const AXLE := 2.6
const BOARD_X := 1.37
const POST_X := 1.435
const ROWS := Vector2i(8, 20)     # boards from 1.25 to 3.125 m
const EAVE := 3.125
const POSTS := [0.98, 2.69, 4.37]  # the shader has them too (post_from, post_m)
const END_BOARD := 4.35
const END_POST := 0.5
const SHEET := 1.5                 # one sheet of the roof, six in a row
const ARC := [Vector2(0.0, 3.46), Vector2(0.55, 3.425), Vector2(1.08, 3.32), Vector2(1.47, 3.15)]

static func draw(p: Pen, o: Dictionary, rng: RandomNumberGenerator) -> void:
	Parts.chassis(p, o, END, AXLE)
	var body := p.v.size()
	p.paint("boards", Pen.PLANK, 0.35)
	Parts.floor_planks(p, 1.33, END_BOARD - 0.02, Vector2(1.16, 1.215), o["floor"], 0.04, rng, false, 0.35)
	var holes: Array = o["holes"]
	for w in 2:
		_side(p, o, w, holes.filter(func(h: Array) -> bool: return int(h[0]) == w).map(func(h: Array) -> Array: return h.slice(1)), rng)
	for w in 2:
		_end(p, o, w, holes.filter(func(h: Array) -> bool: return int(h[0]) == w + 2).map(func(h: Array) -> Array: return h.slice(1)), rng)
	for h in 2:
		_roof_half(p, String((o["roof"] as Array)[h]), -1.0 if h == 0 else 1.0, rng)
	for k in int(o.get("litter", 4)):  # boards that have fallen in
		p.paint("boards", Pen.PLANK, rng.randf_range(0.0, 0.4))
		var a := Vector3(rng.randf_range(-1.0, 1.0), 1.24 + 0.03 * k, rng.randf_range(-3.6, 3.6))
		var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.4, 0.9)
		var b := Vector3(clampf(a.x + way.x, -1.2, 1.2), a.y + (0.0 if rng.randf() < 0.6 else 0.35), clampf(a.z + way.y, -4.0, 4.0))
		Parts.plank(p, a, b, 0.14, 0.03)
	var lean: Array = o.get("lean", [0.0, 0.0])   # the frame has racked: m at the eaves, across and along
	Parts.warp(p, body, func(q: Vector3) -> Vector3: return q + Vector3(float(lean[0]), 0.0, float(lean[1])) * maxf(q.y - 1.2, 0.0) / (EAVE - 1.2))

static func _side(p: Pen, o: Dictionary, w: int, holes: Array, rng: RandomNumberGenerator) -> void:
	var s := -1.0 if w == 0 else 1.0
	var out := Vector3(s, 0, 0)
	var at := Vector3(s * BOARD_X, 0, 0)
	for h: float in [-1.0, 1.0]:
		var bays := [0.98, 2.69, 4.37] if h > 0.0 else [-4.37, -2.69, -0.98]
		Parts.boards(p, at, Vector3.BACK, out, [[bays[0], bays[2]]], ROWS, bays, holes, float(o["lost"]), rng)
		for k in 3:
			var z: float = h * float(POSTS[k])
			var bent := Vector3.ZERO
			for q: Array in o.get("bent", []):   # a post kicked out of line: side, which, m at its foot
				if int(q[0]) == w and int(q[1]) == (k if h > 0.0 else -k - 1):
					bent = Vector3(s * float(q[2]), 0, float(q[2]) * 0.6)
			Parts.post(p, Vector3(s * BOARD_X, 1.22, z) + bent, Vector3(s * BOARD_X, EAVE - 0.02, z), out, 0.045, POST_X - BOARD_X, 0.0)
			# the bracket that carries the side out over the sole bar
			p.paint("red", Pen.GEAR, 0.2)
			p.plate(Vector3(0, 0, z), out, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(1.07, 0.93), Vector2(1.36, 1.12), Vector2(1.07, 1.12)]), [], -0.01, 0.01)
		for k in 2:   # a brace in each bay, falling away from the door
			if not (o.get("braces", []) as Array).has(float((w * 2 + (0 if h < 0.0 else 1)) * 2 + k)):
				Parts.post(p, Vector3(s * (BOARD_X + 0.002), EAVE - 0.05, h * (float(POSTS[k]) + 0.07)), Vector3(s * (BOARD_X + 0.002), 1.27, h * (float(POSTS[k + 1]) - 0.07)), out, 0.03, 0.045)
	# top rail and bottom rail
	p.paint("red", Pen.FRAME, 0.15)
	p.box(Vector3(minf(s * 1.33, s * POST_X), EAVE - 0.03, -END), Vector3(maxf(s * 1.33, s * POST_X), EAVE + 0.045, END))
	p.box(Vector3(minf(s * 1.30, s * POST_X), 1.115, -END), Vector3(maxf(s * 1.30, s * POST_X), 1.25, END))
	# the rail of the door
	p.paint("steel", Pen.GEAR, 0.0, 0.2)
	p.box(Vector3(minf(s * POST_X, s * 1.475), 3.045, -1.05), Vector3(maxf(s * POST_X, s * 1.475), 3.085, 3.0), "x" if s > 0.0 else "X")
	_door(p, String((o["doors"] as Array)[w]), s, rng)
	for q: Array in o.get("loose", []):   # a board off its bolts at one end: side, z from, z to, height, how far out, how far down
		if int(q[0]) == w:
			p.paint("boards", Pen.PLANK, 0.1)
			var a := Vector3(s * (POST_X + 0.02), float(q[3]), float(q[1]))
			var b := Vector3(s * (POST_X + 0.02 + float(q[4])), float(q[3]) - float(q[5]), float(q[2]))
			var up := Vector3(0, 0.14, 0)
			for f: float in [0.0, 1.0]:
				p.quad(a - out * 0.035 * f, b - out * 0.035 * f, b + up - out * 0.035 * f, a + up - out * 0.035 * f, out * (1.0 - 2.0 * f))
			p.quad(a + up, b + up, b + up - out * 0.035, a + up - out * 0.035, Vector3.UP)
			p.quad(a, b, b - out * 0.035, a - out * 0.035, Vector3.DOWN)

# The sliding door: boards in a steel frame. shut, open (slid aside), ajar, hang (by one roller), in (fallen into the wagon), gone.
static func _door(p: Pen, state: String, s: float, rng: RandomNumberGenerator) -> void:
	if state == "gone":
		return
	var home := p.xf
	var top := Vector3(s * 1.48, 3.05, {"open": 1.98, "ajar": 0.75, "hang": 1.30}.get(state, 0.0))
	var turn := Basis.IDENTITY
	if state == "hang":
		top += Vector3(0, 0, 0.95)
		turn = Basis(Vector3.RIGHT, -0.17) * Basis(Vector3.BACK, -s * 0.05)
		p.xf = home * Transform3D(turn, top) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.95))
	elif state == "in":
		p.xf = home * Transform3D(Basis(Vector3.UP, 0.16) * Basis(Vector3.BACK, s * 1.12), Vector3(-s * 0.62, 2.0, 0.25))
	else:
		p.xf = home * Transform3D(Basis(Vector3.RIGHT, rng.randf_range(-0.015, 0.015)), top)
	var out := Vector3(s, 0, 0)
	for k in 11:
		if state != "shut" and rng.randf() < 0.16:
			continue
		var y := -1.86 + k * 0.165
		p.paint("boards", Pen.PLANK, rng.randf_range(-0.05, 0.25))
		var a := Vector3(0, y, -0.96)
		var b := Vector3(0, y, 0.96)
		var up := Vector3(0, 0.152, 0)
		p.quad(a, b, b + up, a + up, out)
		p.quad(a - out * 0.03, b - out * 0.03, b + up - out * 0.03, a + up - out * 0.03, -out)
		p.quad(a + up, b + up, b + up - out * 0.03, a + up - out * 0.03, Vector3.UP)
	p.paint("red", Pen.FRAME, 0.1)
	var x: Array[float] = [minf(0.0, s * 0.022), maxf(0.0, s * 0.022)]
	for z: float in [-0.96, -0.32, 0.32, 0.96]:
		p.box(Vector3(x[0] - 0.03 * float(s > 0.0), -1.88, z - 0.035), Vector3(x[1] + 0.03 * float(s < 0.0), 0.0, z + 0.035), "yY")
	for y: float in [-1.88, -0.06]:
		p.box(Vector3(x[0], y, -0.99), Vector3(x[1], y + 0.07, 0.99))
	p.paint("steel", Pen.GEAR, 0.0, 0.3)
	for z: float in [-0.72, 0.72]:   # rollers
		p.box(Vector3(-0.015, -0.02, z - 0.05), Vector3(0.015, 0.09, z + 0.05))
	p.xf = home

static func _end(p: Pen, o: Dictionary, w: int, holes: Array, rng: RandomNumberGenerator) -> void:
	var sz := -1.0 if w == 0 else 1.0
	var out := Vector3(0, 0, sz)
	Parts.boards(p, Vector3(0, 0, sz * END_BOARD), Vector3.RIGHT, out, [[-1.33, 1.33]], ROWS, [-1.33, -END_POST, END_POST, 1.33], holes, float(o["lost"]), rng)
	if not (o.get("gable", []) as Array).has(float(w)):
		var top := PackedVector2Array([Vector2(-1.34, EAVE), Vector2(1.34, EAVE)])
		for k in range(ARC.size() - 2, -1, -1):
			top.append(ARC[k] - Vector2(0, 0.02))
		for k in range(1, ARC.size() - 1):
			top.append(Vector2(-ARC[k].x, ARC[k].y - 0.02))
		p.paint("boards", Pen.BODY, 0.15)
		p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, out, top, [], END_BOARD - 0.045, END_BOARD, "fb")
	for x: float in [-END_POST, END_POST]:
		Parts.post(p, Vector3(x, 1.2, sz * END_BOARD), Vector3(x, 3.36, sz * END_BOARD), out, 0.045, END - END_BOARD)
	p.paint("red", Pen.FRAME, 0.05)
	for s: float in [-1.0, 1.0]:
		p.box(Vector3(minf(s * 1.32, s * POST_X), 1.2, minf(sz * (END_BOARD - 0.05), sz * END)), Vector3(maxf(s * 1.32, s * POST_X), EAVE, maxf(sz * (END_BOARD - 0.05), sz * END)), "yY")
	p.box(Vector3(-1.32, 1.12, minf(sz * END_BOARD, sz * END)), Vector3(1.32, 1.25, maxf(sz * END_BOARD, sz * END)))
	p.box(Vector3(-1.32, EAVE - 0.03, minf(sz * END_BOARD, sz * (END - 0.03))), Vector3(1.32, EAVE + 0.04, maxf(sz * END_BOARD, sz * (END - 0.03))))
	p.paint("steel", Pen.GEAR, 0.0, 0.5)
	p.tube([Vector3(sz * 1.05, 1.6, sz * END_BOARD), Vector3(sz * 1.05, 1.62, sz * (END + 0.05)), Vector3(sz * 1.05, 2.3, sz * (END + 0.05)), Vector3(sz * 1.05, 2.32, sz * END_BOARD)], 0.013, 3)

# One half of the roof, six sheets: 1 = lies, u = a corner torn up by the wind, p = the sheet is gone and some boards under it are left,
# 0 = only ribs, f = fallen in: it hangs from the eave, its ridge edge down inside the wagon.
static func _roof_half(p: Pen, state: String, s: float, rng: RandomNumberGenerator) -> void:
	var home := p.xf
	var arc: Array[Vector3] = [Vector3(0, ARC[0].y, 0)]
	for k in range(1, ARC.size()):
		arc.append(Vector3(s * ARC[k].x, ARC[k].y, s * (absf(arc[-1].z) + ARC[k].distance_to(ARC[k - 1]))))
	var last := arc.size() - 1
	var hinge := Vector3(s * ARC[last].x, ARC[last].y, 0)
	var fallen := home * Transform3D(Basis(Vector3.BACK, s * rng.randf_range(0.86, 0.98)), hinge) * Transform3D(Basis.IDENTITY, -hinge)
	for k in state.length():
		var z0 := -3.0 * SHEET + k * SHEET
		var z1 := z0 + SHEET
		var c := state[k]
		if c == "f":
			p.xf = fallen
		var lift := 0.0
		if c == "u":
			lift = rng.randf_range(0.16, 0.30)
		for i in last:
			if c in ["1", "u", "f"]:
				var up := Vector4(rng.randf_range(-0.02, 0.01), 0, 0, lift if i == last - 1 else 0.0) if i > 0 else Vector4.ZERO
				var under := Vector4(up.y, up.x, up.w, up.z)
				p.paint("steel", Pen.ROOF, 0.05)
				if s > 0.0:
					p.facet(arc[i], arc[i + 1], z0 - 0.02, z1, up)
				else:
					p.facet(arc[i + 1], arc[i], z0 - 0.02, z1, under)
				p.paint("steel", Pen.ROOF, 0.45)
				var drop := Vector4(-0.008, -0.008, -0.008, -0.008)
				if s > 0.0:
					p.facet(arc[i + 1], arc[i], z0 - 0.02, z1, under + drop)
				else:
					p.facet(arc[i], arc[i + 1], z0 - 0.02, z1, up + drop)
			elif c == "p":
				for j in 2:
					if rng.randf() < 0.45:
						continue
					p.paint("boards", Pen.PLANK, rng.randf_range(0.0, 0.35))
					var a := arc[i].lerp(arc[i + 1], 0.25 + 0.5 * j)
					Parts.plank(p, Vector3(a.x, a.y - 0.02, z0 + rng.randf_range(-0.05, 0.3)), Vector3(a.x, a.y - 0.02, z1 + rng.randf_range(-0.4, 0.05)), 0.2, 0.025)
		for z: float in [z0, (z0 + z1) * 0.5] if c in ["0", "p"] else ([z0] if k > 0 else [z0 + 0.04]):
			_rib(p, arc, z, c != "1")
		if k == state.length() - 1:
			_rib(p, arc, z1 - 0.04, false)
		if c in ["0", "p"] and rng.randf() < 0.8:   # a purlin, some broken off short
			p.paint("boards", Pen.PLANK, 0.2)
			var a: Vector3 = arc[2 if rng.randf() < 0.5 else 1]
			p.box(Vector3(a.x - 0.03, a.y - 0.075, z0), Vector3(a.x + 0.03, a.y - 0.02, z1 - (0.0 if rng.randf() < 0.6 else rng.randf_range(0.3, 0.9))))
		p.xf = home
	# the eave: the edge of the sheet folded down
	for k in state.length():
		if state[k] == "1":
			var x: float = s * (ARC[last].x + 0.004)
			var z0 := -3.0 * SHEET + k * SHEET
			p.paint("steel", Pen.ROOF, 0.25)
			for f: float in [s, -s]:
				p.quad(Vector3(x, 3.15, z0), Vector3(x, 3.15, z0 + SHEET), Vector3(x, 3.09, z0 + SHEET), Vector3(x, 3.09, z0), Vector3(f, 0, 0))

static func _rib(p: Pen, arc: Array[Vector3], z: float, top: bool) -> void:
	p.paint("red", Pen.FRAME, 0.25)
	for i in arc.size() - 1:
		var a := Vector3(arc[i].x, arc[i].y - 0.012, z)
		var b := Vector3(arc[i + 1].x, arc[i + 1].y - 0.012, z)
		var h := Vector3(0, 0, 0.025)
		var d := Vector3(0, -0.055, 0)
		p.quad(a - h + d, b - h + d, b + h + d, a + h + d, Vector3.DOWN)
		for f: float in [-1.0, 1.0]:
			p.quad(a + h * f, b + h * f, b + h * f + d, a + h * f + d, Vector3(0, 0, f))
		if top:
			p.quad(a - h, b - h, b + h, a + h, Vector3.UP)
