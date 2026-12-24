# The photo look of the old small parts of depot 6 (#713): signal box, weigher's hut, platform furniture, wagon graveyard. It only gives
# triangles another material; shapes and colliders stay as they were. Steel, wood, felt and glass of one building become ONE mesh surface
# (shaders/old_photo.gdshader): every flat piece carries its size, so the wear follows the piece. Plastered walls and concrete borrow the
# wagon hall's shaders (#698), silicate brick the outer walls' (#691), the dead wagons the rolling stock's (#699).
# Pictures: tools/bake_photo_old.py, numbers: data/old_photo.json.
class_name Depot6OldSkin
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SHADER := preload("res://shaders/old_photo.gdshader")
const TEX := "res://textures/photo/"
const PIC := 256  # px of one picture; four in each file
const CAST := ["hall_cast_base", "hall_cast_grime", "hall_cast_base", "hall_cast_grime", "hall_cast_wet"]  # no oil pit here: cleaner pictures in the pit shader's five places
const SILICATE := ["clean", "soot1", "soot1", "soot3", "damp2", "damp2", "wash2", "wash2"]  # our five pictures in the wall shader's eight places

static var _pics: Texture2DArray
static var _mats := {}  # building -> ShaderMaterial
static var _wagons := {}  # kind -> ShaderMaterial

static func cfg() -> Dictionary:
	return GameData.load_data("old_photo")

static func look(id: String) -> Dictionary:
	return cfg()["looks"][id]

# Triangles that will become one surface of old_photo.gdshader.
class Pieces:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var own := PackedFloat32Array()

	# One triangle of a flat piece. Both halves of a rectangle have the same bounds, so they agree on where the piece lies and how big it is.
	func tri(p: Array, nn: Vector3, family: int) -> void:
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		var q: Array[Vector2] = []
		var a := nn.abs()
		for c: Vector3 in p:
			q.append(Vector2(c.x, c.z) if a.y > 0.7 else (Vector2(c.z, c.y) if a.x > a.z else Vector2(c.x, c.y)))
			lo = lo.min(q[-1])
			hi = hi.max(q[-1])
		var size := hi - lo
		var from: Vector3 = (p[0] as Vector3).min(p[1]).min(p[2])
		var seed01 := float(absi(hash(((from + nn * 0.3) * 50.0).round())) % 1000) / 1000.0
		for i in 3:
			v.append(p[i])
			n.append(nn)
			uv.append(q[i] - lo)
			uv2.append(Vector2(family, 0.0))
			own.append_array([size.x, size.y, seed01, 1.0 if size.y > size.x else 0.0])

	func add_surface(mesh: Mesh, s: int, xf: Transform3D, family: int) -> void:
		var st := SurfaceTool.new()
		st.create_from(mesh, s)
		st.deindex()
		var arr := st.commit_to_arrays()
		var sv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var sn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var turn := xf.basis.inverse().transposed()
		for i in range(0, sv.size(), 3):
			tri([xf * sv[i], xf * sv[i + 1], xf * sv[i + 2]], (turn * sn[i]).normalized(), family)

	func commit(mesh: ArrayMesh, id: String) -> void:
		if v.is_empty():
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_CUSTOM0] = own
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Depot6OldSkin.material(id))

static func family(name: String) -> int:
	return (cfg()["names"] as Array).find(name)

static func material(id: String) -> ShaderMaterial:
	if _mats.has(id):
		return _mats[id]
	var c := cfg()
	if _pics == null:
		var stack: Array[Image] = []
		for f: String in c["families"]:
			var img := (load(TEX + f + ".png") as Texture2D).get_image()
			img.clear_mipmaps()
			img.convert(Image.FORMAT_RGB8)
			for i in 4:
				var one := img.get_region(Rect2i((i % 2) * PIC, i / 2 * PIC, PIC, PIC))
				one.generate_mipmaps()
				stack.append(one)
		_pics = Texture2DArray.new()
		_pics.create_from_images(stack)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("pics", _pics)
	m.set_shader_parameter("masks", load(TEX + "wall_masks.png"))
	for part: Dictionary in [c["wear"], look(id).get("wear", {})]:
		for k: String in part:
			m.set_shader_parameter(k, float(part[k]))
	_mats[id] = m
	return m

# Plaster with a painted lower part, coming off down to the brick (red, or grey silicate).
static func wall_material(id: String, silicate := false) -> ShaderMaterial:
	return _hall("wall", preload("res://shaders/hall_wall_photo.gdshader"), look(id)["wall"], silicate)

