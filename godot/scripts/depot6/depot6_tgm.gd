# The diesel shunter of depot 6 after a Soviet TGM23: three coupled axles driven by a jackshaft and side rods, a plate frame inside the
# wheels, a long low hood with a rounded top and louvred doors, the cab at one end under an arched roof. Mostly silhouette: bolts and
# hinges are left to the paint. One mesh, three surfaces: photo paint, glass (depot6_loco_atlas.gd), the clean number plates 0417.
# Numbers: data/depot6/tgm.json. Running gear below the footplate: depot6_tgm_gear.gd.
class_name Depot6Tgm
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Kit := preload("res://scripts/depot6/depot6_loco_kit.gd")
const Atlas := preload("res://scripts/depot6/depot6_loco_atlas.gd")

const DECK := 1.40          # the footplate
const HOOD_X := 1.0
const CAB_X := 1.40
const CAB_BACK := -4.26
const CAB_FRONT := -1.90
const CAB_EAVE := 3.98
const STRIPE := Vector2(1.72, 1.86)
# Half of the hood's cross-section from the side wall up over the bend to the middle.
const HOOD_ARC := [Vector2(1.0, 1.40), Vector2(1.0, 2.60), Vector2(0.965, 2.74), Vector2(0.87, 2.86), Vector2(0.73, 2.93), Vector2(0.38, 2.97), Vector2(0.0, 2.985)]
# Half of the cab roof: the gutter's edge, a tight bend, a flat arch.
const ROOF_ARC := [Vector2(1.53, 3.98), Vector2(1.44, 4.09), Vector2(1.08, 4.20), Vector2(0.56, 4.27), Vector2(0.0, 4.295)]

static var _made := {}

static func cfg() -> Dictionary:
	return GameData.load_data("depot6/tgm")

# {mesh, tris, radius, surfaces}
static func model() -> Dictionary:
	if not _made.is_empty():
		return _made
	var c := cfg()
	var p := Pen.new()       # photo paint
	var a := Pen.new()       # glass
	var plates := Pen.new()  # 0417
	Depot6TgmGear.add(p, a, c)
	_drop_hidden(p)
	_hood(p, a, c)
	_hood_top(p, a, c)
	_deck(p, a)
	_cab(p, a)
	_cab_roof(p, a)
	_plates(p, plates, c)
	var pm := Depot6RollingLook.material("shunter", "black", "shunter_marks_2")
	pm.set_shader_parameter("marks_clean", true)
	_made = Kit.mesh([[p, Kit.paint_material("shunter", c["look"])], [a, Atlas.material()], [plates, pm]])
	return _made

# Throws away what no eye can reach: faces of wheels, springs, shoes and rods that look inwards at the frame plate from close behind it.
static func _drop_hidden(p: Pen) -> void:
	var keep := Pen.new()
	for i in range(0, p.v.size(), 3):
		var side := signf(p.v[i].x)
		var hidden := absf(p.n[i].x + side) < 0.02
		for k in 3:
			hidden = hidden and absf(p.v[i + k].x) > 0.71 and p.v[i + k].y > 0.76 and absf(p.v[i + k].z) < 3.9
		if hidden:
			continue
		for k in 3:
			keep.v.append(p.v[i + k])
			keep.n.append(p.n[i + k])
			keep.uv.append(p.uv[i + k])
			keep.uv2.append(p.uv2[i + k])
			keep.col.append(p.col[i + k])
	p.v = keep.v
	p.n = keep.n
	p.uv = keep.uv
	p.uv2 = keep.uv2
	p.col = keep.col

static func _both(arc: Array) -> Array:
	var out := arc.duplicate()
	for i in range(arc.size() - 2, -1, -1):
		out.append(Vector2(-arc[i].x, arc[i].y))
	return out

static func _ring(arc: Array, z: float, wide := 1.0, drop := 0.0) -> Array:
	var out: Array = []
	for q: Vector2 in arc:
		out.append(Vector3(q.x * wide, q.y - (drop if q.y > DECK + 0.01 else 0.0), z))
	return out

