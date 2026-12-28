# The garden of the allotments' loading picture (#1172) as a real 3D stage for tools/bake_loading_art.gd: the place's own mast and
# lean-to are moved in, everything else (path, beds, fence, hut, well, washing, neighbours) is built from plain blocks where
# "stage3d" in data/loading_art.json puts it. So sizes, vanishing lines and shadows are right by construction; the paint comes
# later (loading_garden.py), which knows every part by its number in the "ids" picture.
# Metres: the eye stands at 0, 0 and looks along -z, x to the right. Plants are here only as shadows, they are painted.
extends RefCounted

const IDS := ["none", "ground", "bed", "picket", "rail", "wall", "roof", "trim", "door", "glass", "chimney", "leanto", "log",
	"wellroof", "post", "line", "cloth", "farwall", "farroof", "mast", "bark", "can", "bench", "bucket", "farglass", "base"]

var _root: Node3D
var _grey: StandardMaterial3D
var _parts: Array = []  # [mesh, number]
var _rng := RandomNumberGenerator.new()

func build(scene: Node3D, s: Dictionary) -> void:
	_rng.seed = int(s["seed"])
	_grey = StandardMaterial3D.new()
	_grey.albedo_color = Color(0.6, 0.6, 0.6)
	_grey.cull_mode = BaseMaterial3D.CULL_DISABLED
	for n in scene.find_children("*", "GeometryInstance3D", true, false):
		(n as Node3D).visible = false
	for m: Dictionary in s["models"]:
		_move_in(scene, m)
	_root = Node3D.new()
	scene.add_child(_root)
	_block("ground", Vector3(0, -0.05, -190), Vector3(400, 0.1, 400))
	for b: Array in s["beds"]:
		_bed(b[0], b[1], b[2], b[3])
	for f: Dictionary in s["fences"]:
		_fence(f)
	_hut(s["hut"])
	_well(s["well"])
	_washing(s["washing"])
	for n: Dictionary in s["neighbours"]:
		_neighbour(n)
	_near_post(s["nearPost"])
	for t: Array in s["trees"]:
		_tree(t)
	for p: Array in s["sunflowers"]:
		_shadow(Vector3(p[0], p[2] * 0.5, p[1]), Vector3(0.03, p[2] * 0.5, 0.03))
		_shadow(Vector3(p[0], p[2], p[1]), Vector3(0.17, 0.17, 0.08))
		_shadow(Vector3(p[0], p[2] * 0.45, p[1]), Vector3(0.2, 0.25, 0.2))
	for r: Array in s["cabbages"]:
		for i in int(r[3]):
			_shadow(Vector3(r[0], 0.22, lerpf(r[1], r[2], i / (r[3] - 1.0))), Vector3(0.2, 0.16, 0.2))
	for d: Array in s["dahlias"]:
		_shadow(Vector3(d[0], d[2] * 0.9, d[1]), Vector3(d[2], d[2], d[2]))

# Every part in its number as a flat colour, everything else black.
func show_ids(scene: Node3D) -> void:
	var black := _flat(0)
	for n in scene.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).material_override = black
	for p: Array in _parts:
		(p[0] as GeometryInstance3D).material_override = _flat(p[1])

