# The open wagon of depot 6: a Soviet four-axle gondola (полувагон) drawn from its real parts. Pressed sheets between seven tapering hat posts a
# side, a heavy rim round the top (bent here and there), ribbed ends with a ladder and steps, seven pairs of unloading flaps with their latches and
# torsion bars under the floor, 18-100 bogies (depot6_running_gear.gd). It is hollow: floor, inner sheets with the weld seams of the posts, and a
# heap of scrap that never reaches the rim. One mesh with one material per variant; what differs is in data/depot6/gondola.json, the numbers on the
# sides come from tools/bake_wagon_marks.py. Frame: +z along the wagon (the ladder end), x across, y from the rail head (m).
class_name Depot6Gondola
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Gear := preload("res://scripts/depot6/depot6_running_gear.gd")

const END := 6.4
const SILL := 1.12         # lower edge of the bottom rail
const FLOOR := 1.24
const TOP := 3.0
const SHEET_X := 1.40      # outer face of the side sheets
const POST_X := 1.48
const INNER_X := 1.36
const BAY := 1.6           # posts at 0, +-1.6, +-3.2, +-4.8; the shader has it too (rolling_photo.json post_m)
const RAIL := Vector2(1.12, 1.30)   # the bottom rail
const RIM := Vector2(2.85, 3.0)
const END_SHEET := 6.29    # the end walls' sheets, behind their ribs
const RIM_SHAPE := [Vector2(1.36, 2.86), Vector2(1.46, 2.85), Vector2(1.488, 2.88), Vector2(1.488, 2.97), Vector2(1.46, 2.998), Vector2(1.36, 2.998), Vector2(1.335, 2.96), Vector2(1.335, 2.89)]

static var _cache := {}

static func cfg() -> Dictionary:
	return GameData.load_data("depot6/gondola")

# {mesh, tris, radius} of variant i (wrapped).
static func model(i: int) -> Dictionary:
	var list: Array = cfg()["variants"]
	i = posmod(i, list.size())
	if _cache.has(i):
		return _cache[i]
	var o: Dictionary = list[i]
	var p := Pen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(o["seed"])
	for s: float in [-1.0, 1.0]:
		_side(p, o, s, rng)
	for s: float in [-1.0, 1.0]:
		_end(p, o, s)
	_inside(p)
	_heap(p, float(o["heap"]), rng)
	_underframe(p, o)
	for h: float in [-1.0, 1.0]:
		Gear.bogie(p, h * float(cfg()["bogieAt"]), 1.0)
	var m := Depot6RollingLook.material("open")
	var marks := load(Depot6RollingLook.TEX + String(o["marks"]) + ".png")
	m.set_shader_parameter("has_marks", true)
	m.set_shader_parameter("marks", marks)
	m.set_shader_parameter("marks2", marks)
	var far := 0.0
	for q in p.v:
		far = maxf(far, q.length())
	var out := {"mesh": p.mesh(m), "tris": p.tris(), "radius": far}
	_cache[i] = out
	return out

# ---- a long side
static func _side(p: Pen, o: Dictionary, s: float, rng: RandomNumberGenerator) -> void:
	var out := Vector3(s, 0, 0)
	p.letters = true
	for bay in 8:
		var bulge := 0.0
		for b: Array in o["bulged"]:
			if float(b[0]) == s and int(b[1]) == bay:
				bulge = float(b[2])
		var z0 := -END + bay * BAY + 0.05
		_pan(p, s, z0, z0 + BAY - 0.10, RAIL.y, 2.06, 0.022, bulge, rng)
		_pan(p, s, z0, z0 + BAY - 0.10, 2.06, RIM.x + 0.01, 0.022, bulge * 0.7, rng)
	p.paint("red", Pen.FRAME)
	for k in range(-3, 4):
		p.hat(Vector3(s * SHEET_X, RAIL.y - 0.02, k * BAY), Vector3(s * SHEET_X, RIM.x + 0.01, k * BAY), out, 0.065, POST_X - SHEET_X, 0.04, Vector2(0.045, 0.05))
	for h: float in [-1.0, 1.0]:  # corner posts: an angle round the corner
		p.box(Vector3(minf(s * 1.33, s * 1.462), RAIL.y - 0.02, h * (END - 0.055) - 0.055), Vector3(maxf(s * 1.33, s * 1.462), RIM.x + 0.01, h * (END - 0.055) + 0.055), "yY")
	# the bottom rail: an angle, its upper leg slanted so that rain runs off
	p.quad(Vector3(s * 1.47, RAIL.x, -END), Vector3(s * 1.47, RAIL.x, END), Vector3(s * 1.47, RAIL.y - 0.03, END), Vector3(s * 1.47, RAIL.y - 0.03, -END), out)
	p.quad(Vector3(s * 1.47, RAIL.y - 0.03, -END), Vector3(s * 1.47, RAIL.y - 0.03, END), Vector3(s * SHEET_X, RAIL.y + 0.01, END), Vector3(s * SHEET_X, RAIL.y + 0.01, -END), out + Vector3.UP)
	p.quad(Vector3(s * 1.47, RAIL.x, -END), Vector3(s * 1.47, RAIL.x, END), Vector3(s * 1.34, RAIL.x, END), Vector3(s * 1.34, RAIL.x, -END), Vector3.DOWN)
	p.letters = false
	_rim(p, o, s)

