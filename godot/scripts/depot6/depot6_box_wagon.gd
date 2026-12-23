# The covered goods wagon of depot 6 (крытый, 60 t, four axles): a real shape instead of a box. Boards (or pressed sheets, "steel_sides")
# sit 6-7 cm behind a frame of pressed-steel posts and braces, arched sheet roof with a plank walk, four loading hatches, end ladder, hand
# brake, sole bars and brake gear you can look under, and the bogies, buffers and coupling of depot6_running_gear.gd. The sliding door is
# depot6_box_door.gd. Everything is ONE mesh with ONE material per variant (one draw call); variants differ by data/depot6/box_wagon.json.
# Frame: +z along the wagon, x across, y from the rail head (m).
class_name Depot6BoxWagon
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Gear := preload("res://scripts/depot6/depot6_running_gear.gd")

const END := 6.45        # half length of the body (the end posts' faces)
const BOARD_X := 1.49    # the boards' outer face
const POST_X := 1.555    # the posts' outer face; the door's rails are the widest thing, 1.57
const SILL := 1.20
const EAVE := 4.12
const CROWN := 4.46
const END_BOARD := 6.33  # the end wall's boards, 12 cm behind the end posts
const FIRST_POST := 1.06 # the posts beside the door ...
const POST_STEP := 1.332 # ... and the next ones; the shader has the same numbers (rolling_photo.json post_from, post_m)
const END_POST := 0.56   # |x| of the two deep posts of an end wall
# Half of the roof's cross-section: a tight bend at the eave, then a flat arch.
const ARC := [Vector2(1.565, 4.12), Vector2(1.44, 4.235), Vector2(1.03, 4.352), Vector2(0.53, 4.432), Vector2(0.0, 4.46)]

static var _cache := {}

static func cfg() -> Dictionary:
	return GameData.load_data("depot6/box_wagon")

# {mesh, tris, radius} of variant i (wrapped).
static func model(i: int) -> Dictionary:
	var list: Array = cfg()["variants"]
	i = posmod(i, list.size())
	if _cache.has(i):
		return _cache[i]
	var o: Dictionary = list[i]
	var steel: bool = o["sides"] == "steel"
	var p := Pen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(o["seed"])
	_sides(p, o, steel, rng)
	for s: float in [-1.0, 1.0]:
		_end(p, o, s, steel, rng)
	_roof(p, o, rng)
	_underframe(p, o)
	for z: float in [-float(cfg()["bogieAt"]), float(cfg()["bogieAt"])]:
		Gear.bogie(p, z, 1.0)
	p.letters = false
	Depot6BoxDoor.add(p)
	var m := Depot6RollingLook.material("covered_steel" if steel else "covered")
	Depot6BoxDoor.place(m)
	m.set_shader_parameter("has_marks", true)
	m.set_shader_parameter("marks", load(Depot6RollingLook.TEX + String(o["marks"][0]) + ".png"))   # the -x side
	m.set_shader_parameter("marks2", load(Depot6RollingLook.TEX + String(o["marks"][1]) + ".png"))  # the +x side
	var far := 0.0
	for q in p.v:
		far = maxf(far, q.length())
	var out := {"mesh": p.mesh(m), "tris": p.tris(), "radius": far}
	_cache[i] = out
	return out

static func _rect(z0: float, y0: float, z1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(z0, y0), Vector2(z1, y0), Vector2(z1, y1), Vector2(z0, y1)])

