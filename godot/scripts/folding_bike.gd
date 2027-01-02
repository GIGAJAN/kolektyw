# The bicycle you ride to a raid (#1160): an old Soviet folding bike, small fat wheels, one thick low tube with a hinge in the middle,
# tall post and tall swept-back bar. One mesh, one picture (materials/bike/folding_bike.png, painted by folding_bike_art.gd).
# It points along +X, the wheels stand on y = 0, the chain is on +Z; it leans on its kickstand towards -Z.
#
# Every part is a "patch": a bent grid (rings x columns) or a flat sheet. Each patch gets its own piece of the picture, sized by its
# real size, and the painter colours every pixel by where it lies on the bicycle. So rust and mud run over the whole bike.
extends RefCounted

const PICTURE := "res://materials/bike/folding_bike.png"
const SIZE := 512       # the picture, pixels
const PPM := 300.0      # pixels per metre of surface
const LEAN := -0.10
const TURN := 12.0      # degrees the front is turned, the way a bike left on its stand always is

const WHEEL := 0.255
const REAR := Vector3(-0.50, WHEEL, 0)
const FRONT := Vector3(0.50, WHEEL, 0)
const BB := Vector3(-0.07, 0.27, 0)           # bottom bracket
const SEAT_TOP := Vector3(-0.164, 0.56, 0)    # the clamp of the seat post
const POST_TOP := Vector3(-0.255, 0.84, 0)
const HEAD_LOW := Vector3(0.3655, 0.53, 0)
const HEAD_TOP := Vector3(0.32, 0.67, 0)
const HINGE := Vector3(0.12, 0.41, 0)
const MAIN_END := Vector3(-0.105, 0.38, 0)
const STEM_TOP := Vector3(0.24, 0.90, 0)
const LAMP := Vector3(0.425, 0.72, 0)         # the middle of the lens
const RACK_Y := 0.565
const SACK := Vector3(-0.49, 0.565, -0.056)   # the middle of the rack once the bike leans: where the garage lays your sack

# What a patch is made of; the painter has one rule for each.
enum { PAINT, CHROME, STEEL, TYRE, LEATHER, SPRING, GRIP, LENS, REFLECTOR, CLOTH, SPOKES_REAR, SPOKES_FRONT, RING, CHAIN, SPROCKET }

var patches := []        # {m, p: rings of points, n: normals, closed, len: metres along at each ring, size: Vector2 metres, at: Rect2i}
var _xf := Transform3D.IDENTITY

static func build() -> Node3D:
	var bike := Node3D.new()
	bike.name = "Bike"
	var look := MeshInstance3D.new()
	look.name = "Look"
	look.mesh = (load("res://scripts/folding_bike.gd") as GDScript).new().mesh()
	look.material_override = _material()
	look.rotation.x = LEAN
	bike.add_child(look)
	return bike

# Where the lamp's lens is on the standing, leaning bicycle.
static func lamp_at() -> Vector3:
	return Basis(Vector3.RIGHT, LEAN) * (front_turn() * LAMP)

static func lamp_way() -> Vector3:
	return Basis(Vector3.RIGHT, LEAN) * (front_turn().basis * Vector3.RIGHT)

static func front_turn(turn_deg := TURN) -> Transform3D:
	var b := Basis((HEAD_TOP - HEAD_LOW).normalized(), deg_to_rad(turn_deg))
	return Transform3D(b, HEAD_LOW - b * HEAD_LOW)

static func _material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(PICTURE)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.85
	m.metallic_specular = 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED      # mudguards and spokes are seen from both sides
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.3                 # low, so thin spokes last a little longer in the distance
	return m

# turn_deg 0 = the front straight, for the bike you ride (ride_bike.gd); the picture is the same.
# stand_up: the kickstand folded up along the chainstay, as on the bike you ride (bike_front.gd); the picture is the same.
func _init(turn_deg := TURN, stand_up := false) -> void:
	_wheel(REAR, SPOKES_REAR)
	_part(0, "rear_wheel")
	_frame()
	_saddle()
	_rack()
	_drive()
	_stand(stand_up)
	_mudguard(REAR, 28.0, 178.0, 0.0)
	_reflector()
	_xf = front_turn(turn_deg)
	var front_from := patches.size()
	_wheel(FRONT, SPOKES_FRONT)
	_part(front_from, "front_wheel")
	front_from = patches.size()
	_fork()
	_mudguard(FRONT, 50.0, 160.0, 0.009)
	_bar()
	_lamp()
	_part(front_from, "front")   # what turns with the bar (bike_front.gd, for the bike you ride)
	_xf = Transform3D.IDENTITY
	_pack()

