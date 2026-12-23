# The new hand torch (#837, look sample): a 1980s Soviet two-cell torch of pressed tin. Green enamel worn to the metal where the hand and the
# pocket rub it, a rolled bead at each end of the barrel, a black-taped crack, a riveted switch plate with a slide button, a screwed-on
# funnel head with a chipped rim, a glass you can look into (reflector cone, bulb), a screw cap with a wire ring and a grubby cord loop.
# One mesh, one sheet (materials/hands/torch_new.png, painted by tools/bake_fp_hands.gd). A child of scenes/torch.tscn in its metres:
# the axis is z, the lens looks along -z and stays exactly where the old lens is, so the player's light does not move.
extends Node3D

const SHEET := "res://materials/hands/torch_new.png"
const SIZE := Vector2(256, 512)
const R := 0.0162                         # the barrel, where the fist closes
const GRIP_Z := 0.0299                    # the middle of the fist: the Grip marker of scripts/torch.gd (GRIP_UNIT * LENGTH)
const LENS_Z := -0.15015                  # the glass: the marker of scripts/torch.gd (LENS_Z * LENGTH)
const SIDES := 10
# From the cap to the rim: [z, radius]; on the sheet from row 0 to BODY_PX.
const PROFILE := [[0.0990, 0.0130], [0.0945, 0.0174], [0.0790, 0.0174], [0.0770, 0.0162], [-0.0560, 0.0162],
	[-0.0590, 0.0182], [-0.0720, 0.0182], [-0.0750, 0.0166], [-0.1190, 0.0264], [-0.1215, 0.0286], [-0.1500, 0.0286], [-0.1512, 0.0258]]
const BODY_PX := 396.0
# [z, turn in degrees, reach, depth] in metres: a flat on the cap, a long dent by the switch, the rim knocked in where it was dropped.
const DENTS := [[0.088, 200.0, 0.014, 0.0022], [-0.036, 20.0, 0.018, 0.0016], [-0.140, 118.0, 0.026, 0.0050], [-0.104, 300.0, 0.020, 0.0030]]
const FACE_AT := Vector2(64, 454)         # the reflector on the sheet: middle, radius
const FACE_R := 54.0
const PLATE_AT := Rect2(136, 402, 40, 100)
const CORD_AT := Rect2(184, 402, 16, 104)
const SWITCH := [-0.050, -0.018, 118.0]   # from, to, turned to this side (degrees; 90 = up)

var _glow: StandardMaterial3D

func _ready() -> void:
	name = "TorchNew"
	var tin := StandardMaterial3D.new()
	tin.albedo_texture = load(SHEET) as Texture2D
	tin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	tin.roughness = 0.85
	tin.metallic_specular = 0.2
	_glow = tin.duplicate() as StandardMaterial3D
	_glow.emission_enabled = true
	_glow.emission_texture = tin.albedo_texture
	_glow.emission = Palette.TORCH_BULB
	_glow.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	for part: Array in [["Tin", body(), tin], ["Lens", lens(), _glow]]:
		var m := MeshInstance3D.new()
		m.name = part[0]
		m.mesh = part[1]
		m.material_override = part[2]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	light(true)

## The reflector and the bulb behind the glass.
func light(on: bool) -> void:
	_glow.emission_energy_multiplier = 1.6 if on else 0.0

static func _dented(p: Vector3) -> Vector3:
	var r := Vector2(p.x, p.y)
	for d: Array in DENTS:
		var a := deg_to_rad(float(d[1]))
		var at := Vector3(cos(a) * r.length(), sin(a) * r.length(), d[0])
		var k := maxf(0.0, 1.0 - p.distance_to(at) / float(d[2]))
		r -= r.normalized() * float(d[3]) * k
	return Vector3(r.x, r.y, p.z)

static func _at(i: int, j: int) -> Vector3:
	var a := TAU * (j % SIDES) / SIDES
	var r: float = PROFILE[i][1]
	return _dented(Vector3(cos(a) * r, sin(a) * r, PROFILE[i][0]))

static func _tri(st: SurfaceTool, p: Array, uv: Array, group: int) -> void:
	for k in 3:
		st.set_smooth_group(group)
		st.set_uv((uv[k] as Vector2) / SIZE)
		st.add_vertex(p[k])

static func body() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first: float = PROFILE[0][0]
	var last: float = PROFILE[-1][0]
	for i in PROFILE.size() - 1:
		var v0 := (first - float(PROFILE[i][0])) / (first - last) * (BODY_PX - 12.0) + 10.0
		var v1 := (first - float(PROFILE[i + 1][0])) / (first - last) * (BODY_PX - 12.0) + 10.0
		for j in SIDES:
			var u0 := 256.0 * j / SIDES
			var u1 := 256.0 * (j + 1) / SIDES
			_tri(st, [_at(i, j), _at(i, j + 1), _at(i + 1, j + 1)], [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1)], 10 + i)
			_tri(st, [_at(i, j), _at(i + 1, j + 1), _at(i + 1, j)], [Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1)], 10 + i)
	for j in range(1, SIDES - 1):   # the flat of the cap
		_tri(st, [_at(0, 0), _at(0, j + 1), _at(0, j)], [Vector2(128, 2), Vector2(24 * j + 28, 9), Vector2(24 * j, 9)], 2)
	_switch(st)
	_cord(st)
	st.generate_normals()
	return st.commit()