# ---- the two long sides
static func _sides(p: Pen, o: Dictionary, steel: bool, rng: RandomNumberGenerator) -> void:
	var c := cfg()
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		var hw := Vector2(c["hatch"][0], c["hatch"][1]) * 0.5   # half width, half height
		var hatch_z := FIRST_POST + 2.5 * POST_STEP             # the third bay from the door
		var hatch_y := float(c["hatch"][2])
		# the wall itself, in two halves, with its holes
		var wood := "red" if steel else "boards"
		for h: float in [-1.0, 1.0]:
			var holes: Array = [_rect(h * hatch_z - hw.x, hatch_y - hw.y, h * hatch_z + hw.x, hatch_y + hw.y)]
			for g: Array in o["gaps"]:  # missing boards: side, z from, z to, height, and how ragged the broken end is
				if float(g[0]) == s and signf(float(g[1])) == h:
					var y := floorf(float(g[3]) / 0.15625) * 0.15625   # exactly one board of the paint
					holes.append(PackedVector2Array([Vector2(g[1], y + 0.012), Vector2(float(g[2]) - float(g[4]), y + 0.012), Vector2(float(g[2]), y + 0.07), Vector2(float(g[2]) - float(g[4]) * 0.6, y + 0.10),
						Vector2(float(g[2]) - float(g[4]) * 1.5, y + 0.15), Vector2(g[1], y + 0.15)]))
			p.paint(wood, Pen.BODY)
			p.letters = true
			p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, out, _rect(minf(h * 0.99, h * 6.40), SILL, maxf(h * 0.99, h * 6.40), EAVE), holes, BOARD_X - 0.045, BOARD_X, "fh")
		p.quad(Vector3(s * BOARD_X, 3.94, -0.99), Vector3(s * BOARD_X, 3.94, 0.99), Vector3(s * BOARD_X, EAVE, 0.99), Vector3(s * BOARD_X, EAVE, -0.99), out)
		for w: Array in o["loose"]:  # a board that has come off its bolts at one end: side, z from, z to, height, how far out, how far down
			if float(w[0]) != s:
				continue
			var y0 := float(w[3])
			var a := Vector3(s * (BOARD_X + 0.002), y0, w[1])
			var b := Vector3(s * (BOARD_X + float(w[4])), y0 - float(w[5]), w[2])
			var up := Vector3(0, 0.14, 0)
			p.quad(a, b, b + up, a + up, out)
			p.quad(a + up, b + up, b + up - out * 0.05, a + up - out * 0.05, Vector3.UP)
			p.quad(a, b, b - out * 0.05, a - out * 0.05, Vector3.DOWN)
			p.quad(b, b + up, b + up - out * 0.05, b - out * 0.05, Vector3(0, 0, signf(float(w[2]) - float(w[1]))))
		p.letters = false
		p.paint("black", Pen.HOLE)
		p.quad(Vector3(s * 1.34, SILL, -6.34), Vector3(s * 1.34, SILL, 6.34), Vector3(s * 1.34, 4.2, 6.34), Vector3(s * 1.34, 4.2, -6.34), out)
		# the frame
		p.paint("red", Pen.FRAME)
		p.letters = true
		var y0 := SILL + 0.04
		var y1 := EAVE - 0.07
		for h: float in [-1.0, 1.0]:
			for k in 4:
				var z := h * (FIRST_POST + k * POST_STEP)
				p.hat(Vector3(s * BOARD_X, y0, z), Vector3(s * BOARD_X, y1, z), out, 0.05 if k == 0 else 0.042, POST_X - BOARD_X, 0.0 if k == 0 else 0.045)
			for bay: int in [0, 3]:  # the braces, falling towards the bogies
				var za := h * (FIRST_POST + bay * POST_STEP + 0.09)
				var zb := h * (FIRST_POST + (bay + 1) * POST_STEP - 0.09)
				if bay == 3:
					var t := za
					za = zb
					zb = t
				p.hat(Vector3(s * BOARD_X, y1, za), Vector3(s * BOARD_X, y0, zb), out, 0.032, POST_X - BOARD_X - 0.015, 0.0)
			var cz := h * (END - 0.06)
			p.box(Vector3(minf(s * 1.44, s * POST_X), SILL, cz - 0.06), Vector3(maxf(s * 1.44, s * POST_X), EAVE, cz + 0.06), "yY")
		p.box(Vector3(minf(s * BOARD_X, s * POST_X), EAVE - 0.10, -END + 0.02), Vector3(maxf(s * BOARD_X, s * POST_X), EAVE, END - 0.02), ("x" if s > 0.0 else "X") + "YzZ")
		p.box(Vector3(minf(s * BOARD_X, s * POST_X), SILL - 0.05, -END), Vector3(maxf(s * BOARD_X, s * POST_X), SILL + 0.06, END), "x" if s > 0.0 else "X")
		p.letters = false
		for h: float in [-1.0, 1.0]:
			_hatch(p, s, h * hatch_z, hatch_y, hw, (o["open"] as Array).has([s, h]), rng)