# ---- the hood
static func _hood(p: Pen, a: Pen, c: Dictionary) -> void:
	var z0 := float(c["hood"][0])
	var z1 := float(c["hood"][1])
	var z2 := float(c["hood"][2])
	var bays := 4
	var step := (z1 - z0 - 0.16) / bays
	var ajar: Array = c["ajar"]
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		var holes: Array = []
		var y0 := DECK + 0.12
		var y1 := 2.56
		for k in bays:
			if int(ajar[0]) == int(s) and int(ajar[1]) == k:   # only the door left open shows the dark behind it
				holes.append(Kit.rect(z0 + 0.10 + k * step + 0.05, y0 + 0.02, z0 + 0.10 + (k + 1) * step - 0.05, y1 - 0.02))
		p.paint("green", Pen.BODY)
		p.plate(Vector3(s * HOOD_X, 0, 0), Vector3.BACK, Vector3.UP, out, Kit.rect(z0, DECK, z1, 2.60), holes, -0.05, 0.0, "fh")
		if not holes.is_empty():
			p.paint("black", Pen.HOLE)
			p.quad(Vector3(s * 0.90, y0, z0), Vector3(s * 0.90, y0, z1), Vector3(s * 0.90, y1, z1), Vector3(s * 0.90, y1, z0), out)
		for k in bays:
			_door(p, s, z0 + 0.10 + k * step + 0.035, step - 0.07, y0, y1, k, float(ajar[2]) if int(ajar[0]) == int(s) and int(ajar[1]) == k else 0.0)
		# the stripe between the doors
		p.paint("yellow", Pen.BODY)
		for k in bays + 1:
			var a0 := z0 + 0.10 + k * step - 0.035 if k > 0 else z0
			var a1 := z0 + 0.10 + k * step + 0.035 if k < bays else z1
			p.quad(Vector3(s * (HOOD_X + 0.006), STRIPE.x, a0), Vector3(s * (HOOD_X + 0.006), STRIPE.x, a1), Vector3(s * (HOOD_X + 0.006), STRIPE.y, a1), Vector3(s * (HOOD_X + 0.006), STRIPE.y, a0), out)
	# the bent top, then the tapered nose with its rounded edge
	p.paint("green", Pen.BODY)
	var top := _both(HOOD_ARC.slice(1))
	Kit.skin(p, _ring(top, z0), _ring(top, z1), Vector3(0, 2.0, (z0 + z1) * 0.5))
	var all := _both(HOOD_ARC)
	var mid := Vector3(0, 2.0, 2.6)
	var r1 := _ring(all, z1)
	var r2 := _ring(all, z2 - 0.10, 0.93, 0.05)
	var r3 := _ring(all, z2 - 0.02, 0.90, 0.075)
	var r4 := _ring(all, z2, 0.86, 0.12)
	Kit.skin(p, r1, r2, mid)
	Kit.skin(p, r2, r3, mid)
	Kit.skin(p, r3, r4, mid)
	# nose: the radiator's louvre with real depth
	var face := PackedVector2Array()
	for q: Vector3 in r4:
		face.append(Vector2(q.x, q.y))
	var gy := 2.10
	var gw := 1.26
	var gh := 0.98
	p.plate(Vector3(0, 0, z2), Vector3.RIGHT, Vector3.UP, Vector3.BACK, face, [Kit.rect(-gw / 2.0, gy - gh / 2.0, gw / 2.0, gy + gh / 2.0)], 0.0, 0.0, "f")
	Kit.grille(p, Vector3(0, gy, z2), Vector3.RIGHT, Vector3.UP, Vector3.BACK, gw, gh, 10, 0.12, 0.05, 0.03, int(c["lost"]))
	p.paint("green", Pen.BODY)
	p.box(Vector3(-0.02, gy - gh / 2.0, z2 - 0.03), Vector3(0.02, gy + gh / 2.0, z2 + 0.022), "yYz")
	for s: float in [-1.0, 1.0]:  # tail lamps on the nose
		p.paint("steel", Pen.FRAME, 0.1)
		Kit.lamp(p, a, Vector3(s * 0.74, 1.62, z2 + 0.06), Vector3.BACK, Vector3.UP, 0.065, 0.07, 8, 0.0, "lens_red")
	# the head lamp stands on the nose's top edge
	p.paint("steel", Pen.FRAME, 0.05)
	Kit.lamp(p, a, Vector3(0, 3.03, z2 - 0.01), Vector3.BACK, Vector3.UP, 0.165, 0.24, 10, 0.07)
	p.box(Vector3(-0.07, 2.84, z2 - 0.17), Vector3(0.07, 2.90, z2 - 0.05), "y")

