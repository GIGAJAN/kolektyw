# Turns what tools/bake_plots_militia_car.py wrote into the mesh the game loads (#1189).
#   godot --headless --path godot -s res://tools/build_plots_militia_car.gd
# Input : res://data/plots/militia_car.json + .bin (layout: tools/bake_cellar_props.py). Output: res://places/plots/militia_car.res
extends SceneTree

const BASE := "res://data/plots/militia_car"
const Car := preload("res://scripts/plots/plots_militia_car.gd")

func _initialize() -> void:
	var bin := FileAccess.get_file_as_bytes(BASE + ".bin")
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BASE + ".json"))["meshes"][0]
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in int(m["vertices"]):
		var o := int(m["at"]) + i * 14
		pos.append(Vector3(bin.decode_s16(o), bin.decode_s16(o + 2), bin.decode_s16(o + 4)) * 0.0005)
		nrm.append(Vector3(bin.decode_s8(o + 6), bin.decode_s8(o + 7), bin.decode_s8(o + 8)).normalized())
		uv.append(Vector2(bin.decode_u16(o + 10), bin.decode_u16(o + 12)) / 65535.0)
	var from := int(m["at"]) + int(m["vertices"]) * 14
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = bin.slice(from, from + int(m["corners"]) * 4).to_int32_array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var err := ResourceSaver.save(mesh, Car.MESH, ResourceSaver.FLAG_COMPRESS)
	print("MILITIA CAR BUILD %s: %d triangles" % ["OK" if err == OK else "FAIL", int(m["corners"]) / 3])
	quit(0 if err == OK else 1)
