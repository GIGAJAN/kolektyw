# The passenger coach of depot 6: a Soviet all-metal carriage (TsMV / Ammendorf type) drawn from its real parts. Smooth welded sides with five
# pressed ribs below the windows, windows and doors set back into the wall, an arched roof with vents and the chimney of the boiler, rubber
# bellows round the gangway doors, battery box, tank, dynamo and pipes under the floor, KVZ-TsNII bogies (depot6_running_gear.gd). One mesh with
# one material per variant (one draw call); what differs between them is in data/depot6/coach.json, the pictures behind the glass and the numbers
# come from tools/bake_wagon_marks.py. Frame: +z along the coach (the boiler end), x across, y from the rail head (m).
class_name Depot6Coach
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Gear := preload("res://scripts/depot6/depot6_running_gear.gd")

const END := 11.85
const SILL := 1.05
const EAVE := 3.45
const WALL_X := 1.385
const RIB_X := 1.412       # crown of the pressed ribs
const RIBS := Vector3(1.425, 0.1375, 5)  # height of the lowest one, step, how many
const RIB_BAND := Vector2(1.34, 2.06)
const CORNER := 1.305      # |x| of an end wall: the corners are cut
const WIN_STEP := 1.66
const WIN := Vector2(0.525, 0.475)    # half width, half height
const WIN_Y := 2.645
const TOILET := Vector2(0.27, 0.30)
const TOILET_AT := Vector2(9.75, 2.80)
const GLASS_X := WALL_X - 0.05
const DARK_X := 1.27       # the dark inside
const DOOR := Vector2(11.12, 0.40)    # z, half width
const DOOR_Y := Vector2(1.16, 3.28)
const DOOR_X := WALL_X - 0.09
const SHEET := 2.9625        # step of the roof's seams; the shader has it too (rolling_photo.json roof_sheet)
# Half of the roof's cross-section: a tight shoulder, then a flat arch.
const ARC := [Vector2(1.40, 3.45), Vector2(1.36, 3.60), Vector2(1.20, 3.735), Vector2(0.70, 3.875), Vector2(0.0, 3.95)]
const VENTS := [Vector2(-0.42, -8.2), Vector2(0.42, -4.4), Vector2(-0.42, -0.6), Vector2(0.42, 3.6), Vector2(-0.42, 7.4)]  # x, z

static var _cache := {}

static func cfg() -> Dictionary:
	return GameData.load_data("depot6/coach")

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
	_roof(p, rng)
	for s: float in [-1.0, 1.0]:
		_end(p, o, s)
	_underframe(p)
	for h: float in [-1.0, 1.0]:
		Gear.passenger_bogie(p, h * float(cfg()["bogieAt"]), 1.0)
	var m := Depot6RollingLook.material("coach")
	m.set_shader_parameter("windows", Vector4(WIN_STEP, WIN.x, WIN_Y - WIN.y, WIN_Y + WIN.y))
	m.set_shader_parameter("panes", load(Depot6RollingLook.TEX + "coach_windows.png"))
	m.set_shader_parameter("has_marks", true)
	m.set_shader_parameter("marks", load(Depot6RollingLook.TEX + String(o["marks"]) + ".png"))
	var far := 0.0
	for q in p.v:
		far = maxf(far, q.length())
	var out := {"mesh": p.mesh(m), "tris": p.tris(), "radius": far}
	_cache[i] = out
	return out

static func _rect(z0: float, y0: float, z1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(z0, y0), Vector2(z1, y0), Vector2(z1, y1), Vector2(z0, y1)])

# A window outline with cut corners round (z, y).
static func _oct(z: float, y: float, h: Vector2, cut: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(z - h.x + cut, y - h.y), Vector2(z + h.x - cut, y - h.y), Vector2(z + h.x, y - h.y + cut), Vector2(z + h.x, y + h.y - cut),
		Vector2(z + h.x - cut, y + h.y), Vector2(z - h.x + cut, y + h.y), Vector2(z - h.x, y + h.y - cut), Vector2(z - h.x, y - h.y + cut)])

static func _has(list: Array, s: float, k: float) -> bool:
	return list.any(func(e: Array) -> bool: return float(e[0]) == s and float(e[1]) == k)

