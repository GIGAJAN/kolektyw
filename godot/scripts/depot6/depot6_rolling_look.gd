# The photo look of depot 6 rolling stock (#699): one material recipe for the glb models (box wagons, shunter) and for the vehicles built
# from boxes (coaches, open wagons, the VL10). A built vehicle is first collected in its own zone, then becomes ONE mesh in its own frame
# (+z along it, y from the rail head), so shaders/rolling_wear.gdshader lays the wear over the whole body and the vehicle costs one draw
# call. Parts without a paint (glass, copper, insulators) go on to the hall's own zone unchanged; so do the colliders.
# Pictures: tools/bake_photo_rolling.py, numbers: data/rolling_photo.json.
class_name Depot6RollingLook
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SHADER := preload("res://shaders/rolling_wear.gdshader")
const TEX := "res://textures/photo/"
const PIC := 256  # px of one picture; four in each file

static var _pics: Texture2DArray
static var _kinds := {}  # kind -> ShaderMaterial of the built vehicles

static func cfg() -> Dictionary:
	return GameData.load_data("rolling_photo")

# A fresh material for one kind of vehicle. family = paint family of the whole surface, "" = each point says it itself (UV2.x).
static func material(kind: String, family := "", marks := "") -> ShaderMaterial:
	var c := cfg()
	if _pics == null:
		var stack: Array[Image] = []
		for f: String in (c["families"] as Array) + ["rust"]:
			var img := (load(TEX + "rolling_%s.png" % f) as Texture2D).get_image()
			img.clear_mipmaps()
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
	for part: Dictionary in [c["wear"], c["kinds"][kind]]:
		for k: String in part:
			m.set_shader_parameter(k, float(part[k]))
	if family != "":
		m.set_shader_parameter("paint", float((c["families"] as Array).find(family)))
	if marks != "":
		m.set_shader_parameter("has_marks", true)
		m.set_shader_parameter("marks", load(TEX + marks + ".png"))
	return m

# The cleaned lettering of a wagon side, by the old picture on it (null when it has none).
static func marks_of(tex: Texture2D) -> Texture2D:
	var c := cfg()
	for id: String in c["marks"]:
		if (tex.resource_path.get_file().contains(id) or tex.resource_name.contains(id)) and c["marks"][id][1] != "":
			return load(TEX + c["marks"][id][1] + ".png")
	return null

# Boards or sheet steel: the kind of a covered wagon by its model (data "steel_sides").
static func covered_kind(path: String) -> String:
	return "covered_steel" if (cfg()["steel_sides"] as Array).has(path.get_file()) else "covered"

# Material of one surface of a glb model, or null when it keeps its own (glass).
static func for_model(kind: String, sm: StandardMaterial3D) -> ShaderMaterial:
	var c := cfg()
	if sm.albedo_texture != null:
		for id: String in c["marks"]:
			if sm.albedo_texture.resource_path.get_file().contains(id) or sm.albedo_texture.resource_name.contains(id):
				var m := material(kind, _family(kind, c["marks"][id][0]), c["marks"][id][1])
				m.set_shader_parameter("marks_clean", (c["marks"][id] as Array).has("clean"))
				return m
	var hex := sm.albedo_color.to_html(false)
	if (c["models"] as Dictionary).has(hex):
		return material(kind, _family(kind, c["models"][hex]))
	push_error("depot6 rolling look: no paint for %s (%s)" % [sm.resource_name, hex])
	return null

static func _family(kind: String, family: String) -> String:
	return "red" if kind == "covered_steel" and family == "boards" else family

# An empty zone to build one vehicle in; hand it to finish().
static func open(zone: Depot6Zone) -> Depot6Zone:
	return Depot6Zone.new("vehicle", zone.cfg, 0.0)

# Everything collected in `own` becomes one mesh standing at `c` (plan) on height y0 with its +z along d, added to `zone`.
static func finish(own: Depot6Zone, zone: Depot6Zone, kind: String, c: Vector2, d: Vector2, y0: float, name: String) -> void:
	var paints: Dictionary = cfg()["paint"]
	var families: Array = cfg()["families"]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var far := 0.0
	for key: String in own.merge._b:
		var b: Dictionary = own.merge._b[key]
		var colour := String(b["colour"])
		var bare := colour.trim_prefix("roll:").trim_prefix("flat:")
		var bv: PackedVector3Array = b["v"]
		var bn: PackedVector3Array = b["n"]
		if not paints.has(bare):
			for i in range(0, bv.size(), 3):
				zone.merge.tri(bv[i], bv[i + 1], bv[i + 2], bn[i], colour)
			continue
		var fam := Vector2(float(families.find(paints[bare])), 0.0)
		for i in bv.size():
			var q := bv[i]
			var r := Vector2(q.x, q.z) - c
			var local := Vector3(r.x * d.y - r.y * d.x, q.y - y0, r.dot(d))
			v.append(local)
			n.append(Vector3(bn[i].x * d.y - bn[i].z * d.x, bn[i].y, bn[i].x * d.x + bn[i].z * d.y))
			uv2.append(fam)
			far = maxf(far, local.length())
	zone.boxes.append_array(own.boxes)
	if v.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if not _kinds.has(kind):
		_kinds[kind] = material(kind)
	mesh.surface_set_material(0, _kinds[kind])
	zone.custom_meshes.append({"mesh": mesh, "pos": Vector3(c.x, y0, c.y), "yaw": atan2(d.x, d.y), "radius": far, "tris": v.size() / 3, "name": name})