# Every patch added since `from` belongs to this part of the bike you ride (bike_front.gd): what turns on its own.
func _part(from: int, part: String) -> void:
	for i in range(from, patches.size()):
		patches[i]["part"] = part

# ---- the parts ----

func _wheel(c: Vector3, spokes: int) -> void:
	_lathe(TYRE, c, [Vector2(-0.012, 0.2165), Vector2(-0.0220, 0.240), Vector2(0.0, WHEEL + 0.001), Vector2(0.0220, 0.240), Vector2(0.012, 0.2165)], 19)
	_lathe(CHROME, c, [Vector2(-0.0145, 0.219), Vector2(0.0, 0.200), Vector2(0.0145, 0.219)], 19)
	_tube(STEEL, [c + Vector3(0, 0, -0.066), c + Vector3(0, 0, -0.026), c + Vector3(0, 0, 0.026), c + Vector3(0, 0, 0.066)], [0.007, 0.022, 0.022, 0.007], 4)
	# Two shallow cones of spokes, one from each side of the hub, half a gap apart
	for side: float in [-1.0, 1.0]:
		var pts := []
		var flat := []
		for i in 9:
			var a := i * TAU / 8.0
			var o := Vector2(cos(a), sin(a)) * 0.217
			pts.append(c + Vector3(o.x, o.y, 0))
			flat.append((o * Vector2(1, side)).rotated(0.0 if side > 0.0 else TAU / 28.0))
		_fan(spokes, c + Vector3(0, 0, 0.024 * side), pts, flat, 0.43)

func _frame() -> void:
	_tube(PAINT, [Vector3(0.352, 0.588, 0), Vector3(0.225, 0.482, 0), Vector3(0.09, 0.396, 0), MAIN_END], [0.021], 8)
	_tube(PAINT, [BB, SEAT_TOP + Vector3(0.003, -0.01, 0)], [0.0155], 6)
	_tube(PAINT, [BB + Vector3(0, 0, -0.038), BB + Vector3(0, 0, 0.050)], [0.023], 6, true)
	_tube(CHROME, [SEAT_TOP, POST_TOP], [0.0125], 6)
	_tube(STEEL, [SEAT_TOP + Vector3(0.006, -0.018, 0), SEAT_TOP + Vector3(-0.004, 0.014, 0)], [0.0205], 6)
	_box(CHROME, SEAT_TOP + Vector3(-0.012, -0.012, 0.045), Vector3(0.012, 0.075, 0.012), Vector3(8, 0, 24))  # the quick lever
	# The hinge: two thick plates pressed together, a gap between them, the clamp lever on its side
	var along := (Vector3(0.225, 0.482, 0) - Vector3(0.09, 0.396, 0)).normalized()
	var turn := rad_to_deg(atan2(along.y, along.x))
	for q: Array in [[-0.0085, 0.0], [0.0085, 1.5]]:
		_box(PAINT, HINGE + along * float(q[0]), Vector3(0.013, 0.078, 0.062), Vector3(0, 0, turn + float(q[1])))
	_tube(STEEL, [HINGE + Vector3(0.0, -0.046, -0.014), HINGE + Vector3(0.0, -0.046, 0.03)], [0.011], 4, true)
	_tube(CHROME, [HINGE + Vector3(0.004, -0.004, 0.028), HINGE + Vector3(-0.004, -0.009, 0.050), HINGE + Vector3(-0.098, -0.046, 0.048)], [0.008, 0.008, 0.006], 4)
	for z: float in [-1.0, 1.0]:
		_tube(PAINT, [BB + Vector3(-0.01, 0, 0.026 * z), REAR + Vector3(0, 0, 0.055 * z)], [0.0085], 4)
		_tube(PAINT, [Vector3(-0.150, 0.53, 0.012 * z), Vector3(-0.225, 0.472, 0.044 * z), REAR + Vector3(0, 0, 0.055 * z)], [0.008], 4)
	_tube(PAINT, [HEAD_LOW, HEAD_LOW.lerp(HEAD_TOP, 0.16), HEAD_LOW.lerp(HEAD_TOP, 0.86), HEAD_TOP], [0.0235, 0.0175, 0.0175, 0.0225], 6)

