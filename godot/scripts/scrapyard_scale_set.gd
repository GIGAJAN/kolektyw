# The weighing spot of the scrapyard (#685): board wall, tin counter, dial scale, the player's cart with the metals on it, the
# buyer's notebook, one lamp. Only looked at from one camera (nobody walks here): no collisions. The counter top is y 0,
# x is right, the wall is at z -0.76. Pictures: scrapyard_scale_art.gd (baked to materials/scrapyard/).
extends Node3D

const Art := preload("res://scripts/scrapyard_scale_art.gd")

const PLATFORM := Vector3(0.14, 0.098, -0.33)      # the scale; middle of the plate the metal lies on
const DIAL := Vector3(0.14, 0.262, -0.515)
const DIAL_R := 0.13
const SMALL := Vector3(0.0, -0.043, 0.0)           # the small dial, from the middle of the big one
const PAGE := Vector2(0.3, 0.4)
const PAGE_AT := Vector3(-0.282, 0.2, -0.045)
const PAGE_SLANT := 46.0
const MONEY_AT := Vector3(0.45, 0.004, -0.33)
const CART_AT := Vector3(-0.03, 0.0, -0.17)        # the edge the cart tips over: its back left corner

var page_node: Node3D
var cart: Node3D
var needle: Node3D
var small_needle: Node3D

var _mats := {}
var _page_mat: StandardMaterial3D
var _slip_mat: StandardMaterial3D
var _lamp: SpotLight3D
var _lamp_at: Vector3
var _lamp_aim: Vector3
var _rng := RandomNumberGenerator.new()

func build(cfg: Dictionary) -> void:
	_rng.seed = 685
	_room()
	_scale()
	_notebook()
	_cart()
	_small_things()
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
		_mats[tex] = _new_mat(load(Art.DIR + tex + ".png"))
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

# ---- the room ----

func _room() -> void:
	var st := _st()
	_quad(st, Vector3(-1.0, 1.0, -0.76), Vector3(1.0, 1.0, -0.76), Vector3(1.0, -0.1, -0.76), Vector3(-1.0, -0.1, -0.76))
	_done(st, "wall")
	# The counter is an L: along the wall, and down the left side to the buyer's desk; the cart stands in its corner
	st = _st()
	_quad(st, Vector3(-0.9, 0, -0.76), Vector3(0.9, 0, -0.76), Vector3(0.9, 0, -0.18), Vector3(-0.9, 0, -0.18), Rect2(0, 0, 1, 0.58 / 1.2))
	_quad(st, Vector3(-0.9, 0, -0.18), Vector3(-0.08, 0, -0.18), Vector3(-0.08, 0, 0.44), Vector3(-0.9, 0, 0.44), Rect2(0, 0.58 / 1.2, 0.82 / 1.8, 0.62 / 1.2))
	_done(st, "counter")
	st = _st()
	_quad(st, Vector3(-0.08, 0.002, -0.178), Vector3(0.9, 0.002, -0.178), Vector3(0.9, -0.07, -0.174), Vector3(-0.08, -0.07, -0.174), Rect2(0.45, 0, 0.55, 1))
	_quad(st, Vector3(-0.078, 0.002, 0.44), Vector3(-0.078, 0.002, -0.18), Vector3(-0.074, -0.07, -0.18), Vector3(-0.074, -0.07, 0.44), Rect2(0, 0, 0.35, 1))
	_done(st, "counter_edge")

