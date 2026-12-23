# The flat wagon of depot 6: a Soviet four-axle flat (платформа) drawn from its real parts. Fish-belly sole bars and a double spine on cross
# beams, a floor of planks laid across (a few gone, a few off their nails: one sees the frame and the track through the holes), stake pockets,
# low steel drop sides in four pieces a side, some standing, some hanging, one lost, a flap at each end, a brake wheel. 18-100 bogies
# (depot6_running_gear.gd). What it carries is part of the variant: nothing, old wheelsets chocked and wired down, or rails and pipes that have
# slipped against their stakes. One mesh with one material per variant; data/depot6/flat_wagon.json says what differs, also for the wrecks of
# the graveyard. Frame: +z along the wagon, x across, y from the rail head (m).
class_name Depot6FlatWagon
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Gear := preload("res://scripts/depot6/depot6_running_gear.gd")
const Tank := preload("res://scripts/depot6/depot6_tank_wagon.gd")

const END := 6.40
const FLOOR := 1.30
const PLANK := Vector2(1.225, 1.30)
const PLANKS := 47
const SOLE_X := 1.36       # outer face of the sole bars
const SOLE := [Vector2(-6.4, 0.98), Vector2(-3.9, 0.98), Vector2(-2.3, 0.70), Vector2(2.3, 0.70), Vector2(3.9, 0.98), Vector2(6.4, 0.98)]
const POCKETS := [-5.6, -4.0, -2.4, -0.8, 0.8, 2.4, 4.0, 5.6]
const HINGE := Vector2(1.424, 1.262)
const FLAP := 3.18         # length of one drop side
const FLAP_H := 0.45

static var _cache := {}

static func cfg() -> Dictionary:
	return GameData.load_data("depot6/flat_wagon")

# {mesh, tris, radius} of variant i (wrapped); wreck = one of the graveyard's.
static func model(i: int, wreck := false) -> Dictionary:
	var list: Array = cfg()["wrecks" if wreck else "variants"]
	i = posmod(i, list.size())
	var id := "%s%d" % ["w" if wreck else "", i]
	if _cache.has(id):
		return _cache[id]
	var o: Dictionary = list[i]
	var p := Pen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(o["seed"])
	_floor(p, o, rng)
	_frame(p)
	for k in 8:
		_drop_side(p, o, k, rng)
	for s: float in [-1.0, 1.0]:
		_end(p, o, s)
	match String(o["load"]):
		"wheels":
			_wheelsets(p, rng)
		"rails":
			_rails(p, rng)
		_:
			_leftovers(p, rng)
	if o.get("bogies", true):
		for h: float in [-1.0, 1.0]:
			Gear.bogie(p, h * float(cfg()["bogieAt"]), 0.92)
	var m := Depot6RollingLook.material("gear")
	var marks := load(Depot6RollingLook.TEX + "flat_marks.png")
	m.set_shader_parameter("pics", Tank.pics())
	m.set_shader_parameter("has_marks", true)
	m.set_shader_parameter("marks", marks)
	m.set_shader_parameter("marks2", marks)
	for look: Dictionary in [cfg()["look"], o.get("look", {})]:
		for k: String in look:
			m.set_shader_parameter(k, float(look[k]))
	var far := 0.0
	for q in p.v:
		far = maxf(far, q.length())
	var out := {"mesh": p.mesh(m), "tris": p.tris(), "radius": far}
	_cache[id] = out
	return out

