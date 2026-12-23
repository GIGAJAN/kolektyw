# Packs the farm's real buildings (#856) from what `python godot/tools/bake_pgr_farm.py build` left in the temp folder.
#   godot --headless --path godot -s res://tools/build_pgr_farm.gd [-- dir=<folder of the shapes>]
# Output: res://places/pgr/farm_<building>.scn, and farm_front.scn: the accepted sample's front without the back half it only pretended to have
# (its painted stage behind the gate, its short ends, its own bit of roof). The sample's data and its own scene are only read.
extends SceneTree

const OUT := "res://places/pgr/farm_%s.scn"
const BUILDINGS := ["cowshed_a", "cowshed_b", "workshop"]
const NO_SHADOW := ["ground_0", "ground_1", "weeds"]

func _initialize() -> void:
	var dir := OS.get_environment("TMPDIR") if OS.get_environment("TMPDIR") != "" else OS.get_temp_dir()
	dir = dir.path_join("pgr_farm")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
	for b: String in BUILDINGS:
		if not _building(dir.path_join(b), b):
			return quit(1)
	_front()
	print("PGR FARM BUILD OK")
	quit(0)

func _building(base: String, title: String) -> bool:
	var bin := FileAccess.get_file_as_bytes(base + ".bin")
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	if bin.is_empty() or not info is Array:
		push_error("cannot read %s: run tools/bake_pgr_farm.py build" % base)
		return false
	var look := Node3D.new()
	look.name = "Look"
	var tris := 0
	for m: Dictionary in info:
		var pos := PackedVector3Array()
		var nrm := PackedVector3Array()
		var uv := PackedVector2Array()
		var col := PackedColorArray()
		for i in int(m["vertices"]):
			var o := int(m["at"]) + i * 24
			pos.append(Vector3(bin.decode_float(o), bin.decode_float(o + 4), bin.decode_float(o + 8)))
			nrm.append(Vector3(bin.decode_s8(o + 12), bin.decode_s8(o + 13), bin.decode_s8(o + 14)).normalized())
			var s := bin.decode_u8(o + 15) / 255.0
			col.append(Color(s, s, s))
			uv.append(Vector2(bin.decode_float(o + 16), bin.decode_float(o + 20)))
		var from := int(m["at"]) + int(m["vertices"]) * 24
		var mi := _mesh(look, "%s%d" % [String(m["material"]).trim_prefix("farm_").to_pascal_case(), int(m["chunk"])], String(m["material"]), pos, nrm, uv, col,
				bin.slice(from, from + int(m["corners"]) * 4).to_int32_array())
		if String(m["material"]).contains("floor") or m["material"] == "weeds":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tris += int(m["corners"]) / 3
	return _save(look, title, tris)

func _mesh(look: Node3D, title: String, material: String, pos: PackedVector3Array, nrm: PackedVector3Array, uv: PackedVector2Array, col: PackedColorArray, idx: PackedInt32Array) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_TEX_UV] = uv
	if not col.is_empty():
		arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = title
	mi.mesh = mesh
	mi.material_override = load("res://materials/pgr/%s.tres" % material) as Material
	look.add_child(mi)
	mi.owner = look
	return mi

# The sample's front: which of its triangles are real once there is a building behind it.
func _keep(piece: String, a: Vector3, b: Vector3, c: Vector3) -> bool:
	var back := minf(a.z, minf(b.z, c.z))
	var front := maxf(a.z, maxf(b.z, c.z))
	var top := maxf(a.y, maxf(b.y, c.y))
	if piece == "shed":  # its rafters stand steeper than the finished roof; dark sheets hung behind its windows
		return top < 3.02 and front > -0.40
	if piece == "Gate":  # the stage: floor, walls, ceiling, ledge and tubes behind the opening
		return back > -0.5 and front > -0.375
	return true

func _front() -> void:
	var from := (load("res://places/pgr/sample_look.scn") as PackedScene).instantiate()
	var look := Node3D.new()
	look.name = "Look"
	var tris := 0
	for mi: MeshInstance3D in from.get_children():
		if mi.name in [&"Ends", &"RoofCut"]:
			continue
		var arrays := mi.mesh.surface_get_arrays(0)
		var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		var piece := "shed" if mi.name == &"Shed" else String(mi.name)
		for i in range(0, idx.size(), 3):
			if _keep(piece, pos[idx[i]], pos[idx[i + 1]], pos[idx[i + 2]]):
				kept.append_array(idx.slice(i, i + 3))
		var stem := mi.material_override.resource_path.get_file().get_basename()
		var copy := _mesh(look, mi.name, stem, pos, arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_TEX_UV], PackedColorArray(), kept)
		copy.cast_shadow = mi.cast_shadow
		tris += kept.size() / 3
	from.free()
	_save(look, "front", tris)

func _save(look: Node3D, title: String, tris: int) -> bool:
	var scene := PackedScene.new()
	var err := scene.pack(look)
	if err == OK:
		err = ResourceSaver.save(scene, OUT % title, ResourceSaver.FLAG_COMPRESS)
	print("PGR FARM %s: %s, %d meshes, %d triangles" % ["OK" if err == OK else "FAIL", title, look.get_child_count(), tris])
	look.free()
	return err == OK
