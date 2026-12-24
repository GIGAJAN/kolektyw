# Moonlight that falls through the roof and windows of the depot 6 halls (#581): pale patches where it lands, faint slanting shafts in the
# air. All fake: no light node, no shadow pass. What is lit was worked out beforehand by tools/bake_moon_patches.gd, by rays from the moon
# through the finished map, and lies in data/depot6/moon_patches.json, one small map per hall.
#   patches: the lit triangles of the floor, walkways, wagons and end walls are drawn once more, added on top, with their OWN material plus
#            shaders/moon_patch.gdshaderinc. So the moon brightens the concrete with its joints and oil instead of lying on it like paint.
#   shafts:  one mesh for the hall, shaders/moon_shaft.gdshader.
#   at():    how much moonlight reaches a point, for stealth (#582).
# The depot is night only. When it gets a day, hide the nodes "MoonPatches" and let at() return 0.
class_name MoonPatches
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const INCLUDE := "#define MOON_SURFACE\n#include \"res://shaders/moon_patch.gdshaderinc\"\n"
const VERTEX := "\tmoon_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;\n\tmoon_n = normalize(mat3(MODEL_MATRIX) * NORMAL);\n\tVERTEX += NORMAL * 0.003;\n"  # clear of the surface it lies on
const NAME := "MoonPatches"
const MAX_SHAFTS := 6
const ENOUGH := 8  # a mesh that catches fewer blocks of 0.2 x 0.2 m of rays is not worth a draw
const HIT := 0.12  # a point this little under the end of its ray (m) still counts as lit: maps have steps, roofs are bent

static var _maps := {}     # hall -> two bytes a moon ray: its light x 17, the height it ends at
static var _shaders := {}  # source shader path -> the same shader, drawing moonlight

static func look() -> Dictionary:
	return GameData.load_data("depot6/moon_patches")["look"]

static func halls() -> Dictionary:
	return GameData.load_data("depot6/moon_patches")["halls"]

## The point of the floor plane that the moon ray through p reaches when nothing stops it.
static func landing(p: Vector3, floor_y: float) -> Vector2:
	var t := Depot6Moon.travel()
	var k := (p.y - floor_y) / -t.y
	return Vector2(p.x + t.x * k, p.z + t.z * k)

## 0..1: how much moonlight falls on this point of the map. Exact at every height (floor, walkway, a wagon's roof, a man's chest): 0 in the
## shadow of a glazing bar, a wagon or a walkway, under the solid roof, outside and in halls without a map. Costs one lookup, no rays.
static func at(pos: Vector3) -> float:
	for id: String in halls():
		var h: Dictionary = halls()[id]
		var r: Array = h["rect"]
		if pos.x < float(r[0]) or pos.x > float(r[2]) or pos.z < float(r[1]) or pos.z > float(r[3]):
			continue
		var q := ((landing(pos, float(h["floor"])) - Vector2(h["corner"][0], h["corner"][1])) / float(h["texel"])).floor()
		if q.x < 0 or q.y < 0 or q.x >= float(h["size"][0]) or q.y >= float(h["size"][1]):
			return 0.0
		var k := (int(q.y) * int(h["size"][0]) + int(q.x)) * 2
		var m := _map(id)
		return 0.0 if pos.y < m[k + 1] * float(h["stepY"]) - HIT else m[k] / 255.0
	return 0.0

static func unpack(h: Dictionary, what: String, bytes: int) -> PackedByteArray:
	return Marshalls.base64_to_raw(h[what]).decompress(bytes, FileAccess.COMPRESSION_DEFLATE)

static func _map(id: String) -> PackedByteArray:
	if not _maps.has(id):
		var h: Dictionary = halls()[id]
		_maps[id] = unpack(h, "rays", int(h["size"][0]) * int(h["size"][1]) * 2)
	return _maps[id]

# ---- drawing ---------------------------------------------------------------------------------------------------------------

## Hangs the moonlight into the finished interiors. Called at the end of Depot6Cells.finish().
static func build(cells: Depot6Cells, map: Node3D) -> void:
	for id: String in halls():
		var home: Node3D = null
		for c: Dictionary in cells.cells:
			if c["zone"] == cells.zone_of(id):
				home = c["interior"]
		if home == null:
			continue
		var h: Dictionary = halls()[id]
		var tex := _texture(id)
		var all := home.get_node_or_null(NAME)  # one per interior, a child for each hall; player_stealth.gd looks for this very name (#582)
		if all == null:
			all = Node3D.new()
			all.name = NAME
			home.add_child(all)
		var root := Node3D.new()
		root.name = id
		all.add_child(root)
		var coarse := _coarse(h)
		for s: Array in _surfaces(map, h, id):
			_light_up(root, s[0], float(s[1]), s[2], h, tex, coarse)
		root.add_child(_shafts(h, tex))

