# The tank wagon of depot 6: a Soviet four-axle 60 t cistern drawn from its real parts. A barrel of welded sheets with dished ends and a heavier
# sheet under the belly lies in four saddles, held down by four steel straps with tension bolts; a dome with a hinged lid, a safety valve and a
# plank platform, a ladder on each side, the drain valve below. No floor: between barrel and wheels there is only the double spine and a few
# cross beams, so one sees through. 18-100 bogies (depot6_running_gear.gd). One mesh with one material per variant; what differs (paint, words,
# dent, lid, and the wrecks for the graveyard) is in data/depot6/tank_wagon.json. Words, oil and rust runs lie on the unrolled barrel
# (tools/bake_tank_marks.py). Frame: +z along the wagon, x across, y from the rail head (m).
class_name Depot6TankWagon
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Gear := preload("res://scripts/depot6/depot6_running_gear.gd")

const END := 5.5
const AXIS_Y := 2.65
const R := 1.42            # to the corners of the 16 sides: 2.8 m across the flats
const HEAD_Z := 4.95       # where the dished ends begin
const HEAD := [Vector2(1.405, 4.95), Vector2(1.28, 5.13), Vector2(0.86, 5.26), Vector2(0.0, 5.30)]
const STRAPS := [-4.35, -1.45, 1.45, 4.35]   # the shader has them too (post_from, post_m)
const SEAM := 2.9          # a sheet joint half way between two straps
const FACET := PI / 8.0
const BELLY := 3           # facets of the heavier sheet on each side of the bottom
const SPINE := Vector2(0.90, 1.18)
const DECK := 4.09         # planks round the dome
const DOME_R := 0.65
const DOME_TOP := 4.34
const MARK_M := Vector2(512.0 / 48.0, 424.0 / 48.0)   # what one picture of marks covers

const NO_MARK := Vector2(-1, -1)

static var _cache := {}
static var _pics: Texture2DArray

static func cfg() -> Dictionary:
	return GameData.load_data("depot6/tank_wagon")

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
	_barrel(p, o, rng)
	_dome(p, o)
	_platform(p, o, rng)
	for k in STRAPS.size():
		_cradle(p, o, STRAPS[k], not (o.get("straps", []) as Array).has(float(k)))
	for s: float in [-1.0, 1.0]:
		if not (o.get("ladders", []) as Array).has(s):
			_ladder(p, o, s)
		_end(p, o, s)
	_spine(p)
	if o.get("bogies", true):
		for h: float in [-1.0, 1.0]:
			Gear.bogie(p, h * float(cfg()["bogieAt"]), 0.92)
	var far := 0.0
	for q in p.v:
		far = maxf(far, q.length())
	var out := {"mesh": p.mesh(_material(o)), "tris": p.tris(), "radius": far}
	_cache[id] = out
	return out

static func _family(o: Dictionary) -> String:
	return "yellow" if o["paint"] == "white" else "black"

static func _material(o: Dictionary) -> ShaderMaterial:
	var m := Depot6RollingLook.material("gear")
	var marks := load(Depot6RollingLook.TEX + String(o["marks"]) + ".png")
	m.set_shader_parameter("has_marks", true)
	m.set_shader_parameter("marks", marks)
	m.set_shader_parameter("marks2", marks)
	for look: Dictionary in [cfg()["look"], o["look"]]:
		for k: String in look:
			m.set_shader_parameter(k, float(look[k]))
	m.set_shader_parameter("pics", pics())
	return m

# The wagon paints as the tank and the flat wagon need them: faded white in the place of the yellow, bare grey planks in the place of the
# painted boards. Neither of the two wagons has those, so the shader needs no new families.
static func pics() -> Texture2DArray:
	if _pics != null:
		return _pics
	var stack: Array[Image] = []
	var pic := Depot6RollingLook.PIC
	for f: String in (Depot6RollingLook.cfg()["families"] as Array) + ["rust"]:
		f = {"yellow": "white", "boards": "planks"}.get(f, f)
		var img := (load(Depot6RollingLook.TEX + "rolling_%s.png" % f) as Texture2D).get_image()
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGB8)
		for i in 4:
			var one := img.get_region(Rect2i((i % 2) * pic, i / 2 * pic, pic, pic))
			one.generate_mipmaps()
			stack.append(one)
	_pics = Texture2DArray.new()
	_pics.create_from_images(stack)
	return _pics