func _fork() -> void:
	var axis := (HEAD_LOW - HEAD_TOP).normalized()
	_box(PAINT, Vector3(0.369, 0.522, 0), Vector3(0.036, 0.026, 0.118), Vector3(0, 0, 18))
	for z: float in [-1.0, 1.0]:
		var top := Vector3(0.369, 0.52, 0.05 * z)
		_tube(PAINT, [top, top + axis * 0.15, Vector3(0.448, 0.298, 0.054 * z), FRONT + Vector3(0, 0, 0.055 * z)], [0.0135, 0.0125, 0.0105, 0.009], 4)
	# The bottle dynamo by the tyre, its wire is long gone
	_tube(STEEL, [Vector3(0.352, 0.400, 0.050), Vector3(0.366, 0.436, 0.050), Vector3(0.377, 0.463, 0.048)], [0.0145, 0.0145, 0.007], 5, true)

func _bar() -> void:
	_tube(CHROME, [HEAD_TOP, STEM_TOP], [0.0125], 6)
	_tube(CHROME, [STEM_TOP + Vector3(0, 0, -0.024), STEM_TOP + Vector3(0, 0, 0.024)], [0.019], 5, true)
	var half := [Vector3(0.24, 0.90, 0.0), Vector3(0.242, 0.903, 0.045), Vector3(0.264, 0.968, 0.108), Vector3(0.262, 1.014, 0.166), Vector3(0.190, 1.021, 0.248)]
	var pts := []
	for i in half.size():
		pts.append(half[half.size() - 1 - i] * Vector3(1, 1, -1))
	pts.append_array(half.slice(1))
	_tube(CHROME, pts, [0.0115], 5)
	for z: float in [-1.0, 1.0]:
		var a := Vector3(0.216, 1.0225, 0.229 * z)
		var b := Vector3(0.13, 1.02, 0.27 * z)
		if z < 0.0:  # the left grip has slid half off its end
			b += (b - a) * 0.10 + Vector3(0, -0.006, 0)
			a += (b - a) * 0.12
		_tube(GRIP, [a, a.lerp(b, 0.1), b], [0.020, 0.0155, 0.0175], 6, true)
	# One brake lever, on the right, and its cable down to the front
	_tube(CHROME, [Vector3(0.246, 1.018, 0.196), Vector3(0.262, 1.000, 0.222), Vector3(0.232, 0.990, 0.262), Vector3(0.166, 0.984, 0.292)], [0.009, 0.0075, 0.006, 0.0065], 3)
	_tube(GRIP, [Vector3(0.262, 1.004, 0.205), Vector3(0.345, 0.955, 0.125), Vector3(0.368, 0.800, 0.040), Vector3(0.392, 0.530, 0.012)], [0.0035], 3)
	# The bell on the left
	_tube(CHROME, [Vector3(0.250, 1.024, -0.180), Vector3(0.250, 1.040, -0.180), Vector3(0.250, 1.052, -0.180)], [0.024, 0.022, 0.0], 6)

func _lamp() -> void:
	_tube(STEEL, [Vector3(0.330, 0.655, 0.0), Vector3(0.392, 0.692, 0)], [0.007], 4)
	var pts := []
	for x: float in [-0.066, -0.052, -0.022, 0.0]:
		pts.append(LAMP + Vector3(x, 0, 0))
	_tube(STEEL, pts, [0.0, 0.020, 0.033, 0.036], 7)
	_tube(LENS, [LAMP + Vector3(-0.002, 0, 0), LAMP + Vector3(0.006, 0, 0)], [0.0355, 0.0], 7)

