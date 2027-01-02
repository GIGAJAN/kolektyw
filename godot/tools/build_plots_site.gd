# Builds the look of the whole allotment garden (#828) from what tools/bake_plots_sample.py and tools/bake_plots_site.py wrote.
#   godot --headless --path godot -s res://tools/build_plots_site.gd
# Input : res://data/plots/site.json (things), site_layout.json (small pieces), <set>.json + .bin (meshes; layout: see tools/bake_cellar_props.py)
# Output: res://places/plots/site_look.scn. Everything is merged by picture and by quarter of the garden, so the whole of it costs few draw calls.
extends SceneTree

const OUT := "res://places/plots/site_look.scn"
const DIR := "res://data/plots/"
const MATS := "res://materials/plots/"
const WoodLine := preload("res://scripts/outdoor/wood_line.gd")

var _cfg: Dictionary
var _root: Node3D
var _sets := {}    # set -> {"piece/layer": [positions, normals, uvs, indices]}
var _parts := {}   # "material|quarter" -> [positions, normals, uvs, colours, indices]
var _tris := 0
var _sheds := []

func _initialize() -> void:
	_cfg = _json("site")
	_in_a_shed(0.0, 0.0)  # reads what must stay clear
	_root = Node3D.new()
	_root.name = "Look"
	for t: Dictionary in _cfg["things"]:
		if String(t["set"]) != "" and (t.has("body") or not _in_a_shed(t["at"][0], t["at"][1])):
			_thing(t)
	for p: Dictionary in _json("site_layout")["pieces"]:
		if not _in_a_shed(p["at"][0], p["at"][2]):
			_piece(p)
	for key: String in _parts:
		_mesh(key)
	_ground()
	_skirt()
	_puddles()
	var scene := PackedScene.new()
	var err := scene.pack(_root)
	if err == OK:
		err = ResourceSaver.save(scene, OUT, ResourceSaver.FLAG_COMPRESS)
	print("PLOTS SITE BUILD %s: %d meshes, %d triangles" % ["OK" if err == OK else "FAIL", _root.get_child_count(), _tris])
	_root.free()
	quit(0 if err == OK else 1)

func _json(title: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DIR + title + ".json"))

# The two working sheds (#832) and the watchman's hut (#833) stand on what was a plot: no grass, bean poles or plot boards through their floors.
func _in_a_shed(x: float, z: float) -> bool:
	if _sheds.is_empty():
		var all := _json("sheds")
		_sheds = [all["stove"], all["bench"], _json("guardhouse")]
		_sheds.append_array(_json("build")["sheds"])  # and those you put up yourself (#834): the ruin has its own nettles
	for r: Array in _sheds[0]["anvil"]["clear"]:  # room to work round the anvil (#1049)
		if _within(r, x, z):
			return true
	for s: Dictionary in _sheds:
		var p := Vector2(x - float(s["at"][0]), z - float(s["at"][1])).rotated(deg_to_rad(float(s["ry"])))
		if absf(p.x) < float(s["clear"]["half"][0]) and absf(p.y - float(s["clear"].get("z", 0.0))) < float(s["clear"]["half"][1]):
			return true
	return false

func _within(r: Array, x: float, z: float) -> bool:
	return x > float(r[0]) and x < float(r[2]) and z > float(r[1]) and z < float(r[3])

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

# A big thing of site.json. sample = the accepted sample's set as it stands, only shifted.
func _thing(t: Dictionary) -> void:
	var own := bool(t.get("sample", false))
	var s := float(t.get("scale", 1.0))
	var basis := Basis(Vector3.UP, deg_to_rad(float(t.get("ry", 0.0)))).scaled(Vector3(s, s, s))
	if bool(t.get("flip", false)):
		basis = basis * Basis.from_scale(Vector3(-1, 1, 1))
	var tilt: Array = t.get("tilt", [0.0, 0.0])  # degrees round x and z, before it is turned
	basis = basis * Basis(Vector3.RIGHT, deg_to_rad(float(tilt[0]))) * Basis(Vector3.BACK, deg_to_rad(float(tilt[1])))
	var at := Transform3D(basis, Vector3(t["at"][0], float(t.get("y", 0.0)), t["at"][1]))
	var title := String(t["set"]) if own else "site_" + String(t["set"])
	for key: String in _load_set(title):
		if own or key.get_slice("/", 0) == String(t["piece"]):
			_add(title, key, at, float(t.get("tint", 1.0)), false)

