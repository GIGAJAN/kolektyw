# The cable on the stripping bench (#684): a real length of cable whose surface IS the rule of the game. The edge of the knife has a
# height; the marking stripe on the cable's near side spans exactly the heights that count as a good cut (the sheath's thickness),
# above it the blade only scrapes, below it is copper. The cable is kinked the same way the good depth wanders.
# Rebuilt in three pieces (done, under the knife, still whole), so only the short middle one is made anew every frame.
extends Node3D

const Art := preload("res://scripts/strip_bench_art.gd")
const RING := 14      # points of a whole ring outside the stripe
const PER_SLICE := 2

var core_r := 0.013
var skin := 0.012     # thickness of the sheath over the copper
var radius := 0.025
var drawn := {}       # state -> how many slices show it (what the player really sees; the test reads it)

var _g: Node          # the minigame: centre(t), slices, cfg
var _c: Dictionary    # strip_bench.json "cable"
var _span := 0.0
var _top := 0.0       # height of a blade at depth 0
var _deep_at := PackedFloat32Array()
var _mats: Array = []
var _parts: Array[MeshInstance3D] = []
var _p1 := 0.0        # angles from the top of the cable to the stripe's upper and lower edge
var _p2 := 0.0
var _last := ""
var _tools: Array = []

func setup(game: Node, item: String, c: Dictionary) -> void:
	_g = game
	_c = c
	_span = float(c["span"])
	core_r = float(c["coreBase"]) + float(c["corePerThickness"]) * float(game.cfg["thickness"])
	skin = (float(game.cfg["sweetWidth"]) + float(c["bite"])) * _span
	radius = core_r + skin
	_p1 = acos((radius - float(c["bite"]) * _span) / radius)
	_p2 = acos(core_r / radius)
	_top = radius * 2.0 + float(c["lift"]) + (0.5 + float(game.cfg["wobble"]) - float(game.cfg["sweetWidth"]) * 0.5 - float(c["bite"])) * _span
	_deep_at.resize(game.slices.size())
	_deep_at.fill(1.0)
	var sheath := item if Art.SHEATH.has(item) else "power_cable_copper"
	var metal := "core_aluminium" if item == "power_cable_aluminium" else "core_copper"
	_mats = [_mat("sheath_" + sheath), _mat(metal), _mat("scuff")]
	(_mats[2] as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	for i in 4:
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		_parts.append(mi)
		add_child(mi)
	_ends()

static func _mat(tex: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(Art.DIR + tex + ".png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.9
	m.metallic_specular = 0.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

# ---- where things are ----

func x_at(t: float) -> float:
	return lerpf(float(_c["x0"]), float(_c["x1"]), t)

func edge_height(depth: float) -> float:
	return _top - depth * _span

func surface_depth(t: float) -> float:
	return float(_g.centre(t)) - float(_g.cfg["sweetWidth"]) * 0.5 - float(_c["bite"])

func axis(t: float) -> Vector3:
	var side := (sin(t * 7.3 + 0.6) + 0.5 * sin(t * 17.0)) * float(_c["sideWander"])
	return Vector3(x_at(t), edge_height(surface_depth(t)) - radius, side)

# The point of the cable's near side at the height of a blade held at `depth`.
func near_side(t: float, depth: float) -> Vector3:
	var a := axis(t)
	var y := clampf(edge_height(depth) - a.y, core_r * 0.4, radius * 0.985)
	return Vector3(a.x, a.y + y, a.z + sqrt(radius * radius - y * y))

# ---- the cable ----

# Shows the slices as they are; the piece under the knife shows what the blade is doing right now.
func sync(depth: float, biting: bool) -> void:
	var n: int = _g.slices.size()
	var t := clampf((_g.knife_x - _g.X0) / (_g.X1 - _g.X0), 0.0, 1.0)
	var cur := mini(int(t * n + 0.0001), n)
	var key := "%d" % cur + str(_g.slices.hash())
	if cur < n:
		_deep_at[cur] = depth
	if key != _last:
		_last = key
		drawn = {"good": 0, "shallow": 0, "deep": 0, "": 0}
		_open()
		for i in cur:
			_slice(i, 0.0, 1.0, _g.slices[i], _g.slices[i - 1] if i > 0 else "", _g.slices[i + 1] if i + 1 < cur else "")
			drawn[_g.slices[i]] += 1
		_close(_parts[0])
		_open()
		for i in range(cur + 1, n):
			_slice(i, 0.0, 1.0, "", "", "")
			drawn[""] += 1
		_close(_parts[2])
	_open()
	if cur < n:
		var f := clampf(t * n - cur, 0.0, 1.0)
		var now: String = _g.zone_at(depth, (cur + 0.5) / n) if biting else (_g.slices[cur - 1] if cur > 0 else "")
		if f > 0.001:
			_slice(cur, 0.0, f, now, _g.slices[cur - 1] if cur > 0 else "", "")
		_slice(cur, f, 1.0, "", now if f > 0.001 else (_g.slices[cur - 1] if cur > 0 else ""), "")
	_close(_parts[1])

func _open() -> void:
	_tools = []
	for i in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools.append(st)

func _close(mi: MeshInstance3D) -> void:
	var m := ArrayMesh.new()
	for i in 3:
		var before := m.get_surface_count()
		(_tools[i] as SurfaceTool).commit(m)
		if m.get_surface_count() > before:
			m.surface_set_material(before, _mats[i])
	mi.mesh = m

func _rnd(i: int, k: int) -> float:  # 0..1, the same every time
	return fposmod(sin(i * 127.1 + k * 311.7) * 43758.5453, 1.0)

func _quad(k: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	patch(_tools[k], [[a, na, ua], [b, na, ub], [c, nb, uc], [d, nb, ud]])

# Four corners [place, normal, uv]. Turned so that the lit side is the one the normals point to (Godot: clockwise = front).
static func patch(st: SurfaceTool, q: Array) -> void:
	var g: Vector3 = (q[2][0] - q[0][0]).cross(q[3][0] - q[1][0])
	for j: int in ([0, 1, 2, 0, 2, 3] if g.dot(q[0][1] + q[2][1]) < 0.0 else [0, 2, 1, 0, 3, 2]):
		st.set_normal(q[j][1])
		st.set_uv(q[j][2])
		st.add_vertex(q[j][0])

func _dir(phi: float) -> Vector3:
	return Vector3(0.0, cos(phi), sin(phi))

# Where an angle lies on the sheath picture: the stripe always gets the picture's stripe, whatever the cable.
func _v_of(phi: float) -> float:
	if phi < _p1:
		return remap(phi, _p2 - TAU, _p1, 0.0, Art.V_STRIPE.x)
	if phi < _p2:
		return remap(phi, _p1, _p2, Art.V_STRIPE.x, Art.V_STRIPE.y)
	return remap(phi, _p2, PI, Art.V_LOW.x, Art.V_LOW.y)

func _u(x: float) -> float:
	return x / Art.LONG + 0.5

func _lip(at: float, side: int) -> float:  # how far the sheath is laid open here: ragged, never a ruler line
	return _p2 + 0.05 + 0.16 * _rnd(int(roundf(at * 1000.0)), side)

func _slice(i: int, f0: float, f1: float, state: String, left: String, right: String) -> void:
	var n: float = _g.slices.size()
	var open := state == "good" or state == "deep"
	for k in PER_SLICE:
		var a := lerpf(f0, f1, float(k) / PER_SLICE)
		var b := lerpf(f0, f1, float(k + 1) / PER_SLICE)
		_sheath((i + a) / n, (i + b) / n, open)
		if open:
			_core((i + a) / n, (i + b) / n, _deep_at[i] if state == "deep" else -1.0, i * PER_SLICE + k)
		elif state == "shallow":
			_scuffed((i + a) / n, (i + b) / n)
	if not open:
		for e: Array in [[left, f0], [right, f1]]:
			if e[0] == "good" or e[0] == "deep":
				_step((i + float(e[1])) / n)
	if state == "deep":
		_strands(i, (i + (f0 + f1) * 0.5) / n)
	if state != "":
		_crumbs(i, (i + (f0 + f1) * 0.5) / n, state)

func _sheath(t0: float, t1: float, open: bool) -> void:
	var a := axis(t0)
	var b := axis(t1)
	var pa: Array = []
	var pb: Array = []
	if open:  # laid open from the front lip over the bottom to the back lip
		for k in RING - 3:
			pa.append(lerpf(_lip(t0, 1), TAU - _lip(t0, 2), float(k) / (RING - 4)))
			pb.append(lerpf(_lip(t1, 1), TAU - _lip(t1, 2), float(k) / (RING - 4)))
	else:
		pa = [-PI, -PI * 0.8, -PI * 0.6, -PI * 0.4, -PI * 0.2, 0.0, _p1, (_p1 + _p2) * 0.5, _p2, _p2 + 0.4, _p2 + 0.85, PI * 0.8, PI]
		pb = pa
	for k in pa.size() - 1:
		var q: Array = [pa[k], pa[k + 1], pb[k + 1], pb[k]]
		var w: Array = q.map(func(p: float) -> float: return p - TAU if p > PI + 0.001 else p)
		if open and (float(w[1]) < 0.0) != (float(w[0]) < 0.0):
			w[1] = PI
		if open and (float(w[2]) < 0.0) != (float(w[3]) < 0.0):
			w[2] = PI
		_quad(0, a + _dir(q[0]) * radius, a + _dir(q[1]) * radius, b + _dir(q[2]) * radius, b + _dir(q[3]) * radius, _dir((q[0] + q[1]) * 0.5), _dir((q[2] + q[3]) * 0.5),
			Vector2(_u(a.x), _v_of(w[0])), Vector2(_u(a.x), _v_of(w[1])), Vector2(_u(b.x), _v_of(w[2])), Vector2(_u(b.x), _v_of(w[3])))
	if open:  # the thickness of the cut sheath, both lips
		for e in [0, pa.size() - 1]:
			var up := Vector3(0.0, 0.9, 0.2 if e == 0 else -0.2)
			var ra := radius - skin * 0.98
			_quad(0, a + _dir(pa[e]) * radius, b + _dir(pb[e]) * radius, b + _dir(pb[e]) * ra, a + _dir(pa[e]) * ra, up, up,
				Vector2(_u(a.x), Art.V_CUT.x), Vector2(_u(b.x), Art.V_CUT.x), Vector2(_u(b.x), Art.V_CUT.y), Vector2(_u(a.x), Art.V_CUT.y))

# The cut end of a piece of sheath that is still on, next to an opened one.
func _step(t: float) -> void:
	var a := axis(t)
	for k in 6:
		var p0 := lerpf(-_p2 - 0.1, _p2 + 0.1, k / 6.0)
		var p1 := lerpf(-_p2 - 0.1, _p2 + 0.1, (k + 1) / 6.0)
		_quad(0, a + _dir(p0) * radius, a + _dir(p1) * radius, a + _dir(p1) * core_r, a + _dir(p0) * core_r, Vector3(-0.5, 0.6, 0.6).normalized(), Vector3(-0.5, 0.6, 0.6).normalized(),
			Vector2(k * 0.02, Art.V_CUT.x), Vector2((k + 1) * 0.02, Art.V_CUT.x), Vector2((k + 1) * 0.02, Art.V_CUT.y), Vector2(k * 0.02, Art.V_CUT.y))

# Bare metal; with a depth >= 0 its top is sliced away at the height the blade went through.
func _core(t0: float, t1: float, depth: float, id: int) -> void:
	var a := axis(t0)
	var b := axis(t1)
	var cut_a := INF
	var cut_b := INF
	if depth >= 0.0:
		cut_a = clampf(edge_height(depth) - a.y - 0.0015 * _rnd(id, 5), -core_r * 0.3, core_r * 0.8)
		cut_b = clampf(edge_height(depth) - b.y - 0.0015 * _rnd(id + 1, 5), -core_r * 0.3, core_r * 0.8)
	for k in 10:
		var p0 := lerpf(-_p2 - 0.5, _p2 + 0.5, k / 10.0)
		var p1 := lerpf(-_p2 - 0.5, _p2 + 0.5, (k + 1) / 10.0)
		var c: Array[Vector3] = [_dir(p0) * core_r, _dir(p1) * core_r, _dir(p1) * core_r, _dir(p0) * core_r]
		var torn := c[0].y > cut_a or c[1].y > cut_a
		for q in 4:
			c[q].y = minf(c[q].y, cut_a if q < 2 else cut_b)
		var nrm := Vector3.UP if torn else _dir((p0 + p1) * 0.5)
		var v0 := remap(k, 0, 10, Art.V_GOUGE.x + 0.01, Art.V_GOUGE.y - 0.01) if torn else k / 10.0 * (Art.V_GOUGE.x - 0.02)
		var v1 := remap(k + 1, 0, 10, Art.V_GOUGE.x + 0.01, Art.V_GOUGE.y - 0.01) if torn else (k + 1) / 10.0 * (Art.V_GOUGE.x - 0.02)
		_quad(1, a + c[0], a + c[1], b + c[2], b + c[3], nrm, nrm, Vector2(_u(a.x), v0), Vector2(_u(a.x), v1), Vector2(_u(b.x), v1), Vector2(_u(b.x), v0))

func _scuffed(t0: float, t1: float) -> void:
	var a := axis(t0)
	var b := axis(t1)
	var r := radius + 0.0004
	for k in 5:
		var p0 := lerpf(-0.5, _p1 + 0.25, k / 5.0)
		var p1 := lerpf(-0.5, _p1 + 0.25, (k + 1) / 5.0)
		_quad(2, a + _dir(p0) * r, a + _dir(p1) * r, b + _dir(p1) * r, b + _dir(p0) * r, _dir(p0), _dir(p1),
			Vector2(_u(a.x), k / 5.0), Vector2(_u(a.x), (k + 1) / 5.0), Vector2(_u(b.x), (k + 1) / 5.0), Vector2(_u(b.x), k / 5.0))

# A flat strip bent through some points: a cut strand, a paring, a crumb.
func _strip(k: int, pts: Array, wide: Vector3, uv: Vector2, uv_len: Vector2) -> void:
	for i in pts.size() - 1:
		var nrm: Vector3 = (pts[i + 1] - pts[i]).cross(wide).normalized()
		nrm = nrm if nrm.y >= 0.0 else -nrm
		var u0 := uv + Vector2(uv_len.x * i / (pts.size() - 1), 0.0)
		var u1 := uv + Vector2(uv_len.x * (i + 1) / (pts.size() - 1), 0.0)
		_quad(k, pts[i] - wide, pts[i] + wide, pts[i + 1] + wide, pts[i + 1] - wide, nrm, nrm, u0, u0 + Vector2(0, uv_len.y), u1 + Vector2(0, uv_len.y), u1)

func _strands(i: int, t: float) -> void:  # copper that was cut through springs up
	var a := axis(t)
	for k in 3:
		if _rnd(i, 20 + k) < 0.25:
			continue
		var p := a + Vector3((_rnd(i, k) - 0.5) * 0.012, core_r * 0.35, (_rnd(i, k + 3) - 0.35) * core_r * 1.5)
		var out := Vector3(_rnd(i, k + 6) - 0.7, 0.8 + _rnd(i, k + 9), (_rnd(i, k + 12) - 0.4) * 1.6).normalized() * lerpf(0.01, 0.022, _rnd(i, k + 15))
		var bend := Vector3(-0.006, -0.002, 0.004) * _rnd(i, k + 18)
		_strip(1, [p, p + out * 0.55, p + out + bend], Vector3(0.0009, 0.0, 0.0007), Vector2(_rnd(i, k), 0.1), Vector2(0.02, 0.05))

func _crumbs(i: int, t: float, state: String) -> void:  # what falls on the board
	for k in ({"good": 1, "shallow": 4, "deep": 5}[state] as int):
		var front := _rnd(i, 40 + k) > 0.45
		var z := (radius + 0.004 + 0.03 * _rnd(i, 50 + k)) * (1.0 if front else -1.0)
		var p := Vector3(x_at(t) + (_rnd(i, 60 + k) - 0.5) * 0.02, 0.0012, z)
		var d := Vector3.RIGHT.rotated(Vector3.UP, _rnd(i, 70 + k) * TAU) * lerpf(0.002, 0.005, _rnd(i, 80 + k))
		var metal := state == "deep" and k < 3
		_strip(1 if metal else 0, [p, p + d + Vector3(0, 0.002, 0), p + d * 1.7], d.cross(Vector3.UP).normalized() * 0.0009, Vector2(_rnd(i, k), 0.1 if metal else 0.93), Vector2(0.01, 0.05))

# The two pieces outside the cut: the end you already opened with your teeth, and the rest, running off the board.
func _ends() -> void:
	_open()
	var n := 5
	for k in n:
		_sheath(-0.14 * (k + 1) / n, -0.14 * k / n, false)
	_step(-0.14)
	var a := axis(-0.14)
	for k in 13:
		var o := _dir(TAU * k / 13.0) * core_r * (0.75 if k % 3 else 0.3)
		var far := Vector3(-0.022 - 0.014 * _rnd(k, 1), o.y * 1.5 - 0.004 * _rnd(k, 2), o.z * 2.0 + (_rnd(k, 3) - 0.5) * 0.008)
		_strip(1, [a + o + Vector3(0.004, 0, 0), a + o + Vector3(-0.012, 0, 0), a + far], Vector3(0.0, 0.0012, 0.0014), Vector2(_rnd(k, 4), 0.1), Vector2(0.05, 0.05))
	for k in 12:
		_sheath(1.0 + 0.06 * k, 1.06 + 0.06 * k, false)
	_close(_parts[3])
