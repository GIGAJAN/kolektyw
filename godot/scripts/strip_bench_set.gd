# The set of the stripping bench (#684): bench top, cutting board, what lies about, the knife, and the paring that
# lifts off the cable. Only for looking at: no collisions. x runs along the cable, y up from the board, z towards the player.
extends Node3D

const Art := preload("res://scripts/strip_bench_art.gd")
const Cable := preload("res://scripts/strip_cable.gd")

var knife: Node3D       # origin = the point of the edge that meets the cable; the edge runs along its z, cuts towards +x
var glint: StandardMaterial3D
var curl: MeshInstance3D
var _mats := {}
var _cfg: Dictionary

func build(cfg: Dictionary, sheath: Material, copper: Material) -> void:
	_cfg = cfg
	_bench()
	_things()
	_knife()
	curl = MeshInstance3D.new()
	curl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(curl)
	_mats["curl"] = sheath
	_mats["curl_copper"] = copper

func _mat(tex: String) -> StandardMaterial3D:
	if not _mats.has(tex):
		_mats[tex] = Cable._mat(tex)
	return _mats[tex]

func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _add(st: SurfaceTool, m: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	(parent if parent != null else self).add_child(mi)
	return mi

func _face(st: SurfaceTool, o: Vector3, u: Vector3, v: Vector3, r := Rect2(0, 0, 1, 1), flat := Vector3.ZERO) -> void:
	st.set_normal(v.cross(u).normalized() if flat == Vector3.ZERO else flat)
	for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		st.set_uv(r.position + r.size * k)
		st.add_vertex(o + u * k.x + v * k.y)

# A tube along z made of rings [z, radius x, radius y, centre y].
func _tube(st: SurfaceTool, rings: Array, sides: int, along_v := false) -> void:
	for i in rings.size() - 1:
		for k in sides:
			var q: Array = []
			for c: Array in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var r: Array = rings[c[0]]
				var a: float = TAU * c[1] / sides
				var uv := Vector2(float(c[0]) / (rings.size() - 1), float(c[1]) / sides)
				q.append([Vector3(cos(a) * r[1], sin(a) * r[2] + r[3], r[0]), Vector3(cos(a), sin(a), 0.0), Vector2(uv.y, uv.x) if along_v else uv])
			Cable.patch(st, q)

func _group(pos: Vector3, yaw: float, parent: Node3D = null) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = yaw
	(parent if parent != null else self).add_child(n)
	return n

func _bench() -> void:
	var st := _st()
	_face(st, Vector3(-0.75, -0.024, -0.62), Vector3(1.5, 0, 0), Vector3(0, 0, 0.95))
	_add(st, _mat("bench"))
	var g := _group(Vector3(0.0, 0.0, 0.005), 1.6)  # the board was shoved there, not set square
	st = _st()
	_face(st, Vector3(-0.31, 0.0, -0.125), Vector3(0.62, 0, 0), Vector3(0, 0, 0.25))
	_add(st, _mat("board"), g)
	st = _st()
	_face(st, Vector3(-0.31, 0.0, 0.125), Vector3(0.62, 0, 0), Vector3(0, -0.024, 0))
	_face(st, Vector3(0.31, 0.0, 0.125), Vector3(0, 0, -0.25), Vector3(0, -0.024, 0), Rect2(0, 0, 0.4, 1))
	_face(st, Vector3(-0.31, 0.0, -0.125), Vector3(0, 0, 0.25), Vector3(0, -0.024, 0), Rect2(0.5, 0, 0.4, 1))
	_add(st, _mat("board_side"), g)

# The strap over the cable's end, then what lies behind it, half in the dark.
func strap(at: Vector3, r: float) -> void:
	var st := _st()
	var pts: Array[Vector3] = [Vector3(0, 0.001, r + 0.03), Vector3(0, 0.002, r + 0.004)]
	for k in 7:
		var a := lerpf(PI * 0.5, -PI * 0.5, k / 6.0)
		pts.append(Vector3(0, at.y + cos(a) * (r + 0.0012), sin(a) * (r + 0.0012)))
	pts.append_array([Vector3(0, 0.002, -r - 0.004), Vector3(0, 0.001, -r - 0.03)])
	for i in pts.size() - 1:
		_face(st, pts[i] + Vector3(-0.008, 0, 0), Vector3(0.016, 0, 0.002), pts[i + 1] - pts[i], Rect2(float(i) / (pts.size() - 1), 0, 0, 1))
	# along the strap the picture runs lengthwise, so its corners are set by hand
	var arr := st.commit_to_arrays()
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	for i in uv.size():
		var seg := i / 6
		var down: bool = (i % 6) in [2, 4, 5]
		uv[i] = Vector2((seg + (1.0 if down else 0.0)) / (pts.size() - 1), 1.0 if (i % 6) in [1, 2, 4] else 0.0)
	arr[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = _mat("tin")
	mi.position = Vector3(at.x, 0.0, at.z)
	add_child(mi)

func _things() -> void:
	# a stew tin with offcuts, its lid bent up
	var g := _group(Vector3(0.21, -0.024, -0.2), 20.0)
	var up := Node3D.new()
	up.rotation_degrees.x = -90.0
	g.add_child(up)
	var st := _st()
	_tube(st, [[0.075, 0.0385, 0.0375, 0.0], [0.071, 0.037, 0.0365, 0.0], [0.04, 0.0368, 0.0372, 0.001], [0.004, 0.037, 0.037, 0.0], [0.0, 0.038, 0.038, 0.0]], 14, true)
	_add(st, _mat("can"), up)
	st = _st()
	_face(st, Vector3(-0.037, 0.062, -0.037), Vector3(0.074, 0, 0), Vector3(0, 0, 0.074))
	_add(st, _mat("can_in"), g)
	st = _st()
	var lid := Vector3(0.004, 0.106, -0.05)
	for k in 12:  # the lid, sawn round with a knife and bent up
		var q: Array = [[lid, Vector3(0, 0.3, 1).normalized(), Vector2(0.2, 0.5)]]
		for j in [k, k + 1, k + 1]:
			var a: float = TAU * j / 12.0
			var r := 0.034 + 0.0015 * sin(j % 12 * 2.7)
			q.append([lid + Vector3(cos(a) * r, sin(a) * r * 0.95, -sin(a) * r * 0.35), Vector3(0, 0.3, 1).normalized(), Vector2(0.2 + cos(a) * 0.14, 0.5 + sin(a) * 0.4)])
		Cable.patch(st, q)
	_add(st, _mat("can"), g)
	st = _st()
	for k in 9:  # wire ends sticking out of it
		var a := k * 2.4
		var o := Vector3(cos(a) * 0.02, 0.055, sin(a) * 0.02)
		_face(st, o, Vector3(0.0016, 0, 0.0008), Vector3(cos(a) * 0.022, 0.035 + 0.012 * sin(k * 5.0), sin(a) * 0.02), Rect2(0.1 * k, 0.1, 0.02, 0.1), Vector3(0, 0.6, 0.8))
	_add(st, _mat("core_copper"), g)
	# the whetstone
	g = _group(Vector3(-0.21, -0.024, -0.19), -14.0)
	st = _st()
	_face(st, Vector3(-0.075, 0.024, -0.025), Vector3(0.15, 0, 0), Vector3(0, 0, 0.05))
	_face(st, Vector3(-0.075, 0.024, 0.025), Vector3(0.15, 0, 0), Vector3(0, -0.024, 0), Rect2(0, 0.6, 1, 0.4))
	_face(st, Vector3(0.075, 0.024, 0.025), Vector3(0, 0, -0.05), Vector3(0, -0.024, 0), Rect2(0.3, 0.6, 0.3, 0.4))
	_add(st, _mat("stone"), g)
	# old pliers, jaws a little open
	g = _group(Vector3(0.02, -0.018, -0.215), 78.0)
	for s: float in [-1.0, 1.0]:
		var arm := _group(Vector3.ZERO, s * 7.0, g)
		st = _st()
		_tube(st, [[0.105, 0.003, 0.003, 0.0], [0.09, 0.006, 0.005, 0.0], [0.03, 0.0055, 0.005, 0.0], [0.008, 0.009, 0.006, 0.0], [-0.012, 0.0085, 0.006, 0.0], [-0.045, 0.004, 0.004, 0.0]], 6)
		for mi: MeshInstance3D in [_add(st, _mat("steel"), arm)]:
			mi.position.x = -s * 0.004
	# bent nails and one straight one
	st = _st()
	for q: Array in [[-0.09, -0.16, 0.5], [-0.075, -0.175, 2.1], [0.12, -0.14, 1.2]]:
		var d := Vector3(cos(q[2]), 0.0, sin(q[2])) * 0.017
		_face(st, Vector3(q[0], -0.021, q[1]), d.cross(Vector3.UP).normalized() * 0.003, d, Rect2(0.2, 0.2, 0.1, 0.4), Vector3.UP)
		_face(st, Vector3(q[0], -0.021, q[1]) + d, d.cross(Vector3.UP).normalized() * 0.003, d.rotated(Vector3.UP, 0.5) + Vector3(0, 0.005, 0), Rect2(0.4, 0.2, 0.1, 0.4), Vector3.UP)
	_add(st, _mat("steel"))

func _knife() -> void:
	knife = Node3D.new()
	add_child(knife)
	# The blade: tip away from the player, upper face, lower face, back; ground thin to the edge
	var edge: Array[Vector2] = [Vector2(-0.0165, -0.062), Vector2(-0.008, -0.052), Vector2(-0.0022, -0.036), Vector2(0.0, -0.016), Vector2(0.0005, 0.01), Vector2(-0.0004, 0.045), Vector2(-0.001, 0.102)]
	var spine: Array[Vector2] = [Vector2(-0.0165, -0.062), Vector2(-0.0185, -0.05), Vector2(-0.021, -0.036), Vector2(-0.0225, -0.016), Vector2(-0.0235, 0.01), Vector2(-0.024, 0.045), Vector2(-0.023, 0.102)]
	var st := _st()
	for side: float in [1.0, -1.0]:
		for i in edge.size() - 1:
			var q: Array = []
			for c: Array in [[edge[i], 1.0, 0.0], [edge[i + 1], 1.0, 0.0], [spine[i + 1], 0.0, 0.0011], [spine[i], 0.0, 0.0011]]:
				var p: Vector2 = c[0]
				q.append([Vector3(p.x, side * float(c[2]), p.y), Vector3(0.05, side, 0.0).normalized(), Vector2((p.y + 0.062) / 0.165, c[1])])
			Cable.patch(st, q)
	_add(st, _mat("blade"), knife)
	# The line of light on the edge: bright only while the edge sits in the sheath, where it cuts clean
	glint = StandardMaterial3D.new()
	glint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glint.cull_mode = BaseMaterial3D.CULL_DISABLED
	st = _st()
	for i in range(1, edge.size() - 1):
		var a := Vector3(edge[i].x, 0.0003, edge[i].y)
		var b := Vector3(edge[i + 1].x, 0.0003, edge[i + 1].y)
		_face(st, a, Vector3(-0.0014, 0.0003, 0.0), b - a)
	_add(st, glint, knife).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The handle: a stick wound with old cloth tape, longer than it needs to be. No hand: the arms of the game hold things across the
	# palm, so the forearm would have to come through the bench or break at the wrist. The tang is bent up, so the blade lies flat
	# across the cable while the handle rises to the player and leaves the picture at its bottom edge.
	var g := Node3D.new()
	g.position = Vector3(-0.0125, 0.0, 0.066)
	g.rotation_degrees.x = -float(_cfg["knife"]["tang"])
	knife.add_child(g)
	st = _st()
	var rings: Array = [[-0.006, 0.0005, 0.0005, 0.0], [-0.005, 0.0105, 0.0062, 0.0]]
	var turns := 22
	for k in turns + 1:  # every turn of tape lies a little differently; a lump where it was mended
		var z := 0.35 * k / turns
		var lump := 0.0016 * exp(-pow((z - 0.055) / 0.016, 2.0))
		var r := 0.0112 + 0.0016 * sin(z * 17.0) + 0.0007 * sin(k * 2.7) + lump
		rings.append([z, r * 1.12, r * 0.92, 0.0008 * sin(k * 1.9)])
		if k < turns:
			rings.append([z + 0.35 / turns * 0.86, r * 1.12 + 0.0005, r * 0.92 + 0.0005, 0.0008 * sin(k * 1.9)])
	_tube(st, rings, 12)
	_add(st, _mat("handle"), g)
	st = _st()  # an end of tape that came loose
	for q: Array in [[Vector3(0.011, 0.006, 0.05), Vector3(0.009, -0.002, 0.004)], [Vector3(0.02, 0.004, 0.054), Vector3(0.006, -0.009, 0.004)]]:
		_face(st, q[0], q[1], Vector3(-0.001, 0.0, 0.011), Rect2(0.3, 0.4, 0.06, 0.12), Vector3(0.2, 0.9, 0.3).normalized())
	_add(st, _mat("handle"), g)

# The paring: `length` metres of sheath that came off in one piece, sliding up the blade and rolling over itself.
func set_curl(length: float, wide: float, base: Vector3, torn: bool, lean: float) -> void:
	if length < 0.004:
		curl.mesh = null
		return
	var c: Dictionary = _cfg["curl"]
	var thick := float(c["thickness"])
	var steps := clampi(int(length / 0.006), 3, 30)
	var p := Vector3.ZERO
	var ang := deg_to_rad(158.0)
	var rows: Array = []
	for i in steps + 1:
		var f := float(i) / steps
		var up := Vector3(-sin(ang), cos(ang), 0.0) * -1.0  # to the inside of the roll: the old outer skin
		var w := wide * 0.5 * (1.0 - 0.25 * f) * (1.0 + 0.16 * sin(i * 2.3)) * (0.35 if i == steps else 1.0)
		rows.append([p + up * thick * 0.5, p - up * thick * 0.5, w, up, f * length])
		var ds := length / steps
		p += Vector3(cos(ang), sin(ang), 0.0) * ds + Vector3(0, 0, lean * ds)
		ang -= ds / lerpf(float(c["nearRadius"]), float(c["endRadius"]), minf(1.0, f * length / 0.1))
	var skin := _st()
	var under := _st()
	for i in steps:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		var za := Vector3(0, 0, a[2])
		var zb := Vector3(0, 0, b[2])
		var u0 := float(a[4]) / Art.LONG
		var u1 := float(b[4]) / Art.LONG
		for f: Array in [[skin, a[0] - za, a[0] + za, b[0] + zb, b[0] - zb, a[3], 0.2, 0.6], [under, a[1] - za, a[1] + za, b[1] + zb, b[1] - zb, -a[3], 0.925, 0.99],
				[skin, a[0] + za, a[1] + za, b[1] + zb, b[0] + zb, Vector3(0, 0.3, 1), 0.925, 0.99], [skin, a[0] - za, a[1] - za, b[1] - zb, b[0] - zb, Vector3(0, 0.3, -1), 0.925, 0.99]]:
			var nrm := (f[5] as Vector3).normalized()
			Cable.patch(f[0], [[f[1], nrm, Vector2(u0, f[6])], [f[2], nrm, Vector2(u0, f[7])], [f[3], nrm, Vector2(u1, f[7])], [f[4], nrm, Vector2(u1, f[6])]])
	var m := ArrayMesh.new()
	skin.commit(m)
	m.surface_set_material(0, _mats["curl"])
	under.commit(m)
	m.surface_set_material(1, _mats["curl_copper"] if torn else _mats["curl"])
	curl.mesh = m
	curl.position = base
