# What every wreck of the wagon graveyard (depot6_wrecks.gd) has in common: the underframe of the OLD SHORT TWO-AXLE stock (sole bars with W-irons,
# plain axle boxes under long leaf springs, headstocks with side buffers), walls put together board by board so that a lost one leaves a real
# hole, a plank floor, posts with a back, and a way to bend what is already drawn. Frame: +z along the wagon, x across, y from the rail head (m).
class_name Depot6WreckParts
extends RefCounted

const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Gear := preload("res://scripts/depot6/depot6_running_gear.gd")
const Kit := preload("res://scripts/depot6/depot6_loco_kit.gd")

const ROW := 0.15625      # one board; the shader draws its joints at the same step (rolling_photo.json board_m)
const SOLE := Vector2(1.03, 1.075)   # |x| of the sole bars: over the axle boxes, the body stands out over them on brackets
const SOLE_Y := Vector2(0.90, 1.15)
const BUFFER := 0.65      # from the headstock to the face of a buffer

# half = half length of the headstocks, axle = the axles before and behind the middle. o: "buffers" [-z -x, -z +x, +z -x, +z +x] 1 = still
# there, "coupling" [-z, +z], "gear" false = the axles have been taken away with all that held them.
static func chassis(p: Pen, o: Dictionary, half: float, axle: float) -> void:
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		p.paint("black", Pen.GEAR, 0.0)
		p.box(Vector3(minf(s * SOLE.x, s * SOLE.y), SOLE_Y.x, -half + 0.1), Vector3(maxf(s * SOLE.x, s * SOLE.y), SOLE_Y.y, half - 0.1), "yYzZ")
		p.box(Vector3(minf(s * SOLE.x, s * (SOLE.y + 0.05)), SOLE_Y.x - 0.012, -half + 0.1), Vector3(maxf(s * SOLE.x, s * (SOLE.y + 0.05)), SOLE_Y.x + 0.012, half - 0.1), "zZ")
		p.paint("black", Pen.GEAR, 0.15)
		p.box(Vector3(s * 0.32 - 0.04, 0.93, -half + 0.1), Vector3(s * 0.32 + 0.04, SOLE_Y.y, half - 0.1), "YzZ")
	for k in 5:
		var z := (k - 2) * (half - 0.35) / 2.35
		p.box(Vector3(-SOLE.x, 0.98, z - 0.04), Vector3(SOLE.x, SOLE_Y.y, z + 0.04), "xXY")
	var there: Array = o.get("buffers", [1, 1, 1, 1])
	for e in 2:
		var sz := -1.0 if e == 0 else 1.0
		p.paint("black", Pen.GEAR, 0.0)
		p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3(0, 0, sz), PackedVector2Array([Vector2(-1.30, 0.98), Vector2(-1.12, 0.87), Vector2(1.12, 0.87), Vector2(1.30, 0.98), Vector2(1.30, 1.21), Vector2(-1.30, 1.21)]), [], half - 0.10, half)
		for b in 2:
			var x := (-1.0 if b == 0 else 1.0) * Gear.BUFFER_X
			if int(there[e * 2 + b]) == 1:
				Gear.buffer(p, x, half, half + BUFFER, sz, x * sz > 0.0)
			else:  # sawn off: the flange and the black hole of its socket
				p.paint("steel", Pen.GEAR, 0.1)
				p.lathe(Vector3(x, Gear.BUFFER_Y, 0), Vector3(0, 0, sz), Vector3.UP, [Vector2(0.17, half), Vector2(0.17, half + 0.03), Vector2(0.10, half + 0.03)], 6)
				p.paint("black", Pen.HOLE)
				p.lathe(Vector3(x, Gear.BUFFER_Y, 0), Vector3(0, 0, sz), Vector3.UP, [Vector2(0.10, half + 0.02), Vector2(0.0, half + 0.02)], 6)
		if int((o.get("coupling", [1, 1]) as Array)[e]) == 1:
			Gear.coupling(p, half, sz, 0.08 * sz)
	if not o.get("gear", true):
		return
	for h: float in [-1.0, 1.0]:
		axle_set(p, h * axle)
		Gear._brakes(p, -h, -axle)
	p.paint("steel", Pen.GEAR, 0.1)
	p.lathe(Vector3(0.62, 0.80, -0.35), Vector3.BACK, Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.15, 0.0), Vector2(0.15, 0.36), Vector2(0.03, 0.40), Vector2(0.03, 0.75)], 6)
	p.tube([Vector3(0.62, 0.80, 0.40), Vector3(-0.30, 0.76, 0.40)], 0.028, 4, true)
	for h: float in [-1.0, 1.0]:
		p.tube([Vector3(0.10 * h, 0.77, 0.40), Vector3(0.10 * h, 0.44, h * (axle - 0.55))], 0.018, 3)

