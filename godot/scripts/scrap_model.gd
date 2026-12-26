# The anvil, torch, hammer and the scrap itself (#1033, looks #1050). Units are metres; a thing stands on y = 0 at its own origin,
# except the anvil (its face is at y 0). Every thing is one mesh (worn_mesh.gd) on the sheets painted by scrap_art.gd.
# Level 2 of the station adds a tin hood on two posts and a bench grinder on a block: extras().
extends RefCounted

const M := preload("res://scripts/dismantle_model.gd")  # the box/drum helpers and two-colour materials, for small extras
const Worn := preload("res://scripts/worn_mesh.gd")
const Art := preload("res://scripts/scrap_art.gd")

const BLOCK := 0.55  # how high the anvil's face stands over the floor

static var _skins := {}

static func _skin(sheet: String) -> StandardMaterial3D:
	if not _skins.has(sheet):
		_skins[sheet] = Worn.skin(Art.DIR + sheet + ".png")
	return _skins[sheet]

static func _worn(rnd_seed: int, wob := 0.0) -> Worn:
	var w := Worn.new(512, rnd_seed)
	w.wob = wob
	return w

# The anvil on its stump, face at y 0 (the floor is 0.55 below).
static func anvil(parent: Node3D) -> Node3D:
	var n := M.node(parent)
	var w := _worn(1033, 0.002)
	_anvil(w)
	w.put(n, _skin("anvil"))
	return n

# A level ring of the block: x from a to b, half as wide as z, corners cut off by c.
static func _ring(a: float, b: float, z: float, y: float, c: float) -> Array:
	return [Vector3(a + c, y, -z), Vector3(lerpf(a, b, 0.5), y, -z), Vector3(b - c, y, -z), Vector3(b, y, -z + c), Vector3(b, y, z - c), Vector3(b - c, y, z),
		Vector3(lerpf(a, b, 0.72), y, z), Vector3(lerpf(a, b, 0.5), y, z), Vector3(lerpf(a, b, 0.25), y, z), Vector3(a + c, y, z), Vector3(a, y, z - c), Vector3(a, y, -z + c)]

static func _anvil(w: Worn) -> void:
	var was := w.at
	# Face, heel tapering underneath, waist, feet: forged once, black, sunk a little to one side
	var top := _ring(-0.245, 0.135, 0.062, 0.0, 0.006)
	top[6] = Vector3(0.022, -0.006, 0.055)  # a bite out of the near edge
	top[7] = Vector3(-0.012, -0.001, 0.059)
	top[10] += Vector3(0.007, -0.003, 0.0)
	var edge := _ring(-0.245, 0.137, 0.062, -0.012, 0.007)
	var rings := [top, edge, _ring(-0.236, 0.135, 0.060, -0.030, 0.008), _ring(-0.150, 0.128, 0.056, -0.062, 0.010), _ring(-0.098, 0.092, 0.040, -0.088, 0.014),
		_ring(-0.090, 0.084, 0.036, -0.112, 0.014), _ring(-0.112, 0.106, 0.050, -0.138, 0.014), _ring(-0.150, 0.145, 0.088, -0.158, 0.018), _ring(-0.155, 0.150, 0.092, -0.186, 0.018)]
	w.loft(rings, Art.BODY, true)
	w.cap(top, Art.FACE, Vector3.UP)
	# The horn: a table one step lower, then a cone that lifts its tip; its back is rubbed bright
	var horn := []
	for q: Array in [[0.125, 0.040, -0.052, 0.036], [0.165, 0.040, -0.050, 0.035], [0.215, 0.034, -0.045, 0.030], [0.265, 0.025, -0.037, 0.023], [0.305, 0.014, -0.029, 0.013], [0.328, 0.004, -0.024, 0.004]]:
		var row := []
		for k in 9:
			var a := PI * 0.5 - TAU * (k + 0.5) / 9.0 + PI
			row.append(Vector3(q[0], float(q[2]) + sin(a) * float(q[3]), cos(a) * float(q[1])))
		horn.append(row)
	w.loft(horn, Art.HORN)
	# The elm block, wider at the foot, not quite round, its band and the chain that holds the anvil down
	w.lathe([[0.183, -0.186], [0.188, -0.194], [0.190, -0.30], [0.196, -0.42], [0.212, -0.55]], 13, Art.STUMP, Art.RINGS, Rect2(), 0.007)
	w.lathe([[0.192, -0.232], [0.196, -0.234], [0.197, -0.262], [0.193, -0.264]], 13, Art.BAND, Rect2(), Rect2(), 0.007)
	w.box(Vector3(0.03, 0.036, 0.014), Vector3(-0.09, -0.248, 0.178), Art.STEEL, Vector3(0, -0.45, 0.06))
	for s: float in [-1.0, 1.0]:  # spikes over the feet
		w.rod(Vector3(s * 0.135, -0.19, 0.097), Vector3(s * 0.128, -0.150, 0.088), 0.0055, Art.STEEL, 5, Art.STEEL)
	var path := [Vector3(-0.215, -0.262, 0.03), Vector3(-0.178, -0.186, 0.062), Vector3(-0.128, -0.150, 0.062), Vector3(-0.060, -0.128, 0.058), Vector3(0.010, -0.136, 0.062), Vector3(0.078, -0.128, 0.058), Vector3(0.130, -0.150, 0.070), Vector3(0.168, -0.188, 0.090), Vector3(0.176, -0.270, 0.105), Vector3(0.170, -0.36, 0.118)]
	var links := Worn.bend(path, 2)
	for i in links.size() - 1:
		_link(w, links[i], links[i + 1], i % 2 == 0)
	w.at = was