# A sheet with one shallow pressed panel. bulge = m a load has pushed it out in the middle (never as far as the posts).
static func _pan(p: Pen, s: float, z0: float, z1: float, y0: float, y1: float, relief: float, bulge: float, rng: RandomNumberGenerator) -> void:
	var out := Vector3(s, 0, 0)
	var edge := 0.085
	var slope := 0.04
	var ring := func(inset: float, x: float) -> Array[Vector3]:
		return [Vector3(s * x, y0 + inset, z0 + inset), Vector3(s * x, y0 + inset, z1 - inset), Vector3(s * x, y1 - inset, z1 - inset), Vector3(s * x, y1 - inset, z0 + inset)]
	var a: Array[Vector3] = ring.call(0.0, SHEET_X)
	var b: Array[Vector3] = ring.call(edge, SHEET_X)
	var c: Array[Vector3] = ring.call(edge + slope, SHEET_X + relief)
	var mid := (y0 + y1) * 0.5
	for i in 4:
		var j := (i + 1) % 4
		p.paint("red", Pen.BODY)
		p.quad(a[i], a[j], b[j], b[i], out)
		p.paint("red", Pen.BODY, 0.28 if i == 0 else 0.08)
		var side := (b[i] + b[j]) * 0.5 - Vector3(s * SHEET_X, mid, (z0 + z1) * 0.5)
		p.quad(b[i], b[j], c[j], c[i], out + side.normalized())
	p.paint("red", Pen.BODY)
	if bulge == 0.0:
		p.quad(c[0], c[1], c[2], c[3], out)
		return
	var top := Vector3(s * (SHEET_X + relief + bulge), mid + rng.randf_range(-0.08, 0.08), (z0 + z1) * 0.5 + rng.randf_range(-0.2, 0.2))
	for i in 4:
		p.tri(c[i], c[(i + 1) % 4], top, out)

# The heavy tube round the top, bent where the grab of a crane has hit it.
static func _rim(p: Pen, o: Dictionary, s: float) -> void:
	var line: Array[Vector3] = [Vector3(-END, 0, 0)]   # z, m inwards, m down
	var bent: Array = (o["rim"] as Array).filter(func(r: Array) -> bool: return float(r[0]) == s)
	for r: Array in bent:
		line.append_array([Vector3(float(r[1]) - float(r[2]), 0, 0), Vector3(float(r[1]) - float(r[2]) * 0.25, r[3], r[4]), Vector3(float(r[1]) + float(r[2]) * 0.35, float(r[3]) * 0.7, float(r[4]) * 0.8), Vector3(float(r[1]) + float(r[2]), 0, 0)])
	line.append(Vector3(END, 0, 0))
	for k in line.size() - 1:
		for i in RIM_SHAPE.size():
			var a: Vector2 = RIM_SHAPE[i]
			var b: Vector2 = RIM_SHAPE[(i + 1) % RIM_SHAPE.size()]
			p.paint("red", Pen.FRAME, 0.35 if i == 0 else 0.0)
			var q: Array[Vector3] = []
			for e: Vector3 in [line[k], line[k + 1]]:
				q.append(Vector3(s * (a.x - e.y), a.y - e.z, e.x))
				q.append(Vector3(s * (b.x - e.y), b.y - e.z, e.x))
			p.quad(q[0], q[1], q[3], q[2], Vector3(s * (b.y - a.y), -(b.x - a.x), 0))
	for h: float in [-1.0, 1.0]:
		var face := PackedVector2Array(RIM_SHAPE)
		p.plate(Vector3.ZERO, Vector3(s, 0, 0), Vector3.UP, Vector3(0, 0, h), face, [], 0.0, END, "f")