# ---- the floor: planks across, a dark slit between each two; beside a lost one their sides show
static func _floor(p: Pen, o: Dictionary, rng: RandomNumberGenerator) -> void:
	var gone: Array = o["gone"]
	var step := (END - 0.02) * 2.0 / PLANKS
	var home := p.xf
	var run := -1   # first plank of an unbroken stretch: its underside is one face
	for k in PLANKS + 1:
		if k == PLANKS or gone.has(float(k)):
			if run >= 0:
				p.paint("boards", Pen.PLANK, 0.5)
				var a := -END + 0.02 + run * step
				var b := -END + 0.02 + k * step
				p.quad(Vector3(-1.38, PLANK.x, a), Vector3(1.38, PLANK.x, a), Vector3(1.38, PLANK.x, b), Vector3(-1.38, PLANK.x, b), Vector3.DOWN)
			run = -1
			continue
		if run < 0:
			run = k
		var z := -END + 0.02 + (k + 0.5) * step
		var half := step * 0.5 - 0.007
		p.paint("boards", Pen.PLANK, rng.randf_range(-0.05, 0.40))
		var off := Vector3(rng.randf_range(-0.012, 0.012), rng.randf_range(-0.012, 0.0), z)
		var turn := Vector3.ZERO
		var free := gone.has(float(k - 1)) or gone.has(float(k + 1))
		for l: Array in o["loose"]:
			if int(l[0]) == k:
				turn = Vector3(0, deg_to_rad(float(l[3])), float(l[1]) * float(l[2]) / 2.76)
				off.y += float(l[2]) * 0.5
				free = true
		p.xf = home * Transform3D(Basis.from_euler(turn), Vector3(0, PLANK.x, 0) + off)
		p.box(Vector3(-1.38, 0, -half), Vector3(1.38, PLANK.y - PLANK.x, half), "" if free else "yzZ")
		p.xf = home
	# splinters of the lost planks still nailed at one side
	for g: Variant in gone:
		if rng.randf() < 0.6:
			var z := -END + 0.02 + (float(g) + 0.5) * step
			var s := -1.0 if rng.randf() < 0.5 else 1.0
			var l := rng.randf_range(0.15, 0.6)
			p.paint("boards", Pen.PLANK, 0.1)
			p.plate(Vector3(0, PLANK.x, z), Vector3(s, 0, 0), Vector3.BACK, Vector3.UP, PackedVector2Array([Vector2(1.38, -0.11), Vector2(1.38, 0.11), Vector2(1.38 - l * 0.6, 0.10), Vector2(1.38 - l * 0.75, 0.02), Vector2(1.38 - l, -0.04), Vector2(1.38 - l * 0.7, -0.11)]), [], 0.0, 0.07)

# ---- sole bars, spine, cross beams, stake pockets, air brake
static func _mark(q: Vector3, s: float) -> Vector2:
	return Vector2(0.5 - s * q.z / (256.0 / 48.0), (q.y - 0.62) / (32.0 / 48.0))