static func _link(w: Worn, a: Vector3, b: Vector3, turned: bool) -> void:
	var was := w.at
	w.at = was * w.along(a, b) * Transform3D(Basis(Vector3.UP, 0.7 + (PI * 0.5 if turned else 0.0)), Vector3.ZERO)
	var long := a.distance_to(b)
	var ring := []
	for k in 8:
		var t := TAU * k / 7.0
		ring.append(Vector3(sin(t) * 0.0085, long * 0.5 - cos(t) * (long * 0.5 + 0.0055), 0))
	w.tube(ring, 0.0027, Art.CHAIN, 4)
	w.at = was

# Two gas bottles chained together (oxygen blue-grey, propane red-brown), their valves and gauges.
static func bottles(parent: Node3D) -> Node3D:
	var n := M.node(parent)
	var w := _worn(1034, 0.001)
	_bottles(w)
	w.put(n, _skin("anvil"))
	return n

static func _bottles(w: Worn) -> void:
	var was := w.at
	for i in 2:
		var x := i * 0.19
		w.at = was * Transform3D(Basis.from_euler(Vector3(0.012 - 0.03 * i, i * 1.4, 0.018 - 0.04 * i)), Vector3(x, 0, 0))
		var tall := 0.75 - 0.06 * i
		w.lathe([[0.022, tall + 0.075], [0.030, tall + 0.066], [0.056, tall + 0.045], [0.074, tall + 0.012], [0.080, tall - 0.03], [0.080, 0.44], [0.0815, 0.42], [0.080, 0.02], [0.074, 0.0]], 12, Art.OXYGEN if i == 0 else Art.GAS, Rect2(), Rect2(), 0.0022)
		w.lathe([[0.012, tall + 0.105], [0.024, tall + 0.10], [0.025, tall + 0.068]], 8, Art.STEEL, Art.STEEL)
		w.rod(Vector3(0, tall + 0.10, 0), Vector3(0, tall + 0.155, 0), 0.010, Art.BRASS, 6)
		w.lathe([[0.012, tall + 0.172], [0.026, tall + 0.168], [0.027, tall + 0.158], [0.012, tall + 0.154]], 7, Art.STEEL, Art.STEEL)
		w.rod(Vector3(0, tall + 0.13, 0.005), Vector3(0, tall + 0.13, 0.055), 0.009, Art.BRASS, 6, Art.BRASS)
		w.rod(Vector3(0.018, tall + 0.155, 0.052), Vector3(0.024, tall + 0.160, 0.070), 0.021, Art.STEEL, 9, Art.BRASS)  # the gauge
	w.at = was
	var row := []
	for i in 13:  # one chain round both, sagging
		var u := i / 12.0
		row.append(Vector3(lerpf(-0.085, 0.275, u), 0.50 - 0.05 * sin(u * PI), 0.088 - 0.03 * pow(absf(u - 0.5) * 2.0, 4.0)))
	for i in 12:
		_link(w, row[i], row[i + 1], i % 2 == 0)

