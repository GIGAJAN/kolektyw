# Builds the look of the allotment sample (#827) from what tools/bake_plots_sample.py wrote.
#   godot --headless --path godot -s res://tools/build_plots_sample.gd
# Input : res://data/plots/<set>.json + .bin (meshes; layout: see tools/bake_cellar_props.py), res://materials/plots/*.tres
# Output: res://places/plots/sample_look.scn (what you see; colliders and light come from data/plots/sample.json when the scene starts)
extends SceneTree

const SETS := ["shed", "roof", "fence", "yard", "ground"]
const OUT := "res://places/plots/sample_look.scn"

var _root: Node3D

func _initialize() -> void:
	_root = Node3D.new()
	_root.name = "Look"
	var tris := 0
	for s in SETS:
		var n := _add_set(s)
		if n < 0:
			quit(1)
			return
		tris += n
	tris += _far_ground()
	var scene := PackedScene.new()
	var err := scene.pack(_root)
	if err == OK:
		err = ResourceSaver.save(scene, OUT, ResourceSaver.FLAG_COMPRESS)
	print("PLOTS BUILD %s: %d meshes, %d triangles" % ["OK" if err == OK else "FAIL", _root.get_child_count(), tris])
	_root.free()
	quit(0 if err == OK else 1)

func _add_set(set_name: String) -> int:
	var base := "res://data/plots/%s" % set_name
	var bin := FileAccess.get_file_as_bytes(base + ".bin")
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	if bin.is_empty() or not info is Dictionary:
		push_error("cannot read %s.json / .bin: run tools/bake_plots_sample.py" % base)
		return -1
	var tris := 0
	for m in info["meshes"]:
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
		var layer := String(m["layer"])
		var mi := MeshInstance3D.new()
		mi.name = piece.capitalize().replace(" ", "") + ("Cut" if layer == "cut" else "")
		mi.mesh = mesh
		var mat := piece if set_name == "ground" else set_name + ("_cut" if layer == "cut" else "")
		mi.material_override = load("res://materials/plots/%s.tres" % mat) as Material
		if set_name == "ground":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(mi)
		mi.owner = _root
	return tris

# Beyond the skirt only fog and dark: its picture stretched wide on a ring of eight triangles, so that the ground has no end you can see.
func _far_ground() -> int:
	var g := (JSON.parse_string(FileAccess.get_file_as_string("res://data/plots/sample.json")) as Dictionary)["ground"] as Dictionary
	var k := g["skirt"] as Array
	var near := Rect2(k[0], k[1], k[2], k[2])
	var far := near.grow((float(g["far"]) - near.size.x) * 0.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := [near.position, Vector2(near.end.x, near.position.y), near.end, Vector2(near.position.x, near.end.y)]
	var b := [far.position, Vector2(far.end.x, far.position.y), far.end, Vector2(far.position.x, far.end.y)]
	for i in 4:
		var j := (i + 1) % 4
		for p: Vector2 in [b[i], b[j], a[j], b[i], a[j], a[i]]:
			st.set_normal(Vector3.UP)
			st.set_uv((p - far.position) / far.size)
			st.add_vertex(Vector3(p.x, -0.012, p.y))
	var mi := MeshInstance3D.new()
	mi.name = "FarGround"
	mi.mesh = st.commit()
	mi.material_override = load("res://materials/plots/skirt.tres") as Material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mi)
	mi.owner = _root
	return 8