# ---- one long side
static func _side(p: Pen, o: Dictionary, s: float, rng: RandomNumberGenerator) -> void:
	var out := Vector3(s, 0, 0)
	# the wall round the windows, cut by hand: belts, pillars and the corners of the holes (plate() would cost twice the triangles)
	var g := WIN + Vector2(0.03, 0.03)
	var cut := 0.10
	var low := WIN_Y - g.y
	var top := WIN_Y + g.y
	var ends := 5 * WIN_STEP + g.x + 0.05
	p.paint("green", Pen.BODY)
	p.letters = true
	var flat := func(z0: float, y0: float, z1: float, y1: float) -> void:
		p.quad(Vector3(s * WALL_X, y0, z0), Vector3(s * WALL_X, y0, z1), Vector3(s * WALL_X, y1, z1), Vector3(s * WALL_X, y1, z0), out)
	flat.call(-ends, RIB_BAND.y, ends, low)
	flat.call(-ends, top, ends, EAVE)
	for k in range(-5, 7):
		flat.call(maxf((k - 1) * WIN_STEP + g.x, -ends), low, minf(k * WIN_STEP - g.x, ends), top)
	for k in range(-5, 6):
		for a: float in [-1.0, 1.0]:
			for b: float in [-1.0, 1.0]:
				var corner := Vector3(s * WALL_X, WIN_Y + b * g.y, k * WIN_STEP + a * g.x)
				p.tri(corner, corner - Vector3(0, b * cut, 0), corner - Vector3(0, 0, a * cut), out)
	for h: float in [-1.0, 1.0]:
		p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, out, _rect(minf(h * ends, h * 10.6), RIB_BAND.y, maxf(h * ends, h * 10.6), EAVE),
			[_oct(h * TOILET_AT.x, TOILET_AT.y, TOILET + Vector2(0.03, 0.03), 0.08)], 0.0, WALL_X, "f")
	p.letters = false
	p.quad(Vector3(s * WALL_X, SILL, -10.6), Vector3(s * WALL_X, SILL, 10.6), Vector3(s * WALL_X, RIB_BAND.x, 10.6), Vector3(s * WALL_X, RIB_BAND.x, -10.6), out)
	_ribs(p, o, s)
	p.paint("black", Pen.HOLE)
	p.quad(Vector3(s * DARK_X, 1.3, -10.6), Vector3(s * DARK_X, 1.3, 10.6), Vector3(s * DARK_X, EAVE, 10.6), Vector3(s * DARK_X, EAVE, -10.6), out)
	for h: float in [-1.0, 1.0]:
		p.paint("green", Pen.BODY)
		var z0 := h * 10.6
		var z1 := h * (END - 0.08)
		p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, out, _rect(minf(z0, z1), SILL, maxf(z0, z1), EAVE),
			[_rect(h * DOOR.x - DOOR.y, DOOR_Y.x, h * DOOR.x + DOOR.y, DOOR_Y.y)], DOOR_X, WALL_X, "fh")
		p.quad(Vector3(s * WALL_X, SILL, z1), Vector3(s * CORNER, SILL, h * END), Vector3(s * CORNER, EAVE, h * END), Vector3(s * WALL_X, EAVE, z1), Vector3(s, 0, h))
		_door(p, o, s, h)
		_window(p, s, h * TOILET_AT.x, TOILET_AT.y, TOILET, 7)
	# the skirt is folded inwards at the bottom; the rain gutter over the side
	p.paint("green", Pen.FRAME, 0.4)
	p.quad(Vector3(s * WALL_X, SILL, -END + 0.08), Vector3(s * WALL_X, SILL, END - 0.08), Vector3(s * (WALL_X - 0.12), SILL, END - 0.08), Vector3(s * (WALL_X - 0.12), SILL, -END + 0.08), Vector3.DOWN)
	p.paint("steel", Pen.FRAME, 0.1)
	p.quad(Vector3(s * 1.418, 3.42, -END), Vector3(s * 1.418, 3.42, END), Vector3(s * 1.418, 3.462, END), Vector3(s * 1.418, 3.462, -END), out)
	p.quad(Vector3(s * 1.418, 3.42, -END), Vector3(s * 1.418, 3.42, END), Vector3(s * WALL_X, 3.40, END), Vector3(s * WALL_X, 3.40, -END), Vector3.DOWN)
	p.quad(Vector3(s * 1.418, 3.462, -END), Vector3(s * 1.418, 3.462, END), Vector3(s * 1.38, 3.462, END), Vector3(s * 1.38, 3.462, -END), Vector3.UP)
	# the eleven big windows
	var panes: Array = o["panes"]
	var last := -1
	for k in range(-5, 6):
		var cell := int(panes[rng.randi() % panes.size()])
		if cell == last:  # no two neighbours alike
			cell = int(panes[(panes.find(cell) + 1 + rng.randi() % (panes.size() - 1)) % panes.size()])
		last = cell
		_window(p, s, k * WIN_STEP, WIN_Y, WIN, -1 if _has(o["broken"], s, k) else cell)
		if _has(o["boarded"], s, k):
			p.paint("boards", Pen.PLANK)
			for j in 3:
				var home := p.xf
				p.xf = home * Transform3D(Basis(Vector3.RIGHT, rng.randf_range(-0.07, 0.07)), Vector3(s * 1.4115, WIN_Y + (j - 1) * 0.29 + rng.randf_range(-0.04, 0.04), k * WIN_STEP))
				p.box(Vector3(-0.008, -0.075, -0.62 + rng.randf_range(-0.03, 0.05)), Vector3(0.008, 0.075, 0.62 + rng.randf_range(-0.05, 0.03)), "x" if s > 0.0 else "X")
				p.xf = home

