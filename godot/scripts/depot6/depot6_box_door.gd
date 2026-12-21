# The sliding door of the depot 6 box wagons (#616), built into the JS box wagon .glb (boxWagon1..3) by Depot6Shunter.model().
# The old export painted a barn door with an X brace onto the side picture; a real PKP Gags-type covered wagon has a pressed-steel leaf
# with vertical ribs hanging from rollers on a top rail, a bottom guide rail, a vertical locking bar with a lever on its leading edge.
# Model frame of the .glb: z along the wagon, x across (sides at +-1.58), y above the rail top; the wagon floor is at FL = 1.2.
# Everything stays inside the body width (|x| <= HW), so the one wagon collider is unchanged. Detail (ribs, rust, worn paint) is painted
# by shaders/rolling_wear.gdshader kind 8 in this same frame. One extra surface (one draw call) per wagon model.
class_name Depot6BoxDoor
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

const FL := 1.2      # wagon floor above the rail top
const HW := 1.58     # half width of the body (= the old door rails' outer face)
const HB := HW - 0.05
const LEAF := Vector4(-0.95, FL + 0.1, 0.95, FL + 2.75)  # z0, y0, z1, y1
const RAIL_Z := Vector2(-2.9, 1.0)  # the rails run on past the opening on the side the leaf slides to (-z), as the old ones did
const LETTERS := "res://materials/rolling/%s_letters.png"  # tools/bake_boxwagon_letters.gd

# The old .glb door hardware (rails 5.2 m long, the handle, the dark "ajar" gap): dropped, the new door replaces it.
static func is_old_door_part(bb: AABB) -> bool:
	var cx := absf(bb.get_center().x)
	if cx < 1.4:
		return false
	if bb.size.z > 5.0 and bb.size.z < 5.5 and bb.size.y < 0.1:
		return true
	return bb.position.z > -1.1 and bb.end.z < 1.1 and bb.position.y >= 1.3 and bb.size.x < 0.1

# Remembers the lettering plane of each side (texture + how its UV maps from z, y), so the door leaf can carry the same lettering.
static func note_side(sides: Dictionary, mi: MeshInstance3D, local: Transform3D) -> void:
	for s in mi.mesh.get_surface_count():
		var sm := mi.get_active_material(s) as StandardMaterial3D
		if sm == null or sm.albedo_texture == null or sm.albedo_texture.get_width() < 256:
			continue
		var arr := mi.mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var iz0 := 0
		var iz1 := 0
		var iy0 := 0
		var iy1 := 0
		var w: Array[Vector3] = []
		for i in vs.size():
			w.append(local * vs[i])
			if w[i].z < w[iz0].z: iz0 = i
			if w[i].z > w[iz1].z: iz1 = i
			if w[i].y < w[iy0].y: iy0 = i
			if w[i].y > w[iy1].y: iy1 = i
		var au := (uvs[iz1].x - uvs[iz0].x) / maxf(w[iz1].z - w[iz0].z, 0.01)
		var av := (uvs[iy1].y - uvs[iy0].y) / maxf(w[iy1].y - w[iy0].y, 0.01)
		sides[signf(w[0].x)] = {"tex": sm.albedo_texture, "au": au, "bu": uvs[iz0].x - au * w[iz0].z, "av": av, "bv": uvs[iy0].y - av * w[iy0].y}

# The cleaned lettering decal for an old side picture (falls back to the picture itself for any other model).
static func letters(tex: Texture2D) -> Texture2D:
	var p := LETTERS % tex.resource_path.get_file().get_basename()
	return load(p) as Texture2D if ResourceLoader.exists(p) else tex

