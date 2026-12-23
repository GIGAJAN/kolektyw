# Builds the look of the whole night car park (#861) from what tools/bake_carpark_sample.py and tools/bake_carpark_site.py wrote.
#   godot --headless --path godot -s res://tools/build_carpark_site.gd
# Input : res://data/carpark/site.json (what stands where), <set>.json + .bin (meshes; layout: see tools/bake_cellar_props.py), res://materials/carpark/*.tres
# Output: res://places/carpark/site_look.scn. Every car is a node of its own (named by its id: stage 3 works on them); small things are merged by picture
# and by stretches of CHUNK metres, so the whole lot costs few draw calls.
extends SceneTree

const OUT := "res://places/carpark/site_look.scn"
const DIR := "res://data/carpark/"
const MATS := "res://materials/carpark/"
const CHUNK := 24.0
const AS_IN_SAMPLE := ["garages", "booth", "yard", "puddles"]
const FLAT := ["puddles", "site_puddles", "weeds", "site_ground"]  # throw no shadow
const PLANTS := 4  # rows and columns of textures/photo/growth_cards.png: 0 twigs, 1 dock, 2 grass, 3 low tangle

var _cfg: Dictionary
var _first: Dictionary
var _root := Node3D.new()
var _sets := {}   # set -> {"piece/layer": [positions, normals, uvs, indices]}
var _parts := {}  # node name -> [material, positions, normals, uvs, indices]
var _tris := 0
var _rng := RandomNumberGenerator.new()

func _initialize() -> void:
	_cfg = _json("site")
	_first = _json("sample")
	_root.name = "Look"
	_rng.seed = int(_cfg["seed"])
	_ground()
	for s: String in AS_IN_SAMPLE:
		for key: String in _load_set(s):
			_add(s, key, Transform3D.IDENTITY, s.to_pascal_case())
	_cars()
	var g: Dictionary = _cfg["garages"]
	_add("garages_b", "garages_b/solid", _at(g["at"], float(g["ry"])), "GaragesB")
	for i in (_cfg["puddles"] as Array).size():
		_add("site_puddles", "puddle%d/cut" % i, _at(_cfg["puddles"][i]["at"], 0.0), "SitePuddles")
	for t: Dictionary in _cfg["things"]["list"]:
		_add(t["set"], "%s/solid" % t["piece"], _at(t["at"], float(t["ry"])), _chunk(String(t["set"]).to_pascal_case(), t["at"]))
	_fence()
	_kerbs()
	_weeds()
	for id: String in _parts:
		_mesh(id)
	var scene := PackedScene.new()
	var err := scene.pack(_root)
	if err == OK:
		err = ResourceSaver.save(scene, OUT, ResourceSaver.FLAG_COMPRESS)
	print("CARPARK SITE BUILD %s: %d meshes, %d triangles" % ["OK" if err == OK else "FAIL", _root.get_child_count(), _tris])
	_root.free()
	quit(0 if err == OK else 1)

# ---- what stands where

func _ground() -> void:
	var g: Dictionary = _cfg["ground"]
	for i in int(g["count"][1]):
		for k in int(g["count"][0]):
			var n := "site_ground_%d%d" % [i, k]
			_add("site_ground", n + "/solid", _at([g["corner"][0] + k * g["tile"], g["corner"][1] + i * g["tile"]], 0.0), n.to_pascal_case(), n)

func _cars() -> void:
	for c: Dictionary in _cfg["cars"]["list"]:
		var id := String(c["id"])
		var where := _at(c["at"], float(c["ry"]))
		if bool(c.get("sample", false)):  # baked where it stands in the sample
			var was: Dictionary = _first["cars"][id]
			where = where * _at(was["at"], float(was["ry"])).affine_inverse()
		_add(id, id + "/solid", where, id.to_pascal_case())