# A loading hatch: a flat steel frame round the hole; the flap is hinged at the bottom. An open one hangs down crooked.
static func _hatch(p: Pen, s: float, z: float, y: float, h: Vector2, open: bool, rng: RandomNumberGenerator) -> void:
	var out := Vector3(s, 0, 0)
	p.paint("steel", Pen.FRAME, 0.1)
	p.plate(Vector3(0, y, z), Vector3.BACK, Vector3.UP, out, _rect(-h.x - 0.05, -h.y - 0.05, h.x + 0.05, h.y + 0.05), [_rect(-h.x + 0.01, -h.y + 0.01, h.x - 0.01, h.y - 0.01)], BOARD_X - 0.01, BOARD_X + 0.022, "frh")
	p.paint("red", Pen.FRAME)
	var home := p.xf
	var tilt := rng.randf_range(0.02, 0.05) * (1.0 if rng.randf() < 0.5 else -1.0)
	if open:
		p.xf = home * Transform3D(Basis(Vector3.RIGHT, tilt * 1.6), Vector3(s * (BOARD_X + 0.03), y - h.y - 0.03, z))
		p.plate(Vector3.ZERO, Vector3.BACK, Vector3.DOWN, out, _rect(-h.x, 0.0, h.x, h.y * 2.0), [], 0.0, 0.028)
	else:
		p.xf = home * Transform3D(Basis.IDENTITY, Vector3(s * BOARD_X, y, z))
		p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, out, _rect(-h.x + 0.015, -h.y + 0.015, h.x - 0.015, h.y - 0.015), [], -0.02, 0.008, "f")
		p.hat(Vector3(0, 0, -h.x + 0.05), Vector3(0, 0, h.x - 0.05), out, 0.03, 0.03, 0.0)   # the pressed rib that stiffens it
	p.xf = home

# ---- an end wall; sz = -1 the hand brake end, +1 the ladder end
static func _end(p: Pen, o: Dictionary, sz: float, steel: bool, rng: RandomNumberGenerator) -> void:
	var out := Vector3(0, 0, sz)
	var wall := PackedVector2Array([Vector2(-1.47, SILL), Vector2(1.47, SILL)])
	for k in range(1, ARC.size()):
		wall.append(Vector2(ARC[k].x, ARC[k].y))
	for k in range(ARC.size() - 2, 0, -1):
		wall.append(Vector2(-ARC[k].x, ARC[k].y))
	p.paint("red" if steel else "boards", Pen.BODY)
	p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, out, wall, [], 0.0, END_BOARD, "f")
	p.paint("red", Pen.FRAME)
	for x: float in [-END_POST, END_POST]:  # the two deep posts that hold the load
		p.hat(Vector3(x, SILL, sz * END_BOARD), Vector3(x, 4.40, sz * END_BOARD), out, 0.045, END - END_BOARD, 0.05)
	# the arched frame over the end wall
	for k in ARC.size() - 1:
		for s: float in [-1.0, 1.0]:
			var a := Vector3(s * minf(ARC[k].x, 1.55), ARC[k].y, 0)
			var b := Vector3(s * ARC[k + 1].x, ARC[k + 1].y, 0)
			var drop := Vector3(0, -0.10, 0)
			var f := out * END
			p.quad(a + f, b + f, b + f + drop, a + f + drop, out)
			p.quad(a + f + drop, b + f + drop, b + drop + out * END_BOARD, a + drop + out * END_BOARD, Vector3.DOWN)
	# grab rails by the corners, the tail lamp bracket
	p.paint("steel", Pen.GEAR, 0.0, 0.6)
	for s: float in [-1.0, 1.0]:
		var lean := rng.randf_range(-0.02, 0.02)
		p.tube([Vector3(s * 1.27, 1.55, sz * END_BOARD), Vector3(s * 1.27, 1.57, sz * (END + 0.05)), Vector3(s * 1.27 + lean, 2.35, sz * (END + 0.05)), Vector3(s * 1.27 + lean, 2.37, sz * END_BOARD)], 0.014, 3)
	p.paint("steel", Pen.GEAR, 0.1)
	p.box(Vector3(0.92, 1.80, minf(sz * END_BOARD, sz * (END - 0.03))), Vector3(1.02, 1.83, maxf(sz * END_BOARD, sz * (END - 0.03))), "z" if sz > 0.0 else "Z")
	p.box(Vector3(0.94, 1.83, minf(sz * (END - 0.05), sz * (END - 0.03))), Vector3(1.00, 1.98, maxf(sz * (END - 0.05), sz * (END - 0.03))), "y")
	if sz > 0.0:
		_ladder(p, o)
	else:
		_hand_brake(p, o)