static func _frame(p: Pen) -> void:
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		for i in SOLE.size() - 1:
			var a := Vector3(s * SOLE_X, SOLE[i].y, SOLE[i].x)
			var b := Vector3(s * SOLE_X, SOLE[i + 1].y, SOLE[i + 1].x)
			var c := Vector3(s * SOLE_X, PLANK.x, b.z)
			var d := Vector3(s * SOLE_X, PLANK.x, a.z)
			p.paint("black", Pen.FRAME, 0.05)
			p.tri(a, b, c, out, _mark(a, s), _mark(b, s), _mark(c, s))
			p.tri(a, c, d, out, _mark(a, s), _mark(c, s), _mark(d, s))
			var back := Vector3(-s * 0.02, 0, 0)
			p.quad(a + back, b + back, c + back, d + back, -out)
			# flanges: they catch the light above and below, the web between them lies back
			p.paint("black", Pen.FRAME, 0.0)
			var lip := Vector3(s * 0.035, 0, 0)
			var thick := Vector3(0, 0.03, 0)
			p.quad(a + lip, b + lip, b + lip + thick, a + lip + thick, out)
			p.quad(a + thick, b + thick, b + lip + thick, a + lip + thick, Vector3.UP)
			p.quad(a - lip * 2.0, b - lip * 2.0, b + lip, a + lip, Vector3.DOWN)
		p.paint("black", Pen.FRAME, 0.0)
		p.box(Vector3(minf(s * SOLE_X, s * 1.40), PLANK.x - 0.035, -END), Vector3(maxf(s * SOLE_X, s * 1.40), PLANK.x, END), "x" if s > 0.0 else "X")
		for z: float in POCKETS:  # pressed pockets, open above and below
			p.paint("black", Pen.FRAME, 0.2)
			p.box(Vector3(minf(s * SOLE_X, s * 1.41), 1.03, z - 0.075), Vector3(maxf(s * SOLE_X, s * 1.41), 1.21, z + 0.075), "yx" if s > 0.0 else "yX")
		p.paint("black", Pen.GEAR, 0.1)
		p.box(Vector3(minf(s * 0.15, s * 0.25), 0.84, -END + 0.05), Vector3(maxf(s * 0.15, s * 0.25), PLANK.x - 0.01, END - 0.05), "zZ")
	for z: float in [-5.5, -2.9, -1.45, 0.0, 1.45, 2.9, 5.5]:
		p.paint("black", Pen.GEAR, 0.15)
		p.box(Vector3(-SOLE_X + 0.02, 1.03, z - 0.04), Vector3(SOLE_X - 0.02, PLANK.x - 0.01, z + 0.04), "xX")
	for h: float in [-1.0, 1.0]:
		p.paint("black", Pen.GEAR, 0.1)
		p.plate(Vector3(0, 0, h * 4.3), Vector3.RIGHT, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(-SOLE_X + 0.02, 1.02), Vector2(-0.4, 0.90), Vector2(0.4, 0.90), Vector2(SOLE_X - 0.02, 1.02), Vector2(SOLE_X - 0.02, 1.2), Vector2(-SOLE_X + 0.02, 1.2)]), [], -0.18, 0.18)
	p.paint("steel", Pen.GEAR, 0.1)
	p.lathe(Vector3(0.55, 0.80, 0.55), Vector3.BACK, Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.17, 0.34), Vector2(0.03, 0.40), Vector2(0.03, 0.75)], 6)
	p.lathe(Vector3(-0.60, 0.80, -1.3), Vector3.BACK, Vector3.UP, [Vector2(0.0, -0.05), Vector2(0.16, 0.03), Vector2(0.16, 0.78), Vector2(0.0, 0.86)], 6)
	p.tube([Vector3(0.36, 0.95, -6.3), Vector3(0.42, 0.88, 0.0), Vector3(-0.36, 0.95, 6.3)], 0.022, 3)
	p.tube([Vector3(0.55, 0.78, 1.3), Vector3(-0.30, 0.76, 1.3)], 0.03, 4)
	for h: float in [-1.0, 1.0]:
		p.tube([Vector3(0.10 * h, 0.77, 1.3), Vector3(0.10 * h, 0.73, h * 3.8)], 0.018, 3)

# ---- a drop side (0-3 on the -x side, 4-7 on the +x side), drawn standing, turned about its hinge
static func _drop_side(p: Pen, o: Dictionary, k: int, rng: RandomNumberGenerator) -> void:
	var s := -1.0 if k < 4 else 1.0
	var z := (k % 4 - 1.5) * (FLAP + 0.03)
	var home := p.xf
	p.paint("steel", Pen.GEAR, 0.0, 0.3)
	for t: float in [-1.0, 1.0]:  # the hinges stay even when the flap is gone
		p.tube([Vector3(s * (HINGE.x - 0.012), HINGE.y, z + t * 1.05 - 0.07), Vector3(s * (HINGE.x - 0.012), HINGE.y, z + t * 1.05 + 0.07)], 0.02, 4)
	var deg := float(o["flaps"][k])
	if deg < 0.0:
		return
	var tilt := rng.randf_range(-0.006, 0.006)
	p.xf = home * Transform3D(Basis(Vector3.BACK, -s * deg_to_rad(deg + (rng.randf_range(-2.5, 1.0) if deg == 0.0 else 0.0))) * Basis(Vector3.RIGHT, tilt), Vector3(s * HINGE.x, HINGE.y, z))
	var hole := []
	for h: Array in o.get("holes", []):
		if int(h[0]) == k:
			hole = h
	_panel(p, Vector3(s, 0, 0), Vector3.BACK, FLAP, FLAP_H, [-1.05, 0.0, 1.05], hole, rng)
	p.xf = home

