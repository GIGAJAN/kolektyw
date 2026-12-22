# Builds the look of the farm sample (#854) from what tools/bake_pgr_sample.py wrote.
#   godot --headless --path godot -s res://tools/build_pgr_sample.gd
# Input : res://data/pgr/<set>.json + .bin (meshes; layout: see tools/bake_cellar_props.py), res://materials/pgr/*.tres
# Output: res://places/pgr/sample_look.scn (what you see; light, wood and colliders come from data/pgr/sample.json when the scene starts)
extends SceneTree

const SETS := ["wall", "ground", "shed", "gate", "roof", "yard", "weeds"]
const NO_SHADOW := ["ground_0", "ground_1", "weeds"]
const OUT := "res://places/pgr/sample_look.scn"

func _initialize() -> void:
	var look := Node3D.new()
	look.name = "Look"
	var tris := 0
	for s: String in SETS:
		var n := _add_set(look, s)
		if n < 0:
			quit(1)
			return
		tris += n
	var scene := PackedScene.new()
	var err := scene.pack(look)
	if err == OK:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
		err = ResourceSaver.save(scene, OUT, ResourceSaver.FLAG_COMPRESS)
	print("PGR BUILD %s: %d meshes, %d triangles" % ["OK" if err == OK else "FAIL", look.get_child_count(), tris])
	look.free()
	quit(0 if err == OK else 1)

func _add_set(look: Node3D, set_name: String) -> int:
	var base := "res://data/pgr/%s" % set_name
	var bin := FileAccess.get_file_as_bytes(base + ".bin")
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	if bin.is_empty() or not info is Dictionary:
		push_error("cannot read %s.json / .bin: run tools/bake_pgr_sample.py" % base)
		return -1
	var tris := 0
	for m: Dictionary in info["meshes"]:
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
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pos
		arrays[Mesh.ARRAY_NORMAL] = nrm
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = bin.slice(from, from + int(m["corners"]) * 4).to_int32_array()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		tris += int(m["corners"]) / 3
		var piece := String(m["piece"])
		var cut := String(m["layer"]) == "cut"
		var mi := MeshInstance3D.new()
		mi.name = piece.capitalize().replace(" ", "") + ("Cut" if cut else "")
		mi.mesh = mesh
		mi.material_override = load("res://materials/pgr/%s.tres" % (piece + ("_cut" if cut else ""))) as Material
		if piece in NO_SHADOW:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		look.add_child(mi)
		mi.owner = look
	return tris