func _saddle() -> void:
	# Leather stretched from the nose to the back plate: [x, top y, half width, how far the side hangs down]. The nose points a little up.
	var rings := []
	for q: Array in [[-0.402, 0.872, 0.066, 0.020], [-0.395, 0.892, 0.094, 0.036], [-0.350, 0.893, 0.100, 0.046], [-0.300, 0.880, 0.080, 0.046], [-0.240, 0.873, 0.041, 0.042],
			[-0.155, 0.879, 0.022, 0.031], [-0.138, 0.872, 0.012, 0.014]]:
		var x := float(q[0])
		var y := float(q[1])
		var w := float(q[2])
		var d := float(q[3])
		var dip := 0.006 if x > -0.36 and x < -0.2 else 0.002
		rings.append([Vector3(x, y - d, -w * 0.97), Vector3(x, y - d * 0.35, -w), Vector3(x, y - 0.002, -w * 0.72), Vector3(x, y - dip, 0),
				Vector3(x, y - 0.004, w * 0.72), Vector3(x, y - d * 0.4, w), Vector3(x, y - d * 1.08, w * 0.96)])
	_grid(LEATHER, rings, false)
	# The iron under it: two rails, the clamp on the post, two coil springs
	for z: float in [-1.0, 1.0]:
		_tube(STEEL, [Vector3(-0.150, 0.862, 0.008 * z), Vector3(-0.372, 0.826, 0.060 * z)], [0.0045], 3)
		var foot := Vector3(-0.368, 0.822, 0.062 * z)
		var pts := []
		var radii := []
		for i in 4:
			pts.append(foot + Vector3(-0.001 * i, 0.0187 * i, 0))
			radii.append(0.0195 if i in [1, 2] else 0.0145)
		_tube(SPRING, pts, radii, 5)
	_tube(STEEL, [Vector3(-0.253, 0.833, -0.034), Vector3(-0.253, 0.833, 0.034)], [0.016], 5, true)

func _rack() -> void:
	var w := 0.065
	var y := RACK_Y
	# The frame of bent wire, one corner knocked down; it runs on to the seat clamp
	_tube(STEEL, [Vector3(-0.166, 0.538, -0.020), Vector3(-0.30, y, -w * 0.9), Vector3(-0.60, y, -w), Vector3(-0.65, y - 0.002, -w * 0.62), Vector3(-0.662, y - 0.012, 0.0),
			Vector3(-0.652, y - 0.014, w * 0.66), Vector3(-0.60, y - 0.004, w), Vector3(-0.30, y, w * 0.9), Vector3(-0.166, 0.538, 0.020)], [0.0058], 3)
	for q: Array in [[-0.305, 0.0], [-0.385, 0.0], [-0.465, 0.010], [-0.545, 0.0], [-0.61, 0.0]]:  # one bar bent
		var bar := [Vector3(q[0], y, -w), Vector3(q[0], y - 0.002, w)]
		if q[1] != 0.0:
			bar.insert(1, Vector3(q[0] + q[1], y - 0.012, 0.01))
		_tube(STEEL, bar, [0.0045], 3)
	for z: float in [-1.0, 1.0]:
		_tube(STEEL, [Vector3(-0.575, y, w * z), REAR + Vector3(-0.004, 0.004, 0.066 * z)], [0.005], 3)
	# A string somebody tied a load with, its ends left hanging
	_tube(CLOTH, [Vector3(-0.505, 0.574, -0.072), Vector3(-0.496, 0.577, 0.0), Vector3(-0.510, 0.565, 0.076), Vector3(-0.500, 0.556, -0.074)], [0.005], 3)
	_tube(CLOTH, [Vector3(-0.508, 0.566, 0.075), Vector3(-0.522, 0.505, 0.084), Vector3(-0.520, 0.415, 0.086)], [0.005, 0.004, 0.006], 3)