# A pressed-steel flap standing on the origin: sheet, a folded rim on top, a dent-proof ledge below, hat ribs outside. out = its outer face.
static func _panel(p: Pen, out: Vector3, along: Vector3, len: float, high: float, ribs: Array, hole: Array, rng: RandomNumberGenerator) -> void:
	var up := Vector3.UP
	var l := along * len * 0.5
	var foot := 0.03
	p.paint("red", Pen.BODY)
	if hole.is_empty():
		p.quad(-l + up * foot - out * 0.008, l + up * foot - out * 0.008, l + up * high - out * 0.008, -l + up * high - out * 0.008, out)
		p.quad(-l + up * foot - out * 0.018, l + up * foot - out * 0.018, l + up * high - out * 0.018, -l + up * high - out * 0.018, -out)
	else:
		var ring := PackedVector2Array()
		for j in 8:
			var t := TAU * j / 8.0
			var r := rng.randf_range(0.6, 1.0)
			ring.append(Vector2(float(hole[1]) + cos(t) * float(hole[2]) * 0.5 * r, high * 0.42 + sin(t) * high * 0.30 * r))
		p.plate(Vector3.ZERO, along, up, out, PackedVector2Array([Vector2(-len * 0.5, foot), Vector2(len * 0.5, foot), Vector2(len * 0.5, high), Vector2(-len * 0.5, high)]), [ring], -0.018, -0.008, "fb")
	p.paint("red", Pen.FRAME, 0.0)
	var c := up * high
	for e: Array in [[c + out * 0.012, c + up * -0.05 + out * 0.012, out], [c + out * 0.012, c - out * 0.03, up], [c - out * 0.03, c + up * -0.04 - out * 0.03, -out]]:  # the folded rim
		p.quad(e[0] - l, e[0] + l, e[1] + l, e[1] - l, e[2])
	for t: float in [-1.0, 1.0]:
		p.quad(l * t + up * foot + out * 0.01, l * t + c + out * 0.01, l * t + c - out * 0.025, l * t + up * foot - out * 0.025, along * t)
		p.quad(l * t + up * foot + out * 0.008, l * t + c + out * 0.008, l * t * (1.0 - 0.09 / len) + c + out * 0.008, l * t * (1.0 - 0.09 / len) + up * foot + out * 0.008, out)
	for z: float in ribs:
		p.hat(along * z + up * foot - out * 0.006, along * z + up * (high - 0.04) - out * 0.006, out, 0.05, 0.018, 0.0)

# ---- an end: beam, buffers, coupling, flap, steps; -z has the hand brake
static func _end(p: Pen, o: Dictionary, sz: float) -> void:
	var out := Vector3(0, 0, sz)
	p.paint("black", Pen.GEAR)
	p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, out, PackedVector2Array([Vector2(-1.40, 1.0), Vector2(-1.18, 0.87), Vector2(1.18, 0.87), Vector2(1.40, 1.0), Vector2(1.40, 1.225), Vector2(-1.40, 1.225)]), [], END - 0.05, END + 0.02)
	p.paint("steel", Pen.GEAR, 0.0, 0.5)
	for s: float in [-1.0, 1.0]:
		var sx := s * 1.38
		p.tube([Vector3(sx, 1.0, sz * 5.98), Vector3(sx, 0.55, sz * 5.98), Vector3(sx, 0.55, sz * 6.32), Vector3(sx, 1.0, sz * 6.32)], 0.017, 3)
		p.box(Vector3(sx - 0.08, 0.53, minf(sz * 5.99, sz * 6.31)), Vector3(sx + 0.08, 0.555, maxf(sz * 5.99, sz * 6.31)), "yzZ")
	var deg := float(o["ends"][0 if sz < 0.0 else 1])
	var home := p.xf
	if deg >= 0.0:
		p.xf = home * Transform3D(Basis(Vector3.RIGHT, sz * deg_to_rad(deg + (1.5 if deg == 0.0 else 0.0))) * Basis(out, 0.008), Vector3(0, HINGE.y + 0.02, sz * (END + 0.01)))
		var none := RandomNumberGenerator.new()
		_panel(p, out, Vector3.RIGHT, 2.74, 0.42, [-0.9, 0.0, 0.9], [], none)
		p.xf = home
	if sz < 0.0:
		var at := Vector3(1.24, 0, sz * (END + 0.12))
		p.paint("steel", Pen.GEAR, 0.0, 0.3)
		p.tube([at + Vector3.UP * 0.92, at + Vector3.UP * 1.76], 0.022, 4)
		p.box(at + Vector3(-0.06, 1.0, -0.05), at + Vector3(0.06, 1.12, 0.10), "Z")
		Tank.hand_wheel(p, at + Vector3.UP * 1.74, Vector3.UP)
	if float(o.get("end", 0)) == sz:
		return
	for x: float in [-Gear.BUFFER_X, Gear.BUFFER_X]:
		Gear.buffer(p, x, END + 0.02, float(cfg()["bufferFace"]), sz, x * sz > 0.0)
	Gear.coupling(p, END + 0.02, sz, float(o["hoseLean"]) * sz)