func _scale() -> void:
	var g := Node3D.new()
	g.name = "Scale"
	g.position = Vector3(PLATFORM.x, 0.0, PLATFORM.z)
	g.rotation_degrees.y = -2.0
	add_child(g)
	var w := 0.19
	var d := 0.15
	var st := _st()
	_quad(st, Vector3(-w, 0.082, d), Vector3(w, 0.082, d), Vector3(w + 0.006, 0.0, d + 0.006), Vector3(-w - 0.006, 0.0, d + 0.006))
	_done(st, "scale_base", g)
	st = _st()
	_quad(st, Vector3(w, 0.082, d), Vector3(w, 0.082, -d), Vector3(w + 0.006, 0.0, -d), Vector3(w + 0.006, 0.0, d + 0.006))
	_quad(st, Vector3(-w, 0.082, -d), Vector3(-w, 0.082, d), Vector3(-w - 0.006, 0.0, d + 0.006), Vector3(-w - 0.006, 0.0, -d))
	_quad(st, Vector3(-w, 0.082, -d), Vector3(w, 0.082, -d), Vector3(w, 0.082, d), Vector3(-w, 0.082, d))
	_done(st, "scale_side", g)
	# The plate: a shallow tray with a turned-down lip, standing a finger above the casing
	st = _st()
	var p := Vector3(0.17, 0.098, 0.14)
	_quad(st, Vector3(-p.x, p.y, -p.z), Vector3(p.x, p.y, -p.z), Vector3(p.x, p.y, p.z), Vector3(-p.x, p.y, p.z))
	_quad(st, Vector3(-p.x, p.y, p.z), Vector3(p.x, p.y, p.z), Vector3(p.x + 0.004, p.y - 0.013, p.z + 0.004), Vector3(-p.x - 0.004, p.y - 0.013, p.z + 0.004), Rect2(0, 0.95, 1, 0.05))
	_quad(st, Vector3(p.x, p.y, p.z), Vector3(p.x, p.y, -p.z), Vector3(p.x + 0.004, p.y - 0.013, -p.z), Vector3(p.x + 0.004, p.y - 0.013, p.z + 0.004), Rect2(0, 0.95, 1, 0.05))
	_quad(st, Vector3(-p.x, p.y, -p.z), Vector3(-p.x, p.y, p.z), Vector3(-p.x - 0.004, p.y - 0.013, p.z + 0.004), Vector3(-p.x - 0.004, p.y - 0.013, -p.z), Rect2(0, 0.95, 1, 0.05))
	_done(st, "platform", g)
	# The neck, a little narrower at the top
	st = _st()
	var z := DIAL.z - PLATFORM.z
	for f: Array in [[Vector3(-0.045, 0.135, z + 0.03), Vector3(0.045, 0.135, z + 0.03), Vector3(0.062, 0.0, z + 0.045), Vector3(-0.062, 0.0, z + 0.045)],
			[Vector3(0.045, 0.135, z + 0.03), Vector3(0.045, 0.135, z - 0.04), Vector3(0.062, 0.0, z - 0.05), Vector3(0.062, 0.0, z + 0.045)],
			[Vector3(-0.045, 0.135, z - 0.04), Vector3(-0.045, 0.135, z + 0.03), Vector3(-0.062, 0.0, z + 0.045), Vector3(-0.062, 0.0, z - 0.05)]]:
		_quad(st, f[0], f[1], f[2], f[3])
	_done(st, "scale_column", g)
	# The head: a drum with a rolled rim; the face sits a little inside it. Leaned back, and not quite level any more.
	var head := Node3D.new()
	head.position = DIAL
	head.rotation_degrees = Vector3(-14.0, -2.0, 1.6)
	add_child(head)
	st = _st()
	var n := 24
	for ring: Array in [[DIAL_R + 0.012, -0.075, DIAL_R + 0.012, 0.0, 0.3, 0.7], [DIAL_R + 0.012, 0.0, DIAL_R + 0.004, 0.012, 0.1, 0.2], [DIAL_R + 0.004, 0.012, DIAL_R - 0.006, 0.0, 0.0, 0.1]]:
		for i in n:
			var a := Vector3(sin(i * TAU / n), cos(i * TAU / n), 0)
			var b := Vector3(sin((i + 1) * TAU / n), cos((i + 1) * TAU / n), 0)
			_quad(st, a * ring[0] + Vector3(0, 0, ring[1]), b * ring[0] + Vector3(0, 0, ring[1]), b * ring[2] + Vector3(0, 0, ring[3]), a * ring[2] + Vector3(0, 0, ring[3]), Rect2(i / float(n), ring[4], 1.0 / n, ring[5]))
	_done(st, "bezel", head)
	st = _st()
	for i in n:
		var a := Vector2(sin(i * TAU / n), -cos(i * TAU / n))
		var b := Vector2(sin((i + 1) * TAU / n), -cos((i + 1) * TAU / n))
		st.set_normal(Vector3.BACK)
		for q: Vector2 in [Vector2.ZERO, a, b]:
			st.set_uv(Vector2(0.5, 0.5) + q * 0.5)
			st.add_vertex(Vector3(q.x, -q.y, 0) * DIAL_R)
	_done(st, "dial", head)
	needle = _hand(head, Vector3(0, 0, 0.009), 0.1, 0.0052, 0.026)
	small_needle = _hand(head, SMALL + Vector3(0, 0, 0.005), 0.021, 0.0024, 0.006)

