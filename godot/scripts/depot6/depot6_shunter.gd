# Depot 6 JS rolling-stock models (#562 shunter, #565 covered wagons boxWagon1..3; godot/places/depot6_old/*.glb, from tools/export_place.js) as ONE mesh
# with one surface per material, so its 136 small meshes cost about ten draw calls. Paint and texture materials become ShaderMaterials of
# shaders/rolling_wear.gdshader (uv mode, same albedo); the cab glass stays as the model has it. The model runs along +z, rails at y = 0.
class_name Depot6Shunter
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const GLASS := ["1a1f22", "080807", "0c0b09"]  # material names of the cab glass, the smashed pane and the dark ajar-door gap: no wear on these
const WEAR_UV := "res://materials/rolling/rolling_uv.tres"

static var _cache := {}  # model path -> { mesh, lo, hi, radius, tris }

# Returns { mesh: ArrayMesh, lo: Vector3, hi: Vector3 (model frame), radius: float, tris: int } or {} when the glb is missing.
static func model(path: String, rail_top: float) -> Dictionary:
	if _cache.has(path):
		return _cache[path]
	var packed := load(path + ".glb") as PackedScene
	if packed == null:
		push_error("depot6 shunter: cannot load %s.glb (run the export, then import the project)" % path)
		return {}
	var look := packed.instantiate() as Node3D
	var box_wagon := path.contains("boxWagon")
	var sides := {}  # box wagon: side sign (-1 / +1) -> {tex, uv map} of its lettering plane
	var tools := {}  # source material -> SurfaceTool
	var order: Array = []
	var stack: Array = [[look, Transform3D.IDENTITY]]
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	while not stack.is_empty():
		var top: Array = stack.pop_back()
		var n: Node = top[0]
		var local: Transform3D = top[1]
		if n != look:
			local = local * (n as Node3D).transform
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var mi := n as MeshInstance3D
			if box_wagon:
				var mb := local * mi.get_aabb()
				if Depot6BoxDoor.is_old_door_part(mb):  # the old door rails, handle and gap: replaced by the real sliding door below
					for ch in n.get_children():
						stack.append([ch, local])
					continue
				Depot6BoxDoor.note_side(sides, mi, local)
			for s in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(s)
				if not tools.has(mat):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					st.set_material(_worn(mat, rail_top))
					tools[mat] = st
					order.append(mat)
				(tools[mat] as SurfaceTool).append_from(mi.mesh, s, local)
			var bb := local * mi.get_aabb()
			lo = lo.min(bb.position)
			hi = hi.max(bb.end)
		for ch in n.get_children():
			stack.append([ch, local])
	look.free()
	var mesh := ArrayMesh.new()
	for mat in order:
		(tools[mat] as SurfaceTool).commit(mesh)
	if box_wagon:
		Depot6BoxDoor.add(mesh, sides, load(WEAR_UV) as ShaderMaterial)
	var tris := 0
	for i in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(i)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		tris += (idx.size() if idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	var out := {"mesh": mesh, "lo": lo, "hi": hi, "radius": (hi - lo).length() * 0.5, "tris": tris}
	_cache[path] = out
	return out

# A paint / texture material -> rolling_wear (#616): no tiled texture any more. The kind comes from data/wear_layers.json "rollingProc": a
# big texture is a one-off painted decal (box wagon lettering, kept, sampled once by UV), a short one is the warning stripes (drawn in the
# shader), any other texture (the shunter's tiled green) becomes shader paint; a plain colour picks the nearest palette paint. The frame
# (world box + seed) is set per MeshInstance3D by Depot6Zone from the "frame" of the custom mesh. Glass and non-standard materials stay.
static func _worn(mat: Material, rail_top: float) -> Material:
	var sm := mat as StandardMaterial3D
	if sm == null:
		return mat
	for g in GLASS:
		if String(sm.resource_name).contains(g):
			return mat
	var rp: Dictionary = GameData.load_data("wear_layers")["rollingProc"]
	var m := (load(WEAR_UV) as ShaderMaterial).duplicate() as ShaderMaterial
	var name := ""
	if sm.albedo_texture != null:
		var tex := sm.albedo_texture
		if tex.get_width() >= int(rp["glbDecalMinWidth"]):
			m.set_shader_parameter("kind", 6)
			m.set_shader_parameter("decal_tex", Depot6BoxDoor.letters(tex))  # lettering only, not the old painted picture
			m.set_shader_parameter("decal_paint", Palette.new().get_script().get_script_constant_map()["OXIDE_RED"])
			m.set_shader_parameter("albedo_color", sm.albedo_color)
		elif tex.resource_path.get_file().get_basename() in rp["glbPlates"]:  # same size as the stripes, so it goes by name
			m.set_shader_parameter("kind", 9)
			m.set_shader_parameter("decal_tex", tex)
		elif tex.get_height() <= int(rp["glbHazardHeight"]):
			m.set_shader_parameter("kind", 7)
		else:
			name = "LOCO_GREEN"
	else:
		var best := 1e9
		for k in rp["glbKinds"]:
			var d := _col_dist(sm.albedo_color, Palette.new().get_script().get_script_constant_map()[k])
			if d < best:
				best = d
				name = k
	if name != "":
		var pal: Dictionary = Palette.new().get_script().get_script_constant_map()
		m.set_shader_parameter("albedo_color", pal[name] if sm.albedo_texture != null else sm.albedo_color)
		Depot6Merge.apply_rolling_entry(m, rp["kinds"][name])
	return m

static func _col_dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