# ---- the barrel
# A point of the skin: a = angle from the belly towards +x, lift = m outwards. The dent pushes the skin and all that lies on it in.
static func _skin(o: Dictionary, z: float, a: float, lift := 0.0) -> Vector3:
	var out := Vector3(sin(a), -cos(a), 0)
	var q := Vector3(0, AXIS_Y, z) + out * (R + lift - (0.015 if absf(z) > SEAM and absf(z) < 4.35 else 0.0))
	if o.has("dent"):
		var d: Array = o["dent"]
		var y := float(d[2]) - AXIS_Y
		var far := q.distance_to(Vector3(float(d[0]) * sqrt(R * R - y * y), float(d[2]), float(d[1])))
		var k := clampf(1.0 - far / float(d[3]), 0.0, 1.0)
		q -= out * float(d[4]) * minf(k * 1.7, 1.0)
	return q

# Where a point of the skin lies in the picture of marks: along the side, and up from the belly to the crown.
static func _mark(z: float, a: float, s: float) -> Vector2:
	return Vector2(0.5 - s * z / MARK_M.x, ((0.5 if s > 0.0 else 0.0) * MARK_M.y + absf(a) * 1.4) / MARK_M.y)

# Oil that came out of the dome: dirt of a point of the skin, 0..1.
static func _oil(z: float, a: float) -> float:
	var up := absf(a) / PI
	return clampf(1.0 - absf(z) / (0.35 + 0.85 * up * up), 0.0, 1.0) * (0.2 + 0.45 * up)

static func _barrel(p: Pen, o: Dictionary, rng: RandomNumberGenerator) -> void:
	var rings: Array[float] = [-HEAD_Z, -4.35, -SEAM, -1.45, -0.72, 0.72, 1.45, SEAM, 4.35, HEAD_Z]
	if o.has("dent"):
		var at := float(o["dent"][1])
		for z: float in [at - 0.75, at, at + 0.8]:
			if absf(z) < 4.6 and rings.all(func(r: float) -> bool: return absf(r - z) > 0.12):
				rings.append(z)
	for h: Array in o.get("holes", []):  # a hole needs its own piece of sheet
		for z: float in [float(h[2]) - float(h[3]) * 0.62, float(h[2]) + float(h[3]) * 0.62]:
			if rings.all(func(r: float) -> bool: return absf(r - z) > 0.08):
				rings.append(z)
	rings.sort()
	var coarse: Array[float] = [-HEAD_Z, -4.35, -SEAM, SEAM, 4.35, HEAD_Z]
	for i in coarse.size() - 1:  # the heavier sheet under the belly
		for k in range(-BELLY, BELLY - 1):
			if not _holed(o, coarse[i], coarse[i + 1], k):
				_patch(p, o, coarse[i], coarse[i + 1], (k + 0.5) * FACET, (k + 1.5) * FACET, 1.0 if k >= 0 else -1.0, 0.018)
	for i in rings.size() - 1:
		var z0 := rings[i]
		var z1 := rings[i + 1]
		for k in range(-8, 8):  # facet k lies between the corners k and k + 1 (turned by half a facet: a flat side stands upright)
			var a0 := (k + 0.5) * FACET
			var a1 := (k + 1.5) * FACET
			if k == 7:
				_patch(p, o, z0, z1, a0, PI, 1.0, 0.0)     # the crown facet, each half belongs to its side
				_patch(p, o, z0, z1, -PI, -a0, -1.0, 0.0)
				continue
			var s := 1.0 if k >= 0 else -1.0
			if k >= -BELLY and k < BELLY - 1:
				continue
			var hole := _holed(o, z0, z1, k)
			if hole:
				_rusted(p, o, z0, z1, a0, a1, hole, rng)
			else:
				_patch(p, o, z0, z1, a0, a1, s, 0.0)
		if absf(absf(z0) - SEAM) < 0.01:  # the step where one ring of sheet slips under the next
			p.paint(_family(o), Pen.BODY, 0.3)
			for k in 16:
				var a0 := (k + 0.5) * FACET
				var a1 := a0 + FACET
				p.quad(_skin(o, z0, a0, -0.02), _skin(o, z0, a1, -0.02), _skin(o, z0, a1, 0.004), _skin(o, z0, a0, 0.004), Vector3(0, 0, signf(z0)))
	# the lips of the heavier sheet
	p.paint(_family(o), Pen.BODY, 0.45)
	for s: float in [-1.0, 1.0]:
		var a := s * (BELLY - 0.5) * FACET
		for i in coarse.size() - 1:
			p.quad(_skin(o, coarse[i], a, -0.02), _skin(o, coarse[i + 1], a, -0.02), _skin(o, coarse[i + 1], a, 0.018), _skin(o, coarse[i], a, 0.018), Vector3(s * cos(a), 1, 0))
	for sz: float in [-1.0, 1.0]:
		p.paint(_family(o), Pen.BODY, 0.05)
		var from := p.uv.size()
		p.lathe(Vector3(0, AXIS_Y, 0), Vector3(0, 0, sz), Vector3.DOWN, HEAD, 16, true)
		p.paint(_family(o), Pen.BODY, 0.4)   # the weld of the end
		p.lathe(Vector3(0, AXIS_Y, 0), Vector3(0, 0, sz), Vector3.DOWN, [Vector2(R - 0.005, HEAD_Z - 0.03), Vector2(R + 0.008, HEAD_Z - 0.01), Vector2(R - 0.02, HEAD_Z + 0.03)], 16, true)
		for k in range(from, p.uv.size()):
			p.uv[k] = NO_MARK
	if not (o.get("holes", []) as Array).is_empty():  # behind the holes: the dark inside
		p.paint("black", Pen.HOLE)
		for k in 16:
			var a0 := (k + 0.5) * FACET
			var a1 := a0 + FACET
			var c0 := Vector3(sin(a0), -cos(a0), 0) * (R - 0.04) + Vector3(0, AXIS_Y, 0)
			var c1 := Vector3(sin(a1), -cos(a1), 0) * (R - 0.04) + Vector3(0, AXIS_Y, 0)
			var l := Vector3(0, 0, HEAD_Z)
			p.quad(c0 - l, c1 - l, c1 + l, c0 + l, Vector3(0, AXIS_Y, 0) - (c0 + c1) * 0.5)