# The band of pressed ribs: one real relief, with the knocks it got over the years.
static func _ribs(p: Pen, o: Dictionary, s: float) -> void:
	var line: Array[Vector3] = [Vector3(WALL_X, RIB_BAND.x, 0.1)]   # x, y, dirt on the strip that ends here
	for i in int(RIBS.z):
		var y := RIBS.x + i * RIBS.y
		line.append_array([Vector3(WALL_X, y - 0.046, 0.12), Vector3(RIB_X, y - 0.020, 0.32), Vector3(RIB_X, y + 0.020, -1.0), Vector3(WALL_X, y + 0.046, 0.0)])
	line.append(Vector3(WALL_X, RIB_BAND.y, 0.12))
	var cuts: Array[Vector2] = [Vector2(-10.6, 0.0)]   # z, how deep
	var dents: Array = (o["dents"] as Array).filter(func(d: Array) -> bool: return float(d[0]) == s)
	dents.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) < float(b[1]))
	for d: Array in dents:
		cuts.append_array([Vector2(float(d[1]) - float(d[2]), 0.0), Vector2(float(d[1]) - float(d[2]) * 0.2, float(d[3])), Vector2(float(d[1]) + float(d[2]), 0.0)])
	cuts.append(Vector2(10.6, 0.0))
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		p.paint("green", Pen.BODY, maxf(b.z, 0.0), 1.0 if b.z < 0.0 else 0.0)
		for k in cuts.size() - 1:
			var q: Array[Vector3] = []
			for c: Vector2 in [cuts[k], cuts[k + 1]]:
				for e: Vector3 in ([a, b] if q.is_empty() else [b, a]):
					q.append(Vector3(s * (e.x - c.y * sin(PI * inverse_lerp(RIB_BAND.x, RIB_BAND.y, e.y))), e.y, c.x))
			p.quad(q[0], q[1], q[2], q[3], Vector3(s, 0.0, 0.0))
	p.paint("green", Pen.BODY, 0.1)
	for i in int(RIBS.z):  # their ends
		var y := RIBS.x + i * RIBS.y
		for h: float in [-1.0, 1.0]:
			p.quad(Vector3(s * WALL_X, y - 0.046, h * 10.6), Vector3(s * RIB_X, y - 0.020, h * 10.6), Vector3(s * RIB_X, y + 0.020, h * 10.6), Vector3(s * WALL_X, y + 0.046, h * 10.6), Vector3(0, 0, h))

# A window 5 cm deep in the wall: a steel frame round it, black rubber down to the glass, the glass with its picture, the rail of the opening pane.
# cell = picture of coach_windows.png, -1 = the glass is gone, only teeth stand in the frame.
static func _window(p: Pen, s: float, z: float, y: float, h: Vector2, cell: int, wall := WALL_X) -> void:
	var cut := 0.10 if h.x > 0.4 else 0.07
	var r0 := _oct(z, y, h + Vector2(0.05, 0.05), cut + 0.01)
	var r1 := _oct(z, y, h + Vector2(0.015, 0.015), cut)
	var r2 := _oct(z, y, h - Vector2(0.02, 0.02), cut - 0.01)
	var glass := wall - (WALL_X - GLASS_X)
	var at := func(q: Vector2, x: float) -> Vector3: return Vector3(s * x, q.y, q.x)
	for i in 8:
		var j := (i + 1) % 8
		var mid := (r1[i] + r1[j]) * 0.5 - Vector2(z, y)
		p.paint("steel", Pen.FRAME, 0.35 if i == 0 else 0.0)
		p.quad(at.call(r0[i], wall), at.call(r0[j], wall), at.call(r1[j], wall + 0.017), at.call(r1[i], wall + 0.017), Vector3(s, mid.y * 0.3, mid.x * 0.3))
		p.paint("black", Pen.FRAME, 0.2 if i == 0 else 0.0)
		p.quad(at.call(r1[i], wall + 0.017), at.call(r1[j], wall + 0.017), at.call(r2[j], glass), at.call(r2[i], glass), Vector3(0, -mid.y, -mid.x))
	p.paint("black", Pen.PANE)
	var first := p.v.size()
	if cell < 0:
		cell = 4
		var hole := PackedVector2Array([Vector2(z - 0.40, y - 0.18), Vector2(z - 0.22, y - 0.40), Vector2(z - 0.02, y - 0.30), Vector2(z + 0.20, y - 0.43), Vector2(z + 0.41, y - 0.12),
			Vector2(z + 0.30, y + 0.10), Vector2(z + 0.10, y + 0.05), Vector2(z - 0.12, y + 0.14), Vector2(z - 0.36, y + 0.08)])
		p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, Vector3(s, 0, 0), r2, [hole], 0.0, glass, "f")
	else:
		for i in range(1, 7):
			p.tri(at.call(r2[0], glass), at.call(r2[i], glass), at.call(r2[i + 1], glass), Vector3(s, 0, 0))
	var back := p.xf.affine_inverse()
	for k in range(first, p.v.size()):
		var q := back * p.v[k]
		var u := Vector2(-s * (q.z - z) / (WIN.x * 2.0), -(q.y - y) / (WIN.y * 2.0))
		p.uv[k] = (Vector2(cell % 4 + 0.5, cell / 4 + 0.5) + u.clampf(-0.485, 0.485)) / Vector2(4, 2)
	p.paint("steel", Pen.FRAME)
	if h.x > 0.4:  # the narrow pane at the top tips open
		p.box(Vector3(minf(s * glass, s * (glass + 0.026)), y + h.y * 0.34, z - h.x + 0.02), Vector3(maxf(s * glass, s * (glass + 0.026)), y + h.y * 0.34 + 0.036, z + h.x - 0.02), "zZy" + ("x" if s > 0.0 else "X"))