# ---- what lies on it
# Worn wheelsets on their way to a lathe that no longer turns: a beam before and behind each, wire from the axles to the pockets.
static func _wheelsets(p: Pen, rng: RandomNumberGenerator) -> void:
	var home := p.xf
	for i in 6:
		var z := -4.72 + i * 1.62 + rng.randf_range(-0.14, 0.14) + (0.55 if i > 3 else 0.0)
		p.xf = home * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.07, 0.07)), Vector3(rng.randf_range(-0.10, 0.10), FLOOR + Gear.FLANGE - 0.004, z))
		Gear.wheelset(p, 0.0)
		p.paint("steel", Pen.GEAR, 0.0, 0.2)
		for s: float in [-1.0, 1.0]:  # the journals
			p.lathe(Vector3(0, Gear.WHEEL_R, 0), Vector3(s, 0, 0), Vector3.UP, [Vector2(0.075, 0.80), Vector2(0.07, 1.13), Vector2(0.0, 1.13)], 5)
		p.paint("boards", Pen.PLANK, rng.randf_range(0.0, 0.3))
		for t: float in [-1.0, 1.0]:  # the chocks: a wedge across under both wheels
			var turn := rng.randf_range(-0.03, 0.03)
			p.plate(Vector3(turn, -Gear.FLANGE, 0), Vector3(0, 0, t), Vector3.UP, Vector3.RIGHT, PackedVector2Array([Vector2(0.235, 0.0), Vector2(0.52, 0.0), Vector2(0.50, 0.07), Vector2(0.335, 0.13)]), [], -1.02, 1.02, "fb")
			var c := Vector3(1.02, 0, 0)
			for e: Array in [[Vector3(0, 0.102, 0.335 * t), Vector3(0, 0.042, 0.50 * t), Vector3(0, 0.9, 0.4 * t)], [Vector3(0, -0.028, 0.235 * t), Vector3(0, 0.102, 0.335 * t), Vector3(0, 0.3, -t)], [Vector3(0, 0.042, 0.50 * t), Vector3(0, -0.028, 0.52 * t), Vector3(0, 0, t)]]:
				p.quad(e[0] - c, e[0] + c, e[1] + c, e[1] - c, e[2])
		p.xf = home
		if i == 2:
			continue   # this wire has snapped
		p.paint("steel", Pen.GEAR, 0.1)
		var pocket: float = POCKETS[clampi(roundi((z + 5.6) / 1.6), 0, 7)]
		var y := FLOOR + Gear.WHEEL_R + 0.10
		p.tube([Vector3(-1.40, 1.24, pocket), Vector3(-0.50, y, z), Vector3(0.50, y, z), Vector3(1.40, 1.24, pocket)], 0.012, 3)

const RAIL := [Vector2(-0.065, 0.0), Vector2(0.065, 0.0), Vector2(0.065, 0.016), Vector2(0.010, 0.032), Vector2(0.010, 0.105), Vector2(0.036, 0.115), Vector2(0.036, 0.150),
	Vector2(-0.036, 0.150), Vector2(-0.036, 0.115), Vector2(-0.010, 0.105), Vector2(-0.010, 0.032), Vector2(-0.065, 0.016)]