# Hand torch: the nozzle is at the origin, the body leans along +y, its two hoses trail off behind.
static func torch(parent: Node3D) -> Node3D:
	var n := M.node(parent)
	var w := _worn(1035)
	_torch(w)
	for s: float in [-1.0, 1.0]:
		w.tube(Worn.bend([Vector3(s * 0.009, 0.30, 0), Vector3(s * 0.014, 0.37, 0.004), Vector3(0.02 + s * 0.016, 0.47, -0.02), Vector3(0.09 + s * 0.018, 0.56, -0.07), Vector3(0.2 + s * 0.02, 0.60, -0.15), Vector3(0.36 + s * 0.02, 0.58, -0.26)]), 0.0072, Art.HOSE_RED if s < 0.0 else Art.HOSE_BLUE, 5)
	w.put(n, _skin("anvil"))
	return n

static func _torch(w: Worn) -> void:
	w.lathe([[0.0062, 0.030], [0.0066, 0.016], [0.0034, 0.0]], 7, Art.BRASS)  # the copper tip
	w.tube(Worn.bend([Vector3(0, 0.028, 0), Vector3(-0.004, 0.07, 0), Vector3(0.001, 0.12, 0), Vector3(0, 0.18, 0)]), 0.0056, Art.BRASS, 6)
	w.lathe([[0.012, 0.196], [0.0135, 0.192], [0.0135, 0.178], [0.010, 0.174]], 6, Art.BRASS, Art.BRASS)
	w.lathe([[0.011, 0.302], [0.0155, 0.296], [0.0145, 0.245], [0.0165, 0.215], [0.0125, 0.194]], 8, Art.BRASS, Art.STEEL)  # the handle, worn where the hand goes
	for q: Array in [[0.206, 0.020], [0.286, -0.020]]:  # two little valve wheels
		w.rod(Vector3(0, q[0], 0), Vector3(q[1], q[0], 0.006), 0.0035, Art.BRASS, 5)
		w.rod(Vector3(q[1], q[0], 0.006), Vector3(float(q[1]) * 1.35, q[0], 0.008), 0.0095, Art.STEEL, 7, Art.STEEL)
	for s: float in [-1.0, 1.0]:
		w.rod(Vector3(s * 0.006, 0.298, 0), Vector3(s * 0.010, 0.322, 0), 0.0055, Art.BRASS, 6)

# Hammer: the striking face is at the origin, the handle runs along +x towards the hand.
static func hammer(parent: Node3D) -> Node3D:
	var n := M.node(parent)
	var w := _worn(1036, 0.0016)
	w.lathe([[0.013, 0.112], [0.018, 0.100], [0.017, 0.080]], 8, Art.STEEL, Art.STEEL)
	w.box(Vector3(0.042, 0.052, 0.042), Vector3(0, 0.055, 0), Art.STEEL)
	w.lathe([[0.020, 0.032], [0.026, 0.022], [0.027, 0.005], [0.023, 0.0]], 8, Art.STEEL, Rect2(), Art.STEEL)
	w.tube([Vector3(-0.026, 0.055, 0), Vector3(0.03, 0.055, 0), Vector3(0.12, 0.053, 0.001), Vector3(0.22, 0.056, 0), Vector3(0.30, 0.054, 0)], 0.0135, Art.HANDLE, 7)
	w.rod(Vector3(0.298, 0.054, 0), Vector3(0.304, 0.054, 0), 0.0135, Art.HANDLE, 7, Art.HANDLE)
	w.put(n, _skin("anvil"))
	return n

# The torch flame: two unshaded cones, the pale core inside the orange one. Points down -y from the origin.
static func flame(parent: Node3D) -> Node3D:
	var n := M.node(parent)
	for part: Array in [[0.016, 0.085, Palette.FIRE, 0.75], [0.007, 0.05, Palette.TORCH_BULB, 1.0]]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(part[2] as Color, part[3] as float)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		M.drum(n, 0.002, part[1], Vector3(0, -float(part[1]) * 0.5, 0), m, part[0], 6)
	return n