func _drive() -> void:
	var z := 0.052
	_sheet(RING, BB + Vector3(0, 0, z), Vector2(0.18, 0.18))
	_part(patches.size() - 1, "cranks")
	_sheet(SPROCKET, REAR + Vector3(0, 0, 0.040), Vector2(0.08, 0.08))
	# The chain: two runs, the lower one hangs
	for run: Array in [[Vector3(-0.07, 0.353, z), Vector3(-0.29, 0.322, 0.046), Vector3(-0.50, 0.289, 0.040)], [Vector3(-0.07, 0.187, z), Vector3(-0.29, 0.196, 0.046), Vector3(-0.50, 0.221, 0.040)]]:
		var rings := []
		for p: Vector3 in run:
			rings.append([p + Vector3(0, 0.005, 0), p + Vector3(0, -0.005, 0)])
		_grid(CHAIN, rings, false)
	# Cranks and pedals: the right one forward and down, so the left one stays clear of the stand
	var cranks_from := patches.size()
	for s: float in [1.0, -1.0]:
		var d := Vector3(cos(deg_to_rad(CRANK_DEG)), sin(deg_to_rad(CRANK_DEG)), 0) * s
		var a := BB + Vector3(0, 0, 0.078 * s)
		var b := pedal(s) - Vector3(0, 0, 0.052 * s)
		_tube(CHROME, [a - d * 0.016, b + d * 0.012], [0.0155, 0.0105], 4, true)
	_part(cranks_from, "cranks")
	for s: float in [1.0, -1.0]:   # each on its own axle: level, however the cranks stand (bike_front.gd)
		cranks_from = patches.size()
		_box(GRIP, pedal(s), PEDAL)
		_part(cranks_from, "pedal_right" if s > 0.0 else "pedal_left")
	# Half a guard over the upper run: a plate with its top edge folded in over the chain
	var rings := []
	for q: Array in [[0.030, 0.280, 0.010, 0.279], [0.016, 0.326, -0.010, 0.297], [-0.018, 0.359, -0.040, 0.318], [-0.07, 0.376, -0.075, 0.322], [-0.15, 0.366, -0.15, 0.318],
			[-0.26, 0.347, -0.26, 0.306], [-0.375, 0.326, -0.37, 0.296], [-0.415, 0.312, -0.40, 0.297]]:
		var t := clampf((-0.07 - float(q[0])) / 0.34, 0.0, 1.0)
		var o := lerpf(0.064, 0.057, t)
		rings.append([Vector3(q[0], q[1], o - 0.022), Vector3(q[0], q[1], o), Vector3(q[2], q[3], o + 0.001)])
	_grid(PAINT, rings, false)

const CRANK_DEG := -35.0                                  # where the right crank points as built
const PEDAL := Vector3(0.072, 0.024, 0.078)

# The middle of a pedal as built, on its axle (which lies along z); side +1 = the right one.
static func pedal(side: float) -> Vector3:
	var a := deg_to_rad(CRANK_DEG)
	return BB + Vector3(cos(a), sin(a), 0.0) * 0.15 * side + Vector3(0.0, 0.0, 0.136 * side)

const STAND_HINGE := Vector3(-0.088, 0.262, -0.028)
const STAND_FOOT := Vector3(-0.156, 0.025, -0.166)       # down: where its leg meets the ground
const STAND_FOLDED := Vector3(-0.368, 0.227, -0.0475)     # up: the same point, under the left chainstay, inside the crank's sweep

# Down, the bike leans on it. Up, the same stand is swung about its hinge until the leg lies along the chainstay:
# clear of the left crank and pedal, the rear wheel and the cart's hitch bracket (test/wheel_spin_test.gd measures it).
func _stand(up: bool) -> void:
	var from := patches.size()
	_tube(STEEL, [STAND_HINGE, Vector3(-0.10, 0.25, -0.05), STAND_FOOT, Vector3(-0.183, 0.022, -0.176)], [0.010, 0.009, 0.0085, 0.0075], 4, true)
	var swing := Basis(Quaternion((STAND_FOOT - STAND_HINGE).normalized(), (STAND_FOLDED - STAND_HINGE).normalized())) if up else Basis.IDENTITY
	for i in range(from, patches.size()):
		var q: Dictionary = patches[i]
		q["stand"] = true
		if up:   # the patch keeps its size, so its place on the picture is the same
			for row: Array in q["p"]:
				for j in row.size():
					row[j] = STAND_HINGE + swing * ((row[j] as Vector3) - STAND_HINGE)
			for row: Array in q["n"]:
				for j in row.size():
					row[j] = swing * (row[j] as Vector3)