# Louvres pressed out of a sheet: each a slope that sheds the rain and, under its lip, the dark slot it breathes through. `wide` along z
# from z, the lowest slot's foot at y; `step` from one to the next, `proud` = how far a lip stands off the sheet.
static func _louvres(p: Pen, s: float, x: float, z: float, wide: float, y: float, count: int, step: float, proud: float) -> void:
	var out := Vector3(s, 0, 0)
	for i in count:
		var foot := y + step * i
		var lip := foot + step * 0.42
		var top := foot + step * 0.94
		p.paint("black", Pen.HOLE)
		p.quad(Vector3(s * (x + 0.004), foot, z), Vector3(s * (x + 0.004), foot, z + wide), Vector3(s * (x + 0.004), lip, z + wide), Vector3(s * (x + 0.004), lip, z), out)
		p.paint("green", Pen.FRAME)
		p.quad(Vector3(s * (x + proud), lip, z), Vector3(s * (x + proud), lip, z + wide), Vector3(s * x, top, z + wide - 0.02), Vector3(s * x, top, z + 0.02), out + Vector3.UP * 0.5)
		for e: float in [0.0, 1.0]:   # its closed ends
			p.tri(Vector3(s * x, lip, z + wide * e), Vector3(s * (x + proud), lip, z + wide * e), Vector3(s * x, top, z + wide * e + (0.02 - 0.04 * e)), Vector3(0, 0, e * 2.0 - 1.0))

# One door of the hood: a thin leaf, a louvre in its upper half, hinges and a handle. ajar = degrees it stands open.
static func _door(p: Pen, s: float, z: float, w: float, y0: float, y1: float, bay: int, ajar: float) -> void:
	var out := Vector3(s, 0, 0)
	var home := p.xf
	p.xf = home * Transform3D(Basis(Vector3.UP, deg_to_rad(ajar) * s), Vector3(s * HOOD_X, 0, z))   # hinged at its cab-side edge
	var louvre := bay != 1   # one bay has no louvre: only the engine needs air
	p.paint("green", Pen.BODY)
	p.plate(Vector3.ZERO, Vector3.BACK, Vector3.UP, out, Kit.rect(0.0, y0, w, y1), [], -0.012, 0.018, "frb" if ajar > 0.0 else "fr")
	if louvre:
		_louvres(p, s, 0.018, 0.12, w - 0.24, y0 + 0.50, 5, 0.105, 0.05)
	else:
		p.hat(Vector3(s * 0.018, y0 + 0.34, w * 0.5 - 0.35), Vector3(s * 0.018, y0 + 0.34, w * 0.5 + 0.35), out, 0.035, 0.016, 0.0)
		p.hat(Vector3(s * 0.018, y1 - 0.25, w * 0.5 - 0.35), Vector3(s * 0.018, y1 - 0.25, w * 0.5 + 0.35), out, 0.035, 0.016, 0.0)
	p.paint("steel", Pen.GEAR, 0.0, 0.5)
	for y: float in [y0 + 0.10, y1 - 0.06]:
		p.tube([Vector3(s * 0.024, y - 0.05, 0.0), Vector3(s * 0.024, y + 0.05, 0.0)], 0.017, 3)
	p.tube([Vector3(s * 0.018, y0 + 0.47, w - 0.07), Vector3(s * 0.05, y0 + 0.48, w - 0.07), Vector3(s * 0.05, y0 + 0.60, w - 0.075), Vector3(s * 0.018, y0 + 0.61, w - 0.075)], 0.010, 3)
	p.paint("yellow", Pen.BODY)
	p.quad(Vector3(s * 0.023, STRIPE.x, 0), Vector3(s * 0.023, STRIPE.x, w), Vector3(s * 0.023, STRIPE.y, w), Vector3(s * 0.023, STRIPE.y, 0), out)
	p.xf = home