static func _ladder(p: Pen, o: Dictionary) -> void:
	var z := END + 0.075
	p.paint("steel", Pen.GEAR, 0.0, 0.45)
	for x: float in [-0.21, 0.21]:
		p.tube([Vector3(x, 1.24, END - 0.02), Vector3(x, 1.27, z), Vector3(x, 4.30, z), Vector3(x, 4.46, END - 0.05), Vector3(x, 4.44, END - 0.35)], 0.024, 4)
	var bent := int(o["bentRung"])
	for i in 10:
		var y := 1.45 + i * 0.30
		var sag := 0.07 if i == bent else 0.0
		p.tube([Vector3(-0.21, y, z), Vector3(0.02, y - sag, z + sag * 0.5), Vector3(0.21, y, z)] if sag > 0.0 else [Vector3(-0.21, y, z), Vector3(0.21, y, z)], 0.02, 3)

static func _hand_brake(p: Pen, o: Dictionary) -> void:
	var at := Vector3(-0.95, 2.05, -END - 0.09)
	p.paint("steel", Pen.GEAR, 0.0, 0.5)
	p.tube([Vector3(at.x, 1.0, -END + 0.02), Vector3(at.x, at.y, -END + 0.02), Vector3(at.x, at.y, at.z)], 0.02, 4)
	if String(o["brake"]) == "wheel":
		var ring: Array = []
		for i in 9:
			var a := TAU * i / 8.0
			ring.append(at + Vector3(cos(a), sin(a), 0.0) * 0.21)
		p.tube(ring, 0.017, 4)
		for i in 3:
			var a := 0.3 + TAU * i / 3.0
			p.tube([at, at + Vector3(cos(a), sin(a), 0.0) * 0.21], 0.013, 3)
	else:
		p.tube([at + Vector3(-0.04, -0.03, 0), at + Vector3(0.36, 0.16, -0.01), at + Vector3(0.38, 0.17, -0.12)], 0.017, 4, true)

# ---- the roof: sheets over the arch, a raised seam at every joint, planks along the crown
static func _roof(p: Pen, o: Dictionary, rng: RandomNumberGenerator) -> void:
	var arc: Array[Vector3] = []   # x, y, metres along the arc from the crown
	for k in range(ARC.size() - 1, 0, -1):
		arc.append(Vector3(-ARC[ARC.size() - 1 - k].x, ARC[ARC.size() - 1 - k].y, 0))
	for k in range(ARC.size() - 1, -1, -1):
		arc.append(Vector3(ARC[k].x, ARC[k].y, 0))
	var mid := ARC.size() - 1
	for i in range(mid + 1, arc.size()):
		arc[i].z = arc[i - 1].z + Vector2(arc[i].x - arc[i - 1].x, arc[i].y - arc[i - 1].y).length()
		arc[2 * mid - i].z = -arc[i].z
	var ends := END + 0.01
	var cuts: Array[float] = [-ends]
	for k in range(-3, 4):
		cuts.append(k * 1.61)
	cuts.append(ends)
	for k in cuts.size() - 1:
		var zs: Array[float] = [cuts[k], cuts[k + 1]]
		if (o["buckled"] as Array).has(float(k)):
			zs = [cuts[k], (cuts[k] + cuts[k + 1]) * 0.5 + rng.randf_range(-0.2, 0.2), cuts[k + 1]]
		p.paint("steel", Pen.ROOF)
		var before := PackedFloat32Array()
		before.resize(arc.size())
		for j in zs.size() - 1:
			var after := PackedFloat32Array()
			after.resize(arc.size())
			if j == 0 and zs.size() == 3:
				for i in range(1, arc.size() - 1):  # trodden in, or lifted by the wind
					after[i] = rng.randf_range(-0.03, 0.012)
			for i in arc.size() - 1:
				_sheet(p, arc[i], arc[i + 1], zs[j], zs[j + 1], Vector4(before[i], before[i + 1], after[i], after[i + 1]))
			before = after
	for k in range(1, cuts.size() - 1):  # the seams
		p.paint("steel", Pen.ROOF, 0.12)
		for i in arc.size() - 1:
			for h: float in [-1.0, 1.0]:
				_sheet(p, arc[i], arc[i + 1], minf(cuts[k], cuts[k] + h * 0.045), maxf(cuts[k], cuts[k] + h * 0.045), Vector4(0.0, 0.0, 0.018, 0.018) if h < 0.0 else Vector4(0.018, 0.018, 0.0, 0.0))
	# the eave: the sheet is folded down over the top rail
	p.paint("steel", Pen.ROOF, 0.2)
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 1.565, 4.12, 0)
		var z0 := Vector3(0, 0, -ends)
		var z1 := Vector3(0, 0, ends)
		p.quad(a + z0, a + z1, a + z1 + Vector3(0, -0.035, 0), a + z0 + Vector3(0, -0.035, 0), Vector3(s, 0, 0))
		p.quad(a + z0 + Vector3(0, -0.035, 0), a + z1 + Vector3(0, -0.035, 0), Vector3(s * POST_X, 4.085, ends), Vector3(s * POST_X, 4.085, -ends), Vector3.DOWN)
	# the walk: three planks in two lengths, one of them gone
	p.paint("boards", Pen.PLANK)
	var lost := int(o["lostPlank"])
	for k in 6:
		if k == lost:
			continue
		var x := (k % 3 - 1) * 0.19
		var row := k / 3
		var z0 := -6.2 + row * 6.2 + rng.randf_range(0.0, 0.12)
		var z1 := -6.2 + (row + 1) * 6.2 - rng.randf_range(0.02, 0.15)
		var skew := rng.randf_range(-0.015, 0.015)
		var y := Vector2(4.462, 4.497)
		p.quad(Vector3(x - 0.08, y.y, z0), Vector3(x + 0.08, y.y, z0), Vector3(x + 0.08 + skew, y.y, z1), Vector3(x - 0.08 + skew, y.y, z1), Vector3.UP)
		for s: float in [-1.0, 1.0]:
			p.quad(Vector3(x + s * 0.08, y.x, z0), Vector3(x + s * 0.08, y.y, z0), Vector3(x + s * 0.08 + skew, y.y, z1), Vector3(x + s * 0.08 + skew, y.x, z1), Vector3(s, 0, 0))
		p.quad(Vector3(x - 0.08, y.x, z0), Vector3(x + 0.08, y.x, z0), Vector3(x + 0.08, y.y, z0), Vector3(x - 0.08, y.y, z0), Vector3.FORWARD)
		p.quad(Vector3(x - 0.08 + skew, y.x, z1), Vector3(x + 0.08 + skew, y.x, z1), Vector3(x + 0.08 + skew, y.y, z1), Vector3(x - 0.08 + skew, y.y, z1), Vector3.BACK)