# A bent strip over a wheel, from angle a0 to a1 (degrees, 0 = forward, 90 = up). Its rim is dented in one place.
func _mudguard(c: Vector3, a0: float, a1: float, dent: float) -> void:
	var n := 7 if a1 - a0 > 130.0 else 6
	var rings := []
	for i in n + 1:
		var a := deg_to_rad(lerpf(a0, a1, float(i) / n))
		var d := Vector3(cos(a), sin(a), 0)
		var push := dent if i == 2 else 0.007 if dent == 0.0 and i == 5 else 0.0
		var ring := []
		for q: Array in [[-0.030, 0.264], [-0.018, 0.280], [0.018, 0.280], [0.030, 0.264]]:
			ring.append(c + d * (float(q[1]) - push * (1.0 if q[0] > 0.0 else 0.3)) + Vector3(0, 0, float(q[0]) - push * (0.8 if q[0] > 0.02 else 0.0)))
		rings.append(ring)
	_grid(PAINT, rings, false)
	if c.x < 0.0:
		return  # the rack's struts hold the rear one
	var a := deg_to_rad(a0 + 16.0)
	for z: float in [-1.0, 1.0]:
		_tube(STEEL, [c + Vector3(cos(a), sin(a), 0) * 0.266 + Vector3(0, 0, 0.0305 * z), c + Vector3(0, 0, 0.062 * z)], [0.003], 3)

func _reflector() -> void:
	var a := deg_to_rad(166.0)
	var d := Vector3(cos(a), sin(a), 0)
	var p := REAR + d * 0.279
	_tube(STEEL, [p, p + d * 0.012], [0.024, 0.024], 6)
	_tube(REFLECTOR, [p + d * 0.012, p + d * 0.018], [0.024, 0.0], 6)

# ---- building blocks ----