# An entrance door in its recess, side s, end h: leaf, small window, two rails for the hands, the tipped-up footplate, the steps below.
static func _door(p: Pen, o: Dictionary, s: float, h: float) -> void:
	var z := h * DOOR.x
	var out := Vector3(s, 0, 0)
	var home := p.xf
	var ajar := _has(o["ajar"], s, h)
	if ajar:
		# the leaf swings inwards on the hinges nearest the end of the coach; behind it nothing but dark
		p.paint("black", Pen.HOLE)
		var lo := Vector3(minf(s * 0.55, s * DOOR_X), DOOR_Y.x, z - DOOR.y)
		var hi := Vector3(maxf(s * 0.55, s * DOOR_X), DOOR_Y.y, z + DOOR.y)
		p.quad(Vector3(s * 0.55, lo.y, lo.z), Vector3(s * 0.55, lo.y, hi.z), Vector3(s * 0.55, hi.y, hi.z), Vector3(s * 0.55, hi.y, lo.z), out)
		for e: float in [-1.0, 1.0]:
			p.quad(Vector3(lo.x, lo.y, z + e * DOOR.y), Vector3(hi.x, lo.y, z + e * DOOR.y), Vector3(hi.x, hi.y, z + e * DOOR.y), Vector3(lo.x, hi.y, z + e * DOOR.y), Vector3(0, 0, -e))
		p.quad(Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z), Vector3.DOWN)
		p.paint("steel", Pen.GEAR, 0.4)
		p.quad(lo, Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z), Vector3.UP)
		var hinge := Vector3(s * DOOR_X, 0, z + h * (DOOR.y - 0.01))
		p.xf = home * Transform3D(Basis.IDENTITY, hinge) * Transform3D(Basis(Vector3.UP, s * h * 0.62), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -hinge)
	p.paint("green", Pen.BODY)
	var pane := Vector2(0.17, 0.33)
	var pane_y := 2.66
	p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, out, _rect(z - DOOR.y, DOOR_Y.x, z + DOOR.y, DOOR_Y.y), [_oct(z, pane_y, pane + Vector2(0.03, 0.03), 0.07)], DOOR_X - 0.03, DOOR_X, "fbr" if ajar else "f")
	_window(p, s, z, pane_y, pane, 7, DOOR_X)
	# the pressed panel of the lower half, a scratched kick plate, the handle
	_panel(p, s, DOOR_X, 0.014, Vector4(z - 0.27, 1.50, z + 0.27, 2.12))
	p.paint("steel", Pen.GEAR, 0.0, 0.8)
	p.box(Vector3(minf(s * DOOR_X, s * (DOOR_X + 0.035)), 2.19, z - h * 0.29 - 0.06), Vector3(maxf(s * DOOR_X, s * (DOOR_X + 0.035)), 2.215, z - h * 0.29 + 0.06), "yzZ" + ("x" if s > 0.0 else "X"))
	p.xf = home
	p.paint("steel", Pen.GEAR, 0.0, 0.8)
	for e: float in [-1.0, 1.0]:
		var rz := z + e * (DOOR.y - 0.018)
		p.tube([Vector3(s * 1.36, 1.50, rz), Vector3(s * 1.36, 2.90, rz)], 0.018, 4)
	# the footplate over the steps, tipped up against the door
	p.paint("steel", Pen.GEAR, 0.1, 0.35)
	var lean := 0.05 if not ajar else 0.02
	p.plate(Vector3(s * (DOOR_X + 0.035), DOOR_Y.x + 0.01, z), Vector3.BACK, Vector3(-s * lean, 1, 0), out, _rect(-0.32, 0.0, 0.32, 0.30), [], 0.0, 0.018, "fr")
	# the steps
	var gone := _has(o["noStep"], s, h)
	for e: float in [-1.0, 1.0]:
		p.paint("black", Pen.GEAR)
		p.plate(Vector3(0, 0, z + e * 0.36), out, Vector3.UP, Vector3(0, 0, e), PackedVector2Array([Vector2(1.14, SILL + 0.02), Vector2(1.36, SILL + 0.02), Vector2(1.395, 0.46), Vector2(1.17, 0.46)]), [], -0.01, 0.01, "fb")
	p.paint("steel", Pen.GEAR, 0.0, 0.5)
	for k in 2:
		var y := 0.47 + 0.30 * k
		if k == 0 and gone:
			continue
		p.xf = home * Transform3D(Basis(Vector3.RIGHT, 0.10 if gone else 0.0), Vector3(s * 1.28, y, z))
		p.box(Vector3(-0.125, -0.014, -0.355), Vector3(0.125, 0.014, 0.355), "zZ")
	p.xf = home