# Round the lot this way, a stretch's own +z (the arm of the barbed wire) looks out. The backs of the garages close two pieces of the line.
func _fence() -> void:
	var f: Array = _cfg["lot"]["fence"]
	var gate: Array = _first["fence"]["gate"]
	var b: Dictionary = _cfg["garages"]
	var b_long := 0.0
	for q: Dictionary in b["row"]:
		b_long += float(q["w"]) + 0.07
	var a_z0 := float(_first["garages"]["z0"])
	var a_long := 0.0
	for q: Dictionary in _first["garages"]["row"]:
		a_long += float(q["w"]) + 0.07
	var runs := [[f[2], f[1], f[0], f[1]], [f[0], f[1], f[0], a_z0 - a_long], [f[0], a_z0 + 0.1, f[0], f[3]], [f[0], f[3], gate[0] - 0.05, f[3]], [gate[1] + 0.05, f[3], f[2], f[3]],
		[f[2], f[3], f[2], b["at"][1] + b_long], [f[2], b["at"][1] - 0.1, f[2], f[1]]]
	var last := -1
	for r: Array in runs:
		var from := Vector2(r[0], r[1])
		var to := Vector2(r[2], r[3])
		var n := maxi(roundi(from.distance_to(to) / float(_first["fence"]["span"])), 1)
		var step := from.distance_to(to) / n
		var d := (to - from).normalized()
		for i in n:
			var kind := _rng.randi_range(0, 3)
			if kind == last or (kind == 3 and _rng.randf() < 0.5):  # never the same twice running, the one with a hole less often
				kind = (last + 1) % 3
			last = kind
			var p := from + d * step * i
			var at := Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)) * Basis.from_scale(Vector3(step / 2.5, 1, 1)), Vector3(p.x, 0, p.y))
			for layer: String in ["solid", "cut"]:
				_add("fence_parts", "span%d/%s" % [kind, layer], at, _chunk("Fence" + layer.capitalize(), [p.x, p.y]), "fence" + ("_cut" if layer == "cut" else ""))
	var z := float(f[3])
	var leaf_a := Transform3D(Basis(Vector3.UP, deg_to_rad(47.0)), Vector3(float(gate[0]) + 0.04, 0, z))
	var leaf_b := Transform3D(Basis(Vector3.UP, deg_to_rad(-24.0)) * Basis.from_scale(Vector3(-1, 1, 1)), Vector3(float(gate[1]) - 0.02, 0, z))
	for q: Array in [["leafa", leaf_a], ["leafb", leaf_b], ["posts", Transform3D.IDENTITY]]:
		for layer: String in ["solid", "cut"]:
			if _load_set("fence_parts").has("%s/%s" % [q[0], layer]):
				_add("fence_parts", "%s/%s" % [q[0], layer], q[1], _chunk("Fence" + layer.capitalize(), [5.0, z]), "fence" + ("_cut" if layer == "cut" else ""))

# Single stones end to end; the odd ones (sunk, broken, knocked over) come up now and then, one is missing here and there.
func _kerbs() -> void:
	var last := -1
	for r: Array in _cfg["kerbs"]["runs"]:
		var from := Vector2(r[0], r[1])
		var to := Vector2(r[2], r[3])
		var n := maxi(floori(from.distance_to(to)), 1)
		var d := (to - from).normalized()
		for i in n:
			if n > 6 and _rng.randf() < 0.035:
				continue
			var kind := _rng.randi_range(0, 6)
			if n > 6 and _rng.randf() < 0.07:
				kind = _rng.randi_range(7, 8)
			elif kind == last:
				kind = (kind + 1) % 7
			last = kind
			var p := from + d * (i + _rng.randf_range(-0.01, 0.01))
			_add("kerb", "kerb%d/solid" % kind, Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x) + _rng.randf_range(-0.02, 0.02)), Vector3(p.x, _rng.randf_range(-0.03, 0.01), p.y)), _chunk("Kerb", [p.x, p.y]))