# ---- an end wall: sheet behind horizontal ribs, steps and grab irons at the corners; +z has the ladder
static func _end(p: Pen, o: Dictionary, sz: float) -> void:
	var out := Vector3(0, 0, sz)
	var z := sz * END_SHEET
	p.paint("red", Pen.BODY)
	p.quad(Vector3(-1.35, SILL, z), Vector3(1.35, SILL, z), Vector3(1.35, RIM.x + 0.02, z), Vector3(-1.35, RIM.x + 0.02, z), out)
	p.quad(Vector3(-1.35, SILL, z - sz * 0.04), Vector3(1.35, SILL, z - sz * 0.04), Vector3(1.35, RIM.x + 0.02, z - sz * 0.04), Vector3(-1.35, RIM.x + 0.02, z - sz * 0.04), -out)
	p.paint("red", Pen.FRAME)
	for y: float in [1.50, 1.84, 2.18, 2.52]:
		p.hat(Vector3(-1.33, y, z), Vector3(1.33, y, z), out, 0.055, 0.09, 0.0, Vector2(0.055, 0.09))
	# the rim over it and the bottom rail
	p.box(Vector3(-1.34, RIM.x, minf(sz * (END - 0.15), sz * END)), Vector3(1.34, RIM.y - 0.004, maxf(sz * (END - 0.15), sz * END)), "xX")
	p.box(Vector3(-1.47, SILL, minf(z, sz * END)), Vector3(1.47, RAIL.y, maxf(z, sz * END)), "z" if sz > 0.0 else "Z")
	# grab irons at two corners, steps below them
	p.paint("steel", Pen.GEAR, 0.0, 0.6)
	var c := sz * 1.18   # the corner without the ladder
	for y: float in [1.95]:
		p.tube([Vector3(c - 0.17, y, sz * (END - 0.03)), Vector3(c - 0.16, y, sz * (END + 0.06)), Vector3(c + 0.16, y, sz * (END + 0.06)), Vector3(c + 0.17, y, sz * (END - 0.03))], 0.014, 3)
	for s: float in [-1.0, 1.0]:
		var sx := s * 1.40
		p.tube([Vector3(sx, SILL + 0.02, sz * 6.02), Vector3(sx, 0.62, sz * 6.02), Vector3(sx, 0.62, sz * 6.34), Vector3(sx, SILL + 0.02, sz * 6.34)], 0.016, 3)
		p.box(Vector3(sx - 0.07, 0.60, minf(sz * 6.03, sz * 6.33)), Vector3(sx + 0.07, 0.625, maxf(sz * 6.03, sz * 6.33)), "zZ")
	if sz > 0.0:
		p.paint("steel", Pen.GEAR, 0.0, 0.45)
		var lz := END + 0.07
		for x: float in [-1.30, -0.96]:
			p.tube([Vector3(x, 1.22, END - 0.02), Vector3(x, 1.25, lz), Vector3(x, 2.94, lz), Vector3(x, 2.975, END - 0.05)], 0.02, 3)
		for i in 5:
			p.tube([Vector3(-1.30, 1.44 + i * 0.32, lz), Vector3(-0.96, 1.44 + i * 0.32 - (0.05 if i == 3 else 0.0), lz)], 0.017, 3)
	# buffer beam, buffers, coupling
	p.paint("black", Pen.GEAR)
	p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, out, PackedVector2Array([Vector2(-1.40, 1.0), Vector2(-1.18, 0.87), Vector2(1.18, 0.87), Vector2(1.40, 1.0), Vector2(1.40, 1.24), Vector2(-1.40, 1.24)]), [], END - 0.05, END + 0.01)
	for x: float in [-Gear.BUFFER_X, Gear.BUFFER_X]:
		Gear.buffer(p, x, END + 0.01, float(cfg()["bufferFace"]), sz, x * sz > 0.0)
	Gear.coupling(p, END + 0.01, sz, float(o["hoseLean"]) * sz)