static func add(mesh: ArrayMesh, sides: Dictionary, base: ShaderMaterial) -> void:
	var pal: Dictionary = (Palette.new().get_script() as GDScript).get_script_constant_map()
	var m := base.duplicate() as ShaderMaterial
	Depot6Merge.apply_rolling_entry(m, GameData.load_data("wear_layers")["rollingProc"]["kinds"]["OXIDE_RED"])
	m.set_shader_parameter("kind", 8)
	m.set_shader_parameter("albedo_color", pal["OXIDE_RED"])
	m.set_shader_parameter("steel_col", pal["STEEL_DARK"])
	m.set_shader_parameter("door_box", LEAF)
	m.set_shader_parameter("door_band_y", 1.33)
	m.set_shader_parameter("door_handle", Vector2(0.75, FL + 1.1))
	m.set_shader_parameter("door_rail", Vector3(RAIL_Z.x, RAIL_Z.y, FL + 2.8))
	m.set_shader_parameter("door_shoe_z", 0.7)
	if sides.has(-1.0):
		m.set_shader_parameter("decal_tex", letters(sides[-1.0]["tex"]))
	if sides.has(1.0):
		m.set_shader_parameter("decal_tex2", letters(sides[1.0]["tex"]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	for sg in [-1.0, 1.0]:
		var sd: Dictionary = sides.get(sg, {})
		# the leaf, set proud of the body; it carries the side's lettering (same UV map as the side plane)
		_box(st, sg, LEAF.x, LEAF.z, HB, HW - 0.02, LEAF.y, LEAF.w, sd)
		# hardware (UV < 0 = painted as steel): leaf edge stiles, top and bottom rail, two roller hangers, locking bar + lever, guide shoes
		_box(st, sg, -0.98, -0.92, HB, HW, LEAF.y, LEAF.w, {})
		_box(st, sg, 0.92, 0.98, HB, HW, LEAF.y, LEAF.w, {})
		_box(st, sg, RAIL_Z.x, RAIL_Z.y, HB, HW - 0.005, FL + 2.8, FL + 2.88, {})
		_box(st, sg, RAIL_Z.x, RAIL_Z.y, HB, HW - 0.02, FL + 0.02, FL + 0.08, {})
		for hz in [-0.7, 0.7]:
			_box(st, sg, hz - 0.07, hz + 0.07, HW - 0.035, HW, FL + 2.75, FL + 2.9, {})
			_box(st, sg, hz - 0.06, hz + 0.06, HW - 0.03, HW, FL + 0.01, FL + 0.13, {})
		_box(st, sg, 0.86, 0.90, HW - 0.02, HW, FL + 0.2, FL + 2.65, {})
		_box(st, sg, 0.61, 0.86, HW - 0.015, HW, FL + 1.08, FL + 1.13, {})
	st.commit(mesh)

# Box between z0..z1, |x| = c0..c1 on side sg, y0..y1. The face against the body is skipped. sd = side UV map ({} = hardware, UV -1).
static func _box(st: SurfaceTool, sg: float, z0: float, z1: float, c0: float, c1: float, y0: float, y1: float, sd: Dictionary) -> void:
	var x0 := minf(sg * c0, sg * c1)
	var x1 := maxf(sg * c0, sg * c1)
	var faces := [
		[Vector3(sg, 0, 0), [Vector3(sg * c1, y0, z0), Vector3(sg * c1, y0, z1), Vector3(sg * c1, y1, z1), Vector3(sg * c1, y1, z0)]],
		[Vector3(0, 1, 0), [Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1)]],
		[Vector3(0, -1, 0), [Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1)]],
		[Vector3(0, 0, 1), [Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1)]],
		[Vector3(0, 0, -1), [Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0)]],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var q: Array = f[1]
		for tri in [[0, 1, 2], [0, 2, 3]]:
			var a: Vector3 = q[tri[0]]
			var b: Vector3 = q[tri[1]]
			var c: Vector3 = q[tri[2]]
			if (b - a).cross(c - a).dot(n) > 0.0:  # Godot: front faces wind clockwise
				var t := b
				b = c
				c = t
			for v in [a, b, c]:
				st.set_normal(n)
				st.set_uv(Vector2(-1, -1) if sd.is_empty() else Vector2(float(sd["au"]) * v.z + float(sd["bu"]), float(sd["av"]) * v.y + float(sd["bv"])))
				st.add_vertex(v)