# A pressed panel standing `high` off a wall at x; r = z0, y0, z1, y1.
static func _panel(p: Pen, s: float, x: float, high: float, r: Vector4) -> void:
	var t := 0.022
	var o := _rect(r.x, r.y, r.z, r.w)
	var n := _rect(r.x + t, r.y + t, r.z - t, r.w - t)
	p.paint("green", Pen.BODY, 0.25)
	for i in 4:
		var j := (i + 1) % 4
		var m := (o[i] + o[j]) * 0.5 - (o[0] + o[2]) * 0.5
		p.quad(Vector3(s * x, o[i].y, o[i].x), Vector3(s * x, o[j].y, o[j].x), Vector3(s * (x + high), n[j].y, n[j].x), Vector3(s * (x + high), n[i].y, n[i].x), Vector3(s, m.y, m.x))
	p.paint("green", Pen.BODY)
	p.quad(Vector3(s * (x + high), n[0].y, n[0].x), Vector3(s * (x + high), n[1].y, n[1].x), Vector3(s * (x + high), n[2].y, n[2].x), Vector3(s * (x + high), n[3].y, n[3].x), Vector3(s, 0, 0))

# ---- the roof
static func _roof(p: Pen, rng: RandomNumberGenerator) -> void:
	var mid := ARC.size() - 1
	var arc: Array[Vector3] = []   # x, y, metres along the arc from the crown
	arc.resize(2 * mid + 1)
	for i in range(mid, -1, -1):
		var far: float = 0.0 if i == mid else arc[2 * mid - i - 1].z + (ARC[i] as Vector2).distance_to(ARC[i + 1])
		arc[2 * mid - i] = Vector3(ARC[i].x, ARC[i].y, far)
		arc[i] = Vector3(-ARC[i].x, ARC[i].y, -far)
	var chimney := 10.35
	for k in range(-4, 4):
		var z0 := k * SHEET
		p.paint("steel", Pen.ROOF, 0.22 if k == 3 else rng.randf_range(0.0, 0.06))   # the boiler has smoked over the last sheet
		for i in arc.size() - 1:
			p.facet(arc[i], arc[i + 1], z0, z0 + SHEET)
		if k == -4:
			continue
		p.paint("steel", Pen.ROOF, 0.10)
		for i in arc.size() - 1:
			for h: float in [-1.0, 1.0]:
				p.facet(arc[i], arc[i + 1], minf(z0, z0 + h * 0.04), maxf(z0, z0 + h * 0.04), Vector4(0.0, 0.0, 0.018, 0.018) if h < 0.0 else Vector4(0.018, 0.018, 0.0, 0.0))
	for e: Vector2 in VENTS:
		var at := Vector3(e.x, 3.905, e.y)
		p.paint("steel", Pen.GEAR, 0.1)
		p.lathe(at, Vector3.UP, Vector3.BACK, [Vector2(0.10, -0.02), Vector2(0.09, 0.05)], 6)
		p.lathe(at, Vector3.UP, Vector3.BACK, [Vector2(0.09, 0.05), Vector2(0.18, 0.045), Vector2(0.17, 0.085), Vector2(0.0, 0.135)], 6)
	p.paint("black", Pen.GEAR, 0.4)
	p.lathe(Vector3(0.55, 3.88, chimney), Vector3.UP, Vector3.BACK, [Vector2(0.14, 0.0), Vector2(0.085, 0.03), Vector2(0.08, 0.11)], 8)
	p.paint("steel", Pen.GEAR, 0.5)
	p.lathe(Vector3(0.55, 3.88, chimney), Vector3.UP, Vector3.BACK, [Vector2(0.08, 0.11), Vector2(0.15, 0.105), Vector2(0.0, 0.165)], 8)
	p.paint("steel", Pen.GEAR)   # the filler hatch of the water tank
	p.box(Vector3(-0.78, 3.80, -10.75), Vector3(-0.36, 3.955, -10.25), "y")