# One axle: the wheels and, on each side, the W-iron that guides the axle box, the box with its lid, the long spring and its hangers.
static func axle_set(p: Pen, z: float) -> void:
	Gear.wheelset(p, z)
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		var at := Vector3(0, 0, z)
		p.paint("steel", Pen.GEAR, 0.05)
		var stay := PackedVector2Array([Vector2(0.235, 0.52), Vector2(0.49, 0.98), Vector2(0.235, 0.98)])
		p.plate(at, Vector3.BACK, Vector3.UP, out, PackedVector2Array([Vector2(-0.64, 1.10), Vector2(-0.60, 1.0), Vector2(-0.235, 0.29), Vector2(-0.165, 0.29), Vector2(-0.165, 0.68), Vector2(0.165, 0.68),
			Vector2(0.165, 0.29), Vector2(0.235, 0.29), Vector2(0.60, 1.0), Vector2(0.64, 1.10)]), [stay, Kit.flip(stay)], 1.012, 1.028)
		p.box(Vector3(minf(s * 1.01, s * 1.04), 0.25, z - 0.25), Vector3(maxf(s * 1.01, s * 1.04), 0.29, z + 0.25))   # ties the two horns
		p.paint("steel", Pen.GEAR, 0.0)
		p.box(Vector3(minf(s * 0.93, s * 1.15), 0.33, z - 0.15), Vector3(maxf(s * 0.93, s * 1.15), 0.62, z + 0.15))
		p.paint("black", Pen.GEAR, 0.1)
		p.box(Vector3(minf(s * 1.15, s * 1.18), 0.36, z - 0.11), Vector3(maxf(s * 1.15, s * 1.18), 0.57, z + 0.11), "x" if s > 0.0 else "X")
		p.paint("steel", Pen.GEAR, 0.0, 0.2)
		Kit.leaf_spring(p, Vector3(s * 1.09, 0.64, z), Vector3.BACK, Vector3.UP, out, 0.62, 4, 0.022, 0.085, 0.06)
		p.box(Vector3(s * 1.09 - 0.055, 0.615, z - 0.05), Vector3(s * 1.09 + 0.055, 0.75, z + 0.05), "y")   # the buckle
		for t: float in [-0.62, 0.62]:
			p.tube([Vector3(s * 1.10, 0.93, z + t * 1.10), Vector3(s * 1.09, 0.76, z + t)], 0.025, 3)