# What catches the light: [mesh, strength, only its flat parts at these heights]. look.on names materials (walls, floors with a strength of
# their own) and nodes (walkways, wagons); look.leave = the ones a hall goes without. Whatever else is flat at the height of a baked patch is
# the floor or deck that patch lies on and gets look.floor: a new texture there changes its material's name, not its place (#1023).
static func _surfaces(map: Node3D, h: Dictionary, id: String) -> Array:
	var r: Array = h["rect"]
	var room := AABB(Vector3(r[0], -1, r[1]), Vector3(float(r[2]) - float(r[0]), 10.0, float(r[3]) - float(r[1]))).grow(-0.5)
	var on: Dictionary = look()["on"]
	var leave: Array = look()["leave"].get(id, [])
	var heights := {}
	for p: Dictionary in h["patches"]:
		heights[float(p["y"])] = true
	var out := []
	for mi: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		var box := mi.global_transform * mi.get_aabb() if mi.mesh != null else AABB()
		if mi.mesh == null or mi.skin != null or String(mi.name).ends_with("Glass") or not room.intersects(box) or String(map.get_path_to(mi)).contains("/%s/" % NAME):
			continue
		var mat := mi.get_active_material(0) as ShaderMaterial
		if mat == null:
			continue
		var file := mat.resource_path.get_file() if mat.resource_path != "" else mat.resource_name.trim_prefix("layer:")
		if leave.any(func(k: String) -> bool: return String(mi.name).begins_with(k) or file.begins_with(k)):
			continue
		var named := on.keys().filter(func(k: String) -> bool: return String(mi.name).begins_with(k) or file.begins_with(k))
		if not named.is_empty():
			out.append([mi, on[named[0]], []])
		else:
			var at := heights.keys().filter(func(y: float) -> bool: return y > box.position.y - 0.03 and y < box.end.y + 0.03)
			if not at.is_empty() and mat.shader.code.contains("void vertex() {"):
				out.append([mi, look()["floor"], at])
	return out

# Copies the triangles of one mesh that moon rays end on, each surface with its own material turned into moonlight.
static func _light_up(root: Node3D, mi: MeshInstance3D, strength: float, heights: Array, h: Dictionary, tex: Texture2D, coarse: Dictionary) -> void:
	var out := ArrayMesh.new()
	var tris := 0
	var at := mi.global_transform
	var d := Depot6Moon.direction()
	for s in mi.mesh.get_surface_count():
		var src := mi.get_active_material(s) as ShaderMaterial
		if src == null:
			continue
		var arr := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var index := PackedInt32Array(arr[Mesh.ARRAY_INDEX]) if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var keep := PackedInt32Array()
		var blocks := 0
		for i in range(0, index.size(), 3):
			if (at.basis * n[index[i]]).dot(d) <= 0.0:
				continue
			if not heights.is_empty() and ((at.basis * n[index[i]]).normalized().y < 0.95 or not heights.any(func(y: float) -> bool: return absf((at * v[index[i]]).y - y) < 0.03)):
				continue
			var got := _hit(at * v[index[i]], at * v[index[i + 1]], at * v[index[i + 2]], h, coarse)
			if got > 0:
				blocks += got
				keep.append_array([index[i], index[i + 1], index[i + 2]])
		if blocks < ENOUGH:
			continue
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _pick(arr, keep), [], {}, mi.mesh.surface_get_format(s) & ~Mesh.ARRAY_FORMAT_INDEX & (0xff << Mesh.ARRAY_FORMAT_CUSTOM_BASE))
		out.surface_set_material(out.get_surface_count() - 1, _moonlit(src, strength, h, tex))
		tris += keep.size() / 3
	if tris == 0:
		return
	var node := MeshInstance3D.new()
	node.name = "Moonlit%d" % root.get_child_count()  # not the name of what it lies on: wagons and walkways are looked up by theirs
	node.set_meta("on", String(mi.name))
	node.mesh = out
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta("tris", tris)
	root.add_child(node)
	node.global_transform = at

# The corners listed in `keep`, as arrays without an index.
static func _pick(arr: Array, keep: PackedInt32Array) -> Array:
	var corners: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for k in Mesh.ARRAY_MAX:
		if arr[k] == null or k == Mesh.ARRAY_INDEX:
			continue
		var from: Variant = arr[k]
		var to: Variant = from.duplicate()
		var per: int = from.size() / corners
		to.resize(keep.size() * per)
		for i in keep.size():
			for j in per:
				to[i * per + j] = from[keep[i] * per + j]
		out[k] = to
	return out