# A tube along points; one radius for all, or one for each point. `ends` closes it with flat ends.
func _tube(m: int, pts: Array, radii: Array, n: int, ends := false) -> void:
	var rings := []
	var last := pts.size() - 1
	var up := Vector3.ZERO
	for i in pts.size():
		var d: Vector3 = ((pts[mini(i + 1, last)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		if i == 0:  # carried along the bends, so the tube never twists
			up = d.cross(Vector3.BACK if absf(d.z) < 0.8 else Vector3.RIGHT)
		up = (up - d * up.dot(d)).normalized()
		var side := d.cross(up)
		var r: float = radii[mini(i, radii.size() - 1)]
		var ring := []
		for k in n + 1:
			ring.append((pts[i] as Vector3) + (up * cos((k + 0.5) * TAU / n) + side * sin((k + 0.5) * TAU / n)) * r)
		rings.append(ring)
	_grid(m, rings, true)
	if ends:
		for i: int in [0, last]:
			var mid := []
			mid.resize(n + 1)
			mid.fill(pts[i])
			_grid(m, [rings[i], mid], true)

# A shape turned round the wheel's axle: profile of (z, radius).
func _lathe(m: int, c: Vector3, profile: Array, n: int) -> void:
	var rings := []
	for i in n + 1:
		var a := i * TAU / n - PI * 0.5  # a corner at the very bottom: it stands on the ground
		var ring := []
		for q: Vector2 in profile:
			ring.append(c + Vector3(cos(a) * q.y, sin(a) * q.y, q.x))
		rings.append(ring)
	_grid(m, rings, false, true)

func _box(m: int, c: Vector3, s: Vector3, euler_deg := Vector3.ZERO) -> void:
	var b := Basis.from_euler(euler_deg * PI / 180.0)
	var h := s * 0.5
	# a belt round the two longest sides, then the two ends
	var belt := []
	var front := []
	var back := []
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
		front.append(c + b * Vector3(q.x * h.x, q.y * h.y, h.z))
		back.append(c + b * Vector3(q.x * h.x, q.y * h.y, -h.z))
	for i in 4:
		belt = [[back[i], back[i + 1]], [front[i], front[i + 1]]]
		_grid(m, belt, false)
	_grid(m, [[front[0], front[3]], [front[1], front[2]]], false)
	_grid(m, [[back[0], back[3]], [back[1], back[2]]], false)

func _grid(m: int, rings: Array, closed: bool, loop := false) -> void:
	var rows := []
	for r: Array in rings:
		rows.append(r.map(func(p: Vector3) -> Vector3: return _xf * p))
	var lens := [0.0]
	var wide := 0.0
	for i in rows.size():
		var w := 0.0
		for j in rows[i].size() - 1:
			w += rows[i][j].distance_to(rows[i][j + 1])
		wide = maxf(wide, w)
		if i > 0:
			var l := 0.0
			for j in rows[i].size():
				l = maxf(l, rows[i][j].distance_to(rows[i - 1][j]))
			lens.append(lens[-1] + l)
	patches.append({"m": m, "p": rows, "n": _normals(rows, closed, loop), "len": lens, "size": Vector2(lens[-1], wide)})

# Soft normals inside one patch, pointing away from its middle.
func _normals(p: Array, closed: bool, loop: bool) -> Array:
	var ni := p.size()
	var nj: int = p[0].size()
	var out := []
	for i in ni:
		var row := []
		row.resize(nj)
		row.fill(Vector3.ZERO)
		out.append(row)
	var mid := Vector3.ZERO
	for i in ni:
		for j in nj:
			mid += p[i][j] / float(ni * nj)
	var away := 0.0
	for i in ni - 1:
		for j in nj - 1:
			var n: Vector3 = (p[i + 1][j + 1] - p[i][j]).cross(p[i][j + 1] - p[i + 1][j])
			var c: Vector3 = (p[i][j] + p[i + 1][j + 1] + p[i][j + 1] + p[i + 1][j]) * 0.25
			var from := mid
			if closed:
				from = Vector3.ZERO
				for k in nj - 1:
					from += (p[i][k] + p[i + 1][k]) * 0.5 / float(nj - 1)
			away += n.dot(c - from)
			for q: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i, j + 1), Vector2i(i + 1, j + 1)]:
				out[q.x][q.y] += n
	for i in ni:
		if closed:
			out[i][0] += out[i][nj - 1]
			out[i][nj - 1] = out[i][0]
	if loop:
		for j in nj:
			out[0][j] += out[ni - 1][j]
			out[ni - 1][j] = out[0][j]
	for i in ni:
		for j in nj:
			out[i][j] = (out[i][j] * (1.0 if away >= 0.0 else -1.0)).normalized()
	return out

# A flat sheet with holes in it, facing the side of the bike.
func _sheet(m: int, c: Vector3, s: Vector2) -> void:
	var h := s * 0.5
	var flat := [Vector2(-h.x, h.y), Vector2(h.x, h.y), Vector2(h.x, -h.y), Vector2(-h.x, -h.y)]
	var pts := flat.map(func(q: Vector2) -> Vector3: return _xf * (c + Vector3(q.x, q.y, 0)))
	patches.append({"m": m, "size": s, "tri": [[pts[0], pts[1], pts[2]], [pts[0], pts[2], pts[3]]], "flat": [[flat[0], flat[1], flat[2]], [flat[0], flat[2], flat[3]]]})

func _fan(m: int, c: Vector3, pts: Array, flat: Array, size: float) -> void:
	var tri := []
	var uv := []
	for i in pts.size() - 1:
		tri.append([_xf * c, _xf * (pts[i] as Vector3), _xf * (pts[i + 1] as Vector3)])
		uv.append([Vector2.ZERO, flat[i], flat[i + 1]])
	patches.append({"m": m, "size": Vector2(size, size), "tri": tri, "flat": uv})

# ---- the picture's pieces and the mesh ----

# Shelves, the tallest first; both cones of a wheel share one sheet of spokes.
func _pack() -> void:
	var order := range(patches.size())
	for q: Dictionary in patches:
		q["at"] = Rect2i(0, 0, maxi(2, ceili(q["size"].x * PPM)), maxi(2, ceili(q["size"].y * PPM)))
	order.sort_custom(func(a: int, b: int) -> bool:
		var ha: Vector2i = patches[a]["at"].size
		var hb: Vector2i = patches[b]["at"].size
		return ha.y > hb.y if ha.y != hb.y else ha.x > hb.x if ha.x != hb.x else a < b)
	var shelves := []  # [y, height, used width]
	var shared := {}
	var bottom := 0
	for i: int in order:
		var q: Dictionary = patches[i]
		var s: Vector2i = q["at"].size + Vector2i(2, 2)  # one pixel of the same paint all round
		if q["m"] in [SPOKES_REAR, SPOKES_FRONT]:
			if shared.has(q["m"]):
				q["at"] = shared[q["m"]]
				q["same"] = true
				continue
		var shelf := []
		for f: Array in shelves:
			if f[1] >= s.y and f[2] + s.x <= SIZE:
				shelf = f
				break
		if shelf.is_empty():
			shelf = [bottom, s.y, 0]
			shelves.append(shelf)
			bottom += s.y
		q["at"].position = Vector2i(shelf[2] + 1, shelf[0] + 1)
		shelf[2] += s.x
		shared[q["m"]] = q["at"]
	if bottom > SIZE:
		push_error("folding bike: the picture is too small (%d of %d rows)" % [bottom, SIZE])

# The whole bicycle, or one part of it: "front" = fork, mudguard, bar and lamp (what turns with the bar), "front_wheel" and
# "rear_wheel" (each turns on its axle, FRONT and REAR), "cranks" = cranks and chainring (they turn about BB),
# "pedal_right" and "pedal_left" (each on its axle at the end of its crank, pedal()), "body" = the rest.
func mesh(part := "") -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Dictionary in patches:
		if part != "" and part != String(q.get("part", "body")):
			continue
		var at := Rect2(q["at"])
		if q.has("tri"):
			for i in q["tri"].size():
				var t: Array = q["tri"][i]
				st.set_normal((t[2] - t[0]).cross(t[1] - t[0]).normalized())
				for k in 3:
					st.set_uv((at.position + ((q["flat"][i][k] as Vector2) * Vector2(1, -1) / q["size"] + Vector2(0.5, 0.5)) * at.size) / SIZE)
					st.add_vertex(t[k])
			continue
		var p: Array = q["p"]
		var n: Array = q["n"]
		var nj: int = p[0].size()
		for i in p.size() - 1:
			for j in nj - 1:
				_tri(st, q, at, [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1)])
				_tri(st, q, at, [Vector2i(i, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)])
	return st.commit()