func _piece(p: Dictionary) -> void:
	var s := float(p["scale"])
	var turn := Basis(Vector3.UP, deg_to_rad(float(p["ry"]))) * Basis(Vector3.BACK, deg_to_rad(float(p["rz"])))
	var size := Vector3(s * float(p["stretch"]) * (-1.0 if p["flip"] else 1.0), s, s)
	var at := Transform3D(turn * Basis.from_scale(size), Vector3(p["at"][0], p["at"][1], p["at"][2]))
	for key: String in _load_set(String(p["set"])):
		if key.get_slice("/", 0) == String(p["piece"]):
			_add(String(p["set"]), key, at, float(p["tint"]), bool(p["sway"]))

func _add(title: String, key: String, at: Transform3D, tint: float, sway: bool) -> void:
	var src: Array = _load_set(title)[key]
	var mat := title + ("_cut" if key.get_slice("/", 1) == "cut" else "")
	var quarter := Vector2i(int(at.origin.x > 0.0), int(at.origin.z > 0.0))
	if at.origin.z > 50.0:  # along the road inside the wood (#1189) piece by piece, as its trees: not drawn while it lies behind you
		quarter = Vector2i(0, 2)
		for z: float in _cfg["edge"]["more"]["wood"]["parts"]:
			quarter.y += int(at.origin.z > z)
	var id := "%s|%d%d" % [mat, quarter.x, quarter.y]
	if not _parts.has(id):
		_parts[id] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	var pos: PackedVector3Array = _parts[id][0]  # typed variables, not casts: a cast would append to a copy
	var nrm: PackedVector3Array = _parts[id][1]
	var uv: PackedVector2Array = _parts[id][2]
	var col: PackedColorArray = _parts[id][3]
	var idx: PackedInt32Array = _parts[id][4]
	var first := pos.size()
	var normals := at.basis.inverse().transposed()
	for v: Vector3 in src[0]:
		var p := at * v
		pos.append(_swayed(p) if sway else p)
		col.append(Color(tint, tint, tint))
	for n: Vector3 in src[1]:
		nrm.append((normals * n).normalized())
	uv.append_array(src[2])
	var tri: PackedInt32Array = src[3]
	var mirrored := at.basis.determinant() < 0.0
	for i in range(0, tri.size(), 3):
		if title == "yard":  # the accepted sample's beds: their boards and weeds at the end where the anvil stands now
			var mid := (pos[first + tri[i]] + pos[first + tri[i + 1]] + pos[first + tri[i + 2]]) / 3.0
			if mid.y < 1.3 and _sheds[0]["anvil"]["clear"].any(func(r: Array) -> bool: return _within(r, mid.x, mid.z)):
				continue
		idx.append(first + tri[i])
		idx.append(first + tri[i + (2 if mirrored else 1)])
		idx.append(first + tri[i + (1 if mirrored else 2)])

# The fence leans in and out in long slow waves, by where it stands: no two stretches of it look the same.
func _swayed(p: Vector3) -> Vector3:
	var half: Array = _cfg["fence"]["half"]
	var gate: Array = _cfg["fence"]["gate"]
	var off_x := absf(absf(p.x) - float(half[0]))
	var off_z := absf(absf(p.z) - float(half[1]))
	var tied := maxf(off_x, off_z)  # at the corners and the gate posts it stands where it is tied
	if p.z > 0.0 and off_z < off_x:
		tied = minf(tied, maxf(absf(p.x - float(gate[0])) - float(gate[1]) * 0.5, 0.0))
	var k := float(_cfg["fence"]["sway"]) * p.y / 1.6 * minf(tied / 2.5, 1.0)
	var s := p.x + p.z
	var lean := k * (sin(s * 0.47 + 1.0) + 0.7 * sin(s * 1.13) + 0.5 * sin(s * 0.19 + 2.0))
	var low := 0.05 * p.y * minf(tied, 1.0) * sin(s * 0.61 + 0.4)
	if off_x < off_z:
		return p + Vector3(lean, -absf(low), 0)
	return p + Vector3(0, -absf(low), lean)

func _mesh(key: String) -> void:
	var a: Array = _parts[key]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = a[0]
	arrays[Mesh.ARRAY_NORMAL] = a[1]
	arrays[Mesh.ARRAY_TEX_UV] = a[2]
	arrays[Mesh.ARRAY_COLOR] = a[3]
	arrays[Mesh.ARRAY_INDEX] = a[4]
	_node(key.replace("|", "_").to_pascal_case(), arrays, _material(key.get_slice("|", 0)), true)

var _made := {}