# The hole of facet k between z0 and z1, or [].
static func _holed(o: Dictionary, z0: float, z1: float, k: int) -> Array:
	for h: Array in o.get("holes", []):
		if (float(h[0]) > 0.0) == (k >= 0) and int(h[1]) == (k + 1 if k >= 0 else -k - 1) and float(h[2]) > z0 and float(h[2]) < z1:
			return h
	return []

static func _patch(p: Pen, o: Dictionary, z0: float, z1: float, a0: float, a1: float, s: float, lift: float) -> void:
	p.paint(_family(o), Pen.BODY)
	var q: Array[Vector3] = [_skin(o, z0, a0, lift), _skin(o, z0, a1, lift), _skin(o, z1, a1, lift), _skin(o, z1, a0, lift)]
	var u: Array[Vector2] = [_mark(z0, a0, s), _mark(z0, a1, s), _mark(z1, a1, s), _mark(z1, a0, s)]
	var mid := (a0 + a1) * 0.5
	var out := Vector3(sin(mid), -cos(mid), 0)
	var from := p.v.size()
	p.tri(q[0], q[1], q[2], out, u[0], u[1], u[2])
	p.tri(q[0], q[2], q[3], out, u[0], u[2], u[3])
	for k in range(from, p.v.size()):
		var w := p.v[k]
		p.col[k].r = 1.0 - _oil(w.z, atan2(w.x, AXIS_Y - w.y))

# A piece of sheet the rust has eaten through: a ragged hole, its edge thin and dark.
static func _rusted(p: Pen, o: Dictionary, z0: float, z1: float, a0: float, a1: float, hole: Array, rng: RandomNumberGenerator) -> void:
	var a := _skin(o, (z0 + z1) * 0.5, a0)
	var b := _skin(o, (z0 + z1) * 0.5, a1)
	var up := (b - a).normalized()
	var out := Vector3(sin((a0 + a1) * 0.5), -cos((a0 + a1) * 0.5), 0)
	var wide := a.distance_to(b)
	var ring := PackedVector2Array()
	for k in 9:
		var t := TAU * k / 9.0
		var r := rng.randf_range(0.62, 1.0)
		ring.append(Vector2(float(hole[2]) - a.z + cos(t) * float(hole[3]) * 0.5 * r, clampf(wide * 0.5 + sin(t) * float(hole[4]) * 0.5 * r, 0.04, wide - 0.04)))
	p.paint(_family(o), Pen.SCRAP, 0.1)
	p.plate(a, Vector3.BACK, up, out, PackedVector2Array([Vector2(z0 - a.z, 0), Vector2(z1 - a.z, 0), Vector2(z1 - a.z, wide), Vector2(z0 - a.z, wide)]), [ring], -0.02, 0.0, "fbh")