# ---- what is seen from above: the inner sheets with the welds of the posts, the floor of flaps
static func _inside(p: Pen) -> void:
	for s: float in [-1.0, 1.0]:
		p.paint("red", Pen.BODY, 0.1)
		p.quad(Vector3(s * INNER_X, FLOOR, -END_SHEET), Vector3(s * INNER_X, FLOOR, END_SHEET), Vector3(s * INNER_X, RIM.x + 0.02, END_SHEET), Vector3(s * INNER_X, RIM.x + 0.02, -END_SHEET), Vector3(-s, 0, 0))
		p.paint("steel", Pen.GEAR, 0.0, 0.2)
		for k in range(-3, 4):  # a flat bar welded over each joint
			var z := k * BAY
			p.quad(Vector3(s * (INNER_X - 0.012), FLOOR, z - 0.05), Vector3(s * (INNER_X - 0.012), FLOOR, z + 0.05), Vector3(s * (INNER_X - 0.012), RIM.x, z + 0.05), Vector3(s * (INNER_X - 0.012), RIM.x, z - 0.05), Vector3(-s, 0, 0))
	p.paint("steel", Pen.BODY)
	p.quad(Vector3(-INNER_X, FLOOR, -END_SHEET), Vector3(INNER_X, FLOOR, -END_SHEET), Vector3(INNER_X, FLOOR, END_SHEET), Vector3(-INNER_X, FLOOR, END_SHEET), Vector3.UP)

	p.paint("black", Pen.HOLE)   # seen through the gap of a flap that hangs open
	p.quad(Vector3(-INNER_X, FLOOR - 0.02, -END_SHEET), Vector3(INNER_X, FLOOR - 0.02, -END_SHEET), Vector3(INNER_X, FLOOR - 0.02, END_SHEET), Vector3(-INNER_X, FLOOR - 0.02, END_SHEET), Vector3.DOWN)

