# The building kit of the "bench" screens (#686), made for the scrapyard's weighing spot (#685) and shared with the pawnshop:
# boxes, turned shapes and tubes on painted pictures, one lamp, the money. A set extends this and builds its place in build().
extends Node3D

const MONEY := "res://materials/scrapyard/"

var dir := ""  # folder of the set's own pictures

var _mats := {}
var _lamp: SpotLight3D
var _lamp_at: Vector3
var _lamp_aim: Vector3
var _rng := RandomNumberGenerator.new()

func hang_lamp(cfg: Dictionary) -> void:
	var l: Dictionary = cfg["lamp"]
	_lamp = SpotLight3D.new()
	_lamp.light_color = Palette.FLASHLIGHT
	_lamp.light_energy = float(l["energy"])
	_lamp.spot_range = float(l["range"])
	_lamp.spot_angle = float(l["angle"])
	_lamp.spot_attenuation = float(l["attenuation"])
	_lamp.spot_angle_attenuation = 0.5
	_lamp.light_specular = 0.0
	_lamp.shadow_enabled = true
	_lamp.shadow_bias = 0.01
	_lamp.shadow_blur = 0.3
	add_child(_lamp)
	_lamp_at = Vector3(l["pos"][0], l["pos"][1], l["pos"][2])
	_lamp_aim = Vector3(l["aim"][0], l["aim"][1], l["aim"][2])
	animate(0.0, cfg)

# The lamp hangs on its cable: the shadows are never quite still.
func animate(t: float, cfg: Dictionary) -> void:
	var l: Dictionary = cfg["lamp"]
	var swing := Vector3(sin(t * 0.8), 0.0, sin(t * 1.13 + 0.7) * 0.6) * float(l["swing"])
	_lamp.look_at_from_position(_lamp_at + swing, _lamp_aim + swing * 2.0, Vector3.FORWARD)
	_lamp.light_energy = float(l["energy"]) * (1.0 - float(l["flicker"]) * (0.5 + 0.5 * sin(t * 19.0) * sin(t * 6.7)))

# ---- building blocks ----

func _new_mat(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func mat(tex: String) -> StandardMaterial3D:
	if not _mats.has(tex):
		_mats[tex] = _new_mat(load(tex if tex.begins_with("res://") else dir + tex + ".png"))
	return _mats[tex]

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _done(st: SurfaceTool, tex: String, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat(tex)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	(parent if parent != null else self).add_child(mi)
	return mi

# Four corners as seen from outside: top left, top right, bottom right, bottom left.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, r := Rect2(0, 0, 1, 1)) -> void:
	st.set_normal((c - a).cross(b - a).normalized() if a.is_equal_approx(d) else (d - a).cross(b - a).normalized())
	var p := [a, b, c, d]
	var uv := [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uv[i])
		st.add_vertex(p[i])

# A box from a metal's picture: every face takes its own random piece of it, `ts` = metres the picture covers.
func _bx(st: SurfaceTool, xf: Transform3D, s: Vector3, ts := 0.12) -> void:
	var h := s * 0.5
	for f: Array in [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT],
			[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.RIGHT, Vector3.BACK, Vector3.DOWN]]:
		var u: Vector3 = f[0] * h
		var v: Vector3 = f[1] * h
		var n: Vector3 = f[2] * h
		var size := Vector2(minf(1.0, u.length() * 2.0 / ts), minf(1.0, v.length() * 2.0 / ts))
		_quad(st, xf * (n - u + v), xf * (n + u + v), xf * (n + u - v), xf * (n - u - v), _bit(size))

func _bit(size: Vector2) -> Rect2:
	return Rect2(Vector2(_rng.randf() * (1.0 - size.x), _rng.randf() * (1.0 - size.y)), size)

# A cylinder or cone standing on its transform's origin; `whole` wraps the whole picture round it once.
func _cy(st: SurfaceTool, xf: Transform3D, r0: float, r1: float, h: float, n: int, whole := false, top := true) -> void:
	var size := Vector2.ONE if whole else Vector2(1.0, minf(1.0, h / 0.12))
	var r := _bit(size)
	for i in n:
		var a := Vector3(cos(i * TAU / n), 0, -sin(i * TAU / n))
		var b := Vector3(cos((i + 1) * TAU / n), 0, -sin((i + 1) * TAU / n))
		_quad(st, xf * (a * r1 + Vector3.UP * h), xf * (b * r1 + Vector3.UP * h), xf * (b * r0), xf * (a * r0), Rect2(r.position + Vector2(r.size.x * i / n, 0), Vector2(r.size.x / n, r.size.y)))
		if top:
			var c := Vector2(0.5, 0.5)
			st.set_normal((xf.basis * Vector3.UP).normalized())
			for q: Array in [[Vector3.ZERO, 0.0], [b, r1], [a, r1]]:
				st.set_uv(c + Vector2(q[0].x, q[0].z) * minf(0.48, r1 / 0.12))
				st.add_vertex(xf * (q[0] * float(q[1]) + Vector3.UP * h))

# A tube along points: wires, pipes, the rim of the bed. The picture runs along it, so painted strands follow the bend.
func _tube(st: SurfaceTool, pts: Array, r: float, n: int, closed := false, ts := 0.12) -> void:
	var rings := []
	var m := pts.size()
	for i in m:
		var d: Vector3 = (pts[(i + 1) % m] - pts[posmod(i - 1, m)]) if closed else (pts[mini(i + 1, m - 1)] - pts[maxi(i - 1, 0)])
		d = d.normalized()
		var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(d)
		var ring := []
		for k in n:
			ring.append(pts[i] + (side * cos(k * TAU / n) + up * sin(k * TAU / n)) * r)
		rings.append(ring)
	var u := 0.0
	for i in (m if closed else m - 1):
		var a: Array = rings[i]
		var b: Array = rings[(i + 1) % m]
		var l: float = pts[i].distance_to(pts[(i + 1) % m]) / ts
		for k in n:
			_quad(st, a[k], b[k], b[(k + 1) % n], a[(k + 1) % n], Rect2(u, k / float(n), l, 1.0 / n))
		u += l

func _loop(o: Vector3, r: float, seg: int, wob: float, tilt := Vector3.ZERO, squash := 1.0) -> Array:
	var b := Basis.from_euler(tilt)
	var pts := []
	for i in seg:
		var a := i * TAU / seg
		var q := r * (1.0 + _rng.randf_range(-wob, wob))
		pts.append(o + b * Vector3(cos(a) * q, _rng.randf_range(-wob, wob) * r * 0.5, sin(a) * q * squash))
	return pts

static func _at(p: Vector3, euler_deg := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(euler_deg * PI / 180.0), p)

# ---- the money ----

func banknote() -> Node3D:
	var st := _st()
	for i in 2:  # it was folded once and will not lie flat
		var x := -0.047 + i * 0.047
		_quad(st, Vector3(x, 0.006 * (1 - i), -0.022), Vector3(x + 0.047, 0.006 * i, -0.022), Vector3(x + 0.047, 0.006 * i, 0.022), Vector3(x, 0.006 * (1 - i), 0.022), Rect2(i * 0.5, 0, 0.5, 1))
	return _done(st, MONEY + "banknote.png")

func coin() -> Node3D:
	var st := _st()
	_cy(st, Transform3D.IDENTITY, 0.0105, 0.0105, 0.003, 9, true)
	return _done(st, MONEY + "coin.png")