# ---- on top
static func _dome(p: Pen, o: Dictionary) -> void:
	var up := Vector3.UP
	p.paint(_family(o), Pen.FRAME, 0.5)
	var from := p.uv.size()
	p.lathe(Vector3.ZERO, up, Vector3.BACK, [Vector2(DOME_R + 0.05, 3.86), Vector2(DOME_R + 0.05, 4.0), Vector2(DOME_R, 4.0), Vector2(DOME_R, 4.23), Vector2(0.55, DOME_TOP - 0.02)], 10, true)
	p.paint(_family(o), Pen.ROOF, 0.55)
	p.lathe(Vector3.ZERO, up, Vector3.BACK, [Vector2(0.55, DOME_TOP - 0.02), Vector2(0.0, DOME_TOP)], 10, true)
	# the neck of the manhole, lid, hinge
	var c := Vector3(0.10, 0, 0.10)
	var lid := String(o["lid"])
	p.paint("black", Pen.FRAME, 0.55)
	p.lathe(c, up, Vector3.BACK, [Vector2(0.27, DOME_TOP - 0.02), Vector2(0.27, DOME_TOP + 0.045)] + ([Vector2(0.23, DOME_TOP + 0.045)] if lid != "closed" else []), 10)
	for k in range(from, p.uv.size()):
		p.uv[k] = NO_MARK
	if lid != "closed":
		p.paint("black", Pen.HOLE)
		p.lathe(c, up, Vector3.BACK, [Vector2(0.23, DOME_TOP + 0.045), Vector2(0.0, DOME_TOP + 0.02)], 10)
	var home := p.xf
	if lid != "off":
		# hinged on the -x side; open it lies back over the edge of the dome
		var hinge := c + Vector3(-0.31, DOME_TOP + 0.045, 0)
		p.xf = home * Transform3D(Basis(Vector3.BACK, deg_to_rad(196.0) if lid == "open" else deg_to_rad(-1.5)), hinge + (Vector3(0, 0.03, 0) if lid == "open" else Vector3.ZERO))
		var m := Vector3(0.31, 0, 0)
		p.paint("black", Pen.FRAME, 0.35)
		p.lathe(m, up, Vector3.BACK, [Vector2(0.29, 0.0), Vector2(0.29, 0.028), Vector2(0.20, 0.045), Vector2(0.0, 0.055)], 10)
		p.paint("steel", Pen.GEAR, 0.1)
		p.lathe(m, Vector3.DOWN, Vector3.BACK, [Vector2(0.29, 0.0), Vector2(0.0, 0.0)], 10)
		p.box(Vector3(-0.05, -0.02, -0.07), Vector3(0.12, 0.05, 0.07), "yX")
		p.xf = home
	# the swing bolts round it: standing in their forks when closed, fallen outwards when open
	p.paint("steel", Pen.GEAR, 0.0, 0.5)
	for k in 6:
		var a := TAU * (k + 0.5) / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		if d.x < -0.95:
			continue
		var foot := c + d * 0.31 + up * (DOME_TOP + 0.005)
		p.tube([foot, foot + (up * 0.095 if lid == "closed" else d * 0.10 + up * 0.015)], 0.022, 4, true)
	# safety valve and the pipe stub beside it
	p.paint("steel", Pen.GEAR, 0.1)
	p.lathe(Vector3(-0.30, 0, -0.33), up, Vector3.BACK, [Vector2(0.075, DOME_TOP - 0.03), Vector2(0.075, DOME_TOP + 0.03), Vector2(0.05, DOME_TOP + 0.03), Vector2(0.05, DOME_TOP + 0.08), Vector2(0.065, DOME_TOP + 0.085), Vector2(0.0, DOME_TOP + 0.11)], 6)