func _flat(i: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color8(i * 8, i * 8, i * 8)
	return m

func _move_in(scene: Node3D, m: Dictionary) -> void:
	var n := scene.get_node(String(m["node"])) as Node3D
	var turned := Basis(Vector3.UP, deg_to_rad(float(m["yaw"]))).scaled(Vector3.ONE * float(m.get("scale", 1.0)))
	n.global_transform = Transform3D(turned, Vector3(m["at"][0], m["at"][1], m["at"][2]))
	for path: String in m["show"]:
		var g := n.get_node(path) as GeometryInstance3D
		var up: Node = g
		while up is Node3D:
			(up as Node3D).visible = true
			up = up.get_parent()
		_parts.append([g, IDS.find(String(m["id"]))])

func _mesh(id: String, mesh: Mesh, t: Transform3D) -> MeshInstance3D:
	var g := MeshInstance3D.new()
	g.mesh = mesh
	g.material_override = _grey
	g.transform = t
	_root.add_child(g)
	_parts.append([g, IDS.find(id)])
	return g

func _block(id: String, at: Vector3, size: Vector3, turn := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(id, b, Transform3D(Basis.from_euler(turn * PI / 180.0), at))

func _shadow(at: Vector3, half: Vector3) -> void:
	var m := SphereMesh.new()
	m.radial_segments = 8
	m.rings = 4
	var g := _mesh("none", m, Transform3D(Basis.from_scale(half * 2.0), at))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

# A flat outline (x, y) pulled out along z by depth, centred: gables, pickets, bed ridges.
func _slab(id: String, outline: PackedVector2Array, depth: float, t: Transform3D) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := Geometry2D.triangulate_polygon(outline)
	for z: float in [depth / 2, -depth / 2]:
		for i in range(0, tri.size(), 3):
			_face(st, Vector3(0, 0, signf(z)), [Vector3(outline[tri[i]].x, outline[tri[i]].y, z), Vector3(outline[tri[i + 1]].x, outline[tri[i + 1]].y, z),
				Vector3(outline[tri[i + 2]].x, outline[tri[i + 2]].y, z)])
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var out := Vector3(b.y - a.y, a.x - b.x, 0).normalized()
		_face(st, out, [Vector3(a.x, a.y, depth / 2), Vector3(b.x, b.y, depth / 2), Vector3(b.x, b.y, -depth / 2)])
		_face(st, out, [Vector3(a.x, a.y, depth / 2), Vector3(b.x, b.y, -depth / 2), Vector3(a.x, a.y, -depth / 2)])
	return _mesh(id, st.commit(), t)

# One triangle that really looks where its normal points (clockwise from outside), or the light would fall on its back.
func _face(st: SurfaceTool, normal: Vector3, p: Array) -> void:
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(normal) > 0:
		p.reverse()
	st.set_normal(normal)
	for v: Vector3 in p:
		st.add_vertex(v)

func _bed(x: float, wide: float, z0: float, z1: float) -> void:
	var w := wide / 2
	_slab("bed", PackedVector2Array([Vector2(-w, 0), Vector2(w, 0), Vector2(w * 0.55, 0.16), Vector2(-w * 0.55, 0.16)]),
		absf(z1 - z0), Transform3D(Basis(), Vector3(x, 0, (z0 + z1) / 2)))

func _fence(f: Dictionary) -> void:
	var a := Vector3(f["from"][0], 0, f["from"][1])
	var b := Vector3(f["to"][0], 0, f["to"][1])
	var along := (b - a).normalized()
	var face := Basis(along, Vector3.UP, along.cross(Vector3.UP))
	var tall: float = f["tall"]
	var n := int(a.distance_to(b) / float(f["step"]))
	for i in n:
		var h := tall * _rng.randf_range(0.95, 1.04)
		var w: float = float(f["wide"]) / 2
		if _rng.randf() < 0.02:
			continue  # one is missing here and there
		_slab("picket", PackedVector2Array([Vector2(-w, 0.05), Vector2(w, 0.05), Vector2(w, h - w * 1.3), Vector2(0, h), Vector2(-w, h - w * 1.3)]), 0.02,
			Transform3D(face * Basis(Vector3.BACK, deg_to_rad(_rng.randf_range(-1.5, 1.5))), a + along * (i + 0.5) * float(f["step"])))
	for y: float in [0.28, 0.74]:
		_mesh("rail", _box(Vector3(a.distance_to(b), 0.06, 0.04)), Transform3D(face, (a + b) / 2 + Vector3(0, tall * y, 0) + face.z * 0.03))
	for i in range(0, n + 1, int(f["postEvery"])):
		_mesh("rail", _box(Vector3(0.09, tall * 0.98, 0.09)), Transform3D(face, a + along * i * float(f["step"]) + Vector3(0, tall * 0.49, 0) + face.z * 0.08))

func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m

# A house with its ridge along z. x0..x1, z0 (near)..z1 (far), low = eaves, high = ridge, over = how far the roof hangs over.
func _house(wall: String, roof: String, h: Dictionary) -> void:
	var x0: float = h["x"][0]
	var x1: float = h["x"][1]
	var z0: float = h["z"][0]
	var z1: float = h["z"][1]
	var half := (x1 - x0) / 2
	var mid := Vector3((x0 + x1) / 2, 0, (z0 + z1) / 2)
	var low: float = h["low"]
	var high: float = h["high"]
	_slab(wall, PackedVector2Array([Vector2(-half, 0), Vector2(half, 0), Vector2(half, low), Vector2(0, high), Vector2(-half, low)]), z0 - z1, Transform3D(Basis(), mid))
	var over: float = h["over"]
	var pitch := atan2(high - low, half)
	var slope := (half + over) / cos(pitch)
	for side: float in [-1.0, 1.0]:
		var t := Transform3D(Basis(Vector3.BACK, -side * pitch), Vector3.ZERO)
		t.origin = mid + Vector3(0, high + 0.05, 0) + t.basis * Vector3(side * slope / 2, 0, 0)
		_mesh(roof, _box(Vector3(slope, 0.06, z0 - z1 + over * 2)), t)

func _hut(h: Dictionary) -> void:
	_house("wall", "roof", h)
	var x: float = h["x"][0]
	var z0: float = h["z"][0]
	var z1: float = h["z"][1]
	_block("base", Vector3((x + h["x"][1]) / 2, 0.16, (z0 + z1) / 2), Vector3(h["x"][1] - x + 0.08, 0.32, z0 - z1 + 0.08))
	for w: Array in h["sideWindows"]:  # [near z, far z, bottom, top] in the long wall
		var mid := Vector3(x, (w[2] + w[3]) / 2, (w[0] + w[1]) / 2)
		_block("glass", mid, Vector3(0.04, w[3] - w[2], w[0] - w[1]))
		_frame(mid, Vector3(0, 0, 1), w[0] - w[1], w[3] - w[2])
		for leaf: float in [-1.0, 1.0]:  # shutters, folded back against the wall but not quite
			var wide: float = (w[0] - w[1]) * 0.5
			var t := Transform3D(Basis(Vector3.UP, deg_to_rad(-leaf * 14.0)), Vector3.ZERO)
			t.origin = Vector3(x - 0.02, mid.y, mid.z + leaf * ((w[0] - w[1]) / 2 + 0.06)) + t.basis * Vector3(0, 0, leaf * wide / 2)
			_mesh("door", _box(Vector3(0.035, w[3] - w[2], wide)), t)
	for w: Array in h["frontWindows"]:  # [left x, right x, bottom, top] in the gable
		var mid := Vector3((w[0] + w[1]) / 2, (w[2] + w[3]) / 2, z0)
		_block("glass", mid, Vector3(w[1] - w[0], w[3] - w[2], 0.04))
		_frame(mid, Vector3(1, 0, 0), w[1] - w[0], w[3] - w[2])
	var d: Array = h["door"]
	_block("door", Vector3(x - 0.01, d[2] / 2 + 0.2, (d[0] + d[1]) / 2), Vector3(0.06, d[2], d[0] - d[1]))
	for z: float in [d[0], d[1]]:
		_block("trim", Vector3(x - 0.02, d[2] / 2 + 0.2, z), Vector3(0.1, d[2] + 0.1, 0.1))
	_block("trim", Vector3(x - 0.02, d[2] + 0.24, (d[0] + d[1]) / 2), Vector3(0.1, 0.1, d[0] - d[1] + 0.1))
	_block("bench", Vector3(x - 0.3, 0.1, (d[0] + d[1]) / 2), Vector3(0.6, 0.2, d[0] - d[1] + 0.3))
	for z: float in [z0, z1]:
		_block("trim", Vector3(x, h["low"] / 2, z), Vector3(0.12, h["low"], 0.12))
	var c: Array = h["chimney"]
	_block("chimney", Vector3(c[0], c[2] / 2, c[1]), Vector3(0.42, c[2], 0.42))
	_block("chimney", Vector3(c[0], c[2], c[1]), Vector3(0.52, 0.1, 0.52))
	var b: Array = h["bench"]
	_block("bench", Vector3(x - 0.35, 0.45, (b[0] + b[1]) / 2), Vector3(0.32, 0.05, b[0] - b[1]))
	for z: float in [b[0] - 0.15, b[1] + 0.15]:
		_block("bench", Vector3(x - 0.35, 0.22, z), Vector3(0.26, 0.44, 0.06))

func _frame(at: Vector3, along: Vector3, wide: float, tall: float) -> void:
	var out := Vector3(along.z, 0, along.x) * 0.08 + Vector3.ONE * 0.001
	for s: float in [-1.0, 0.0, 1.0]:
		var t := 0.09 if s != 0.0 else 0.04
		_block("trim", at + along * s * (wide / 2 + (0.03 if s != 0.0 else 0.0)), along * t + Vector3.UP * (tall + 0.14) + out)
	for s: float in [-1.0, 0.35, 1.0]:
		var t := 0.09 if s != 0.35 else 0.04
		_block("trim", at + Vector3.UP * s * (tall / 2 + (0.03 if s != 0.35 else 0.0)), along * (wide + 0.14) + Vector3.UP * t + out)

func _well(w: Dictionary) -> void:
	var at := Vector3(w["at"][0], 0, w["at"][1])
	var turn := Basis(Vector3.UP, deg_to_rad(float(w["yaw"])))
	for i in 5:
		for s: float in [-1.0, 1.0]:
			_mesh("log", _box(Vector3(1.36, 0.15, 0.15)), Transform3D(turn, at + turn * Vector3(0, 0.09 + i * 0.17, s * 0.52)))
			_mesh("log", _box(Vector3(0.15, 0.15, 1.36)), Transform3D(turn, at + turn * Vector3(s * 0.52, 0.15 + i * 0.17, 0)))
	for s: float in [-1.0, 1.0]:
		_mesh("post", _box(Vector3(0.1, 2.0, 0.1)), Transform3D(turn, at + turn * Vector3(s * 0.6, 1.0, 0)))
		var tilt := Basis(Vector3.RIGHT, deg_to_rad(s * 38.0))
		_mesh("wellroof", _box(Vector3(1.7, 0.05, 0.95)), Transform3D(turn * tilt, at + turn * (Vector3(0, 2.32, 0) + tilt * Vector3(0, 0, s * 0.42))))
	_slab("wellroof", PackedVector2Array([Vector2(-0.62, 1.86), Vector2(0.62, 1.86), Vector2(0, 2.33)]), 1.3, Transform3D(turn * Basis(Vector3.UP, PI / 2), at))
	_mesh("log", _box(Vector3(1.2, 0.16, 0.16)), Transform3D(turn, at + turn * Vector3(0, 1.45, 0)))
	_mesh("line", _box(Vector3(0.025, 0.4, 0.025)), Transform3D(turn, at + turn * Vector3(0.05, 1.2, 0)))
	_mesh("bucket", _box(Vector3(0.26, 0.26, 0.26)), Transform3D(turn, at + turn * Vector3(0.05, 0.98, 0.0)))

# Posts at the given spots, the line sags between them, the washing hangs from it: [how far along 0..1 of the whole line, width, height].
func _washing(w: Dictionary) -> void:
	var tall: float = w["tall"]
	var posts: Array = w["posts"]
	for p: Array in posts:
		_block("post", Vector3(p[0], tall / 2, p[1]), Vector3(0.08, tall, 0.08), Vector3(_rng.randf_range(-2, 2), 0, _rng.randf_range(-3, 3)))
		_block("post", Vector3(p[0], tall - 0.1, p[1]), Vector3(0.6, 0.06, 0.06))
	var at := func(k: float) -> Vector3:
		var i := mini(int(k * (posts.size() - 1)), posts.size() - 2)
		var t := k * (posts.size() - 1) - i
		return Vector3(lerpf(posts[i][0], posts[i + 1][0], t), tall - 0.1 - 0.7 * t * (1 - t), lerpf(posts[i][1], posts[i + 1][1], t))
	for i in 40:
		var a: Vector3 = at.call(i / 40.0)
		var b: Vector3 = at.call((i + 1) / 40.0 - 0.0001)
		_mesh("line", _box(Vector3(0.02, 0.02, a.distance_to(b))), Transform3D(Basis.looking_at(b - a), (a + b) / 2))
	for c: Array in w["cloths"]:
		var top: Vector3 = at.call(c[0])
		var ahead: Vector3 = at.call(minf(c[0] + 0.02, 0.9999)) - at.call(c[0] - 0.02)
		ahead.y = 0
		var swing := Basis.looking_at(ahead) * Basis(Vector3.UP, deg_to_rad(float(c[3]))) * Basis(Vector3.BACK, deg_to_rad(_rng.randf_range(3, 9)))
		_mesh("cloth", _box(Vector3(0.02, c[2], c[1])), Transform3D(swing, top - swing.y * float(c[2]) / 2))

func _neighbour(n: Dictionary) -> void:
	_house("farwall", "farroof", n)
	if n.has("window"):
		var w: Array = n["window"]
		_block("farglass", Vector3((w[0] + w[1]) / 2, (w[2] + w[3]) / 2, n["z"][0]), Vector3(w[1] - w[0], w[3] - w[2], 0.06))

func _near_post(p: Dictionary) -> void:
	var at := Vector3(p["at"][0], 0, p["at"][1])
	var tall: float = p["tall"]
	_block("post", at + Vector3(0, tall / 2, 0), Vector3(0.13, tall, 0.13), Vector3(0, 12, -2.5))

# [x, z, height, radius of the crown]: the trunk is real, the crown throws its shadow through many small leaves' worth of holes.
func _tree(t: Array) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.035 * t[2]
	trunk.bottom_radius = 0.045 * t[2]
	trunk.height = t[2] * 0.5
	trunk.radial_segments = 7
	_mesh("bark", trunk, Transform3D(Basis(Vector3.BACK, 0.06), Vector3(t[0], t[2] * 0.25, t[1])))
	for i in 42:
		var v := Vector3(_rng.randfn(), _rng.randfn() * 0.7, _rng.randfn()).normalized() * float(t[3]) * pow(_rng.randf(), 0.4)
		_shadow(Vector3(t[0], t[2] * 0.68, t[1]) + v * Vector3(1, 0.7, 1), Vector3.ONE * t[3] * _rng.randf_range(0.13, 0.26))
