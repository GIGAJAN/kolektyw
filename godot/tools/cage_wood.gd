# Builds the cellar's cage wood (#659): board fronts with real gaps, partitions and doors, ONE mesh per panel.
# Used by build_cellar.gd; the numbers are in data/cellar/layout.json, "cage_wood" (its _comment explains the lists).
# The same lists are painted by bake_cellar_cages.py, so every board lies exactly on its own place in the picture.
extends RefCounted

# How much light each side keeps (vertex colour): board edges and backs are dark, or thin gaps would glow.
const FRONT := Color(1, 1, 1)
const EDGE := Color(0.36, 0.36, 0.36)
const BACK := Color(0.45, 0.45, 0.45)
const FACES := {"e": Vector3.RIGHT, "w": Vector3.LEFT, "n": Vector3.FORWARD, "s": Vector3.BACK}

var _st: SurfaceTool
var _origin: Vector3
var _right: Vector3
var _normal: Vector3
var _ppm: float
var _atlas: Vector2
var _pic: Rect2
var _roll := Transform2D.IDENTITY

func build(p: Dictionary, conf: Dictionary) -> ArrayMesh:
	_ppm = float(conf["px_per_m"])
	_atlas = Vector2(conf["atlas"][0], conf["atlas"][1])
	_origin = Vector3(p["at"][0], p["at"][1], p["at"][2])
	_normal = FACES[p["face"]]
	_right = Vector3.UP.cross(_normal)
	_pic = Rect2(p["pic"][0], p["pic"][1], p["pic"][2], p["pic"][3])
	_roll = Transform2D.IDENTITY
	if p.has("roll"):  # a sagging door: degrees, and the point (its last good hinge) it hangs from
		var hinge := Vector2(p["roll"][1], p["roll"][2])
		_roll = Transform2D(deg_to_rad(float(p["roll"][0])), hinge) * Transform2D(0.0, -hinge)
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for kind in ["boards", "beams", "sheets", "metal"]:
		for b in p.get(kind, []):
			_slab(_points(b as Array), float(b[0]), float(b[1]))
	var strip := 0
	for b in p.get("rails", []):  # behind the boards: grain from the strips at the bottom of the picture
		var s: Array = conf["strips"][strip % (conf["strips"] as Array).size()]
		strip += 1
		_rail(_points(b as Array), float(b[0]), float(b[1]), Vector2(s[0], s[1]))
	for l in p.get("locks", []):
		_lock(l as Array, conf["locks"][int(l[4])] as Array)
	if p.has("clad"):
		_clad(p["clad"] as Dictionary)
	return _st.commit()