# Dry plants as crossed cards, as in the sample: in the strips, along the fence, at the foot of the garages and in the cracks; never where a car stands or a
# person has to lie, walk in or work.
func _weeds() -> void:
	var q: Dictionary = _cfg["weeds"]
	_rng.seed = int(q["seed"])
	var f: Array = _cfg["lot"]["fence"]
	var strips: Array = _cfg["grass"]["strips"]
	for i in int(q["strips"]):
		var s: Array = strips[0 if _rng.randf() < 0.55 else 1]
		_plant(_rng.randf_range(s[0] + 0.3, s[2] - 0.3), _rng.randf_range(s[1] + 0.3, s[3] - 0.3), _rng.randf_range(0.35, 0.85), [0, 1, 2, 2, 2, 3])
	for i in int(q["fence"]):
		var x := _rng.randf_range(f[0], f[2])
		var z := _rng.randf_range(f[1], f[3])
		match _rng.randi_range(0, 4):
			0, 1: z = f[3] - 0.05
			2: z = f[1] + 0.12
			3: x = f[0] + 0.12
			4: x = f[2] - 0.12
		_plant(x + _rng.randfn(0.0, 0.10), z + _rng.randfn(0.0, 0.10), _rng.randf_range(0.35, 0.85), [0, 1, 2, 2])
	for i in int(q["garages"]):
		var south := _rng.randf() < 0.5
		var z := _rng.randf_range(-9.0, 6.2) if south else _rng.randf_range(-21.9, -6.7)
		_plant(-9.80 if south else 49.86, z, _rng.randf_range(0.25, 0.55), [1, 2, 2, 3])
	for i in int(q["cracks"]):
		var x := _rng.randf_range(-14.0, 49.0)
		if absf(x - 5.0) > 1.8:
			_plant(x, _rng.randf_range(-32.0, 9.3), _rng.randf_range(0.12, 0.26), [2, 3])

func _plant(x: float, z: float, size: float, rows: Array) -> void:
	var turn := _rng.randf() * PI
	var col := _rng.randi_range(0, PLANTS - 1)
	var row: int = rows[_rng.randi_range(0, rows.size() - 1)]
	var tall := size * _rng.randf_range(0.75, 1.15)
	var up := Vector3(_rng.randfn(0.0, 0.06), tall, _rng.randfn(0.0, 0.06))
	if _taken(x, z, size) or absf(x - 5.0) < 2.7 and z > 8.5:
		return
	var id := _chunk("Weeds", [x, z])
	if not _parts.has(id):
		_parts[id] = ["weeds", PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array()]
	var pos: PackedVector3Array = _parts[id][1]
	var nrm: PackedVector3Array = _parts[id][2]
	var uv: PackedVector2Array = _parts[id][3]
	var idx: PackedInt32Array = _parts[id][4]
	var u := float(col) / PLANTS + 0.004
	var v := float(row) / PLANTS + 0.004
	for k in 2:
		var d := Vector3(cos(turn + k * 1.45), 0, sin(turn + k * 1.45)) * size * 0.5
		var p := Vector3(x, -0.01, z)
		var at := pos.size()
		pos.append_array([p - d + up, p + d + up, p + d, p - d])
		uv.append_array([Vector2(u, v), Vector2(u + 0.242, v), Vector2(u + 0.242, v + 0.242), Vector2(u, v + 0.242)])
		for i in 4:
			nrm.append(Vector3.UP)
		idx.append_array([at, at + 1, at + 2, at, at + 2, at + 3])

func _taken(x: float, z: float, size: float) -> bool:
	var sizes := _json("cars")
	for c: Dictionary in _cfg["cars"]["list"]:
		var p := _at(c["at"], float(c["ry"])).affine_inverse() * Vector3(x, 0, z)
		var half := float(sizes[c["id"]]["size"][0]) * 0.5
		var more := float(c["work"]["clear"]) + 0.3 if c.has("work") else 0.0
		if p.x > -half - size * 0.3 and p.x < half + size * 0.3 + more and absf(p.z) < float(sizes[c["id"]]["size"][2]) * 0.5 + size * 0.3 and size > 0.3:
			return true
		if absf(p.x) < half and absf(p.z) < 1.9:
			return true
	for t: Dictionary in _cfg["things"]["list"]:
		if t.has("box"):
			var p := _at(t["at"], float(t["ry"])).affine_inverse() * Vector3(x, 0, z)
			if absf(p.x) < float(t["box"][0]) * 0.5 and absf(p.z) < float(t["box"][2]) * 0.5:
				return true
	return false

