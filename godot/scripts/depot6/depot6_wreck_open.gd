# The dead open wagons and the bare flat wagon of the graveyard, both on the old short two-axle frame (depot6_wreck_parts.gd). Open: low sides of
# thin sheet between posts, pushed out by what lay in them, rust holes that climb a sheet like a small tree, sheets and floor planks gone, an
# end wall fallen in. Flat: nothing but the frame, a few planks and stakes. What is gone where: data/depot6/wrecks.json.
# Frame: +z along, x across, y from the rail head (m).
class_name Depot6WreckOpen
extends RefCounted

const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Parts := preload("res://scripts/depot6/depot6_wreck_parts.gd")
const Kit := preload("res://scripts/depot6/depot6_loco_kit.gd")

const END := 3.75
const AXLE := 2.15
const BAY := 1.46          # five bays a side; the shader has it too (post_m)
const SHEET_X := 1.36
const SILL := 1.20
const RIM := 2.02
const FLAT_END := 4.45
const FLAT_AXLE := 2.6

static func draw(p: Pen, o: Dictionary, rng: RandomNumberGenerator) -> void:
	Parts.chassis(p, o, END, AXLE)
	Parts.floor_planks(p, 1.32, END - 0.06, Vector2(1.16, 1.21), o["floor"], 0.06, rng, true, 0.25)
	for w in 2:
		_side(p, o, w, rng)
	for w in 2:
		_end(p, o, w, rng)
	for k in 5:   # what is left of a load: planks and a bar, half through the floor
		p.paint("boards" if k < 3 else "steel", Pen.PLANK if k < 3 else Pen.SCRAP, rng.randf_range(0.0, 0.3))
		var a := Vector3(rng.randf_range(-0.9, 0.9), 1.25, rng.randf_range(-3.0, 3.0))
		var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.5, 0.9)
		Parts.plank(p, a - Vector3(0, 0.5 if k == 1 else 0.0, 0), Vector3(clampf(a.x + way.x, -1.2, 1.2), a.y + rng.randf_range(0.0, 0.25), clampf(a.z + way.y, -3.5, 3.5)), 0.15 if k < 3 else 0.05, 0.035)

# m the top of a side leans out at z, from the numbers at its six posts.
static func _lean(bend: Array, z: float) -> float:
	var t := clampf(z / BAY + 2.5, 0.0, 4.999)
	return lerpf(float(bend[int(t)]), float(bend[int(t) + 1]), t - int(t))