# One facet of the roof from z0 to z1, its four corners raised by lift = (a z0, b z0, a z1, b z1).
static func _sheet(p: Pen, a: Vector3, b: Vector3, z0: float, z1: float, lift: Vector4) -> void:
	var out := Vector3(a.y - b.y, b.x - a.x, 0)
	var ua := Vector2(a.z, 0)
	var ub := Vector2(b.z, 0)
	p.tri(Vector3(a.x, a.y + lift.x, z0), Vector3(b.x, b.y + lift.y, z0), Vector3(b.x, b.y + lift.w, z1), out, ua, ub, ub)
	p.tri(Vector3(a.x, a.y + lift.x, z0), Vector3(b.x, b.y + lift.w, z1), Vector3(a.x, a.y + lift.z, z1), out, ua, ub, ua)

# ---- under the floor
static func _underframe(p: Pen, o: Dictionary) -> void:
	p.paint("boards", Pen.GEAR, 0.4)
	p.quad(Vector3(-1.5, SILL - 0.02, -6.4), Vector3(1.5, SILL - 0.02, -6.4), Vector3(1.5, SILL - 0.02, 6.4), Vector3(-1.5, SILL - 0.02, 6.4), Vector3.DOWN)
	# fish-belly sole bars: shallow over the bogies, deep between them; a channel with its flanges turned inwards
	var belly: Array[Vector2] = [Vector2(-6.44, 1.04), Vector2(-3.0, 1.04), Vector2(-2.0, 0.80), Vector2(2.0, 0.80), Vector2(3.0, 1.04), Vector2(6.44, 1.04)]
	for s: float in [-1.0, 1.0]:
		p.paint("black", Pen.GEAR)
		var side := PackedVector2Array(belly)
		side.append_array([Vector2(6.44, SILL), Vector2(-6.44, SILL)])
		p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector3(s, 0, 0), side, [], 1.485, 1.51, "fb")
		for k in belly.size() - 1:
			var a := Vector3(s * 1.51, belly[k].y, belly[k].x)
			var b := Vector3(s * 1.51, belly[k + 1].y, belly[k + 1].x)
			var inw := Vector3(-s * 0.11, 0, 0)
			p.quad(a, b, b + inw, a + inw, Vector3.DOWN)
		for z: float in [-1.7, 1.7]:  # stiffeners on the deep part
			p.box(Vector3(minf(s * 1.51, s * 1.545), 0.82, z - 0.012), Vector3(maxf(s * 1.51, s * 1.545), SILL - 0.05, z + 0.012), ("x" if s > 0.0 else "X") + "Y")
		# the step under the door, one hanger bent
		p.paint("steel", Pen.GEAR, 0.0, 0.4)
		var kick := float(o["stepBent"]) * s
		p.tube([Vector3(s * 1.50, 0.86, -0.30), Vector3(s * 1.50, 0.50, -0.30 + kick), Vector3(s * 1.50, 0.50 - absf(kick) * 0.4, 0.30 + kick), Vector3(s * 1.50, 0.86, 0.30)], 0.016, 4)
		p.box(Vector3(minf(s * 1.41, s * 1.55), 0.475, -0.28 + kick), Vector3(maxf(s * 1.41, s * 1.55), 0.50, 0.28 + kick))
	p.paint("black", Pen.GEAR, 0.15)
	p.box(Vector3(-0.17, 0.90, -3.2), Vector3(0.17, SILL - 0.02, 3.2), "Y")   # the centre sill
	for h: float in [-1.0, 1.0]:
		p.box(Vector3(-0.17, 1.0, minf(h * 3.2, h * 6.4)), Vector3(0.17, SILL - 0.02, maxf(h * 3.2, h * 6.4)), "Y")
	for z: float in [-4.3, -2.6, -1.0, 1.0, 2.6, 4.3]:  # cross members
		p.box(Vector3(-1.49, 1.02, z - 0.05), Vector3(1.49, SILL - 0.02, z + 0.05), "xXY")
	# buffer beams: a channel, web outside, the lower corners cut
	for sz: float in [-1.0, 1.0]:
		p.paint("black", Pen.GEAR)
		p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3(0, 0, sz), PackedVector2Array([Vector2(-1.51, 1.05), Vector2(-1.20, 0.89), Vector2(1.20, 0.89), Vector2(1.51, 1.05), Vector2(1.51, SILL), Vector2(-1.51, SILL)]), [], END - 0.03, END + 0.01)
		p.box(Vector3(-1.20, 0.89, minf(sz * (END - 0.13), sz * (END - 0.03))), Vector3(1.20, 0.905, maxf(sz * (END - 0.13), sz * (END - 0.03))), "xX")
		p.quad(Vector3(-1.5, SILL - 0.004, sz * (END_BOARD - 0.02)), Vector3(1.5, SILL - 0.004, sz * (END_BOARD - 0.02)), Vector3(1.5, SILL - 0.004, sz * END), Vector3(-1.5, SILL - 0.004, sz * END), Vector3.UP)
		for x: float in [-Gear.BUFFER_X, Gear.BUFFER_X]:
			Gear.buffer(p, x, END + 0.01, float(cfg()["bufferFace"]), sz, x * sz > 0.0)
		Gear.coupling(p, END + 0.01, sz, float(o["hoseLean"]) * sz)
	# air brake: cylinder with its rod, tank, distributor, the pipe along the wagon and the pull rods to the bogies
	p.paint("steel", Pen.GEAR, 0.1)
	p.lathe(Vector3(0.62, 0.86, 0.9), Vector3.BACK, Vector3.UP, [Vector2(0.0, -0.02), Vector2(0.17, 0.0), Vector2(0.17, 0.34), Vector2(0.03, 0.40), Vector2(0.03, 0.80)], 6)
	p.lathe(Vector3(-0.66, 0.84, -1.6), Vector3.BACK, Vector3.UP, [Vector2(0.0, -0.05), Vector2(0.13, 0.0), Vector2(0.17, 0.06), Vector2(0.17, 0.80), Vector2(0.13, 0.86), Vector2(0.0, 0.91)], 6)
	p.box(Vector3(0.45, 0.80, -0.55), Vector3(0.70, 1.04, -0.25))
	p.tube([Vector3(0.38, 0.98, -6.4), Vector3(0.52, 1.0, -3.0), Vector3(0.52, 0.98, 3.0), Vector3(-0.38, 0.98, 6.4)], 0.024, 3)
	p.tube([Vector3(0.52, 0.99, -0.4), Vector3(-0.60, 0.95, -0.9)], 0.016, 3)
	p.tube([Vector3(0.62, 0.86, 1.7), Vector3(-0.35, 0.80, 1.7)], 0.03, 4, true)
	for h: float in [-1.0, 1.0]:
		p.tube([Vector3(0.12 * h, 0.82, 1.7), Vector3(0.12 * h, 0.76, h * 3.9)], 0.019, 3)