# ---- pieces into meshes

func _at(p: Array, ry: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(ry)), Vector3(p[0], 0, p[1]))

func _chunk(title: String, p: Array) -> String:
	return "%s_%d%d" % [title, floori((float(p[0]) + 16.0) / CHUNK), floori((float(p[1]) + 37.0) / CHUNK)]

func _json(title: String) -> Dictionary:
	if not _sets.has("json " + title):
		_sets["json " + title] = JSON.parse_string(FileAccess.get_file_as_string(DIR + title + ".json"))
	return _sets["json " + title]

func _load_set(title: String) -> Dictionary:
	if _sets.has(title):
		return _sets[title]
	var bin := FileAccess.get_file_as_bytes(DIR + title + ".bin")
	var out := {}
	for m: Dictionary in _json(title)["meshes"]:
		var at := int(m["at"])
		var count := int(m["vertices"])
		var pos := PackedVector3Array()
		var nrm := PackedVector3Array()
		var uv := PackedVector2Array()
		for i in count:
			var o := at + i * 14
			pos.append(Vector3(bin.decode_s16(o), bin.decode_s16(o + 2), bin.decode_s16(o + 4)) * 0.0005)
			nrm.append(Vector3(bin.decode_s8(o + 6), bin.decode_s8(o + 7), bin.decode_s8(o + 8)).normalized())
			uv.append(Vector2(bin.decode_u16(o + 10), bin.decode_u16(o + 12)) / 65535.0)
		var from := at + count * 14
		out["%s/%s" % [m["piece"], m["layer"]]] = [pos, nrm, uv, bin.slice(from, from + int(m["corners"]) * 4).to_int32_array()]
	_sets[title] = out
	return out

func _add(title: String, key: String, at: Transform3D, node: String, material := "") -> void:
	var src: Array = _load_set(title)[key]
	if material == "":
		material = title + ("_cut" if key.get_slice("/", 1) == "cut" else "")
	if not _parts.has(node):
		_parts[node] = [material, PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array()]
	var pos: PackedVector3Array = _parts[node][1]  # typed variables, not casts: a cast would append to a copy
	var nrm: PackedVector3Array = _parts[node][2]
	var uv: PackedVector2Array = _parts[node][3]
	var idx: PackedInt32Array = _parts[node][4]
	var first := pos.size()
	var normals := at.basis.inverse().transposed()
	for v: Vector3 in src[0]:
		pos.append(at * v)
	for n: Vector3 in src[1]:
		nrm.append((normals * n).normalized())
	uv.append_array(src[2])
	var tri: PackedInt32Array = src[3]
	var flip := at.basis.determinant() < 0.0
	for i in range(0, tri.size(), 3):
		idx.append(first + tri[i])
		idx.append(first + tri[i + (2 if flip else 1)])
		idx.append(first + tri[i + (1 if flip else 2)])

func _mesh(id: String) -> void:
	var p: Array = _parts[id]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = p[1]
	arrays[Mesh.ARRAY_NORMAL] = p[2]
	arrays[Mesh.ARRAY_TEX_UV] = p[3]
	arrays[Mesh.ARRAY_INDEX] = p[4]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_tris += (p[4] as PackedInt32Array).size() / 3
	var mi := MeshInstance3D.new()
	mi.name = id
	mi.mesh = mesh
	mi.material_override = load(MATS + String(p[0]) + ".tres") as Material
	for f: String in FLAT:
		if String(p[0]).begins_with(f):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mi)
	mi.owner = _root