static func _side(p: Pen, o: Dictionary, w: int, rng: RandomNumberGenerator) -> void:
	var s := -1.0 if w == 0 else 1.0
	var out := Vector3(s, 0, 0)
	var family := String(o.get("paint", "red"))
	var from := p.v.size()
	var state := String((o["sides"] as Array)[w])
	for k in 5:
		var z0 := (k - 2.5) * BAY
		p.paint("red", Pen.FRAME, 0.0)
		if state[k] != "-":   # the rim: an angle, bent with the side
			p.box(Vector3(minf(s * 1.33, s * 1.42), RIM - 0.06, z0), Vector3(maxf(s * 1.33, s * 1.42), RIM, z0 + BAY), "zZ")
		if state[k] in ["0", "-"]:
			continue
		var holes: Array = []
		if state[k] == "t":
			holes = _rust_tree(z0 + BAY * rng.randf_range(0.35, 0.65), rng)
		elif state[k] == "h":
			holes = [Parts.ragged(z0 + BAY * rng.randf_range(0.4, 0.6), rng.randf_range(1.42, 1.7), rng.randf_range(0.35, 0.7), rng.randf_range(0.25, 0.42), 8, rng)]
		var sheet := PackedVector2Array([Vector2(z0, SILL), Vector2(z0 + BAY, SILL), Vector2(z0 + BAY, RIM), Vector2(z0, RIM)])
		if state[k] == "c":   # a corner rusted away from below
			sheet = PackedVector2Array([Vector2(z0, SILL + 0.34), Vector2(z0 + 0.22, SILL + 0.27), Vector2(z0 + 0.34, SILL + 0.10), Vector2(z0 + 0.6, SILL), Vector2(z0 + BAY, SILL), Vector2(z0 + BAY, RIM), Vector2(z0, RIM)])
		p.paint(family, Pen.BODY, 0.0)
		p.plate(Vector3(s * SHEET_X, 0, 0), Vector3.BACK, Vector3.UP, out, sheet, holes, -0.012, 0.0, "fh")
		p.paint(family, Pen.BODY, 0.3)
		p.plate(Vector3(s * SHEET_X, 0, 0), Vector3.BACK, Vector3.UP, out, sheet, holes, -0.012, 0.0, "b" if state[k] != "c" else "br")
	for k in 6:
		var z := (k - 2.5) * BAY
		Parts.post(p, Vector3(s * SHEET_X, SILL - 0.04, z), Vector3(s * SHEET_X, RIM - 0.05, z), out, 0.05, 0.07)
	var bend: Array = (o["bend"] as Array)[w]
	Parts.warp(p, from, func(q: Vector3) -> Vector3:
		var up := clampf((q.y - SILL) / (RIM - SILL), 0.0, 1.0)
		var d := _lean(bend, q.z)
		return q + Vector3(s * d * up, -absf(d) * 0.35 * up, 0))
	p.paint("red", Pen.FRAME, 0.1)
	p.box(Vector3(minf(s * 1.30, s * 1.42), 1.10, -END), Vector3(maxf(s * 1.30, s * 1.42), SILL + 0.02, END))
	for k in 6:
		p.paint("red", Pen.GEAR, 0.2)
		p.plate(Vector3(0, 0, (k - 2.5) * BAY), out, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(1.07, 0.93), Vector2(1.34, 1.10), Vector2(1.07, 1.10)]), [], -0.01, 0.01)

# Rust holes one above the other, smaller and further apart on the way up: a trunk and two or three branches.
static func _rust_tree(z: float, rng: RandomNumberGenerator) -> Array:
	var out := [Parts.ragged(z, SILL + 0.18, 0.56, 0.30, 8, rng)]
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	for e: Array in [[0.03, 0.43, 0.24, 0.18], [-0.21, 0.56, 0.17, 0.15], [0.25, 0.58, 0.15, 0.12], [0.37, 0.71, 0.09, 0.08], [-0.34, 0.70, 0.08, 0.09]]:
		out.append(Parts.ragged(z + side * float(e[0]), SILL + float(e[1]), float(e[2]), float(e[3]), 6, rng))
	return out

static func _end(p: Pen, o: Dictionary, w: int, rng: RandomNumberGenerator) -> void:
	var sz := -1.0 if w == 0 else 1.0
	var out := Vector3(0, 0, sz)
	var fall := float((o["ends"] as Array)[w])   # degrees it has fallen in; negative = gone
	if fall >= 0.0:
		var home := p.xf
		var foot := Vector3(0, SILL + 0.03, sz * (END - 0.08))
		p.xf = home * Transform3D(Basis(Vector3.RIGHT, -sz * deg_to_rad(fall)) * Basis(Vector3.BACK, 0.02 * sz), foot) * Transform3D(Basis.IDENTITY, -foot)
		var family := String(o.get("paint", "red"))
		var hole := [] if fall > 20.0 else [Parts.ragged(rng.randf_range(-0.8, 0.8), 1.55, 0.5, 0.35, 8, rng)]
		p.paint(family, Pen.BODY, 0.1)
		p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, out, Kit.rect(-1.33, SILL, 1.33, RIM), hole, END - 0.09, END - 0.078, "fbh")
		for x: float in [-0.62, 0.62]:
			Parts.post(p, Vector3(x, SILL, sz * (END - 0.078)), Vector3(x, RIM - 0.03, sz * (END - 0.078)), out, 0.05, 0.075)
		p.paint("red", Pen.FRAME, 0.05)
		p.box(Vector3(-1.33, RIM - 0.05, minf(sz * (END - 0.12), sz * END)), Vector3(1.33, RIM + 0.01, maxf(sz * (END - 0.12), sz * END)))
		p.xf = home
	p.paint("red", Pen.FRAME, 0.1)
	for s: float in [-1.0, 1.0]:   # what is left of the corner posts
		p.box(Vector3(minf(s * 1.33, s * 1.42), 1.12, minf(sz * (END - 0.09), sz * END)), Vector3(maxf(s * 1.33, s * 1.42), RIM - 0.02 if fall >= 0.0 else SILL + 0.35, maxf(sz * (END - 0.09), sz * END)))
	p.box(Vector3(-1.32, 1.12, minf(sz * (END - 0.09), sz * END)), Vector3(1.32, SILL + 0.01, maxf(sz * (END - 0.09), sz * END)))