# The planks one walks on round the dome: two on each long side, two across each end, on brackets that stand on the barrel.
static func _platform(p: Pen, o: Dictionary, rng: RandomNumberGenerator) -> void:
	var lost: Array = o["platform"]
	var home := p.xf
	var n := 0
	for s: float in [-1.0, 1.0]:
		for x: float in [0.80, 1.06]:
			if not lost.has(float(n)):
				p.paint("boards", Pen.PLANK, rng.randf_range(0.0, 0.35))
				p.xf = home * Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.008, 0.008), rng.randf_range(-0.012, 0.012), 0)), Vector3(s * x, DECK, rng.randf_range(-0.04, 0.04)))
				p.box(Vector3(-0.115, -0.022, -1.22), Vector3(0.115, 0.022, 1.22))
			n += 1
	for sz: float in [-1.0, 1.0]:
		for z: float in [0.84, 1.07]:
			if not lost.has(float(n)):
				p.paint("boards", Pen.PLANK, rng.randf_range(0.0, 0.35))
				p.xf = home * Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(-0.015, 0.015), 0)), Vector3(rng.randf_range(-0.03, 0.03), DECK + 0.045, sz * z))
				p.box(Vector3(-1.16, -0.022, -0.10), Vector3(1.16, 0.022, 0.10))
			n += 1
	p.xf = home
	p.paint("steel", Pen.GEAR, 0.1)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			# an angle under the planks and its foot on the barrel
			p.box(Vector3(minf(s * 0.62, s * 1.18), DECK - 0.07, z - 0.025), Vector3(maxf(s * 0.62, s * 1.18), DECK - 0.022, z + 0.025))
			p.plate(Vector3(0, 0, z), Vector3(s, 0, 0), Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(1.16, DECK - 0.07), Vector2(1.08, DECK - 0.07), Vector2(0.98, 3.62), Vector2(1.06, 3.55)]), [], -0.02, 0.02)
	p.xf = home

# ---- what holds the barrel: a cross beam on the spine, a saddle, the strap over the barrel with its two tension bolts
static func _cradle(p: Pen, o: Dictionary, z: float, strapped: bool) -> void:
	p.paint("black", Pen.GEAR, 0.05)
	p.plate(Vector3(0, 0, z), Vector3.RIGHT, Vector3.UP, Vector3.BACK, PackedVector2Array([Vector2(-1.06, 1.06), Vector2(-0.32, 0.94), Vector2(0.32, 0.94), Vector2(1.06, 1.06), Vector2(1.06, 1.18), Vector2(-1.06, 1.18)]), [], -0.09, 0.09)
	var arc := PackedVector2Array([Vector2(-0.84, 1.17), Vector2(0.84, 1.17)])
	for k: float in [2.5, 1.5, 0.5, -0.5, -1.5, -2.5]:
		arc.append(Vector2(sin(k * FACET), -cos(k * FACET)) * (R + 0.004) + Vector2(0, AXIS_Y))
	p.paint("steel", Pen.GEAR, 0.15)
	p.plate(Vector3(0, 0, z), Vector3.RIGHT, Vector3.UP, Vector3.BACK, arc, [], -0.12, 0.12, "fbr")
	if not strapped:
		return
	p.paint("steel", Pen.FRAME, 0.0, 0.0)
	var low := 2.5 * FACET
	for k in range(2, 13):  # from the lower side over the crown to the other
		var a0 := (k + 0.5) * FACET
		var a1 := a0 + FACET
		var o0 := Vector3(sin((a0 + a1) * 0.5), -cos((a0 + a1) * 0.5), 0)
		p.quad(_skin(o, z - 0.055, a0, 0.016), _skin(o, z - 0.055, a1, 0.016), _skin(o, z + 0.055, a1, 0.016), _skin(o, z + 0.055, a0, 0.016), o0)
	for s: float in [-1.0, 1.0]:
		var top := _skin(o, z, s * low, 0.02)
		var foot := Vector3(s * 0.90, 1.16, z)
		var way := (foot - top).normalized()
		p.paint("steel", Pen.GEAR, 0.0, 0.4)
		p.tube([top - way * 0.02, foot], 0.022, 4)
		p.paint("steel", Pen.GEAR, 0.0)
		p.tube([top - way * 0.10, top + way * 0.10], 0.048, 4, true)   # the eye the bolt goes through