# A clock hand: a long pointed blade with a short tail.
func _hand(parent: Node3D, o: Vector3, l: float, w: float, tail: float) -> Node3D:
	var g := Node3D.new()
	g.position = o
	parent.add_child(g)
	var st := _st()
	_quad(st, Vector3(-w * 0.25, l, 0), Vector3(w * 0.25, l, 0), Vector3(w, 0, 0), Vector3(-w, 0, 0), Rect2(0, 0, 1, 0.8))
	_quad(st, Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(w * 1.5, -tail, 0), Vector3(-w * 1.5, -tail, 0), Rect2(0, 0.8, 1, 0.2))
	_done(st, "needle", g)
	return g

# ---- the notebook ----

func _notebook() -> void:
	page_node = Node3D.new()
	page_node.name = "Notebook"
	page_node.position = PAGE_AT
	# Page space: x right, y up the page, z out of the paper
	page_node.basis = Basis.from_euler(Vector3(deg_to_rad(-90.0 + PAGE_SLANT), 0, 0)) * Basis(Vector3.BACK, deg_to_rad(1.6))
	add_child(page_node)
	var w := PAGE.x * 0.5
	var h := PAGE.y * 0.5
	var st := _st()
	_quad(st, Vector3(-w, h, 0), Vector3(w, h, 0), Vector3(w, -h, 0), Vector3(-w, -h, 0))
	_page_mat = _new_mat(load(Art.DIR + "paper.png"))
	_done(st, "paper", page_node).material_override = _page_mat
	# The left page rises from the spine and curls; under both, a few more leaves, not quite in line
	st = _st()
	for i in 3:
		var x0 := -w - PAGE.x * i / 3.0
		var x1 := -w - PAGE.x * (i + 1) / 3.0
		var z0: float = [0.0, 0.012, 0.014][i]
		var z1: float = [0.012, 0.014, 0.004][i]
		_quad(st, Vector3(x1, h, z1), Vector3(x0, h, z0), Vector3(x0, -h, z0), Vector3(x1, -h, z1), Rect2(1.0 - (i + 1) / 3.0, 0, 1.0 / 3.0, 1))
	for k in 3:
		var e := 0.003 + k * 0.003
		_quad(st, Vector3(-w, h - e, -e), Vector3(w + e * 0.8, h - e * 0.5, -e), Vector3(w + e, -h - e, -e), Vector3(-w, -h - e * 0.6, -e), Rect2(0.0, 0.3, 0.9, 0.7))
	_done(st, "paper_left", page_node)
	# The sloping desk it lies on
	st = _st()
	_bx(st, _at(Vector3(-0.13, -0.012, -0.024)), Vector3(0.62, 0.45, 0.026), 0.7)
	_bx(st, _at(Vector3(-0.13, -0.232, -0.004)), Vector3(0.62, 0.018, 0.04), 0.7)
	_done(st, "slant", page_node)
	st = _st()
	for x: float in [-0.4, -0.12]:
		_quad(st, Vector3(x, 0.29, -0.17), Vector3(x, 0.0, -0.17), Vector3(x, 0.0, 0.1), Vector3(x, 0.03, 0.1), Rect2(0, 0, 0.8, 0.8))
	_done(st, "slant")

func set_page(img: Image) -> void:
	_page_mat.albedo_texture = ImageTexture.create_from_image(img)

func set_slip(img: Image) -> void:
	_slip_mat.albedo_texture = ImageTexture.create_from_image(img)