# The riveted plate and the button on it, pushed forward: on.
static func _switch(st: SurfaceTool) -> void:
	var turn := Basis(Vector3.BACK, deg_to_rad(float(SWITCH[2]) - 90.0))
	var plate := [Vector3(-0.0065, 0.0135, 0), Vector3(-0.0048, 0.0186, 0), Vector3(0.0048, 0.0186, 0), Vector3(0.0065, 0.0135, 0)]
	var z0: float = SWITCH[1]
	var z1: float = SWITCH[0]
	for k in 3:
		var a: Vector3 = turn * (plate[k + 1] + Vector3(0, 0, z0))
		var b: Vector3 = turn * (plate[k] + Vector3(0, 0, z0))
		var c: Vector3 = turn * (plate[k] + Vector3(0, 0, z1))
		var d: Vector3 = turn * (plate[k + 1] + Vector3(0, 0, z1))
		var u0: float = PLATE_AT.position.x + [6.0, 0.0, 40.0][k]
		var u1: float = PLATE_AT.position.x + [0.0, 40.0, 34.0][k]
		var top := PLATE_AT.position.y
		_tri(st, [a, b, c], [Vector2(u1, top), Vector2(u0, top), Vector2(u0, top + 76)], 1 << 6 | k)
		_tri(st, [a, c, d], [Vector2(u1, top), Vector2(u0, top + 76), Vector2(u1, top + 76)], 1 << 6 | k)
	var lo := Vector3(-0.0034, 0.0184, z1 + 0.007)
	var hi := Vector3(0.0034, 0.0222, z1 + 0.017)
	var box := AABB(lo, hi - lo)
	var u := PLATE_AT.position + Vector2(2, 80)
	for side: Array in [[2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3], [0, 1, 3, 2], [4, 6, 7, 5]]:   # endpoints: x is bit 2, y bit 1, z bit 0
		var q := side.map(func(e: int) -> Vector3: return Vector3(lo.x if e & 4 == 0 else hi.x, lo.y if e & 2 == 0 else hi.y, lo.z if e & 1 == 0 else hi.z))
		var out: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25 - box.get_center()
		if ((q[1] - q[0]) as Vector3).cross(q[2] - q[0]).dot(out) > 0.0:
			q.reverse()
		q = q.map(func(p: Vector3) -> Vector3: return turn * p)
		_tri(st, [q[0], q[1], q[2]], [u, u + Vector2(18, 0), u + Vector2(18, 18)], 1 << 7 | side[0] * 8 + side[1])
		_tri(st, [q[0], q[2], q[3]], [u, u + Vector2(18, 18), u + Vector2(0, 18)], 1 << 7 | side[0] * 8 + side[1])

# A knotted cord through the cap's wire ring; it hangs straight down off the end. Two crossed strips would read as paper: a three-sided tube.
const CORD := [Vector3(0.000, -0.013, 0.0975), Vector3(0.004, -0.022, 0.104), Vector3(0.011, -0.050, 0.107), Vector3(0.001, -0.074, 0.105), Vector3(-0.008, -0.048, 0.105)]
static func _cord(st: SurfaceTool) -> void:
	for i in CORD.size():
		var a: Vector3 = CORD[i]
		var b: Vector3 = CORD[(i + 1) % CORD.size()] if i < CORD.size() - 1 else CORD[1]
		var d := (b - a).normalized()
		var e1 := d.cross(Vector3.BACK).normalized() * 0.0014
		var e2 := d.cross(e1)
		for k in 3:
			var off0 := e1 * cos(TAU * k / 3.0) + e2 * sin(TAU * k / 3.0)
			var off1 := e1 * cos(TAU * (k + 1) / 3.0) + e2 * sin(TAU * (k + 1) / 3.0)
			var x := CORD_AT.position.x + k * 5.0
			var y := CORD_AT.position.y + i * 14.0
			_tri(st, [a + off0, a + off1, b + off1], [Vector2(x, y), Vector2(x + 5, y), Vector2(x + 5, y + 14)], 1 << 10)
			_tri(st, [a + off0, b + off1, b + off0], [Vector2(x, y), Vector2(x + 5, y + 14), Vector2(x, y + 14)], 1 << 10)

# Behind the glass: the cone goes in towards the bulb, which stands out of its middle.
static func lens() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: Array in [[LENS_Z - 0.0008, 0.0258, 1.0, LENS_Z + 0.018, 0.0052, 0.22], [LENS_Z + 0.018, 0.0052, 0.22, LENS_Z + 0.004, 0.0, 0.0]]:
		for j in SIDES:
			var p := []
			var uv := []
			for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var a := Vector2.from_angle(TAU * ((j + k.x) % SIDES) / SIDES)
				var r: float = ring[1 + 3 * k.y]
				p.append(Vector3(a.x * r, a.y * r, ring[3 * k.y]))
				uv.append(FACE_AT + a * FACE_R * float(ring[2 + 3 * k.y]))
			_tri(st, [p[0], p[1], p[2]], [uv[0], uv[1], uv[2]], 1)
			if float(ring[4]) > 0.0:
				_tri(st, [p[3], p[4], p[5]], [uv[3], uv[4], uv[5]], 1)
	st.generate_normals()
	return st.commit()

## How far a point of the torch's own space is from its tin (metres, negative inside), without dents: never less room than there is.
static func off(p: Vector3) -> float:
	var q := Vector2(Vector2(p.x, p.y).length(), p.z)
	var best := 9.0
	var line := [Vector2(0, PROFILE[0][0])] + PROFILE.map(func(e: Array) -> Vector2: return Vector2(e[1], e[0])) + [Vector2(0, PROFILE[-1][0])]
	var inside := false
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		best = minf(best, Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q))
		if (a.y > q.y) != (b.y > q.y) and q.x < a.x + (q.y - a.y) / (b.y - a.y) * (b.x - a.x):
			inside = true
	return -best if inside else best