static func spark(parent: Node3D) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Palette.TORCH_BULB
	return M.box(parent, Vector3.ONE * 0.007, Vector3.ZERO, m)

# One piece of scrap by item id, about 0.3 m long, lying on y = 0. "" = a sack holding some of everything.
static func scrap(parent: Node3D, item: String) -> Node3D:
	var n := M.node(parent)
	if item == "manhole_lid":  # on the manhole's own sheet (#1128)
		(load("res://scripts/manhole_art.gd") as GDScript).call("broken", n)
		return n
	var w := _worn(hash(item) % 100000, 0.0015)
	match item:
		"scrap_rod":  # water pipe torn off a wall: an elbow, a coupling, a flattened end; and a bar of reinforcing steel
			w.tube(Worn.bend([Vector3(-0.17, 0.018, -0.030), Vector3(0.05, 0.018, -0.024), Vector3(0.118, 0.018, -0.022), Vector3(0.142, 0.030, -0.02), Vector3(0.146, 0.075, -0.021)], 3), 0.0165, Art.PIPE, 8)
			w.rod(Vector3(0.146, 0.062, -0.021), Vector3(0.147, 0.092, -0.021), 0.0215, Art.STEEL_B, 8, Art.DARK)
			w.rod(Vector3(-0.166, 0.018, -0.030), Vector3(-0.172, 0.018, -0.030), 0.0168, Art.STEEL_B, 8, Art.DARK)
			w.rod(Vector3(0.150, 0.016, 0.030), Vector3(-0.150, 0.017, 0.012), 0.0145, Art.PIPE, 8, Art.DARK)
			w.rod(Vector3(0.020, 0.0163, 0.0222), Vector3(-0.022, 0.0165, 0.0195), 0.0205, Art.STEEL_B, 8, Art.RUST)
			w.tube(Worn.bend([Vector3(-0.155, 0.040, 0.03), Vector3(-0.04, 0.043, -0.002), Vector3(0.07, 0.046, -0.012), Vector3(0.16, 0.062, 0.012)], 3), 0.0075, Art.RUST, 5)
		"scrap_radiator":  # five cast-iron sections, one of them cracked off short
			for i in 5:
				var x := -0.12 + i * 0.06
				var lean := 0.006 * sin(i * 2.2)
				var high := 0.158 if i != 4 else 0.128
				w.tube([Vector3(x, 0.028, -0.020), Vector3(x, 0.075, -0.027), Vector3(x + lean, high - 0.02, -0.026), Vector3(x + lean, high, -0.012), Vector3(x + lean, high, 0.012), Vector3(x + lean, high - 0.02, 0.026), Vector3(x, 0.075, 0.027), Vector3(x, 0.028, 0.020), Vector3(x, 0.022, 0.0), Vector3(x, 0.028, -0.020)], 0.0205,
					Rect2(10 + i * 40, 56, 72, 138), 6)
				w.box(Vector3(0.022, high - 0.045, 0.036), Vector3(x + lean * 0.5, 0.022 + high * 0.42, 0), Art.IRON)
			for y: float in [0.040, 0.140]:
				w.rod(Vector3(-0.150, y, 0), Vector3(0.148 if y < 0.1 else 0.085, y, 0), 0.0175, Art.IRON, 8, Art.DARK)
				w.rod(Vector3(-0.146, y, 0), Vector3(-0.160, y, 0), 0.0215, Art.STEEL_B, 6, Art.DARK)
			for x: float in [-0.12, 0.12]:
				w.box(Vector3(0.018, 0.026, 0.05), Vector3(x, 0.012, 0), Art.IRON, Vector3.ZERO, 900.0, 0.7)
		"scrap_rim":  # a lorry's wheel, its flange bent where it hit the kerb
			w.lathe([[0.132, 0.074], [0.127, 0.070], [0.114, 0.050], [0.113, 0.026], [0.126, 0.006], [0.131, 0.0]], 18, Art.RIM_SIDE, Rect2(), Rect2(), 0.0035)
			w.lathe([[0.024, 0.062], [0.047, 0.062], [0.054, 0.050], [0.090, 0.030], [0.106, 0.036], [0.118, 0.062], [0.1315, 0.074]], 18, Art.RIM_SIDE, Rect2(), Rect2(), 0.0035, Vector2.ONE, Art.RIM)
			w.lathe([[0.0245, 0.0615], [0.020, 0.030]], 12, Art.DARK, Art.DARK)
			for i in 4:  # four studs, the fifth sheared
				var a := TAU * i / 5.0 + 0.3
				w.rod(Vector3(cos(a) * 0.037, 0.058, sin(a) * 0.037), Vector3(cos(a) * 0.037, 0.078 - 0.004 * (i % 2), sin(a) * 0.037), 0.0052, Art.STEEL_B, 6, Art.STEEL_B)
		"scrap_beam":  # a length of rail, cut off with a torch at both ends
			var rows := []
			for x: float in [0.172, 0.06, -0.06, -0.165]:
				var row := []
				for q: Vector2 in [Vector2(-0.024, 0.117), Vector2(0.024, 0.117), Vector2(0.027, 0.108), Vector2(0.026, 0.092), Vector2(0.008, 0.083), Vector2(0.007, 0.030), Vector2(0.014, 0.020), Vector2(0.047, 0.010), Vector2(0.047, 0.0),
						Vector2(-0.047, 0.0), Vector2(-0.047, 0.010), Vector2(-0.014, 0.020), Vector2(-0.007, 0.030), Vector2(-0.008, 0.083), Vector2(-0.026, 0.092), Vector2(-0.027, 0.108)]:
					row.append(Vector3(x + (0.012 * sin(q.y * 60.0 + q.x * 80.0) if absf(x) > 0.1 else 0.0), q.y, q.x))
				rows.append(row)
			w.loft(rows, Art.RAIL)
			for e: int in [0, 3]:
				_end(w, rows[e], Art.RAIL_END, Vector3.RIGHT if e == 0 else Vector3.LEFT)
			w.rod(Vector3(-0.09, 0.055, -0.009), Vector3(-0.09, 0.055, 0.011), 0.011, Art.DARK, 8, Art.DARK)  # the bolt hole of the joint
		"milk_can":
			w.lathe([[0.049, 0.262], [0.0445, 0.250], [0.042, 0.226], [0.050, 0.212], [0.072, 0.186], [0.0765, 0.172], [0.0775, 0.166], [0.0755, 0.160], [0.0745, 0.030], [0.0765, 0.024], [0.0765, 0.004], [0.073, 0.0]], 16, Art.CAN, Art.CAN_TOP, Rect2(), 0.0038)
			w.lathe([[0.020, 0.281], [0.046, 0.274], [0.0525, 0.266], [0.0515, 0.254]], 14, Art.CAN_TOP, Art.CAN_TOP, Rect2(), 0.0015)
			w.tube(Worn.bend([Vector3(-0.028, 0.272, 0.004), Vector3(-0.022, 0.292, 0.004), Vector3(0.012, 0.296, 0.002), Vector3(0.026, 0.274, 0.0)], 3), 0.0042, Art.STEEL_B, 5)
			for s: float in [-1.0, 1.0]:  # its ears; one bent flat against the side
				var out := 0.112 if s > 0.0 else 0.094
				w.tube(Worn.bend([Vector3(s * 0.070, 0.196, 0), Vector3(s * out, 0.196, 0.003), Vector3(s * (out + 0.002), 0.160, 0.004), Vector3(s * 0.073, 0.140, 0)], 3), 0.0065, Art.CAN_TOP, 5)
		"battery_plates":  # grids in a lopsided stack, paste falling out, one snapped, a strap still joining two lugs
			for i in 6:
				w.at = Transform3D(Basis.from_euler(Vector3(0.03 * sin(i * 1.3), sin(i * 3.3) * 0.16, 0.03 * cos(i * 2.1))), Vector3(sin(i * 2.1) * 0.012, 0.007 + i * 0.0125, cos(i * 1.7) * 0.010))
				var wide := 0.17 if i != 5 else 0.10
				w.box(Vector3(wide, 0.0055, 0.13), Vector3(0.03 if i == 5 else 0.0, 0, 0), {"top": Art.PLATE if i % 2 else Rect2(Art.PLATE.end.x - 1, Art.PLATE.position.y, -Art.PLATE.size.x + 2, Art.PLATE.size.y), "side": Rect2(204, 452, 100, 8), "bottom": Art.PLATE})
				w.box(Vector3(0.026, 0.0055, 0.032), Vector3(-0.05 + i * 0.020, 0, -0.080), Art.STEEL_B)
			w.at = Transform3D.IDENTITY
			w.box(Vector3(0.075, 0.016, 0.018), Vector3(-0.012, 0.052, -0.100), Art.STEEL_B, Vector3(0.1, 0.12, 0.2))
			for i in 7:  # crumbs
				w.box(Vector3(0.012, 0.004, 0.010), Vector3(-0.11 + i * 0.035, 0.002, 0.082 + 0.012 * sin(i * 5.0)), Art.DARK if i % 2 else Art.STEEL_B, Vector3(0, i, 0))
		"":
			w.lathe([[0.090, 0.150], [0.100, 0.140], [0.082, 0.116], [0.108, 0.085], [0.128, 0.040], [0.118, 0.0]], 13, Art.SACK, Art.DARK, Rect2(), 0.012)
			w.tube(Worn.bend([Vector3(-0.03, 0.10, 0.0), Vector3(-0.06, 0.22, 0.01), Vector3(-0.085, 0.27, 0.0), Vector3(-0.13, 0.275, 0.01)], 3), 0.0125, Art.PIPE, 7)
			w.rod(Vector3(0.01, 0.10, -0.03), Vector3(0.05, 0.285, -0.05), 0.010, Art.RUST, 6, Art.DARK)
			w.box(Vector3(0.05, 0.16, 0.007), Vector3(0.035, 0.17, 0.035), Art.RAIL_END, Vector3(-0.15, 0.4, -0.45))
			w.tube(Worn.bend([Vector3(-0.01, 0.12, 0.05), Vector3(-0.005, 0.20, 0.075), Vector3(0.04, 0.215, 0.09), Vector3(0.075, 0.16, 0.10)], 3), 0.0035, Art.STEEL_B, 4)
		_:  # a scrap item added later: a lump of plate offcuts
			for i in 5:
				w.box(Vector3(0.19 - 0.02 * i, 0.009, 0.11 - 0.01 * (i % 3)), Vector3(0.01 * sin(i * 3.0), 0.008 + i * 0.016, 0), Art.RUST if i % 2 else Art.STEEL_B, Vector3(0.05 * sin(i * 2.0), i * 0.7, 0.05 * cos(i)))
	w.at = Transform3D.IDENTITY
	w.put(n, _skin("scrap"))
	return n

