# Depot 6 real-shaped props (#801): the meshes made and painted by tools/bake_depot_props.py (data/depot6/props_<set>.json +
# .bin, materials/depot6_props/). A piece is modelled round its own origin: x = width (from 0), y up, z from the wall it backs
# on to its front. Look only: the caller keeps its own box collider.
class_name Depot6Shapes
extends RefCounted

static var _sets := {}  # set -> piece -> [{mesh, radius, tris, layer}], loaded once, dropped by clear()

static func clear() -> void:
	_sets.clear()

# Stands `piece` in a prop's frame c = {o, uv, vv, fy} (depot6_garage_parts.gd), one mesh per layer.
static func place(zone: Depot6Zone, set_name: String, piece: String, c: Dictionary) -> void:
	var o: Vector2 = c["o"]
	var vv: Vector2 = c["vv"]
	var pieces := _load(set_name)
	if not pieces.has(piece):
		push_error("no piece %s in depot prop set %s" % [piece, set_name])
		return
	for m in pieces[piece]:
		var layer := "" if m["layer"] == "solid" else "_" + String(m["layer"])
		zone.custom_meshes.append({"mesh": m["mesh"], "pos": Vector3(o.x, float(c["fy"]), o.y), "yaw": atan2(vv.x, vv.y), "radius": m["radius"], "tris": m["tris"],
			"name": "%s%s_%d_%d" % [piece, layer, roundi(o.x), roundi(o.y)]})  # unique: Godot renames duplicate names

static func _load(set_name: String) -> Dictionary:
	if _sets.has(set_name):
		return _sets[set_name]
	var out := {}
	var base := "res://data/depot6/props_%s" % set_name
	var bin := FileAccess.get_file_as_bytes(base + ".bin")
	var info := JSON.parse_string(FileAccess.get_file_as_string(base + ".json")) as Dictionary
	if bin.is_empty() or info == null:
		push_error("cannot read %s.json / .bin: run tools/bake_depot_props.py" % base)
		return out
	for m in info["meshes"]:
		var at := int(m["at"])
		var count := int(m["vertices"])
		var pos := PackedVector3Array()
		var nrm := PackedVector3Array()
		var uv := PackedVector2Array()
		pos.resize(count)
		nrm.resize(count)
		uv.resize(count)
		var radius := 0.0
		for i in count:  # 14 bytes a vertex, layout: tools/bake_cellar_props.py
			var p := at + i * 14
			pos[i] = Vector3(bin.decode_s16(p), bin.decode_s16(p + 2), bin.decode_s16(p + 4)) * 0.0005
			nrm[i] = Vector3(bin.decode_s8(p + 6), bin.decode_s8(p + 7), bin.decode_s8(p + 8)).normalized()
			uv[i] = Vector2(bin.decode_u16(p + 10), bin.decode_u16(p + 12)) / 65535.0
			radius = maxf(radius, pos[i].length())
		var from := at + count * 14
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pos
		arrays[Mesh.ARRAY_NORMAL] = nrm
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = bin.slice(from, from + int(m["corners"]) * 4).to_int32_array()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var layer := String(m["layer"])
		mesh.surface_set_material(0, load("res://materials/depot6_props/%s%s.tres" % [set_name, "" if layer == "solid" else "_" + layer]))
		var piece := String(m["piece"])
		if not out.has(piece):
			out[piece] = []
		(out[piece] as Array).append({"mesh": mesh, "radius": radius, "tris": int(m["corners"]) / 3, "layer": layer})
	_sets[set_name] = out
	return out