# What stands on the hood: the fan over the radiator, the exhaust, the header tank, a filter box.
static func _hood_top(p: Pen, _a: Pen, _c: Dictionary) -> void:
	var up := Vector3.UP
	var fan := Vector3(0, 2.95, 2.55)
	p.paint("steel", Pen.FRAME, 0.05)
	p.lathe(fan, up, Vector3.BACK, [Vector2(0.50, 0.0), Vector2(0.47, 0.14), Vector2(0.42, 0.14), Vector2(0.42, 0.0)], 14)
	p.paint("black", Pen.HOLE)
	p.lathe(fan, up, Vector3.BACK, [Vector2(0.43, 0.045), Vector2(0.0, 0.045)], 14)
	p.paint("steel", Pen.GEAR, 0.1)
	for i in 5:
		var d := Vector3(cos(TAU * i / 5.0 + 0.3), 0, sin(TAU * i / 5.0 + 0.3))
		var w := d.cross(up)
		p.quad(fan + d * 0.07 - w * 0.03 + up * 0.10, fan + d * 0.07 + w * 0.03 + up * 0.06, fan + d * 0.40 + w * 0.10 + up * 0.06, fan + d * 0.40 - w * 0.10 + up * 0.10, up)
	p.lathe(fan, up, Vector3.BACK, [Vector2(0.09, 0.05), Vector2(0.08, 0.12), Vector2(0.0, 0.12)], 6)
	for x: float in [-0.21, 0.0, 0.21]:  # the guard over it
		p.tube([fan + Vector3(x, 0.15, -sqrt(0.2 - x * x)), fan + Vector3(x, 0.15, sqrt(0.2 - x * x))], 0.010, 3)
	# exhaust: a bent-looking stack with a rain cap that no longer closes
	p.paint("red", Pen.GEAR, 0.35)
	var ex := Vector3(0.34, 2.93, 0.55)
	p.lathe(ex, up, Vector3.BACK, [Vector2(0.20, 0.0), Vector2(0.18, 0.06), Vector2(0.115, 0.09), Vector2(0.105, 0.56), Vector2(0.125, 0.60), Vector2(0.095, 0.60), Vector2(0.09, 0.45), Vector2(0.0, 0.45)], 8)
	var home := p.xf
	p.xf = home * Transform3D(Basis(Vector3.RIGHT, -0.62), ex + Vector3(0, 0.62, -0.12))
	p.box(Vector3(-0.13, 0.0, 0.0), Vector3(0.13, 0.015, 0.25))
	p.xf = home
	# the header tank across the hood in front of the cab
	p.paint("green", Pen.FRAME)
	p.lathe(Vector3(-0.52, 3.12, -1.15), Vector3.RIGHT, up, [Vector2(0.0, 0.0), Vector2(0.165, 0.05), Vector2(0.165, 0.99), Vector2(0.0, 1.04)], 10)
	p.paint("steel", Pen.GEAR)
	for x: float in [-0.30, 0.30]:
		p.box(Vector3(x - 0.025, 2.95, -1.33), Vector3(x + 0.025, 3.20, -0.97), "y")
	p.lathe(Vector3(0.12, 3.27, -1.15), up, Vector3.BACK, [Vector2(0.05, 0.0), Vector2(0.05, 0.06), Vector2(0.0, 0.07)], 6)
	# air filter box with a sloping lid
	p.paint("green", Pen.FRAME, 0.1)
	p.plate(Vector3(-0.32, 0, 0), Vector3.BACK, up, Vector3.RIGHT, PackedVector2Array([Vector2(0.95, 2.94), Vector2(1.62, 2.94), Vector2(1.62, 3.10), Vector2(1.50, 3.17), Vector2(1.07, 3.17), Vector2(0.95, 3.10)]), [], -0.24, 0.24)
	p.paint("steel", Pen.GEAR)
	p.tube([Vector3(-0.32, 3.05, 0.97), Vector3(-0.32, 3.05, 0.62), Vector3(-0.32, 2.94, 0.55)], 0.07, 6)