# ---- an end; sz = +1 the boiler end, with the ladder to the roof
static func _end(p: Pen, o: Dictionary, sz: float) -> void:
	var out := Vector3(0, 0, sz)
	var shoulder := Vector2(CORNER, lerpf(ARC[1].y, ARC[2].y, inverse_lerp(ARC[1].x, ARC[2].x, CORNER)))
	var wall := PackedVector2Array([Vector2(-CORNER, SILL), Vector2(CORNER, SILL), shoulder])
	for k in range(2, ARC.size()):
		wall.append(ARC[k])
	for k in range(ARC.size() - 2, 1, -1):
		wall.append(Vector2(-ARC[k].x, ARC[k].y))
	wall.append(Vector2(-shoulder.x, shoulder.y))
	p.paint("green", Pen.BODY)
	p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, out, wall, [_rect(-0.37, 1.28, 0.37, 3.18)], END - 0.05, END, "fh")
	for s: float in [-1.0, 1.0]:  # the shoulder of the roof over the cut corner
		p.quad(Vector3(s * CORNER, EAVE, sz * END), Vector3(s * 1.40, EAVE, sz * END), Vector3(s * ARC[1].x, ARC[1].y, sz * END), Vector3(s * CORNER, shoulder.y, sz * END), out)
		p.tri(Vector3(s * CORNER, EAVE, sz * END), Vector3(s * 1.40, EAVE, sz * END), Vector3(s * WALL_X, EAVE, sz * (END - 0.08)), Vector3.DOWN)
	# the gangway door
	p.paint("green", Pen.BODY, 0.2)
	p.quad(Vector3(-0.37, 1.28, sz * (END - 0.05)), Vector3(0.37, 1.28, sz * (END - 0.05)), Vector3(0.37, 3.18, sz * (END - 0.05)), Vector3(-0.37, 3.18, sz * (END - 0.05)), out)
	p.paint("black", Pen.HOLE)
	p.quad(Vector3(-0.18, 2.25, sz * (END - 0.044)), Vector3(0.18, 2.25, sz * (END - 0.044)), Vector3(0.18, 2.95, sz * (END - 0.044)), Vector3(-0.18, 2.95, sz * (END - 0.044)), out)
	_bellows(p, sz)
	# lamps: a dull lens in a deep ring
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * 1.0, 3.30, 0)
		p.paint("steel", Pen.GEAR)
		p.lathe(at, out, Vector3.UP, [Vector2(0.105, END), Vector2(0.10, END + 0.07), Vector2(0.075, END + 0.07)], 7)
		p.paint("red" if s > 0.0 else "yellow", Pen.GEAR, 0.1)
		p.lathe(at, out, Vector3.UP, [Vector2(0.075, END + 0.07), Vector2(0.0, END + 0.05)], 7)
		if s * sz > 0.0:
			continue
		p.paint("steel", Pen.GEAR, 0.0, 0.7)
		p.tube([Vector3(s * 1.22, 1.42, sz * END), Vector3(s * 1.22, 1.44, sz * (END + 0.06)), Vector3(s * 1.22, 2.3, sz * (END + 0.06)), Vector3(s * 1.22, 2.32, sz * END)], 0.014, 3)
	if sz > 0.0:
		p.paint("steel", Pen.GEAR, 0.0, 0.4)
		var z := END + 0.08
		for x: float in [0.80, 1.10]:
			p.tube([Vector3(x, 1.36, END), Vector3(x, 1.38, z), Vector3(x, 3.72, z), Vector3(x, 3.86, END - 0.03), Vector3(x, 3.80, END - 0.30)], 0.02, 3)
		for i in 7:
			p.tube([Vector3(0.80, 1.55 + i * 0.32, z), Vector3(1.10, 1.55 + i * 0.32, z)], 0.017, 3)
	# buffer beam, buffers, coupling
	p.paint("black", Pen.GEAR)
	p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, out, PackedVector2Array([Vector2(-1.30, 1.0), Vector2(-1.12, 0.86), Vector2(1.12, 0.86), Vector2(1.30, 1.0), Vector2(1.30, 1.22), Vector2(-1.30, 1.22)]), [], END - 0.06, END + 0.01)
	for x: float in [-Gear.BUFFER_X, Gear.BUFFER_X]:
		Gear.buffer(p, x, END + 0.01, float(cfg()["bufferFace"]), sz, x * sz > 0.0)
	Gear.coupling(p, END + 0.01, sz, float(o["hoseLean"]) * sz)