# The sample's materials; the site's own sets take the same two kinds with their own picture, plus a tint per piece.
func _material(title: String) -> Material:
	if _made.has(title):
		return _made[title]
	var mat: Material
	if title.begins_with("site_ground") or title.begins_with("site_strip") or title.begins_with("site_skirt"):
		mat = (load(MATS + "ground.tres") as ShaderMaterial).duplicate()
		(mat as ShaderMaterial).set_shader_parameter("tex", load(MATS + title + ".png"))
	elif title.begins_with("site_puddles"):
		mat = ShaderMaterial.new()
		(mat as ShaderMaterial).shader = load("res://shaders/plots_puddle.gdshader")
		(mat as ShaderMaterial).set_shader_parameter("tex", load(MATS + title + ".png"))
		(mat as ShaderMaterial).set_shader_parameter("glow", float(_cfg["night"]["puddle"]))  # still water gives the sky back (#949)
		var look: Dictionary = _cfg["water_look"]
		(mat as ShaderMaterial).set_shader_parameter("sky", float(look["sky"]))
		(mat as ShaderMaterial).set_shader_parameter("gaps", float(look["gaps"]))
		(mat as ShaderMaterial).set_shader_parameter("tops", Vector2(look["tops"][0], look["tops"][1]))
	elif title.ends_with("_cut"):
		mat = load(MATS + title + ".tres") if not title.begins_with("site_") else (load(MATS + "fence_cut.tres") as ShaderMaterial).duplicate()
		if title.begins_with("site_"):
			(mat as ShaderMaterial).set_shader_parameter("tex", load(MATS + title.trim_suffix("_cut") + ".png"))
	else:
		mat = load(MATS + title + ".tres") if not title.begins_with("site_") else (load(MATS + "shed.tres") as StandardMaterial3D).duplicate()
		if title.begins_with("site_"):
			(mat as StandardMaterial3D).albedo_texture = load(MATS + title + ".png")
			(mat as StandardMaterial3D).vertex_color_use_as_albedo = true
	_made[title] = mat
	return mat

func _node(title: String, arrays: Array, mat: Material, shadow: bool, at := Vector3.ZERO) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_tris += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arrays[Mesh.ARRAY_INDEX] != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	var mi := MeshInstance3D.new()
	mi.name = title
	mi.mesh = mesh
	mi.position = at
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not ["Skirt", "Strip", "FarG", "Under"].any(func(s: String) -> bool: return title.begins_with(s)):  # the coarse ground stays under what is not drawn
		mi.visibility_range_end = WoodLine.seen_to(_cfg["edge"]["more"]["wood"], mi.transform * mi.get_aabb())
	_root.add_child(mi)
	mi.owner = _root

# Where each fine tile lies: the grid of the garden, then those along the road outside the gate (#1189).
func _tiles() -> Dictionary:
	var g: Dictionary = _cfg["ground"]
	var size := Vector2.ONE * float(g["tile"])
	var out := {}
	for i in int(g["count"][1]):
		for k in int(g["count"][0]):
			out["ground_%d%d" % [i, k]] = Rect2(Vector2(g["corner"][0], g["corner"][1]) + Vector2(k, i) * size, size)
	for i in (g["more"] as Array).size():
		out["ground_m%d" % i] = Rect2(Vector2(g["more"][i][0], g["more"][i][1]), size)
	return out

func _ground() -> void:
	var tiles := _tiles()
	for title: String in tiles:
		var s: Array = _load_set("site_ground")[title + "/solid"]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s[0]
		arrays[Mesh.ARRAY_NORMAL] = s[1]
		arrays[Mesh.ARRAY_TEX_UV] = s[2]
		arrays[Mesh.ARRAY_INDEX] = s[3]
		var mid: Vector2 = (tiles[title] as Rect2).get_center()
		_node(title.to_pascal_case(), arrays, _material("site_" + title), false, Vector3(mid.x, 0, mid.y))

# The coarse picture round the tiles, and beyond it only fog, dark and the wood: the same picture stretched wide.
func _skirt() -> void:
	var g: Dictionary = _cfg["ground"]
	var k: Array = g["skirt"]
	var near := Rect2(k[0], k[1], k[2], k[2])
	var strips := {}
	for i in (g["strip"] as Array).size():
		strips["strip_%d" % i] = Rect2(Vector2(g["strip"][i][0], g["strip"][i][1]), Vector2.ONE * float(g["strip_size"]))
		_flat_part("strip_%d" % i, strips["strip_%d" % i], _tiles().values())
	var far := near.grow((float(g["far"]) - near.size.x) * 0.5)
	for i in 4:
		var half := near.size * 0.5
		var part := Rect2(near.position + Vector2(i % 2, i / 2) * half, half)
		var title := "skirt_%d%d" % [i / 2, i % 2]
		_flat_part(title, part, _tiles().values() + strips.values())
	# Beyond the pictures there is only the black floor of the wood: the outer strip of the picture, stretched. The whole picture stretched is as pale as the
	# garden, and showed as a pale bar between the trees (#1189).
	var floor_of_wood := Rect2(0.01, 0.01, 0.1, 0.1)
	_ring("FarGround", near, far, strips.values(), func(p: Vector2) -> Vector2: return floor_of_wood.position + (p - far.position) / far.size * floor_of_wood.size)
	_underlay()