# ---- the footplate, its valance and the handrails
static func _deck(p: Pen, _a: Pen) -> void:
	p.paint("steel", Pen.BODY, 0.1)
	p.box(Vector3(-1.45, DECK - 0.03, -4.40), Vector3(1.45, DECK, 4.40), "y")
	p.paint("black", Pen.GEAR, 0.3)
	p.quad(Vector3(-1.44, DECK - 0.031, -4.4), Vector3(1.44, DECK - 0.031, -4.4), Vector3(1.44, DECK - 0.031, 4.4), Vector3(-1.44, DECK - 0.031, 4.4), Vector3.DOWN)
	for s: float in [-1.0, 1.0]:
		p.paint("black", Pen.GEAR, 0.0, 0.3)
		p.box(Vector3(minf(s * 1.40, s * 1.43), 1.24, -4.24), Vector3(maxf(s * 1.40, s * 1.43), DECK - 0.03, 4.24), "Y")   # the valance
		p.paint("steel", Pen.FRAME, 0.0, 0.4)
		p.box(Vector3(minf(s * 1.435, s * 1.455), DECK, -1.72), Vector3(maxf(s * 1.435, s * 1.455), DECK + 0.07, 3.66), "y")    # the kick edge
		# handrail along the edge of the running board, one standard knocked in
		p.paint("yellow", Pen.FRAME, 0.15)
		var x := s * 1.41
		p.tube([Vector3(x, 1.80, 3.60), Vector3(x, 2.22, 3.62), Vector3(x, 2.31, 3.52), Vector3(x - s * (0.05 if s > 0.0 else 0.0), 2.31 - (0.03 if s > 0.0 else 0.0), 1.2), Vector3(x, 2.31, -1.0), Vector3(s * 1.405, 2.31, CAB_FRONT + 0.0)], 0.019, 4)
		p.tube([Vector3(x, DECK, 3.60), Vector3(x, 1.80, 3.60)], 0.019, 4)
		for z: float in [2.4, 1.2, 0.0, -1.0]:
			var kick := -s * 0.05 if s > 0.0 and z == 1.2 else 0.0
			p.tube([Vector3(x, DECK, z), Vector3(x + kick, 2.31 + (0.6 * kick * s), z)], 0.015, 4)
		# the corner post by the front steps
		p.tube([Vector3(s * 1.36, DECK, 4.34), Vector3(s * 1.36, 2.24, 4.34), Vector3(s * 1.28, 2.32, 4.34), Vector3(s * 0.86, 2.32, 4.34), Vector3(s * 0.80, 2.24, 4.34), Vector3(s * 0.80, DECK, 4.34)], 0.019, 4)