# Three fat rubber folds round the gangway door, a steel frame that meets the next coach, the bridge plate.
static func _bellows(p: Pen, sz: float) -> void:
	var path: Array[Vector2] = [Vector2(-0.58, 1.29), Vector2(-0.58, 3.16), Vector2(-0.42, 3.32), Vector2(0.42, 3.32), Vector2(0.58, 3.16), Vector2(0.58, 1.29)]
	var away: Array[Vector2] = []   # outwards at every corner, long enough to keep the thickness
	for i in path.size():
		var a := (path[i] - path[maxi(i - 1, 0)]).normalized() if i > 0 else (path[1] - path[0]).normalized()
		var b := (path[mini(i + 1, path.size() - 1)] - path[i]).normalized() if i < path.size() - 1 else a
		var n := (Vector2(-a.y, a.x) + Vector2(-b.y, b.x)).normalized()
		away.append(n / n.dot(Vector2(-a.y, a.x)))
	var fold: Array[Vector2] = []   # how far out, z
	for k in 3:
		var z := END + k * 0.105
		fold.append_array([Vector2(-0.01, z), Vector2(0.07, z + 0.022), Vector2(0.07, z + 0.080)])
	fold.append(Vector2(-0.01, END + 0.315))
	var at := func(i: int, r: float, z: float) -> Vector3: return Vector3(path[i].x + away[i].x * r, path[i].y + away[i].y * r, sz * z)
	for i in path.size() - 1:
		var up := (away[i] + away[i + 1]) * 0.5
		var o := Vector3(up.x, up.y, 0)
		for k in fold.size() - 1:
			p.paint("black", Pen.GEAR, 0.35 if k % 3 == 2 else 0.0)
			p.quad(at.call(i, fold[k].x, fold[k].y), at.call(i + 1, fold[k].x, fold[k].y), at.call(i + 1, fold[k + 1].x, fold[k + 1].y), at.call(i, fold[k + 1].x, fold[k + 1].y),
				o * (fold[k + 1].y - fold[k].y) + Vector3(0, 0, -sz) * (fold[k + 1].x - fold[k].x))
		p.paint("black", Pen.GEAR, 0.3)
		p.quad(at.call(i, -0.10, END), at.call(i + 1, -0.10, END), at.call(i + 1, -0.10, END + 0.31), at.call(i, -0.10, END + 0.31), -o)
		p.paint("steel", Pen.GEAR, 0.0, 0.45)
		p.quad(at.call(i, -0.12, END + 0.355), at.call(i + 1, -0.12, END + 0.355), at.call(i + 1, 0.075, END + 0.355), at.call(i, 0.075, END + 0.355), Vector3(0, 0, sz))
		p.quad(at.call(i, 0.075, END + 0.31), at.call(i + 1, 0.075, END + 0.31), at.call(i + 1, 0.075, END + 0.355), at.call(i, 0.075, END + 0.355), o)
		p.quad(at.call(i, -0.12, END + 0.31), at.call(i + 1, -0.12, END + 0.31), at.call(i + 1, -0.12, END + 0.355), at.call(i, -0.12, END + 0.355), -o)
	p.paint("steel", Pen.GEAR, 0.0, 0.5)
	p.box(Vector3(-0.50, 1.275, minf(sz * END, sz * (END + 0.36))), Vector3(0.50, 1.30, maxf(sz * END, sz * (END + 0.36))), "z" if sz > 0.0 else "Z")