# ---- the scrap: a rough mound of small stuff, and on it things one can name
static func _heap(p: Pen, high: float, rng: RandomNumberGenerator) -> void:
	var nz := 10
	var nx := 5
	var h: Array[PackedVector3Array] = []
	for i in nz + 1:
		var row := PackedVector3Array()
		for j in nx + 1:
			var z := lerpf(-END_SHEET + 0.04, END_SHEET - 0.04, float(i) / nz)
			var x := lerpf(-INNER_X + 0.02, INNER_X - 0.02, float(j) / nx)
			var hump := 0.35 + 0.65 * pow(sin(PI * (0.5 + 0.5 * z / END_SHEET)), 0.7) * (0.75 + 0.25 * sin(z * 1.9 + high * 9.0))
			var y := FLOOR + high * hump * (1.0 - 0.45 * absf(x) / INNER_X) * rng.randf_range(0.65, 1.15)
			if i > 0 and i < nz and j > 0 and j < nx:
				z += rng.randf_range(-0.3, 0.3)
				x += rng.randf_range(-0.15, 0.15)
			row.append(Vector3(x, minf(y, 2.55), z))
		h.append(row)
	for i in nz:
		for j in nx:
			p.paint("black" if rng.randf() < 0.7 else "steel", Pen.SCRAP, rng.randf_range(0.35, 0.65))   # small stuff, mud and rust flakes: darker than what lies on it
			if rng.randf() < 0.5:
				p.tri(h[i][j], h[i][j + 1], h[i + 1][j + 1], Vector3.UP)
				p.tri(h[i][j], h[i + 1][j + 1], h[i + 1][j], Vector3.UP)
			else:
				p.tri(h[i][j], h[i][j + 1], h[i + 1][j], Vector3.UP)
				p.tri(h[i][j + 1], h[i + 1][j + 1], h[i + 1][j], Vector3.UP)
	var home := p.xf
	# lies on the mound at z, turned
	var put := func(z: float, x: float, up: float, turn: float, tip: float, roll: float) -> void:
		var i := clampi(roundi((z / END_SHEET * 0.5 + 0.5) * nz), 0, nz)
		var j := clampi(roundi((x / INNER_X * 0.5 + 0.5) * nx), 0, nx)
		p.xf = home * Transform3D(Basis.from_euler(Vector3(tip, turn, roll)), Vector3(x, minf(h[i][j].y + up + 0.12, 2.68), z))
	# two rolled beams
	var beam := PackedVector2Array([Vector2(-0.09, -0.12), Vector2(0.09, -0.12), Vector2(0.09, -0.10), Vector2(0.012, -0.10), Vector2(0.012, 0.10), Vector2(0.09, 0.10), Vector2(0.09, 0.12), Vector2(-0.09, 0.12), Vector2(-0.09, 0.10), Vector2(-0.012, 0.10), Vector2(-0.012, -0.10), Vector2(-0.09, -0.10)])
	for e: Array in [[-2.7, 0.35, 0.10, 0.22, 0.10, 0.5, 1.6], [2.2, -0.45, 0.06, -0.15, -0.09, 0.2, 1.3]]:
		put.call(e[0], e[1], e[2], e[3], e[4], e[5])
		p.paint("red" if float(e[0]) < 0.0 else "steel", Pen.SCRAP)
		p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK, beam, [], -float(e[6]), float(e[6]))
	# pipes, open at the ends
	for e: Array in [[-4.4, -0.5, 0.12, 0.35, 0.10, 0.075, 1.1], [-4.1, -0.15, 0.16, 0.12, 0.04, 0.05, 1.3], [0.3, 0.55, 0.12, -0.3, 0.12, 0.09, 1.2], [4.2, 0.3, 0.12, 0.5, -0.10, 0.06, 1.4]]:
		put.call(e[0], e[1], e[2], e[3], e[4], 0.0)
		p.paint("steel", Pen.SCRAP, 0.1)
		p.tube([Vector3(0, 0, -float(e[6])), Vector3(0, 0.02, 0.1), Vector3(0, -0.04, float(e[6]))], e[5], 5)
		p.paint("black", Pen.HOLE)
		for t: float in [-1.0, 1.0]:
			p.lathe(Vector3(0, 0.0 if t < 0.0 else -0.04, 0), Vector3(0, 0, t), Vector3.UP, [Vector2(float(e[5]) * 0.95, float(e[6]) - 0.004), Vector2(0.0, float(e[6]) - 0.02)], 5)
	# crumpled sheets: a strip folded a few times, seen from both sides
	for e: Array in [[-1.0, -0.45, 0.10, 0.4, 0.15, 0.2, "green"], [3.3, 0.35, 0.14, 1.1, -0.2, -0.15, "red"], [-5.2, 0.45, 0.10, 0.8, 0.1, -0.3, "steel"], [1.4, 0.1, 0.16, 2.2, 0.1, 0.1, "steel"]]:
		put.call(e[0], e[1], e[2], e[3], e[4], e[5])
		p.paint(e[6], Pen.SCRAP)
		var a := Vector3(-0.45, 0.0, -0.60)
		var b := Vector3(0.45, rng.randf_range(-0.05, 0.12), -0.55)
		for k in 4:
			var step := Vector3(rng.randf_range(-0.06, 0.06), rng.randf_range(0.04, 0.16) * (1.0 if k % 2 == 0 else -1.0), rng.randf_range(0.22, 0.36))
			var c := a + step
			var d := b + Vector3(rng.randf_range(-0.12, 0.05), step.y * rng.randf_range(0.2, 1.2), step.z)
			for o: Vector3 in [Vector3.UP, Vector3.DOWN]:
				p.tri(a, b, d, o)
				p.tri(a, d, c, o)
			a = c
			b = d
	# two wheel rims of a lorry and a drum somebody drove over
	for e: Array in [[0.9, -0.75, 0.12, 0.3, 0.35, 0.2], [5.0, -0.5, 0.12, 0.0, -0.5, 0.3]]:
		put.call(e[0], e[1], e[2], e[3], e[4], e[5])
		p.paint("steel", Pen.SCRAP, 0.05)
		p.lathe(Vector3.ZERO, Vector3.UP, Vector3.BACK, [Vector2(0.30, -0.10), Vector2(0.25, -0.03), Vector2(0.30, 0.10), Vector2(0.23, 0.01), Vector2(0.09, -0.01)], 9)
	put.call(-3.4, 0.7, 0.16, 0.6, 0.12, 0.25)
	p.xf = p.xf * Transform3D(Basis.from_scale(Vector3(1.15, 0.62, 1.0)))
	p.paint("green", Pen.SCRAP)
	p.lathe(Vector3.ZERO, Vector3.BACK, Vector3.UP, [Vector2(0.0, -0.40), Vector2(0.29, -0.44), Vector2(0.27, -0.10), Vector2(0.23, 0.04), Vector2(0.29, 0.44), Vector2(0.0, 0.40)], 7)
	p.xf = home