func _points(b: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(2, b.size(), 2):
		out.append(Vector2(b[i], b[i + 1]))
	var area := 0.0
	for i in out.size():
		area += out[i].cross(out[(i + 1) % out.size()])
	if area < 0.0:  # always counter-clockwise, so the edges know which way is out
		out.reverse()
	return out

func _at(q: Vector2, d: float) -> Vector3:
	var r := _roll * q
	return _origin + _right * r.x + Vector3.UP * r.y - _normal * d

func _uv(q: Vector2) -> Vector2:
	return Vector2(_pic.position.x + q.x * _ppm, _pic.end.y - q.y * _ppm) / _atlas

func _tri(v: Array, uv: Array, n: Vector3, c: Color) -> void:
	var a := v[0] as Vector3
	var order := [0, 1, 2] if ((v[1] as Vector3) - a).cross((v[2] as Vector3) - a).dot(n) < 0.0 else [0, 2, 1]
	for i in order:
		_st.set_normal(n)
		_st.set_color(c)
		_st.set_uv(uv[i])
		_st.add_vertex(v[i])

# A flat piece cut to any outline, from depth d0 to d1 behind the panel's plane (minus = sticks out of it).
func _slab(q: PackedVector2Array, d0: float, d1: float, uvs := PackedVector2Array()) -> void:
	var own := not uvs.is_empty()
	var tri := Geometry2D.triangulate_polygon(q)
	if tri.is_empty():
		push_error("cage wood: bad outline %s" % q)
	for i in range(0, tri.size(), 3):
		var f := []
		var k := []
		var t := []
		for j in 3:
			var at := tri[i + j]
			f.append(_at(q[at], d0))
			k.append(_at(q[at], d1))
			t.append(uvs[at] if own else _uv(q[at]))
		_tri(f, t, _normal, FRONT)
		_tri(k, t, -_normal, BACK)
	for i in q.size():
		var a := q[i]
		var b := q[(i + 1) % q.size()]
		var away := _roll.basis_xform(Vector2(b.y - a.y, a.x - b.x)).normalized()
		var n := (_right * away.x + Vector3.UP * away.y).normalized()
		# the edge shows the wood just inside it
		var ta := uvs[i] if own else _uv(a)
		var tb := uvs[(i + 1) % q.size()] if own else _uv(b)
		var into := Vector2(-away.x, away.y) * absf(d1 - d0) * _ppm / _atlas
		var v := [_at(a, d0), _at(b, d0), _at(b, d1), _at(a, d1)]
		var t := [ta, tb, tb + into, ta + into]
		_tri([v[0], v[1], v[2]], [t[0], t[1], t[2]], n, EDGE)
		_tri([v[0], v[2], v[3]], [t[0], t[2], t[3]], n, EDGE)

func _rail(q: PackedVector2Array, d0: float, d1: float, strip: Vector2) -> void:
	var box := Rect2(q[0], Vector2.ZERO)
	for e in q:
		box = box.expand(e)
	var upright := box.size.y > box.size.x
	var uvs := PackedVector2Array()
	for e in q:
		var r := e - box.position
		uvs.append((strip + (Vector2(r.y, r.x) if upright else r) * _ppm) / _atlas)
	_slab(q, d0, d1, uvs)

# A hanging padlock: [u, y of the staple, size, lean in degrees, which picture]
func _lock(l: Array, pic: Array) -> void:
	var s := float(l[2])
	var turn := Transform2D(deg_to_rad(float(l[3])), Vector2(l[0], l[1]))
	var round_body := int(l[4]) == 1
	var body := PackedVector2Array([Vector2(-0.5, -1.35), Vector2(0.5, -1.35), Vector2(0.5, -0.45), Vector2(-0.5, -0.45)])
	if round_body:
		body = PackedVector2Array([Vector2(-0.3, -1.45), Vector2(0.3, -1.45), Vector2(0.55, -1.1), Vector2(0.55, -0.7), Vector2(0.38, -0.45), Vector2(-0.38, -0.45), Vector2(-0.55, -0.7), Vector2(-0.55, -1.1)])
	var arch := [[-0.36, -0.5, -0.22, 0.1], [0.22, -0.5, 0.36, 0.1], [-0.36, 0.06, 0.36, 0.2]]
	var parts := [[body, -0.036, -0.012]]
	for a in arch:
		parts.append([PackedVector2Array([Vector2(a[0], a[1]), Vector2(a[2], a[1]), Vector2(a[2], a[3]), Vector2(a[0], a[3])]), -0.027, -0.019])
	for part in parts:
		var q := PackedVector2Array()
		var uvs := PackedVector2Array()
		for e in part[0]:
			q.append(turn * (e * s))
			uvs.append(Vector2(float(pic[0]) + (e.x + 0.6) / 1.2 * float(pic[2]), float(pic[1]) + (0.25 - e.y) / 1.75 * float(pic[3])) / _atlas)
		_slab(q, part[1], part[2], uvs)

# A thin sheet nailed over the boards, knocked about: "dents" = [u, y, radius, depth (minus = bulges out)].
func _clad(c: Dictionary) -> void:
	var nx := int(c["grid"][0])
	var ny := int(c["grid"][1])
	var box := Rect2(c["box"][0], c["box"][1], float(c["box"][2]) - float(c["box"][0]), float(c["box"][3]) - float(c["box"][1]))
	for i in nx:
		for j in ny:
			var q := []
			var v := []
			var t := []
			for o in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var e: Vector2 = box.position + Vector2(i + o.x, j + o.y) / Vector2(nx, ny) * box.size
				var d := float(c["d"])
				for dent in c["dents"]:
					d += float(dent[3]) * smoothstep(float(dent[2]), 0.0, e.distance_to(Vector2(dent[0], dent[1])))
				q.append(e)
				v.append(_at(e, d))
				t.append(_uv(e))
			for k in ([[0, 1, 2], [0, 2, 3]] if (i + j) % 2 == 0 else [[0, 1, 3], [1, 2, 3]]):
				var n := ((v[k[1]] as Vector3) - (v[k[0]] as Vector3)).cross((v[k[2]] as Vector3) - (v[k[0]] as Vector3)).normalized()
				if n.dot(_normal) < 0.0:
					n = -n
				_tri([v[k[0]], v[k[1]], v[k[2]]], [t[k[0]], t[k[1]], t[k[2]]], n, FRONT)