# On how many blocks of rays does this triangle catch light (counted up to ENOUGH)? Too many is harmless for the picture, the shader looks
# again per pixel, but every mesh that slips in costs a draw. So the ray in the middle of a block has to meet the triangle's plane where the rays of that block end.
static func _hit(a: Vector3, b: Vector3, c: Vector3, h: Dictionary, coarse: Dictionary) -> int:
	var r: Array = h["rect"]
	var room := AABB(a, Vector3.ZERO).expand(b).expand(c).grow(0.3)
	if room.position.x > r[2] or room.end.x < r[0] or room.position.z > r[3] or room.end.z < r[1]:
		return 0  # one mesh often spans several halls
	var d := Depot6Moon.direction()
	var n := (b - a).cross(c - a).normalized()
	var facing := n.dot(d)
	if absf(facing) < 0.001:
		return 0
	var size := float(coarse["block"])
	var floor_y := float(h["floor"])
	var corner := Vector2(h["corner"][0], h["corner"][1])
	var box := Rect2(landing(a, floor_y), Vector2.ZERO).expand(landing(b, floor_y)).expand(landing(c, floor_y))
	var lo := ((box.position - corner) / size).floor().max(Vector2.ZERO)
	var hi := ((box.end - corner) / size).floor().min(Vector2(coarse["w"] - 1, coarse["h"] - 1))
	var slack := HIT + size * 0.5 * (absf(n.x) + absf(n.z)) / absf(facing) * d.y  # how much the height changes inside a block
	var n_hit := 0
	for j in range(int(lo.y), int(hi.y) + 1):
		for i in range(int(lo.x), int(hi.x) + 1):
			var span: Variant = coarse["cells"].get(Vector2i(i, j))
			if span == null:
				continue
			var from := Vector3(corner.x + (i + 0.5) * size, floor_y, corner.y + (j + 0.5) * size)
			var p := from + d * (n.dot(a - from) / n.dot(d))
			if p.y >= span.x - slack and p.y <= span.y + slack and room.has_point(p):
				n_hit += 1
				if n_hit >= ENOUGH:
					return n_hit
	return n_hit

# Blocks of rays that hold light: block -> the lowest and the highest place its rays end at (m).
static func _coarse(h: Dictionary) -> Dictionary:
	var block := int(h["block"])
	var w := (int(h["size"][0]) + block - 1) / block
	var n := (int(h["size"][1]) + block - 1) / block
	var bytes := unpack(h, "blocks", w * n * 2)
	var cells := {}
	for k in w * n:
		if bytes[k * 2] <= bytes[k * 2 + 1]:
			cells[Vector2i(k % w, k / w)] = Vector2(bytes[k * 2], bytes[k * 2 + 1]) * float(h["stepY"])
	return {"cells": cells, "block": block * float(h["texel"]), "w": w, "h": n}

# R = light, G = where the ray ends. Mipmaps are for R only, the shader reads G from the full picture.
static func _texture(id: String) -> ImageTexture:
	var h: Dictionary = halls()[id]
	var img := Image.create_from_data(int(h["size"][0]), int(h["size"][1]), false, Image.FORMAT_RG8, _map(id))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# The surface's own shader, drawing only what the moon adds: every surface shader of the halls ends its fragment() with the colour in ALBEDO.
static func moonlit_code(code: String) -> String:
	var from := code.find("shader_type spatial;")
	code = code.insert(from + "shader_type spatial;".length(), "\nrender_mode blend_add, unshaded, shadows_disabled, fog_disabled, depth_draw_never;\n" + INCLUDE)
	code = code.replace("void vertex() {", "void vertex() {\n" + VERTEX)
	code = code.replace("void fragment() {", "void fragment() {\n\tfloat moon_here = moon_light(length(VERTEX));\n\tif (moon_here <= 0.0) discard;")
	return code.insert(code.rfind("}"), "\tALBEDO = moon_on(ALBEDO, moon_here);\n")

