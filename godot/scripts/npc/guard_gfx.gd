# Shared builders for the railway guard model (#534): flat-shaded primitives and cached matte materials.
# Port of the helpers at the top of src/raid/guardModel.js (box / cyl / rod / at) and of the
# `sheet` / `cap` / tube surfaces of src/raid/guardJacket.js.
# The model is built in the JS frame: +Z is forward, +Y up. RailwayGuard turns the whole thing 180 degrees once.
class_name GuardGfx
extends RefCounted

static var _mats := {}
static var _geos := {}

## Stops drawing every mesh under `node` farther than `end` metres (+ `margin` of hysteresis), with the renderer's own switch,
## like the map zones: nothing is hidden or paused, so brains and lights keep running (#594). end 0 = no limit.
static func set_draw_range(node: Node, end: float, margin: float) -> void:
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.visibility_range_end = end
		mi.visibility_range_end_margin = margin

## One matte StandardMaterial3D per colour, shared by every guard (roughness 1, no specular shine).
static func mat(color: Color, double_sided := false) -> StandardMaterial3D:
	var key := color.to_html(false) + ("d" if double_sided else "")
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 1.0
		m.metallic_specular = 0.0
		if double_sided:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]

## Glass of the torch: own material per guard because it switches on and off (unshaded: a fake glow).
static func glow_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

# De-indexes a primitive and gives every triangle its own normal: the faceted look of the JS
# flat-shaded Lambert material (Godot's primitives are smooth-shaded round the cylinder).
static func _flat(src: Mesh) -> ArrayMesh:
	var arr := src.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	for i in range(0, idx.size(), 3):
		var a := v[idx[i]]
		var b := v[idx[i + 1]]
		var c := v[idx[i + 2]]
		var smooth := nrm[idx[i]] + nrm[idx[i + 1]] + nrm[idx[i + 2]]
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-14:
			n = smooth
		elif n.dot(smooth) < 0.0:
			n = -n
		n = n.normalized()
		ov.push_back(a)
		ov.push_back(b)
		ov.push_back(c)
		on.push_back(n)
		on.push_back(n)
		on.push_back(n)
	var out := ArrayMesh.new()
	var a2 := []
	a2.resize(Mesh.ARRAY_MAX)
	a2[Mesh.ARRAY_VERTEX] = ov
	a2[Mesh.ARRAY_NORMAL] = on
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
	return out

static func _inst(mesh: Mesh, color: Color, double_sided := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color, double_sided)
	return mi

# Flat copies of the primitives are cached by their numbers: the same box is one mesh in every guard.
static func box(w: float, h: float, d: float, color: Color) -> MeshInstance3D:
	var key := "b%.4f,%.4f,%.4f" % [w, h, d]
	if not _geos.has(key):
		var m := BoxMesh.new()
		m.size = Vector3(w, h, d)
		_geos[key] = _flat(m)
	return _inst(_geos[key], color)

# A cylinder standing along Y, r_top at +Y (like THREE.CylinderGeometry).
static func cyl(r_top: float, r_bot: float, h: float, color: Color, seg := 8) -> MeshInstance3D:
	var key := "c%.4f,%.4f,%.4f,%d" % [r_top, r_bot, h, seg]
	if not _geos.has(key):
		var m := CylinderMesh.new()
		m.top_radius = r_top
		m.bottom_radius = r_bot
		m.height = h
		m.radial_segments = seg
		m.rings = 1
		_geos[key] = _flat(m)
	return _inst(_geos[key], color)

# A cylinder lying along Z, r_front at the +Z end.
static func rod(r_front: float, r_back: float, length: float, color: Color, seg := 8) -> MeshInstance3D:
	var m := cyl(r_front, r_back, length, color, seg)
	m.rotation.x = PI / 2.0
	return m

static func ball(r: float, color: Color, w := 8, h := 6) -> MeshInstance3D:
	var key := "s%.4f,%d,%d" % [r, w, h]
	if not _geos.has(key):
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = w
		m.rings = h
		_geos[key] = _flat(m)
	return _inst(_geos[key], color)

# A ring in the XY plane (axis along Z) like THREE.TorusGeometry(R, tube, tubeSeg, ringSeg).
static func torus(big_r: float, tube_r: float, tube_seg: int, ring_seg: int, color: Color) -> MeshInstance3D:
	var key := "t%.4f,%.4f,%d,%d" % [big_r, tube_r, tube_seg, ring_seg]
	if not _geos.has(key):
		var t := TorusMesh.new()
		t.inner_radius = big_r - tube_r
		t.outer_radius = big_r + tube_r
		t.rings = ring_seg
		t.ring_segments = tube_seg
		_geos[key] = _flat(t)
	var m := _inst(_geos[key], color)
	m.rotation.x = PI / 2.0
	return m