# Middle of a written line, and the line under a point of the page (-1 = none).
func row_centre(line: int) -> Vector3:
	return page_node.transform * Vector3(-0.005, PAGE.y * 0.5 - (Art.line_y(line) + 6.0) / 800.0, 0.0)

func row_under(from: Vector3, dir: Vector3) -> int:
	var inv := page_node.transform.affine_inverse()
	var o := inv * from
	var d := inv.basis * dir
	if absf(d.z) < 1e-5:
		return -1
	var p := o - d * (o.z / d.z)
	if absf(p.x) > PAGE.x * 0.5 or absf(p.y) > PAGE.y * 0.5:
		return -1
	var y := (PAGE.y * 0.5 - p.y) * 800.0 - Art.TOP * Art.SQ
	return int(floorf(y / (2.0 * Art.SQ)))

# ---- the cart and the rest ----

func _cart() -> void:
	cart = Node3D.new()
	cart.name = "Cart"
	cart.position = CART_AT
	add_child(cart)
	var w := 0.66
	var d := 0.3
	var y := -0.004
	var st := _st()
	_quad(st, Vector3(0, y, 0), Vector3(w, y, 0), Vector3(w, y, d), Vector3(0, y, d))
	_done(st, "cart", cart)
	st = _st()
	for r: Array in [[Vector3(w * 0.5, y + 0.012, 0.0), Vector3(w, 0.034, 0.006), 0.0], [Vector3(w * 0.5, y + 0.01, d), Vector3(w + 0.02, 0.036, 0.008), 0.6], [Vector3(0.0, y + 0.01, d * 0.5), Vector3(0.007, 0.034, d), 0.0], [Vector3(w, y + 0.014, d * 0.5), Vector3(0.008, 0.044, d), -1.2]]:
		_bx(st, _at(r[0], Vector3(0, 0, r[2])), r[1], 0.74)
	_done(st, "cart_rail", cart)
	# The pull bar, stood up against the end of the bed and bent by some kerb
	st = _st()
	var a := Vector3(w - 0.15, 0.0, 0.03)
	var b := Vector3(w - 0.085, 0.0, 0.15)
	_tube(st, [a, a + Vector3(-0.004, 0.07, 0.0), a + Vector3(0.004, 0.135, 0.004), a + Vector3(0.014, 0.152, 0.02), b + Vector3(0.006, 0.156, -0.02), b + Vector3(0.0, 0.138, 0.0), b + Vector3(0.006, 0.07, 0.0), b], 0.0085, 6, false, 0.6)
	_done(st, "handle", cart)

func _small_things() -> void:
	# Cast-iron weights nobody has checked for years
	var st := _st()
	for q: Array in [[Vector3(0.43, 0, -0.58), 0.036, 0.07], [Vector3(0.52, 0, -0.56), 0.028, 0.055], [Vector3(0.375, 0, -0.52), 0.02, 0.036]]:
		var xf := _at(q[0], Vector3(0, _rng.randf_range(-40, 40), 0))
		_cy(st, xf, q[1], q[1] * 0.93, q[2], 10, true)
		_cy(st, xf * _at(Vector3(0, q[2], 0)), q[1] * 0.35, q[1] * 0.3, q[2] * 0.16, 6)
		_cy(st, xf * _at(Vector3(0, q[2] * 1.16, 0)), q[1] * 0.55, q[1] * 0.5, q[2] * 0.2, 8)
	_done(st, "weight")
	st = _st()
	var m := _at(Vector3(-0.075, 0, -0.52), Vector3(0, 205, 0))
	_cy(st, m, 0.034, 0.036, 0.075, 12, true, false)
	_tube(st, [m * Vector3(0.034, 0.062, 0), m * Vector3(0.056, 0.058, 0), m * Vector3(0.056, 0.024, 0), m * Vector3(0.034, 0.018, 0)], 0.0045, 4, false, 0.4)
	_done(st, "mug")
	st = _st()
	_cy(st, m * _at(Vector3(0, 0.0, 0)), 0.03, 0.033, 0.058, 12)
	_done(st, "copper_burnt")  # what is left of the tea
	# The slip about the elevator, on one nail
	st = _st()
	_quad(st, Vector3(-0.114, 0.006, 0.0), Vector3(0.114, -0.006, 0.0), Vector3(0.107, -0.245, 0.02), Vector3(-0.12, -0.236, 0.012))
	_slip_mat = _new_mat(load(Art.DIR + "slip.png"))
	var s := _done(st, "slip")
	s.position = Vector3(-0.108, 0.375, -0.75)
	s.material_override = _slip_mat