static func cast_material(id: String) -> ShaderMaterial:
	return _hall("pit", preload("res://shaders/hall_concrete_photo.gdshader"), look(id)["cast"], false)

static func _hall(what: String, shader: Shader, numbers: Dictionary, silicate: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	var pics: Dictionary = Depot6HallSkin.PICTURES[what]
	for k: String in pics:
		var names: Array = pics[k]
		if k == "under" and silicate:
			names = ["old_silicate_clean", "old_silicate_soot1", "old_silicate_soot3", "old_silicate_damp2"]
		elif k == "states":
			names = CAST
		m.set_shader_parameter(k, names.map(func(n: String) -> Texture2D: return load(TEX + n + ".png")))
	m.set_shader_parameter("masks", load(TEX + "wall_masks.png"))
	m.set_shader_parameter("hall_masks", load(TEX + "hall_masks.png"))
	for k: String in numbers:
		m.set_shader_parameter(k, float(numbers[k]))
	return m

# Outer walls of grey silicate brick up to h: the red walls' recipe with grey pictures.
static func silicate_material(h: float) -> ShaderMaterial:
	var m := WallPhoto.material(WallPhoto.plain_skin(h)).duplicate() as ShaderMaterial
	m.set_meta("grey", true)  # same recipe, other bricks (test/depot6_wall_photo_test.gd)
	m.set_shader_parameter("bricks", SILICATE.map(func(s: String) -> Texture2D: return load(TEX + "old_silicate_%s.png" % s)))
	return m

# What a surface of an old model becomes: a family, "wall", "cast", or "" = as before.
static func of_model(paint: Dictionary, mat: Material, box: AABB) -> String:
	var sm := mat as StandardMaterial3D
	if sm == null or sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or (sm.albedo_texture != null and sm.albedo_texture.resource_path.contains(".glb::")):
		return ""  # lamps, labels
	var name := sm.resource_name.trim_suffix("_tex")
	if name == "" and sm.albedo_texture != null:  # one of the old shared tiles
		name = sm.albedo_texture.resource_path.get_file().get_basename().replace("_", "-")
	var f := String(paint.get(name.get_slice("_", name.get_slice_count("_") - 1), ""))
	if f == "cream":  # the same colour is on the walls and on the frames of windows and doors
		var big := int(box.size.x > 2.0) + int(box.size.y > 2.0) + int(box.size.z > 2.0)
		return "wall" if big > 1 else f
	return f

# The meshes of the wagon graveyard, wagon by wagon: each gets the rolling stock's look in its own frame. The rest (stacks) is one mesh.
static func graveyard(from: Node3D, xf: Transform3D, pos: Vector3, parent: Node3D, range_end: float, margin: float) -> int:
	var c := look("graveyard")
	var gy: Dictionary = GameData.load_data("depot2")["GRAVEYARD"]
	var reach: Array = c["reach"]
	var cars: Array = []  # {at, along, kind, half, y}
	for w: Dictionary in gy["wagons"]:
		var ry := float(w.get("ry", 0.0))
		cars.append({"at": Vector2(w["x"], w["z"]), "along": Vector2(cos(ry), -sin(ry)), "kind": c["kinds"][w["kind"]], "half": float(reach[0]), "y": float(w.get("y", 0.0)), "done": (Depot6Wrecks.cfg()["wagons"][cars.size()] as Dictionary).has("shape")})
	var lo: Dictionary = gy["loco"]
	cars.append({"at": Vector2((float(lo["x0"]) + float(lo["x1"])) * 0.5, lo["z"]), "along": Vector2(1, 0), "kind": c["kinds"]["loco"], "half": (float(lo["x1"]) - float(lo["x0"])) * 0.5 + 1.0, "y": 0.0, "done": false})
	for car: Dictionary in cars:
		car["v"] = PackedVector3Array()
		car["n"] = PackedVector3Array()
		car["uv2"] = PackedVector2Array()
	var rolling: Array = Depot6RollingLook.cfg()["families"]
	var rest := Pieces.new()
	var here := Vector2(pos.x, pos.z)
	for item: Array in meshes_of(from):
		var mi: MeshInstance3D = item[0]
		var at: Transform3D = xf * (item[1] as Transform3D)
		for s in mi.mesh.get_surface_count():
			var name := mi.get_active_material(s).resource_name
			var hex := name.get_slice("_", 1)
			var fam := Vector2(rolling.find(c["wagon"].get(hex, "steel")), 0.0)
			var st := SurfaceTool.new()
			st.create_from(mi.mesh, s)
			st.deindex()
			var arr := st.commit_to_arrays()
			var sv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var sn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for i in range(0, sv.size(), 3):
				var p := [at * sv[i], at * sv[i + 1], at * sv[i + 2]]
				var nn := (at.basis * sn[i]).normalized()
				var mid: Vector3 = (p[0] + p[1] + p[2]) / 3.0
				var hit: Variant = null
				for car: Dictionary in cars:
					var r := Vector2(mid.x, mid.z) + here - (car["at"] as Vector2)
					var d: Vector2 = car["along"]
					if absf(r.dot(d)) < float(car["half"]) and absf(r.x * d.y - r.y * d.x) < float(reach[1]):
						hit = car
						break
				var span: Vector3 = (p[0] as Vector3).max(p[1]).max(p[2]) - (p[0] as Vector3).min(p[1]).min(p[2])
				if hit != null and hit["done"]:  # drawn by depot6_wrecks.gd
					continue
				var hole: bool = hex == String(c["hole"]) and span.y > 1.0 and Vector2(span.x, span.z).length() > 1.0  # wheels are smaller
				if hit == null or hole:
					rest.tri(p, nn, family("hole" if hole else c["paint"].get(hex, "steel")))
					continue
				var d: Vector2 = hit["along"]
				var hv: PackedVector3Array = hit["v"]  # a cast instead of a typed variable would append to a copy
				var hn: PackedVector3Array = hit["n"]
				var hf: PackedVector2Array = hit["uv2"]
				for q: Vector3 in p:
					var r := Vector2(q.x, q.z) + here - (hit["at"] as Vector2)
					hv.append(Vector3(r.x * d.y - r.y * d.x, q.y - float(hit["y"]), r.dot(d)))
					hn.append(Vector3(nn.x * d.y - nn.z * d.x, nn.y, nn.x * d.x + nn.z * d.y))
					hf.append(fam)
	var count := 0
	Depot6Wrecks.place(parent, float(GameData.load_data("depot6/shells")["tracks"]["railTop"]), range_end, margin)
	for car: Dictionary in cars:
		if car["done"]:
			count += 1
			continue
		if (car["v"] as PackedVector3Array).is_empty():
			push_error("depot6 graveyard: no triangles for the %s at %s" % [car["kind"], car["at"]])
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = car["v"]
		arrays[Mesh.ARRAY_NORMAL] = car["n"]
		arrays[Mesh.ARRAY_TEX_UV2] = car["uv2"]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var kind: String = car["kind"]
		if not _wagons.has(kind):
			_wagons[kind] = Depot6RollingLook.material(kind)
		mesh.surface_set_material(0, _wagons[kind])
		var d: Vector2 = car["along"]
		_show(parent, mesh, "Wagon%d" % count, Vector3((car["at"] as Vector2).x, car["y"], (car["at"] as Vector2).y), atan2(d.x, d.y), range_end, margin)
		count += 1
	var stacks := ArrayMesh.new()
	rest.commit(stacks, "graveyard")
	_show(parent, stacks, "Look", pos, 0.0, range_end, margin)
	return count + 1

static func _show(parent: Node3D, mesh: Mesh, name: String, at: Vector3, yaw: float, range_end: float, margin: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.position = at
	mi.rotation.y = yaw
	mi.visibility_range_end = range_end + mesh.get_aabb().size.length() * 0.5
	mi.visibility_range_end_margin = margin
	parent.add_child(mi)

# Every visible mesh under a node with its place: [[MeshInstance3D, Transform3D]].
static func meshes_of(from: Node3D) -> Array:
	var out := []
	var stack: Array = [[from, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var top: Array = stack.pop_back()
		var node: Node = top[0]
		var local: Transform3D = top[1]
		if node != from and node is Node3D:
			local = local * (node as Node3D).transform
		if node is Node3D and not (node as Node3D).visible:
			continue
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			out.append([node, local])
		for ch in node.get_children():
			stack.append([ch, local])
	return out

# Boxes for one building, collected apart from the zone: box() them with "@<family>" colours, then finish().
static func open(id: String) -> Depot6Merge:
	var mg := Depot6Merge.new()
	mg.cell = 0.0
	var paint: Dictionary = look(id)["paint"]
	for k: String in paint:
		mg.remap[k] = "@" + String(paint[k])
	return mg

static func finish(mg: Depot6Merge, zone: Depot6Zone, id: String, name: String) -> void:
	var out := Pieces.new()
	for key: String in mg._b:
		var b: Dictionary = mg._b[key]
		take(out, b["v"], b["n"], String(b["colour"]).trim_prefix("@"))
	var mesh := ArrayMesh.new()
	var mid := _centre(out.v)
	out.commit(mesh, id)
	_hand_over(zone, mesh, mid, name)

static func take(out: Pieces, v: PackedVector3Array, n: PackedVector3Array, name: String) -> void:
	var f := family(name)
	for i in range(0, v.size(), 3):
		out.tri([v[i], v[i + 1], v[i + 2]], n[i], f)

static func _centre(v: PackedVector3Array) -> Vector3:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for q in v:
		lo = lo.min(q)
		hi = hi.max(q)
	var mid := (lo + hi) * 0.5
	for i in v.size():
		v[i] -= mid
	return mid

static func _hand_over(zone: Depot6Zone, mesh: ArrayMesh, mid: Vector3, name: String) -> void:
	var tris := 0
	for s in mesh.get_surface_count():
		tris += (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	zone.custom_meshes.append({"mesh": mesh, "pos": mid, "radius": mesh.get_aabb().size.length() * 0.5, "tris": tris, "name": name})

# The weigher's hut: whatever the wall, roof, window and prop builders put there, by where it stands and what colour it had.
static func hut(zone: Depot6Zone) -> void:
	var c := look("hut")
	var r: Array = c["rect"]
	var rc := Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1])
	var near := rc.grow(0.45)
	var h := float(c["h"])
	var pieces := Pieces.new()
	var out_wall := [PackedVector3Array(), PackedVector3Array()]
	var in_wall := [PackedVector3Array(), PackedVector3Array()]
	var cast := [PackedVector3Array(), PackedVector3Array()]
	var here := func(m: Vector3, _n: Vector3) -> bool: return near.has_point(Vector2(m.x, m.z)) and m.y > -0.01
	for colour: String in _colours(zone):
		var to := String((c["paint"] as Dictionary).get(colour, ""))
		if to == "" or to == "keep":
			continue
		var got := _pull(zone, colour, here)
		var v: PackedVector3Array = got[0]
		var n: PackedVector3Array = got[1]
		for i in range(0, v.size(), 3):
			var m := (v[i] + v[i + 1] + v[i + 2]) / 3.0
			var into: Variant = null
			if to == "wall":  # a face near the outside of the hut that looks out of it, or one that looks into the room
				var d := Vector2(n[i].x, n[i].z)
				var side := (Vector2(m.x, m.z) - rc.get_center()) / (rc.size * 0.5)
				var inside := rc.grow(-0.3).has_point(Vector2(m.x, m.z)) or (d.length() > 0.5 and side.dot(d) < 0.0 and maxf(absf(side.x), absf(side.y)) < 0.95)
				into = in_wall if inside else out_wall
			elif to == "cast":
				into = cast
			if into == null:
				pieces.tri([v[i], v[i + 1], v[i + 2]], n[i], family("timber" if to == "felt" and n[i].y < -0.5 else to))
			else:
				var iv: PackedVector3Array = into[0]
				var inn: PackedVector3Array = into[1]
				for k in 3:
					iv.append(v[i + k])
					inn.append(n[i + k])
	var mesh := ArrayMesh.new()
	for part: Array in [[out_wall, silicate_material(h)], [in_wall, wall_material("hut", true)], [cast, cast_material("hut")]]:
		if (part[0][0] as PackedVector3Array).is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var pv: PackedVector3Array = part[0][0]
		for i in pv.size():
			pv[i] -= Vector3(rc.get_center().x, 0.0, rc.get_center().y)
		arrays[Mesh.ARRAY_VERTEX] = pv
		arrays[Mesh.ARRAY_NORMAL] = part[0][1]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, part[1])
	for i in pieces.v.size():
		pieces.v[i] -= Vector3(rc.get_center().x, 0.0, rc.get_center().y)
	pieces.commit(mesh, "hut")
	_hand_over(zone, mesh, Vector3(rc.get_center().x, 0.0, rc.get_center().y), "WeigherHut")

static func _colours(zone: Depot6Zone) -> Array:
	var seen := {}
	for key: String in zone.merge._b:
		seen[zone.merge._b[key]["colour"]] = true
	return seen.keys()

# Takes the triangles of one colour for which want(centre, normal) says yes out of the zone: [points, normals].
static func _pull(zone: Depot6Zone, colour: String, want: Callable) -> Array:
	var put := "layer:hall_pulled"
	Depot6HallSkin._move(zone, {"from": {"pulled": [colour]}}, "pulled", want)
	if not zone.merge._b.has(put):
		return [PackedVector3Array(), PackedVector3Array()]
	var b: Dictionary = zone.merge._b[put]
	zone.merge._b.erase(put)
	return [b["v"], b["n"]]