static func _ladder(p: Pen, o: Dictionary, s: float) -> void:
	p.paint("steel", Pen.GEAR, 0.0, 0.45)
	var line := func(z: float) -> Array:
		return [Vector3(s * 1.10, DECK - 0.02, z), Vector3(s * 1.30, DECK - 0.10, z), Vector3(s * 1.475, 3.30, z), Vector3(s * 1.475, 0.62, z)]
	for z: float in [-0.21, 0.21]:
		p.tube(line.call(z), 0.021, 3)
	for k in 10:
		var y := 0.72 + k * 0.33
		var x := 1.475 if y <= 3.30 else lerpf(1.475, 1.30, (y - 3.30) / (DECK - 0.10 - 3.30))
		var sag := 0.05 if float(o["bentRung"][0]) == s and int(o["bentRung"][1]) == k else 0.0
		p.tube([Vector3(s * x, y, -0.21), Vector3(s * (x - sag), y - sag, 0.02), Vector3(s * x, y, 0.21)] if sag > 0.0 else [Vector3(s * x, y, -0.21), Vector3(s * x, y, 0.21)], 0.017, 3)
	# stays: to the barrel, and below to the spine
	for z: float in [-0.21, 0.21]:
		p.tube([Vector3(s * 1.475, 2.65, z), Vector3(s * 1.38, 2.65, z)], 0.016, 3)
	p.paint("black", Pen.GEAR, 0.1)
	p.box(Vector3(minf(s * 0.24, s * 1.47), 1.05, -0.24), Vector3(maxf(s * 0.24, s * 1.47), 1.10, -0.18), "x" if s > 0.0 else "X")
	p.box(Vector3(minf(s * 0.24, s * 1.47), 1.05, 0.18), Vector3(maxf(s * 0.24, s * 1.47), 1.10, 0.24), "x" if s > 0.0 else "X")

# ---- an end: beam, buffers, coupling, a narrow plank deck, steps; -z has the hand brake
static func _end(p: Pen, o: Dictionary, sz: float) -> void:
	var out := Vector3(0, 0, sz)
	p.paint("black", Pen.GEAR)
	p.plate(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, out, PackedVector2Array([Vector2(-1.42, 1.0), Vector2(-1.18, 0.87), Vector2(1.18, 0.87), Vector2(1.42, 1.0), Vector2(1.42, 1.20), Vector2(-1.42, 1.20)]), [], END - 0.09, END + 0.01)
	for s: float in [-1.0, 1.0]:  # the short side sills: they end at the last saddle
		p.box(Vector3(minf(s * 1.02, s * 1.10), 1.02, minf(sz * 4.3, sz * (END - 0.08))), Vector3(maxf(s * 1.02, s * 1.10), 1.16, maxf(sz * 4.3, sz * (END - 0.08))), "zZ")
	p.paint("boards", Pen.PLANK, 0.2)
	for k in 2:
		var z := sz * (5.16 + k * 0.23)
		p.box(Vector3(-1.38 + k * 0.05, 1.20, z - 0.105), Vector3(1.40, 1.235, z + 0.105))
	p.paint("steel", Pen.GEAR, 0.0, 0.5)
	for s: float in [-1.0, 1.0]:
		var sx := s * 1.36
		p.tube([Vector3(sx, 1.02, sz * 5.12), Vector3(sx, 0.55, sz * 5.12), Vector3(sx, 0.55, sz * 5.46), Vector3(sx, 1.02, sz * 5.46)], 0.018, 3)
		p.box(Vector3(sx - 0.08, 0.53, minf(sz * 5.13, sz * 5.45)), Vector3(sx + 0.08, 0.555, maxf(sz * 5.13, sz * 5.45)), "zZ")
		# the grab iron at the corner of the deck
		p.tube([Vector3(s * 1.36, 1.22, sz * 5.45), Vector3(s * 1.36, 2.0, sz * 5.45), Vector3(s * 1.10, 2.12, sz * 5.45), Vector3(s * 1.10, 1.22, sz * 5.45)], 0.018, 3)
	if sz < 0.0:
		var at := Vector3(0.72, 0, sz * 5.42)
		p.paint("steel", Pen.GEAR, 0.0, 0.3)
		p.tube([at + Vector3.UP * 0.95, at + Vector3.UP * 1.98], 0.022, 4)
		p.box(at + Vector3(-0.07, 1.23, -0.05), at + Vector3(0.07, 1.42, 0.05), "y")
		hand_wheel(p, at + Vector3.UP * 1.95, Vector3.UP)
	if float(o.get("end", 0)) == sz:
		return
	for x: float in [-Gear.BUFFER_X, Gear.BUFFER_X]:
		Gear.buffer(p, x, END + 0.01, float(cfg()["bufferFace"]), sz, x * sz > 0.0)
	Gear.coupling(p, END + 0.01, sz, float(o["hoseLean"]) * sz)