static func at(n: Node3D, x: float, y: float, z: float) -> Node3D:
	n.position = Vector3(x, y, z)
	return n

## A limb that swings from its top end: the mesh hangs below an empty pivot.
static func limb(radius: float, length: float, color: Color) -> Node3D:
	var pivot := Node3D.new()
	var m := cyl(radius, radius * 0.88, length, color, 8)
	m.position.y = -length / 2.0
	pivot.add_child(m)
	return pivot

# --- surfaces (the jacket) ---------------------------------------------------

# Builds a flat-shaded mesh from triangles given the JS way (counter-clockwise seen from outside);
# Godot wants them clockwise, so the order is flipped here and the normal taken from the JS order.
static func tri_mesh(pts: Array, tris: Array, color: Color, double_sided := false) -> MeshInstance3D:
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	for i in range(0, tris.size(), 3):
		var a: Vector3 = pts[tris[i]]
		var b: Vector3 = pts[tris[i + 1]]
		var c: Vector3 = pts[tris[i + 2]]
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-14:
			continue
		n = n.normalized()
		ov.push_back(a)
		ov.push_back(c)
		ov.push_back(b)
		on.push_back(n)
		on.push_back(n)
		on.push_back(n)
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = ov
	arrays[Mesh.ARRAY_NORMAL] = on
	if ov.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _inst(mesh, color, double_sided)

## A grid surface: fn(u, y) -> Vector3 for u in 0..1 (round the trunk) and y from rows_y (up).
static func sheet(cols: int, rows_y: Array, fn: Callable, color: Color, double_sided := false) -> MeshInstance3D:
	var pts := []
	for r in rows_y.size():
		for c in cols + 1:
			pts.append(fn.call(float(c) / cols, rows_y[r]))
	var tris := []
	for r in rows_y.size() - 1:
		for c in cols:
			var a: int = r * (cols + 1) + c
			var up: int = a + cols + 1
			tris.append_array([a, a + 1, up, a + 1, up + 1, up])
	return tri_mesh(pts, tris, color, double_sided)

## A flat lid closing a ring of points (top of the shoulders, bottom of the trunk).
static func lid(ring: Array, centre: Vector3, color: Color, up: bool) -> MeshInstance3D:
	var pts := [centre]
	pts.append_array(ring)
	var n := ring.size()
	var tris := []
	for i in range(1, n + 1):
		var nx := 1 if i == n else i + 1
		tris.append_array([0, i, nx] if up else [0, nx, i])
	return tri_mesh(pts, tris, color)

## A round tube along a Catmull-Rom curve through `points` (like THREE.TubeGeometry on a CatmullRomCurve3).
static func tube(points: Array, tubular: int, radius: float, radial: int, color: Color) -> MeshInstance3D:
	var segs := points.size() - 1
	var centres := []
	for i in tubular + 1:
		var t := float(i) / tubular * segs
		var k := mini(int(t), segs - 1)
		var p0: Vector3 = points[maxi(k - 1, 0)]
		var p1: Vector3 = points[k]
		var p2: Vector3 = points[k + 1]
		var p3: Vector3 = points[mini(k + 2, segs)]
		centres.append(p1.cubic_interpolate(p2, p0, p3, t - k))
	var pts := []
	for i in centres.size():
		var tg: Vector3 = (centres[mini(i + 1, centres.size() - 1)] - centres[maxi(i - 1, 0)]).normalized()
		var ref := Vector3.BACK if absf(tg.z) < 0.9 else Vector3.RIGHT
		var nrm := tg.cross(ref).normalized()
		var bin := tg.cross(nrm)
		for j in radial:
			var ang := TAU * j / radial
			pts.append(centres[i] + (nrm * cos(ang) + bin * sin(ang)) * radius)
	var tris := []
	for i in tubular:
		for j in radial:
			var a: int = i * radial + j
			var b: int = i * radial + (j + 1) % radial
			var c: int = (i + 1) * radial + j
			var d: int = (i + 1) * radial + (j + 1) % radial
			tris.append_array([a, c, b, b, c, d])
	# Make every triangle face away from the middle of its ring.
	for i in range(0, tris.size(), 3):
		var ia: int = tris[i]
		var ctr: Vector3 = centres[ia / radial]
		var a2: Vector3 = pts[tris[i]]
		var b2: Vector3 = pts[tris[i + 1]]
		var c2: Vector3 = pts[tris[i + 2]]
		if (b2 - a2).cross(c2 - a2).dot((a2 + b2 + c2) / 3.0 - ctr) < 0.0:
			var tmp: int = tris[i + 1]
			tris[i + 1] = tris[i + 2]
			tris[i + 2] = tmp
	return tri_mesh(pts, tris, color)