# ---- the cab
static func _cab(p: Pen, a: Pen) -> void:
	var r := 0.13   # the rounded corners, two facets
	var side := Kit.round_rect(-3.12, 2.72, -2.20, 3.62, 0.09)
	var door := Kit.rect(-4.02, DECK + 0.08, -3.36, 3.78)
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		var at := Vector3(s * CAB_X, 0, 0)
		p.paint("green", Pen.BODY)
		p.plate(at, Vector3.BACK, Vector3.UP, out, Kit.rect(CAB_BACK + r, DECK, CAB_FRONT - r, CAB_EAVE), [side, door], 0.0, 0.0, "f")
		for zz: Array in [[CAB_BACK, 1.0], [CAB_FRONT, -1.0]]:  # corners
			var z := float(zz[0])
			var i := float(zz[1])
			var pts := [Vector2(CAB_X, z + i * r), Vector2(CAB_X - r * 0.29, z + i * r * 0.29), Vector2(CAB_X - r, z)]
			for k in 2:
				var q: Vector2 = pts[k]
				var w: Vector2 = pts[k + 1]
				p.quad(Vector3(s * q.x, DECK, q.y), Vector3(s * w.x, DECK, w.y), Vector3(s * w.x, CAB_EAVE, w.y), Vector3(s * q.x, CAB_EAVE, q.y), Vector3(s, 0, -i))
		p.paint("black", Pen.FRAME)
		Kit.window(p, a, at, Vector3.BACK, Vector3.UP, out, side, 0.045, 0.05)
		p.paint("green", Pen.FRAME, 0.1)
		p.box(Vector3(minf(s * 1.355, s * 1.385), 2.73, -2.69), Vector3(maxf(s * 1.355, s * 1.385), 3.61, -2.63), "yY" + ("x" if s > 0.0 else "X"))   # where the two panes slide past each other
		# rain strip over the window and the door
		p.quad(Vector3(s * 1.40, 3.86, -4.08), Vector3(s * 1.40, 3.86, -2.12), Vector3(s * 1.445, 3.83, -2.12), Vector3(s * 1.445, 3.83, -4.08), Vector3(s, 2, 0))
		p.quad(Vector3(s * 1.40, 3.80, -4.08), Vector3(s * 1.40, 3.80, -2.12), Vector3(s * 1.445, 3.83, -2.12), Vector3(s * 1.445, 3.83, -4.08), Vector3(s, -2, 0))
		# the door, 4 cm into the wall
		p.paint("green", Pen.BODY)
		Kit.frame(p, at, Vector3.BACK, Vector3.UP, out, door, 0.03, 0.04, 0.012)
		var pane := Kit.round_rect(-3.91, 2.78, -3.47, 3.60, 0.07)
		p.plate(at, Vector3.BACK, Vector3.UP, out, door, [pane], 0.0, -0.04, "f")
		p.paint("black", Pen.FRAME)
		Kit.window(p, a, at - out * 0.04, Vector3.BACK, Vector3.UP, out, pane, 0.03, 0.03, 0.012)
		p.paint("green", Pen.FRAME, 0.2)
		p.hat(at + Vector3(-s * 0.04, 1.85, -3.90), at + Vector3(-s * 0.04, 1.85, -3.48), out, 0.04, 0.014, 0.0)
		p.hat(at + Vector3(-s * 0.04, 2.45, -3.90), at + Vector3(-s * 0.04, 2.45, -3.48), out, 0.04, 0.014, 0.0)
		p.paint("steel", Pen.GEAR, 0.0, 1.0)
		p.tube([at + Vector3(-s * 0.04, 2.24, -3.47), at + Vector3(s * 0.01, 2.24, -3.47), at + Vector3(s * 0.01, 2.22, -3.60)], 0.013, 4, true)
		p.paint("steel", Pen.FRAME, 0.3)
		p.box(Vector3(minf(s * 1.37, s * 1.47), DECK + 0.05, -4.02), Vector3(maxf(s * 1.37, s * 1.47), DECK + 0.08, -3.36), "x" if s > 0.0 else "X")   # sill
		# grab rails both sides of the door
		p.paint("yellow", Pen.FRAME, 0.2)
		for z: float in [-4.09, -3.27]:
			p.tube([Vector3(s * 1.40, 1.62, z), Vector3(s * 1.47, 1.65, z), Vector3(s * 1.47, 2.62, z), Vector3(s * 1.40, 2.65, z)], 0.016, 4)
		# stripe
		p.paint("yellow", Pen.BODY)
		for zz: Array in [[CAB_BACK + r, -4.06], [-3.32, CAB_FRONT - r]]:
			p.quad(Vector3(s * 1.407, STRIPE.x, zz[0]), Vector3(s * 1.407, STRIPE.x, zz[1]), Vector3(s * 1.407, STRIPE.y, zz[1]), Vector3(s * 1.407, STRIPE.y, zz[0]), out)
		p.quad(Vector3(s * 1.367, STRIPE.x, -4.02), Vector3(s * 1.367, STRIPE.x, -3.36), Vector3(s * 1.367, STRIPE.y, -3.36), Vector3(s * 1.367, STRIPE.y, -4.02), out)
	# end walls up to the arch of the roof
	var wall := PackedVector2Array([Vector2(-(CAB_X - r), DECK), Vector2(CAB_X - r, DECK), Vector2(CAB_X - r, CAB_EAVE)])
	for q: Vector2 in [Vector2(1.08, 4.17), Vector2(0.56, 4.24), Vector2(0.0, 4.265), Vector2(-0.56, 4.24), Vector2(-1.08, 4.17), Vector2(-(CAB_X - r), CAB_EAVE)]:
		wall.append(q)
	var fore := Kit.round_rect(0.36, 3.06, 1.18, 3.72, 0.09)    # over the hood
	var aft := Kit.round_rect(0.24, 2.72, 1.14, 3.62, 0.09)
	for e: Array in [[CAB_FRONT, 1.0, fore], [CAB_BACK, -1.0, aft]]:
		var at := Vector3(0, 0, float(e[0]))
		var out := Vector3(0, 0, float(e[1]))
		p.paint("green", Pen.BODY)
		p.plate(at, Vector3.RIGHT, Vector3.UP, out, wall, [e[2], Kit.flip(e[2])], 0.0, 0.0, "f")
		for m: float in [-1.0, 1.0]:
			var broken := float(e[1]) > 0.0 and m > 0.0
			var poly: PackedVector2Array = e[2] if m > 0.0 else Kit.flip(e[2])
			p.paint("black", Pen.FRAME)
			Kit.window(p, a, at, Vector3.RIGHT, Vector3.UP, out, poly, 0.045, 0.05, 0.018, "cracked" if broken else "wiped",
				PackedVector2Array([Vector2(0.45, 3.20), Vector2(0.66, 3.13), Vector2(0.78, 3.24), Vector2(1.06, 3.17), Vector2(0.99, 3.40), Vector2(1.10, 3.58), Vector2(0.80, 3.55), Vector2(0.70, 3.67), Vector2(0.58, 3.50), Vector2(0.47, 3.52), Vector2(0.55, 3.36)]) if broken else PackedVector2Array())
			if not broken:
				p.paint("steel", Pen.GEAR, 0.0, 0.3)
				var x := m * (float(poly[0].x) * m - 0.36 if m > 0.0 else 0.77)
				var y := poly[0].y + 0.05
				p.tube([at + Vector3(x, y, 0) + out * 0.02, at + Vector3(x, y, 0) + out * 0.035, at + Vector3(x + 0.20, y - 0.52, 0) - out * 0.02], 0.009, 3)
	# the back wall below its windows: hand lamp bracket, a rail, two dead lamps over the beam
	var back := Vector3(0, 0, -1)
	p.paint("yellow", Pen.FRAME, 0.2)
	p.tube([Vector3(-0.95, 2.52, CAB_BACK), Vector3(-0.93, 2.52, CAB_BACK - 0.06), Vector3(0.93, 2.50, CAB_BACK - 0.06), Vector3(0.95, 2.50, CAB_BACK)], 0.016, 4)
	p.paint("yellow", Pen.BODY)
	p.quad(Vector3(-1.27, STRIPE.x, CAB_BACK - 0.007), Vector3(1.27, STRIPE.x, CAB_BACK - 0.007), Vector3(1.27, STRIPE.y, CAB_BACK - 0.007), Vector3(-1.27, STRIPE.y, CAB_BACK - 0.007), back)
	for s: float in [-1.0, 1.0]:
		p.paint("steel", Pen.FRAME, 0.1)
		Kit.lamp(p, a, Vector3(s * 0.98, 2.12, CAB_BACK - 0.08), back, Vector3.UP, 0.085, 0.09, 8, 0.0, "lens_red" if s > 0.0 else "lens")