# ---- the metals ----

# Where a heap lies on the cart: two rows when there are many, always the same place for the same set of metals.
static func slot(i: int, n: int) -> Vector3:
	var back := n if n <= 4 else ceili(n / 2.0)
	var row := 0 if i < back else 1
	var many := back if row == 0 else n - back
	var k := i if row == 0 else i - back
	var step := 0.49 / maxf(many, 1.0)
	var z := 0.12 if n <= 4 else (0.062 if row == 0 else 0.172)
	return Vector3(0.04 + step * (k + 0.5), 0.0, z + (0.012 if k % 2 else -0.012))

# One heap, about 0.12 across and standing on its origin; each metal is a thing you know it by.
func heap(id: String) -> Node3D:
	_rng.seed = 7000 + Art.METALS.find(id)
	var g := Node3D.new()
	var st := _st()
	match id:
		"steel":  # angle iron, pipe ends, a plate, a cog
			for i in 5:
				var xf := _at(Vector3(_rng.randf_range(-0.015, 0.015), 0.008 + i * 0.009, _rng.randf_range(-0.02, 0.02)), Vector3(_rng.randf_range(-7, 7), i * 67.0 + _rng.randf_range(-15, 15), _rng.randf_range(-10, 10)))
				_bx(st, xf, Vector3(0.115, 0.003, 0.018))
				_bx(st, xf * _at(Vector3(0, 0.008, 0.008)), Vector3(0.115, 0.016, 0.003))
			for i in 3:
				_cy(st, _at(Vector3(-0.045 + i * 0.03, 0.03 + i * 0.012, 0.03 - i * 0.03), Vector3(82, i * 55.0 - 40.0, 0)), 0.011, 0.011, 0.07, 7)
			_bx(st, _at(Vector3(0.02, 0.05, -0.015), Vector3(18, 30, -14)), Vector3(0.065, 0.003, 0.05))
			for i in 8:
				var xf := _at(Vector3(-0.022, 0.066, 0.006), Vector3(24, 0, 12)) * _at(Vector3.ZERO, Vector3(0, i * 45.0, 0))
				_bx(st, xf * _at(Vector3(0.026, 0.0055, 0)), Vector3(0.008, 0.01, 0.009))
			_cy(st, _at(Vector3(-0.022, 0.06, 0.006), Vector3(24, 0, 12)) * _at(Vector3(0, 0.0055, 0)), 0.024, 0.024, 0.011, 12)
		"aluminium":  # a dented pot, a lid, bent sheet and a profile
			_cy(st, _at(Vector3(-0.02, 0.0, -0.012), Vector3(4, 0, -7)), 0.034, 0.038, 0.052, 10, false, false)
			_cy(st, _at(Vector3(-0.02, 0.0, -0.012), Vector3(4, 0, -7)), 0.032, 0.033, 0.012, 10)
			_cy(st, _at(Vector3(0.035, 0.022, 0.026), Vector3(52, 0, -20)), 0.036, 0.03, 0.006, 10)
			for i in 4:
				var o := Vector3(_rng.randf_range(-0.04, 0.05), 0.006 + i * 0.008, _rng.randf_range(-0.03, 0.04))
				var xf := _at(o, Vector3(_rng.randf_range(-20, 20), _rng.randf_range(0, 180), _rng.randf_range(-15, 15)))
				_bx(st, xf, Vector3(0.06, 0.002, 0.035))
				_bx(st, xf * _at(Vector3(0.036, 0.012, 0), Vector3(0, 0, 58)), Vector3(0.03, 0.002, 0.034))
			_bx(st, _at(Vector3(0.01, 0.05, 0.0), Vector3(0, 28, 24)), Vector3(0.13, 0.009, 0.009))
		"lead":  # cast slabs and a length of soft pipe flopped over them
			for q: Array in [[-0.024, 0.0, 0.0, 6.0], [0.03, 0.0, 0.01, -9.0], [0.002, 0.021, -0.004, 82.0], [0.006, 0.042, 0.006, 12.0]]:
				_bar(st, _at(Vector3(q[0], q[1], q[2]), Vector3(0, 90.0 + q[3], 0)), 0.088, 0.044, 0.02)
			_tube(st, [Vector3(-0.062, 0.01, 0.05), Vector3(-0.04, 0.05, 0.035), Vector3(-0.01, 0.073, 0.012), Vector3(0.03, 0.072, -0.01), Vector3(0.06, 0.04, -0.02), Vector3(0.068, 0.008, -0.022)], 0.0095, 6)
		"brass":  # a tap, elbows, nuts and rings
			_cy(st, _at(Vector3(-0.012, 0.03, 0.012), Vector3(86, 35, 0)), 0.012, 0.015, 0.062, 8)
			_cy(st, _at(Vector3(0.002, 0.03, 0.03)), 0.01, 0.008, 0.034, 8)
			_bx(st, _at(Vector3(0.002, 0.067, 0.03), Vector3(0, 40, 6)), Vector3(0.046, 0.006, 0.01))
			for i in 9:
				var a := i * 2.4
				_cy(st, _at(Vector3(cos(a), 0, sin(a)) * (0.016 + i * 0.0042) + Vector3(0, 0.002 + maxf(0.0, 0.028 - i * 0.004), 0), Vector3(_rng.randf_range(-35, 35), i * 50.0, _rng.randf_range(-35, 35))), 0.0145, 0.0145, 0.014, 6)
			_tube(st, [Vector3(0.02, 0.012, -0.03), Vector3(0.04, 0.018, -0.026), Vector3(0.05, 0.03, -0.01), Vector3(0.05, 0.036, 0.012)], 0.011, 7)
		"copper_burnt":  # a scorched tangle out of the stove
			for i in 5:
				_tube(st, _loop(Vector3(_rng.randf_range(-0.014, 0.014), 0.014 + i * 0.011, _rng.randf_range(-0.012, 0.012)), _rng.randf_range(0.028, 0.046), 9, 0.2, Vector3(_rng.randf_range(-0.45, 0.45), 0, _rng.randf_range(-0.45, 0.45)), 0.8), 0.0085, 5, true, 0.1)
			for i in 6:
				var a := i * 1.1
				var o := Vector3(cos(a), 0, sin(a) * 0.8)
				_tube(st, [o * 0.03 + Vector3(0, 0.05, 0), o * 0.052 + Vector3(0, 0.055 + 0.012 * (i % 3), 0), o * 0.068 + Vector3(0, 0.022, 0.006)], 0.0028, 3)
		"copper_bright":  # neat coils of clean wire, one leaning on the others
			for i in 3:
				_tube(st, _loop(Vector3(-0.004 * i, 0.012 + i * 0.02, 0), 0.043 - i * 0.0015, 12, 0.03), 0.0125, 6, true, 0.1)
			_tube(st, _loop(Vector3(0.034, 0.045, 0.034), 0.034, 12, 0.03, Vector3(1.05, 0, -0.2)), 0.0085, 5, true, 0.1)
			_tube(st, [Vector3(-0.04, 0.066, 0.01), Vector3(-0.058, 0.07, 0.022), Vector3(-0.066, 0.04, 0.036), Vector3(-0.055, 0.006, 0.05)], 0.0032, 4)
		"copper_ingot":
			for q: Array in [[-0.026, 0.0, 0.0, 88.0], [0.026, 0.0, 0.004, 93.0], [0.0, 0.026, 0.0, 6.0]]:
				_bar(st, _at(Vector3(q[0], q[1], q[2]), Vector3(0, q[3], 0)), 0.098, 0.042, 0.025)
		"silver":  # spoons and forks in a tin
			_can(g, 0.036, 0.034)
			for i in 6:
				var xf := _at(Vector3(cos(i * 1.05) * 0.016, 0.006, sin(i * 1.05) * 0.016), Vector3(sin(i * 1.05) * 20, i * 40.0, -cos(i * 1.05) * 20))
				_bx(st, xf * _at(Vector3(0, 0.032, 0)), Vector3(0.0055, 0.064, 0.003))
				_cy(st, xf * _at(Vector3(0, 0.074, -0.002), Vector3(90, 0, 0)), 0.0105, 0.0085, 0.004, 7)
		"gold":  # a matchbox of gilded contacts, half open
			_box_of(g, Vector3(0.062, 0.018, 0.04))
			for i in 16:
				_bx(st, _at(Vector3(0.026 + _rng.randf_range(-0.02, 0.02), 0.017 + _rng.randf() * 0.005, _rng.randf_range(-0.013, 0.013)), Vector3(_rng.randf_range(-30, 30), _rng.randf_range(0, 180), _rng.randf_range(-30, 30))), Vector3(0.013, 0.004, 0.0055), 0.05)
		"palladium":  # a jar lid heaped with little capacitors
			_can(g, 0.043, 0.014)
			_cy(st, _at(Vector3(0, 0.012, 0)), 0.04, 0.022, 0.017, 9)
			_cy(st, _at(Vector3(0, 0.029, 0)), 0.022, 0.006, 0.008, 7)
		"platinum":  # a small crucible and a twist of thin wire
			_cy(st, _at(Vector3(-0.016, 0.0, 0), Vector3(0, 0, 4)), 0.017, 0.028, 0.036, 10, false, false)
			_cy(st, _at(Vector3(-0.016, 0.0, 0), Vector3(0, 0, 4)), 0.016, 0.02, 0.012, 10)
			for i in 3:
				_tube(st, _loop(Vector3(0.036, 0.004 + i * 0.005, 0.014), 0.018, 9, 0.12), 0.0026, 4, true)
	_done(st, id, g)
	return g