# ---- under the floor
static func _underframe(p: Pen, o: Dictionary) -> void:
	p.paint("black", Pen.GEAR, 0.1)
	p.box(Vector3(-0.17, 0.88, -END + 0.05), Vector3(0.17, FLOOR - 0.02, END - 0.05), "zZY")   # the centre sill
	for k in range(-4, 4):  # cross members between the flaps
		var z := (k + 0.5) * BAY
		p.plate(Vector3(0, 0, z), Vector3.RIGHT, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(-1.36, 1.13), Vector2(-0.17, 0.95), Vector2(0.17, 0.95), Vector2(1.36, 1.13), Vector2(1.36, 1.22), Vector2(-1.36, 1.22)]), [], -0.04, 0.04, "fb")
		p.quad(Vector3(-1.36, 1.13, z - 0.04), Vector3(-0.17, 0.95, z - 0.04), Vector3(-0.17, 0.95, z + 0.04), Vector3(-1.36, 1.13, z + 0.04), Vector3.DOWN)
		p.quad(Vector3(1.36, 1.13, z - 0.04), Vector3(0.17, 0.95, z - 0.04), Vector3(0.17, 0.95, z + 0.04), Vector3(1.36, 1.13, z + 0.04), Vector3.DOWN)
	var home := p.xf
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		for k in range(-3, 4):
			var z := k * BAY
			var open := 0.0
			for g: Array in o["hang"]:
				if float(g[0]) == s and int(g[1]) == k:
					open = deg_to_rad(float(g[2]))
			# hinged at the centre sill, the outer edge drops; two pressed ribs and a turned-up lip stiffen it
			p.xf = home * Transform3D(Basis(Vector3.BACK, -s * (open + 0.05)), Vector3(s * 0.20, 1.135, z))
			p.paint("steel", Pen.GEAR, 0.05)
			var l := 1.16
			p.quad(Vector3(0, -0.02, -0.72), Vector3(0, -0.02, 0.72), Vector3(s * l, -0.02, 0.72), Vector3(s * l, -0.02, -0.72), Vector3.DOWN)
			p.quad(Vector3(s * l, -0.05, -0.72), Vector3(s * l, -0.05, 0.72), Vector3(s * l, 0.045, 0.72), Vector3(s * l, 0.045, -0.72), out)
			p.quad(Vector3(s * l, -0.05, -0.72), Vector3(s * l, -0.05, 0.72), Vector3(s * (l - 0.06), -0.02, 0.72), Vector3(s * (l - 0.06), -0.02, -0.72), Vector3(-s * 0.3, -1, 0))
			if open > 0.0:
				p.quad(Vector3(0, 0, -0.72), Vector3(0, 0, 0.72), Vector3(s * l, 0, 0.72), Vector3(s * l, 0, -0.72), Vector3.UP)
			for r: float in [-0.36, 0.36]:
				p.hat(Vector3(0.0, -0.02, r), Vector3(s * (l - 0.05), -0.02, r), Vector3.DOWN, 0.05, 0.035, 0.0)
			p.xf = home
			# the latches: hooks on the bottom rail that hold the lip
			p.paint("steel", Pen.GEAR, 0.0, 0.5)
			for r: float in [-0.5, 0.5]:
				var swung := 0.12 if open > 0.0 else 0.0
				p.plate(Vector3(0, 0, z + r), out, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(1.475, 1.27), Vector2(1.44, 1.27), Vector2(1.35 + swung * 0.6, 1.02), Vector2(1.465, 1.0)]), [], -0.025, 0.025, "fb")
				p.quad(Vector3(s * 1.475, 1.27, z + r - 0.025), Vector3(s * 1.475, 1.27, z + r + 0.025), Vector3(s * 1.465, 1.0, z + r + 0.025), Vector3(s * 1.465, 1.0, z + r - 0.025), out)
		p.paint("steel", Pen.GEAR, 0.1)
		p.tube([Vector3(s * 1.27, 1.0, -5.6), Vector3(s * 1.27, 1.0, 5.6)], 0.026, 4)   # the torsion bar that helps to lift the flaps
	# air brake
	p.paint("steel", Pen.GEAR, 0.1)
	p.lathe(Vector3(0.52, 0.80, 0.6), Vector3.BACK, Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.17, 0.34), Vector2(0.03, 0.40), Vector2(0.03, 0.80)], 6)
	p.lathe(Vector3(-0.55, 0.78, -1.5), Vector3.BACK, Vector3.UP, [Vector2(0.0, -0.05), Vector2(0.16, 0.03), Vector2(0.16, 0.80), Vector2(0.0, 0.88)], 6)
	p.tube([Vector3(0.38, 0.95, -6.35), Vector3(0.40, 0.90, 0.0), Vector3(-0.38, 0.95, 6.35)], 0.024, 3)
	p.tube([Vector3(0.52, 0.80, 1.4), Vector3(-0.30, 0.76, 1.4)], 0.03, 4)
	for h: float in [-1.0, 1.0]:
		p.tube([Vector3(0.10 * h, 0.77, 1.4), Vector3(0.10 * h, 0.72, h * 3.9)], 0.019, 3)