static func _cab_roof(p: Pen, a: Pen) -> void:
	var z0 := CAB_BACK - 0.13
	var z1 := CAB_FRONT + 0.20
	var arc: Array[Vector3] = []   # x, y, metres along the arc
	for q: Vector2 in _both(ROOF_ARC):
		var last: Vector3 = arc[-1] if not arc.is_empty() else Vector3(q.x, q.y, -1.6)
		arc.append(Vector3(q.x, q.y, last.z + Vector2(q.x - last.x, q.y - last.y).length()))
	for i in arc.size() - 1:
		var b := arc[i]
		var c := arc[i + 1]
		var out := Vector3(b.y - c.y, c.x - b.x, 0)
		out = out if out.y > 0.0 else -out
		var ub := Vector2(b.z, 0)
		var uc := Vector2(c.z, 0)
		p.paint("steel", Pen.ROOF)
		p.tri(Vector3(b.x, b.y, z0), Vector3(c.x, c.y, z0), Vector3(c.x, c.y, z1), out, ub, uc, uc)
		p.tri(Vector3(b.x, b.y, z0), Vector3(c.x, c.y, z1), Vector3(b.x, b.y, z1), out, ub, uc, ub)
		p.paint("steel", Pen.FRAME, 0.15)
		for e: Array in [[z0, CAB_BACK, -1.0], [z1, CAB_FRONT, 1.0]]:  # the folded edge and the underside of the overhang
			var drop := Vector3(0, -0.045, 0)
			var u := Vector3(b.x, b.y, e[0])
			var v := Vector3(c.x, c.y, e[0])
			p.quad(u, v, v + drop, u + drop, Vector3(0, 0, e[2]))
			p.quad(u + drop, v + drop, Vector3(c.x, c.y - 0.045, e[1]), Vector3(b.x, b.y - 0.045, e[1]), Vector3.DOWN)
	for s: float in [-1.0, 1.0]:  # the gutter: a small trough with its spout at the back
		p.paint("steel", Pen.FRAME, 0.35)
		p.plate(Vector3(0, 0, 0), Vector3(s, 0, 0), Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(1.39, 3.94), Vector2(1.555, 3.94), Vector2(1.575, 4.01), Vector2(1.555, 4.01), Vector2(1.53, 3.98), Vector2(1.39, 3.98)]), [], z0, z1)
	# horn: two trumpets of different length on one foot; a hatch
	p.paint("steel", Pen.GEAR, 0.0, 0.4)
	p.box(Vector3(-0.80, 4.22, -3.76), Vector3(-0.50, 4.34, -3.64), "y")
	for h: Array in [[-0.72, 0.42], [-0.57, 0.30]]:
		p.lathe(Vector3(float(h[0]), 4.40, -3.72), Vector3.BACK, Vector3.UP, [Vector2(0.0, -0.08), Vector2(0.035, -0.06), Vector2(0.028, 0.0), Vector2(0.034, float(h[1]) * 0.7), Vector2(0.085, float(h[1])), Vector2(0.0, float(h[1]) - 0.05)], 7)
	p.paint("steel", Pen.FRAME, 0.1)
	var home := p.xf
	p.xf = home * Transform3D(Basis(Vector3.FORWARD, 0.07), Vector3(0.42, 4.275, -3.0))
	p.box(Vector3(-0.27, 0.0, -0.30), Vector3(0.27, 0.05, 0.30), "y")
	p.xf = home
	# the lamp over the cab's back windows
	p.paint("steel", Pen.FRAME, 0.05)
	Kit.lamp(p, a, Vector3(0, 4.06, z0 - 0.04), Vector3(0, 0, -1), Vector3.UP, 0.13, 0.17, 10, 0.05)

# The number 0417 on both cab sides: a black backing plate, on it the clean picture. Never quite level.
static func _plates(p: Pen, plates: Pen, c: Dictionary) -> void:
	var w := float(c["plate"][0]) * 0.5
	var h := float(c["plate"][1]) * 0.5
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * CAB_X, 2.28, -2.64)
		var tilt := 0.02 * s
		var u := Vector3(0, sin(tilt), -s * cos(tilt))   # to the reader's right
		var v := Vector3(0, cos(tilt), s * sin(tilt))
		p.paint("steel", Pen.FRAME, 0.2)
		p.plate(at, u, v, Vector3(s, 0, 0), Kit.rect(-w - 0.03, -h - 0.03, w + 0.03, h + 0.03), [], 0.0, 0.016, "fr")
		plates.look = Vector2.ZERO
		var o := at + Vector3(s * 0.021, 0, 0)
		plates.tri(o - u * w - v * h, o + u * w - v * h, o + u * w + v * h, Vector3(s, 0, 0), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1))   # the picture is stored upside down, as the glb had it
		plates.tri(o - u * w - v * h, o + u * w + v * h, o - u * w + v * h, Vector3(s, 0, 0), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1))