# Old rails in two layers on bearers, pipes on top that have rolled against the stakes of the +x side.
static func _rails(p: Pen, rng: RandomNumberGenerator) -> void:
	var home := p.xf
	p.paint("boards", Pen.PLANK, 0.2)
	for z: float in [-3.6, 0.1, 3.7]:
		p.box(Vector3(-1.15, FLOOR - 0.005, z - 0.07), Vector3(1.2, FLOOR + 0.09, z + 0.07), "y")
	var outline := PackedVector2Array(RAIL)
	for i in 10:
		var top := i > 5
		var x := (-0.95 + i * 0.30 if not top else -0.62 + (i - 6) * 0.33) + rng.randf_range(-0.04, 0.04)
		var half := rng.randf_range(4.0, 5.1)
		var turn := Vector3(0, rng.randf_range(-0.010, 0.010) if i != 9 else 0.055, (0.0 if rng.randf() < 0.75 else PI * 0.42) if top else 0.0)
		p.xf = home * Transform3D(Basis.from_euler(turn), Vector3(x, FLOOR + 0.092 + (0.155 if top else 0.0) + (0.03 if turn.z > 0.0 else 0.0), rng.randf_range(-0.6, 0.6)))
		p.paint("red" if rng.randf() < 0.5 else "steel", Pen.SCRAP, rng.randf_range(0.0, 0.3))
		p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK, outline, [], -half, half)
	p.xf = home
	var base := FLOOR + 0.42
	for e: Array in [[0.95, 0.12, 0.13, 3.4, -0.5, 0.000], [0.66, 0.115, 0.13, 3.8, 0.4, -0.012], [0.33, 0.09, 0.10, 4.3, -0.2, 0.03], [0.82, 0.31, 0.11, 3.1, 0.7, -0.035], [-0.25, 0.09, 0.09, 2.6, 1.2, 0.09]]:
		var r: float = e[2]
		var at := Vector3(e[0], base + float(e[1]), e[4])
		var way := Vector3(e[5], 0.004, 1.0).normalized()
		var h: float = e[3]
		p.paint("steel" if r < 0.12 else "red", Pen.SCRAP, 0.05)
		p.tube([at - way * h, at + way * h], r, 7)
		for t: float in [-1.0, 1.0]:  # open ends: the edge of the pipe and the dark in it
			p.paint("steel", Pen.SCRAP, 0.0)
			p.lathe(at, way * t, Vector3.UP, [Vector2(r, h), Vector2(r * 0.86, h)], 7)
			p.paint("black", Pen.HOLE)
			p.lathe(at, way * t, Vector3.UP, [Vector2(r * 0.86, h - 0.002), Vector2(0.0, h - 0.004)], 7)
	# the stakes: trimmed trunks, those the load leans on have given way
	for k in [1, 3, 4, 6]:
		var z: float = POCKETS[k]
		for s: float in [-1.0, 1.0]:
			var lean := 0.02 if s > 0.0 else rng.randf_range(-0.06, 0.01)
			var y := rng.randf_range(1.98, 2.14)
			p.paint("boards", Pen.PLANK, rng.randf_range(0.0, 0.3))
			p.xf = home * Transform3D(Basis(Vector3.BACK, -s * lean), Vector3(s * 1.38, 1.0, z))
			p.box(Vector3(-0.035, 0.0, -0.05), Vector3(0.035, y - 1.0, 0.05))
			p.xf = home
		if k != 4:
			p.paint("steel", Pen.GEAR, 0.1)
			p.tube([Vector3(-1.36, 1.92, z), Vector3(-0.5, 1.72, z + 0.02), Vector3(0.45, 1.84, z), Vector3(1.40, 1.90, z)], 0.012, 3)

# An empty one is never quite empty: a plank, a chock, a coil of wire.
static func _leftovers(p: Pen, rng: RandomNumberGenerator) -> void:
	var home := p.xf
	p.paint("boards", Pen.PLANK, 0.0)
	p.xf = home * Transform3D(Basis.from_euler(Vector3(0.012, 0.5, 0)), Vector3(0.35, FLOOR + 0.02, 3.4))
	p.box(Vector3(-0.09, 0.0, -1.1), Vector3(0.09, 0.04, 1.1))
	p.xf = home * Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0.3, 1.2), 0)), Vector3(-0.7, FLOOR, 1.6))
	p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector3.RIGHT, PackedVector2Array([Vector2(0, 0), Vector2(0.30, 0), Vector2(0.28, 0.07), Vector2(0.10, 0.14)]), [], -0.16, 0.16)
	p.xf = home
	p.paint("steel", Pen.GEAR, 0.1)
	var ring: Array = []
	for k in 13:
		ring.append(Vector3(-0.55 + cos(k * 0.95) * (0.26 + 0.02 * (k % 3)), FLOOR + 0.015 + 0.004 * k, -3.3 + sin(k * 0.95) * 0.27))
	p.tube(ring, 0.012, 3)