# Closes a loft whose rings stand across x.
static func _end(w: Worn, row: Array, r: Rect2, out: Vector3) -> void:
	var flat := PackedVector2Array()
	for v: Vector3 in row:
		flat.append(Vector2(v.z, v.y))
	var idx := Geometry2D.triangulate_polygon(flat)
	for i in range(0, idx.size(), 3):
		var p := []
		var uv := []
		for k in 3:
			var q := flat[idx[i + k]]
			p.append(row[idx[i + k]])
			uv.append(r.position + Vector2(q.x / 0.1 + 0.5, 1.0 - q.y / 0.12) * r.size)
		w.tri(p, uv, [out, out, out], out)

# The work corner's back wall, one picture 3.0 x 1.6 m.
static func wall(parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.0, 1.6)
	mi.mesh = q
	mi.material_override = _skin("wall")
	parent.add_child(mi)
	return mi

# Level 2 (#1050): a hood of roof tin on two posts over the anvil, and a bench grinder on a block beside it. Origin = the floor under
# the anvil, whose length runs along z; `front` = which way along x you stand (-1 or 1). Everything that stands on the floor is inside
# the station's own collider.
static func _extras(w: Worn, front: float) -> void:
	var was := w.at
	w.wob = 0.003
	for z: float in [-0.36, 0.33]:  # posts of angle iron, one patched with wire
		w.box(Vector3(0.034, 1.66, 0.034), Vector3(-front * 0.25, 0.83, z), Art.STEEL, Vector3(0.012 * signf(z), 0.1, front * 0.008))
		w.box(Vector3(0.09, 0.012, 0.09), Vector3(-front * 0.25, 0.006, z), Art.STEEL)
		w.rod(Vector3(-front * 0.25, 1.28, z), Vector3(front * 0.10, 1.62, z), 0.009, Art.STEEL, 5)
	w.box(Vector3(0.028, 0.028, 0.72), Vector3(-front * 0.25, 1.63, -0.015), Art.STEEL)
	# the hood: four sheets leaning together under a short pipe; the near one hangs a corner lower
	var low := [Vector3(-front * 0.30, 1.62, -0.43), Vector3(front * 0.27, 1.60, -0.42), Vector3(front * 0.29, 1.565, 0.40), Vector3(-front * 0.30, 1.63, 0.41)]
	var hem := []
	var high := []
	for k in 4:
		hem.append(low[k] + Vector3(0, 0.055, 0))
		high.append(Vector3(-front * 0.03 + (0.075 if (low[k] as Vector3).x > 0.0 else -0.075), 1.90, -0.01 + (0.08 if (low[k] as Vector3).z > 0.0 else -0.08)))
	for k in 4:
		var j := (k + 1) % 4
		var out: Vector3 = (low[k] + low[j]) * 0.5 - Vector3(0, 1.62, 0)
		var piece := Rect2(396, 468, 116, 36) if k % 2 == 0 else Rect2(511, 468, -115, 36)
		for side: float in [1.0, -1.0]:
			w.quad(high[k], high[j], hem[j], hem[k], piece, out * side)
			w.quad(hem[k], hem[j], low[j], low[k], Rect2(396, 502, 116, 10), out * side)
	w.at = was * Transform3D(Basis.from_euler(Vector3(0.0, 0.0, front * 0.05)), Vector3(-front * 0.03, 1.88, -0.01))
	w.lathe([[0.078, 0.26], [0.080, 0.13], [0.084, 0.12], [0.084, 0.10], [0.080, 0.09], [0.082, 0.0]], 10, Art.HOOD, Rect2(), Rect2(), 0.003)
	w.lathe([[0.02, 0.335], [0.125, 0.29]], 10, Art.HOOD)
	for a: float in [0.4, 2.5, 4.6]:
		w.rod(Vector3(cos(a) * 0.076, 0.24, sin(a) * 0.076), Vector3(cos(a) * 0.08, 0.31, sin(a) * 0.08), 0.004, Art.STEEL, 4)
	# the bench grinder on a block, turned a little so that you see it from the side: a ribbed motor in the middle, a stone at each end
	# (one worn smaller) under its guard of sheet steel, a rest in front of each, the cable down the back
	var g := Vector3(front * 0.10, 0, 0.47)
	w.at = was * Transform3D(Basis.IDENTITY, g)
	w.lathe([[0.112, 0.40], [0.116, 0.39], [0.116, 0.2], [0.124, 0.0]], 9, Art.STUMP, Art.RINGS, Rect2(), 0.006)
	var body := was * Transform3D(Basis(Vector3.UP, -0.22 * front).scaled(Vector3.ONE * 1.42), g + Vector3(0, 0.40, 0))
	w.at = body
	w.box(Vector3(0.115, 0.012, 0.105), Vector3(0, 0.006, 0), Art.STEEL)
	w.box(Vector3(0.058, 0.066, 0.066), Vector3(0, 0.044, 0), Art.MOTOR, Vector3.ZERO, 340.0, 0.8)
	var axle := 0.122
	w.rod(Vector3(0, axle, -0.140), Vector3(0, axle, 0.140), 0.009, Art.STEEL, 6, Art.STEEL)
	w.at = body * w.along(Vector3(0, axle, -0.064), Vector3(0, axle, 0.064))
	w.lathe([[0.018, 0.128], [0.043, 0.122], [0.052, 0.108], [0.053, 0.020], [0.043, 0.006], [0.018, 0.0]], 12, Art.MOTOR)
	w.at = body
	w.box(Vector3(0.03, 0.03, 0.045), Vector3(-front * 0.045, axle + 0.03, 0.0), Art.STEEL)  # the switch, its cover gone
	for side: float in [-1.0, 1.0]:
		var big := 0.082 if side < 0.0 else 0.068
		var z := side * 0.106
		w.rod(Vector3(0, axle, z - 0.013), Vector3(0, axle, z + 0.013), big, Art.GRIT, 14, Art.STONE)
		# the guard: closed at the back and over the top, open where you hold the work and on the outside
		var hood := []
		var rim := []
		for k in 9:
			var a := lerpf(0.75, 4.3, k / 8.0)
			var out := Vector3(cos(a) * front, sin(a), 0)
			hood.append([Vector3(0, axle, z - 0.021) + out * (big + 0.013), Vector3(0, axle, z + 0.021) + out * (big + 0.013)])
			rim.append([Vector3(0, axle, z + side * 0.021) + out * (big + 0.013), Vector3(0, axle, z + side * 0.021) + out * (big - 0.012)])
		w.grid(hood, Art.HOOD, Vector3.UP)
		w.grid(rim, Art.HOOD, Vector3(0, 0, side))
		w.box(Vector3(0.042, 0.007, 0.048), Vector3(front * (big + 0.024), axle - 0.014, z), Art.STEEL, Vector3(0, 0, front * 0.12))
		w.rod(Vector3(front * (big + 0.030), axle - 0.018, z), Vector3(front * 0.045, 0.012, z * 0.45), 0.007, Art.STEEL, 5)
	w.tube(Worn.bend([Vector3(-front * 0.03, 0.05, -0.02), Vector3(-front * 0.09, 0.03, -0.03), Vector3(-front * 0.10, -0.12, -0.04), Vector3(-front * 0.10, -0.265, -0.03), Vector3(-front * 0.16, -0.276, 0.02)]), 0.006, Art.HOSE_BLUE, 5)
	w.at = was