# One flat sheet a little under all the ground: two meshes that share an edge can still leave a single pixel open between them, and the pale sky must not
# show in it (#1189). Heights that differ are a fault of tile_mesh() in tools/plots_site_ground.py (test/plots_site_test.gd _seams), not covered here.
func _underlay() -> void:
	var g: Dictionary = _cfg["ground"]
	var all := Rect2(g["skirt"][0], g["skirt"][1], g["skirt"][2], g["skirt"][2])
	for b: Array in g["beyond"]:
		all = all.merge(Rect2(b[0], b[1], b[2], b[3]))
	_flat("Underlay", [all.position, Vector2(all.end.x, all.position.y), all.end, all.position, all.end, Vector2(all.position.x, all.end.y)],
		func(p: Vector2) -> Vector2: return (p - all.position) / all.size, "site_skirt_00", -0.3)

func _flat_part(title: String, part: Rect2, finer: Array) -> void:
	var pts := []
	for r: Rect2 in _round(part, finer):
		pts.append_array([r.position, Vector2(r.end.x, r.position.y), r.end, r.position, r.end, Vector2(r.position.x, r.end.y)])
	_flat(title.to_pascal_case(), pts, func(p: Vector2) -> Vector2: return (p - part.position) / part.size, "site_" + title, -0.012)

# What is left of a rectangle when all the finer pictures are cut out of it.
func _round(part: Rect2, finer: Array) -> Array[Rect2]:
	var left: Array[Rect2] = [part]
	for t: Rect2 in finer:
		var next: Array[Rect2] = []
		for r in left:
			var h := r.intersection(t)
			if not h.has_area():
				next.append(r)
				continue
			for q: Rect2 in [Rect2(r.position, Vector2(r.size.x, h.position.y - r.position.y)), Rect2(Vector2(r.position.x, h.end.y), Vector2(r.size.x, r.end.y - h.end.y)),
					Rect2(Vector2(r.position.x, h.position.y), Vector2(h.position.x - r.position.x, h.size.y)), Rect2(Vector2(h.end.x, h.position.y), Vector2(r.end.x - h.end.x, h.size.y))]:
				if q.size.x > 0.01 and q.size.y > 0.01:
					next.append(q)
		left = next
	return left

func _ring(title: String, inner: Rect2, outer: Rect2, finer: Array, uv_of: Callable) -> void:
	var pts := []
	for r in _round(outer, [inner] + finer):
		pts.append_array([r.position, Vector2(r.end.x, r.position.y), r.end, r.position, r.end, Vector2(r.position.x, r.end.y)])
	_flat(title, pts, uv_of, "site_skirt_00", -0.012)

func _flat(title: String, pts: Array, uv_of: Callable, mat: String, y: float) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	for p: Vector2 in pts:
		v.append(Vector3(p.x, y, p.y))
		n.append(Vector3.UP)
		uv.append(uv_of.call(p))
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	_node(title, arrays, _material(mat), false)

const PUDDLES := 16  # in one picture (tools/plots_site_ground.py)

func _puddles() -> void:
	for first in range(0, (_cfg["puddles"] as Array).size(), PUDDLES):
		var all: Array = (_cfg["puddles"] as Array).slice(first, first + PUDDLES)
		var sheet := "" if first == 0 else str(first / PUDDLES + 1)
		for far: bool in [false, true]:  # those in the wood are a mesh of their own: the title screen mirrors the node Puddles, and one of them showed there
			if all.any(func(q: Dictionary) -> bool: return (float(q["at"][1]) > 50.0) == far):
				_puddle_sheet(all, sheet, far)

func _puddle_sheet(all: Array, sheet: String, far: bool) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	const ROW := 4  # so many to a row and a column of the picture
	for i in all.size():
		if (float(all[i]["at"][1]) > 50.0) != far:
			continue
		var turn := deg_to_rad(float(all[i].get("ry", 0.0)))
		var half := Vector2(all[i]["r"][0], all[i]["r"][1]) * 1.6
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var y := float(_cfg["water"]) if not all[i].has("ry") else -0.016  # on the road the picture itself has the shore, so it lies over the ground
			v.append(Vector3(all[i]["at"][0], y, all[i]["at"][1]) + Vector3((c.x * 2 - 1) * half.x, 0, (c.y * 2 - 1) * half.y).rotated(Vector3.UP, turn))
			n.append(Vector3.UP)
			uv.append(Vector2(i % ROW + c.x, i / ROW + c.y) / ROW)
			col.append(Color.WHITE if all[i].has("ry") else Color.BLACK)  # on the road: real water (shaders/plots_puddle.gdshader)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = col
	_node(("PuddlesRoad" if far else "Puddles") + sheet, arrays, _material("site_puddles" + sheet), false)