# ---- walls of boards
# Cuts [a, b] out of the pieces of one board. A piece = [from, to, how far the top corner lies off at each end]: broken ends are slanted.
static func cut(pieces: Array, a: float, b: float, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for q: Array in pieces:
		if b <= q[0] or a >= q[1]:
			out.append(q)
			continue
		if a > float(q[0]) + 0.08:
			out.append([q[0], a, q[2], rng.randf_range(-0.09, 0.09)])
		if b < float(q[1]) - 0.08:
			out.append([b, q[1], rng.randf_range(-0.09, 0.09), q[3]])
	return out

# A wall of horizontal boards: at + du * u + UP * y, its outer face looks along `out`. spans = where it has boards when whole, bays = the lines
# of the posts; holes = [u0, u1, y0, y1]; `lost` = share of the lengths between two posts that have gone on their own.
static func boards(p: Pen, at: Vector3, du: Vector3, out: Vector3, spans: Array, rows: Vector2i, bays: Array, holes: Array, lost: float, rng: RandomNumberGenerator, thick := 0.045, inside := 0.35) -> void:
	var up := Vector3.UP
	var wall: Array = []
	for r in range(rows.x, rows.y):
		var y := (r + 0.5) * ROW
		var pieces: Array = spans.map(func(q: Array) -> Array: return [q[0], q[1], 0.0, 0.0])
		for h: Array in holes:
			if y > float(h[2]) and y < float(h[3]):
				pieces = cut(pieces, float(h[0]) - rng.randf_range(0.0, 0.22), float(h[1]) + rng.randf_range(0.0, 0.22), rng)
		for k in bays.size() - 1:
			if rng.randf() < lost:
				var whole := rng.randf() < 0.5
				pieces = cut(pieces, float(bays[k]) + (0.0 if whole else rng.randf_range(0.1, 0.9)), float(bays[k + 1]), rng)
		wall.append(pieces)
	for i in wall.size():
		var y0 := (rows.x + i) * ROW + 0.004
		var y1 := (rows.x + i + 1) * ROW - 0.004
		for q: Array in wall[i]:
			var a := at + du * float(q[0]) + up * y0
			var b := at + du * float(q[1]) + up * y0
			var c := at + du * (float(q[1]) + float(q[3])) + up * y1
			var d := at + du * (float(q[0]) + float(q[2])) + up * y1
			var back := -out * thick
			p.paint("boards", Pen.BODY, 0.0)
			p.quad(a, b, c, d, out)
			p.paint("boards", Pen.BODY, inside)
			p.quad(a + back, b + back, c + back, d + back, -out)
			p.paint("boards", Pen.PLANK, 0.1)
			if i == 0 or wall[i - 1] != wall[i]:
				p.quad(a, b, b + back, a + back, -up)
			if i == wall.size() - 1 or wall[i + 1] != wall[i]:
				p.quad(d, c, c + back, d + back, up)
			if float(q[2]) != 0.0:
				p.quad(a, d, d + back, a + back, -du)
			if float(q[3]) != 0.0:
				p.quad(b, c, c + back, b + back, du)

# A pressed post with a back, for walls one can see through.
static func post(p: Pen, a: Vector3, b: Vector3, out: Vector3, crown: float, deep: float, dirt := 0.0) -> void:
	p.paint("red", Pen.FRAME, dirt)
	p.hat(a, b, out, crown, deep, 0.0)
	var across := (b - a).normalized().cross(out).normalized() * (crown + 0.012)
	p.quad(a - across, b - across, b + across, a + across, -out)

# One plank or bar between two points; wide lies across it as level as it can.
static func plank(p: Pen, a: Vector3, b: Vector3, wide: float, thick: float) -> void:
	var way := (b - a).normalized()
	var side := way.cross(Vector3.UP)
	side = Vector3.RIGHT if side.length() < 0.01 else side.normalized()
	var home := p.xf
	p.xf = home * Transform3D(Basis(side, side.cross(way), -way), (a + b) * 0.5)
	p.box(Vector3(-wide * 0.5, -thick * 0.5, -a.distance_to(b) * 0.5), Vector3(wide * 0.5, thick * 0.5, a.distance_to(b) * 0.5))
	p.xf = home

# A floor of planks laid across, `half_x` wide, from -half_z to half_z. gone = [z0, z1] stretches; single = every plank is a solid of its own.
static func floor_planks(p: Pen, half_x: float, half_z: float, y: Vector2, gone: Array, lost: float, rng: RandomNumberGenerator, single := false, dirt := 0.2) -> void:
	var n := roundi(half_z * 2.0 / 0.22)
	var step := half_z * 2.0 / n
	var left: Array[bool] = []
	for k in n:
		var z := -half_z + (k + 0.5) * step
		left.append(rng.randf() >= lost and not gone.any(func(g: Array) -> bool: return z > float(g[0]) and z < float(g[1])))
	var home := p.xf
	var from := -1
	for k in n + 1:
		var is_there: bool = k < n and left[k]
		if single and is_there:
			p.paint("boards", Pen.PLANK, dirt + rng.randf_range(-0.15, 0.25))
			p.xf = home * Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(-0.02, 0.02), 0)), Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.012, 0.0), -half_z + (k + 0.5) * step))
			var free := k == 0 or k == n - 1 or not left[k - 1] or not left[k + 1]
			p.box(Vector3(-half_x, y.x, -step * 0.5 + 0.007), Vector3(half_x, y.y, step * 0.5 - 0.007), "" if free else "zZ")
			p.xf = home
		elif not single:
			if is_there and from < 0:
				from = k
			elif not is_there and from >= 0:
				p.paint("boards", Pen.PLANK, dirt)
				p.box(Vector3(-half_x, y.x, -half_z + from * step), Vector3(half_x, y.y, -half_z + k * step), "xX")
				from = -1

# Moves every point drawn since `from` by `f` and turns the flat normals after it: bent sheets, posts and rails.
static func warp(p: Pen, from: int, f: Callable) -> void:
	for i in range(from, p.v.size(), 3):
		var old := p.n[i]
		for k in 3:
			p.v[i + k] = f.call(p.v[i + k])
		var g := (p.v[i + 1] - p.v[i]).cross(p.v[i + 2] - p.v[i])
		if g.length_squared() < 1e-14:
			continue
		g = -g.normalized()
		for k in 3:
			p.n[i + k] = g if g.dot(old) > -0.2 else -g

# A ragged ring round (u, v): what the rust has eaten through.
static func ragged(u: float, v: float, w: float, h: float, n: int, rng: RandomNumberGenerator) -> PackedVector2Array:
	var out := PackedVector2Array()
	var turn := rng.randf_range(0.0, 1.0)
	for k in n:
		var t := TAU * (k + turn) / n
		var r := rng.randf_range(0.6, 1.0)
		out.append(Vector2(u + cos(t) * w * 0.5 * r, v + sin(t) * h * 0.5 * r))
	return out