# A cast bar: narrower at the top, like out of a mould.
func _bar(st: SurfaceTool, xf: Transform3D, l: float, w: float, h: float) -> void:
	var a := Vector2(l, w) * 0.5
	var b := Vector2(l * 0.9, w * 0.7) * 0.5
	var p := func(q: Vector2, y: float) -> Vector3: return xf * Vector3(q.x, y, q.y)
	var c := [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]
	for i in 4:
		var size := Vector2(minf(1.0, (l if i % 2 == 0 else w) / 0.12), h / 0.12)
		_quad(st, p.call(c[i] * b, h), p.call(c[(i + 1) % 4] * b, h), p.call(c[(i + 1) % 4] * a, 0.0), p.call(c[i] * a, 0.0), _bit(size))
	_quad(st, p.call(c[3] * b, h), p.call(c[2] * b, h), p.call(c[1] * b, h), p.call(c[0] * b, h), _bit(Vector2(l / 0.12, w / 0.12)))

func _can(g: Node3D, r: float, h: float) -> void:
	var st := _st()
	_cy(st, Transform3D.IDENTITY, r, r * 1.03, h, 12, true, false)
	_done(st, "tin", g)

func _box_of(g: Node3D, s: Vector3) -> void:
	var st := _st()
	_bx(st, _at(Vector3(-0.018, s.y * 0.5, 0), Vector3(0, 4, 0)), s, 0.16)
	_bx(st, _at(Vector3(0.022, s.y * 0.4, 0), Vector3(0, 4, 0)), Vector3(s.x, s.y * 0.75, s.z * 0.88), 0.16)
	_done(st, "tin", g)

# ---- the money ----

func banknote() -> Node3D:
	var st := _st()
	for i in 2:  # it was folded once and will not lie flat
		var x := -0.047 + i * 0.047
		_quad(st, Vector3(x, 0.006 * (1 - i), -0.022), Vector3(x + 0.047, 0.006 * i, -0.022), Vector3(x + 0.047, 0.006 * i, 0.022), Vector3(x, 0.006 * (1 - i), 0.022), Rect2(i * 0.5, 0, 0.5, 1))
	return _done(st, "banknote")

func coin() -> Node3D:
	var st := _st()
	_cy(st, Transform3D.IDENTITY, 0.0105, 0.0105, 0.003, 9, true)
	return _done(st, "coin")