# ---- under the floor
static func _underframe(p: Pen) -> void:
	p.paint("black", Pen.GEAR, 0.4)
	p.quad(Vector3(-1.32, SILL + 0.03, -END), Vector3(1.32, SILL + 0.03, -END), Vector3(1.32, SILL + 0.03, END), Vector3(-1.32, SILL + 0.03, END), Vector3.DOWN)
	p.paint("black", Pen.GEAR, 0.1)
	for s: float in [-1.0, 1.0]:
		p.box(Vector3(s * 1.20 - 0.03, 0.90, -END + 0.05), Vector3(s * 1.20 + 0.03, SILL + 0.03, END - 0.05), "zZY")
	p.box(Vector3(-0.17, 0.90, -END + 0.05), Vector3(0.17, SILL + 0.03, END - 0.05), "zZY")
	for z: float in [-5.8, -1.3, 1.3, 5.8]:
		p.box(Vector3(-1.2, 0.95, z - 0.05), Vector3(1.2, SILL + 0.03, z + 0.05), "xXY")
	# the battery box on one side, a smaller one with the switchgear across from it: bent steel, two lids with a real edge
	for b: Array in [[1.0, 1.55, 3.55], [-1.0, -3.0, -1.7]]:
		var s: float = b[0]
		p.paint("black", Pen.GEAR)
		p.plate(Vector3.ZERO, Vector3(s, 0, 0), Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(0.62, 0.98), Vector2(0.62, 0.47), Vector2(0.70, 0.40), Vector2(1.22, 0.40), Vector2(1.31, 0.50), Vector2(1.31, 0.98)]), [], b[1], b[2])
		var half := (float(b[2]) - float(b[1])) * 0.5
		for k in 2:
			var z0 := float(b[1]) + k * half + 0.05
			p.paint("steel", Pen.GEAR, 0.1)
			p.box(Vector3(minf(s * 1.31, s * 1.328), 0.53, z0), Vector3(maxf(s * 1.31, s * 1.328), 0.94, z0 + half - 0.10), "x" if s > 0.0 else "X")
	# the water tank with its straps, the air tank and the brake cylinder
	p.paint("steel", Pen.GEAR, 0.05)
	p.lathe(Vector3(-0.78, 0.68, 0.9), Vector3.BACK, Vector3.UP, [Vector2(0.0, -0.06), Vector2(0.27, 0.04), Vector2(0.27, 2.2), Vector2(0.0, 2.30)], 8)
	for z: float in [1.4, 2.7]:
		p.tube([Vector3(-1.07, 1.0, z), Vector3(-1.07, 0.58, z), Vector3(-0.93, 0.42, z), Vector3(-0.70, 0.40, z)], 0.018, 3)
	p.lathe(Vector3(0.70, 0.74, -2.6), Vector3.BACK, Vector3.UP, [Vector2(0.0, -0.05), Vector2(0.17, 0.02), Vector2(0.17, 0.95), Vector2(0.0, 1.02)], 6)
	p.lathe(Vector3(0.55, 0.76, -0.9), Vector3.BACK, Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.18, 0.0), Vector2(0.18, 0.32), Vector2(0.03, 0.38), Vector2(0.03, 0.80)], 6)
	p.tube([Vector3(0.55, 0.76, -0.1), Vector3(-0.25, 0.72, -0.1)], 0.028, 4)
	for h: float in [-1.0, 1.0]:
		p.tube([Vector3(0.10 * h, 0.72, -0.1), Vector3(0.10 * h, 0.66, h * 7.4)], 0.018, 3)
		p.paint("black", Pen.GEAR)
		p.tube([Vector3(h * 0.95, SILL + 0.03, h * 10.45), Vector3(h * 0.97, 0.45, h * 10.50)], 0.06, 4)   # the pipe of the toilet
		p.paint("steel", Pen.GEAR, 0.1)
	p.tube([Vector3(1.28, 0.99, -10.4), Vector3(1.28, 0.98, 1.4), Vector3(1.27, 1.0, 10.4)], 0.028, 4)
	p.tube([Vector3(-1.28, 0.99, -10.4), Vector3(-1.28, 0.985, 10.4)], 0.028, 4)
	# the dynamo and its drive: a pulley on the end of an axle, the belt, a small pulley with the shaft to the machine
	var axle := float(cfg()["bogieAt"]) - Gear.P_AXLE
	p.paint("black", Pen.GEAR, 0.1)
	p.lathe(Vector3(0.10, 0.70, 5.0), Vector3.BACK, Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.21, 0.02), Vector2(0.21, 0.52), Vector2(0.0, 0.60)], 8)
	p.paint("steel", Pen.GEAR, 0.0, 0.8)
	var small := Vector3(1.21, 0.78, axle - 0.72)
	p.lathe(Vector3(1.16, Gear.WHEEL_R, axle), Vector3.RIGHT, Vector3.UP, [Vector2(0.155, 0.0), Vector2(0.155, 0.09), Vector2(0.0, 0.07)], 8)
	p.lathe(small - Vector3(0.05, 0, 0), Vector3.RIGHT, Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.09, 0.0), Vector2(0.09, 0.09), Vector2(0.0, 0.09)], 6)
	p.tube([small, Vector3(0.12, 0.70, 5.6)], 0.03, 4)
	p.paint("black", Pen.FRAME)
	var way := Vector3(0, small.y - Gear.WHEEL_R, small.z - axle).normalized()
	var up := Vector3(0, -way.z, way.y)
	for e: float in [-1.0, 1.0]:
		var a := Vector3(1.175, Gear.WHEEL_R, axle) + up * e * 0.158
		var b := Vector3(1.175, small.y, small.z) + up * e * 0.092
		var wide := Vector3(0.06, 0, 0)
		p.quad(a, a + wide, b + wide, b, up * e)
		p.quad(a, a + wide, b + wide, b, -up * e)
		p.quad(a + wide, b + wide, b + wide - up * e * 0.014, a + wide - up * e * 0.014, Vector3.RIGHT)