static func _moonlit(src: ShaderMaterial, strength: float, h: Dictionary, tex: Texture2D) -> ShaderMaterial:
	var path := src.shader.resource_path
	if not _shaders.has(path):
		var sh := Shader.new()
		sh.code = moonlit_code(src.shader.code)
		_shaders[path] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders[path]
	for u: Dictionary in src.shader.get_shader_uniform_list():
		var val: Variant = src.get_shader_parameter(u["name"])
		if val != null:
			m.set_shader_parameter(u["name"], val)
	_numbers(m, h, tex)
	m.set_shader_parameter("moon_strength", strength)
	m.set_shader_parameter("moon_pale", float(look()["pale"]))
	m.set_shader_parameter("moon_steps", float(look()["steps"]))
	if Night.on():
		m.set_shader_parameter("moon_cold", float(Night.part("moon")["cold"]))
	return m

static func _numbers(m: ShaderMaterial, h: Dictionary, tex: Texture2D) -> void:
	m.set_shader_parameter("moon_map", tex)
	m.set_shader_parameter("moon_corner", Vector2(h["corner"][0], h["corner"][1]))
	m.set_shader_parameter("moon_size", Vector2(h["size"][0], h["size"][1]) * float(h["texel"]))
	m.set_shader_parameter("moon_step_y", float(h["stepY"]))
	m.set_shader_parameter("moon_floor", float(h["floor"]))
	m.set_shader_parameter("moon_dir", Depot6Moon.direction())
	m.set_shader_parameter("moon_color", (Pal as GDScript).get_script_constant_map()[String(Depot6Moon.numbers()["color"])])
	m.set_shader_parameter("moon_fog", Vector2(look()["fog"][0], look()["fog"][1]))

# All shafts of a hall in one mesh: a slanted box each (six sides, seen from inside too) and its specks of dust.
static func _shafts(h: Dictionary, tex: Texture2D) -> MeshInstance3D:
	var L := look()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var list: Array = (h["shafts"] as Array).slice(0, MAX_SHAFTS)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(L["seed"])
	var box := AABB()
	var os := PackedVector3Array()
	var us := PackedVector3Array()
	var vs := PackedVector3Array()
	var downs := PackedFloat32Array()
	for i in list.size():
		var s: Dictionary = list[i]
		var o := Vector3(s["o"][0], s["o"][1], s["o"][2])
		var u := Vector3(s["u"][0], s["u"][1], s["u"][2])
		var v := Vector3(s["v"][0], s["v"][1], s["v"][2])
		var t := Depot6Moon.travel()
		os.append(o)
		us.append(u)
		vs.append(v)
		downs.append(float(s["down"]))
		var p := []
		for c in 8:  # bit 0: along u, bit 1: along v, bit 2: the lower end
			var q := o + u * float(c & 1) + v * float((c >> 1) & 1)
			if c & 4:
				q += t * ((q.y - float(s["down"])) / -t.y)
			p.append(q)
			box = AABB(q, Vector3.ZERO) if i == 0 and c == 0 else box.expand(q)
		for f: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_uv2(Vector2(i, 0))
				st.set_uv(Vector2.ZERO)
				st.add_vertex(p[f[k]])
		for k in int(L["dust"]):
			var at := Vector3(rng.randf(), rng.randf(), rng.randf())  # place in the shaft: across, up, along; the shader moves it
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				st.set_uv2(Vector2(i, 1))
				st.set_uv(corner)
				st.add_vertex(at)
	var mesh := st.commit()
	mesh.custom_aabb = box.grow(0.1)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/moon_shaft.gdshader")
	_numbers(m, h, tex)
	os.resize(MAX_SHAFTS)
	us.resize(MAX_SHAFTS)
	vs.resize(MAX_SHAFTS)
	downs.resize(MAX_SHAFTS)
	m.set_shader_parameter("hole", os)
	m.set_shader_parameter("across", us)
	m.set_shader_parameter("upward", vs)
	m.set_shader_parameter("down", downs)
	m.set_shader_parameter("strength", float(L["shaft"]))
	m.set_shader_parameter("steps", float(L["shaftSteps"]))
	m.set_shader_parameter("speck", float(L["speck"]))
	m.set_shader_parameter("speck_size", float(L["speckSize"]))
	m.set_shader_parameter("drift", float(L["drift"]))
	m.set_shader_parameter("rise", float(L["shaftRise"]))
	m.set_shader_parameter("feather", Vector2(L["shaftFeather"][0], L["shaftFeather"][1]))
	m.set_shader_parameter("edge_on", float(L["shaftEdgeOn"]))
	m.set_shader_parameter("room", Vector4(h["rect"][0], h["rect"][1], h["rect"][2], h["rect"][3]))
	mesh.surface_set_material(0, m)
	var node := MeshInstance3D.new()
	node.name = "Shafts"
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta("tris", list.size() * (12 + 2 * int(L["dust"])))
	return node