# A spoked brake wheel round `axis`, 0.36 m across. The flat wagon has the same.
static func hand_wheel(p: Pen, at: Vector3, axis: Vector3) -> void:
	var side := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	var up := axis.cross(side)
	var ring: Array = []
	for k in 9:
		ring.append(at + (side * cos(TAU * k / 8.0) + up * sin(TAU * k / 8.0)) * 0.18)
	p.paint("steel", Pen.GEAR, 0.0, 0.7)
	p.tube(ring, 0.018, 3)
	for k in 3:
		var d := side * cos(TAU * k / 3.0 + 0.3) + up * sin(TAU * k / 3.0 + 0.3)
		p.tube([at - axis * 0.03, at + d * 0.17], 0.013, 3)

# ---- the double spine, the drain between its two channels, the air brake
static func _spine(p: Pen) -> void:
	for s: float in [-1.0, 1.0]:
		p.paint("black", Pen.GEAR, 0.1)
		p.box(Vector3(minf(s * 0.15, s * 0.25), SPINE.x, -END + 0.08), Vector3(maxf(s * 0.15, s * 0.25), SPINE.y, END - 0.08), "zZ")
	for h: float in [-1.0, 1.0]:
		p.paint("black", Pen.GEAR, 0.15)
		p.box(Vector3(-0.42, 0.90, h * 3.9 - 0.22), Vector3(0.42, 0.935, h * 3.9 + 0.22))
	# the drain: a flange under the belly, the valve body, its cap and lever; oil has run over all of it
	p.paint("steel", Pen.GEAR, 0.45)
	p.lathe(Vector3(0, 0, 0), Vector3.DOWN, Vector3.BACK, [Vector2(0.17, -1.26), Vector2(0.17, -1.21), Vector2(0.10, -1.20), Vector2(0.10, -0.90), Vector2(0.13, -0.88), Vector2(0.13, -0.76), Vector2(0.09, -0.74), Vector2(0.09, -0.62), Vector2(0.0, -0.62)], 8)
	p.paint("steel", Pen.GEAR, 0.0, 0.5)
	p.tube([Vector3(0.08, 0.83, 0), Vector3(0.34, 0.80, 0.05), Vector3(0.36, 0.66, 0.06)], 0.018, 3)
	p.paint("steel", Pen.GEAR, 0.1)
	p.lathe(Vector3(0.50, 0.86, 0.62), Vector3.BACK, Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.17, 0.34), Vector2(0.03, 0.40), Vector2(0.03, 0.70)], 6)
	p.lathe(Vector3(-0.50, 0.86, -1.32), Vector3.BACK, Vector3.UP, [Vector2(0.0, -0.05), Vector2(0.16, 0.03), Vector2(0.16, 0.78), Vector2(0.0, 0.86)], 6)
	for x: float in [-0.5, 0.5]:   # brackets on the spine
		p.box(Vector3(minf(x, signf(x) * 0.2), 1.0, x * 1.7 - 0.03), Vector3(maxf(x, signf(x) * 0.2), 1.05, x * 1.7 + 0.03), "xX")
	p.tube([Vector3(0.33, 0.98, -5.4), Vector3(0.36, 0.93, 0.0), Vector3(-0.33, 0.98, 5.4)], 0.022, 3)
	p.tube([Vector3(0.50, 0.84, 1.32), Vector3(-0.30, 0.80, 1.32)], 0.03, 4)
	for h: float in [-1.0, 1.0]:
		p.tube([Vector3(0.10 * h, 0.81, 1.32), Vector3(0.10 * h, 0.74, h * 3.4)], 0.018, 3)