func _tri(st: SurfaceTool, q: Dictionary, at: Rect2, c: Array) -> void:
	var p: Array = q["p"]
	var a: Vector3 = p[c[0].x][c[0].y]
	var face: Vector3 = (p[c[2].x][c[2].y] - a).cross(p[c[1].x][c[1].y] - a)
	if face.length() < 1e-9:
		return
	# The side the light sees must be the side the normals point to
	if face.dot(q["n"][c[0].x][c[0].y] + q["n"][c[1].x][c[1].y] + q["n"][c[2].x][c[2].y]) < 0.0:
		c = [c[0], c[2], c[1]]
	for v: Vector2i in c:
		st.set_normal(q["n"][v.x][v.y])
		st.set_uv((at.position + Vector2(q["len"][v.x] / maxf(1e-6, q["len"][-1]), float(v.y) / (p[0].size() - 1)) * at.size) / SIZE)
		st.add_vertex(p[v.x][v.y])

# Where a point of a grid patch is, u and v from 0 to 1: [position, normal].
static func point(q: Dictionary, u: float, v: float) -> Array:
	var lens: Array = q["len"]
	var s := clampf(u, 0.0, 1.0) * float(lens[-1])
	var i := 0
	while i < lens.size() - 2 and s > float(lens[i + 1]):
		i += 1
	var fi := clampf((s - lens[i]) / maxf(1e-6, lens[i + 1] - lens[i]), 0.0, 1.0)
	var nj: int = q["p"][0].size() - 1
	var y := clampf(v, 0.0, 1.0) * nj
	var j := mini(int(y), nj - 1)
	var fj := y - j
	var out := []
	for k: String in ["p", "n"]:
		var g: Array = q[k]
		out.append((g[i][j] as Vector3).lerp(g[i][j + 1], fj).lerp((g[i + 1][j] as Vector3).lerp(g[i + 1][j + 1], fj), fi))
	return out