# Only what level 2 brings, for a place whose look already has the anvil (the cellar).
static func extras(parent: Node3D, front := 1.0) -> MeshInstance3D:
	var w := _worn(1037)
	_extras(w, front)
	return w.put(parent, _skin("anvil"))

# The whole station as one mesh: front is -x, where you stand.
static func _station_mesh(level: int) -> ArrayMesh:
	var w := _worn(1038, 0.002)
	w.at = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, BLOCK, 0))
	_anvil(w)
	var by := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.2, 0, 0.42 + 0.19))
	w.at = by
	_bottles(w)
	# the torch lies across the anvil's heel, its hoses go down the far side and back to the bottles
	w.at = Transform3D(Basis.from_euler(Vector3(PI * 0.5 - 0.04, 0.9, 0.0)), Vector3(-0.135, BLOCK + 0.019, 0.005))
	_torch(w)
	w.at = Transform3D.IDENTITY
	var ends := [Vector3(0.112, 0.565, 0.200), Vector3(0.121, 0.565, 0.186)]
	for i in 2:
		var home: Vector3 = Vector3(0.255 - 0.005 * i, 0.88 - 0.06 * i, 0.61 - 0.19 * i)
		w.tube(Worn.bend([ends[i], ends[i] + Vector3(0.045, -0.02, 0.03), Vector3(0.215, 0.30, 0.20 + 0.04 * i), Vector3(0.20 - 0.05 * i, 0.012, 0.24 + 0.03 * i), Vector3(0.05 - 0.05 * i, 0.010, 0.33 + 0.03 * i), Vector3(0.14, 0.010, 0.30 + 0.05 * i), Vector3(0.262, 0.35, 0.46 - 0.06 * i), home]), 0.0072, Art.HOSE_BLUE if i == 0 else Art.HOSE_RED, 5)
	if level >= 2:
		_extras(w, -1.0)
	return w.mesh(_skin("anvil"))

# Shows the level on a station brought by anvil_prop(); keeps the mesh node, so what the place set on it stays.
static func set_level_look(level: int, prop: Node3D) -> void:
	var look := prop.find_children("*", "MeshInstance3D", true, false)
	(look[0] as MeshInstance3D).mesh = _station_mesh(level)

# The whole station for a place that has no anvil in its look: front is -x, where you stand; with its own collider.
static func anvil_prop() -> Node3D:
	var n := Node3D.new()
	n.name = "AnvilProp"
	var look := MeshInstance3D.new()
	look.name = "Look"
	look.mesh = _station_mesh(1)
	look.material_override = _skin("anvil")
	n.add_child(look)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.55, 0.83, 1.0)
	shape.shape = s
	shape.position = Vector3(0, 0.415, 0.1)
	body.add_child(shape)
	n.add_child(body)
	return n