# ---- the flat: a bare frame
static func draw_flat(p: Pen, o: Dictionary, rng: RandomNumberGenerator) -> void:
	Parts.chassis(p, o, FLAT_END, FLAT_AXLE)
	Parts.floor_planks(p, 1.38, FLAT_END - 0.03, Vector2(1.165, 1.225), o["floor"], 0.18, rng, true, 0.1)
	for s: float in [-1.0, 1.0]:
		p.paint("red", Pen.FRAME, 0.1)
		p.box(Vector3(minf(s * 1.30, s * 1.33), 1.0, -FLAT_END + 0.02), Vector3(maxf(s * 1.30, s * 1.33), 1.165, FLAT_END - 0.02))   # the side rail, a channel
		for y: float in [1.0, 1.15]:
			p.box(Vector3(minf(s * 1.33, s * 1.39), y, -FLAT_END + 0.02), Vector3(maxf(s * 1.33, s * 1.39), y + 0.015, FLAT_END - 0.02), "zZ")
		for k in 6:
			var z := (k - 2.5) * 1.6
			p.paint("red", Pen.GEAR, 0.2)
			p.plate(Vector3(0, 0, z), Vector3(s, 0, 0), Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(1.07, 0.93), Vector2(1.31, 1.0), Vector2(1.31, 1.14), Vector2(1.07, 1.14)]), [], -0.012, 0.012)
			p.paint("steel", Pen.GEAR, 0.1)   # a stake pocket
			p.box(Vector3(minf(s * 1.33, s * 1.43), 1.03, z - 0.07), Vector3(maxf(s * 1.33, s * 1.43), 1.14, z + 0.07), "x" if s > 0.0 else "X")
	for q: Array in o["stakes"]:   # side, pocket, height, lean out (m), lean along (m)
		var s := -1.0 if int(q[0]) == 0 else 1.0
		var z := (float(q[1]) - 2.5) * 1.6
		p.paint("boards", Pen.PLANK, rng.randf_range(0.0, 0.3))
		Parts.plank(p, Vector3(s * 1.385, 1.0, z), Vector3(s * (1.385 + float(q[3])), float(q[2]), z + float(q[4])), 0.10, 0.07)
	for q: Array in o["loose"]:    # planks off their nails: from, to
		p.paint("boards", Pen.PLANK, rng.randf_range(0.0, 0.3))
		Parts.plank(p, Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[5]), 0.2, 0.045)
	p.paint("black", Pen.GEAR, 0.1)   # the diagonals of the frame, bare to the sky now
	for h: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			Parts.plank(p, Vector3(s * 0.95, 1.06, h * 2.2), Vector3(s * 0.15, 1.06, h * 4.3), 0.08, 0.05)
	p.paint("steel", Pen.GEAR, 0.0, 0.3)   # the hand brake that lost its wheel
	p.tube([Vector3(1.12, 0.85, -FLAT_END - 0.05), Vector3(1.13, 1.55, -FLAT_END - 0.06), Vector3(1.22, 1.95, -FLAT_END - 0.10)], 0.022, 4, true)
