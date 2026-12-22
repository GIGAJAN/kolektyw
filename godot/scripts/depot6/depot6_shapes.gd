# Depot 6 real-shaped props (#801): the meshes made and painted by tools/bake_depot_props.py (data/depot6/props_<set>.json +
# .bin, materials/depot6_props/). A piece is modelled round its own origin: x = width (from 0), y up, z from the wall it backs
# on to its front. Look only: the caller keeps its own box collider.
class_name Depot6Shapes
extends RefCounted

static var _sets := {}  # set -> piece -> [{pos, nrm, uv, idx, material, bounds, radius, layer}], loaded once, dropped by clear()

static func clear() -> void:
	_sets.clear()

# Stands `piece` in a prop's frame c = {o, uv, vv, fy} (depot6_garage_parts.gd). Only records it: merge() draws it.
static func place(zone: Depot6Zone, set_name: String, piece: String, c: Dictionary) -> void:
	var o: Vector2 = c["o"]
	var vv: Vector2 = c["vv"]
	var pieces := _load(set_name)
	if not pieces.has(piece):
		push_error("no piece %s in depot prop set %s" % [piece, set_name])
		return
	for m in pieces[piece]:
		zone.shapes.append({"set": set_name, "piece": piece, "layer": m, "pos": Vector3(o.x, float(c["fy"]), o.y), "yaw": atan2(vv.x, vv.y),
			"id": "%s_%d_%d" % [piece, roundi(o.x), roundi(o.y)]})

# All placements of a zone -> one mesh per (set, layer, cell): they share the picture, so they can share a draw (#809).
# Cells (streaming.shapeCell metres, 0 = the whole zone) keep a large zone from being drawn whole when one corner is in
# view. Each placement learns its mesh and its slice of it ("node", "from_v", "verts", "from_i", "corners"), for the tests.
static func merge(zone: Depot6Zone, parent: Node3D, range_end: float, margin: float, cast_shadow: bool) -> void:
	var cell := float((zone.cfg.get("streaming", {}) as Dictionary).get("shapeCell", 0.0))
	var groups := {}  # node name -> placements
	for p in zone.shapes:
		var layer := String(p["layer"]["layer"])
		var pos: Vector3 = p["pos"]
		var cx := floori(pos.x / cell) if cell > 0.0 else 0
		var cz := floori(pos.z / cell) if cell > 0.0 else 0
		var key := "shapes_%s%s_%d_%d" % [p["set"], "" if layer == "solid" else "_" + layer, cx, cz]
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(p)
	for key in groups:
		var list: Array = groups[key]
		var box := AABB()
		for i in list.size():
			var p: Dictionary = list[i]
			var b: AABB = Transform3D(Basis(Vector3.UP, p["yaw"]), p["pos"]) * (p["layer"]["bounds"] as AABB)
			box = b if i == 0 else box.merge(b)
		var centre := box.get_center()
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		var ix := PackedInt32Array()
		var reach := 0.0
		for p in list:
			var m: Dictionary = p["layer"]
			var basis := Basis(Vector3.UP, p["yaw"])  # a pure turn: the winding stays
			var from_v := v.size()
			var from_i := ix.size()
			var src: PackedInt32Array = m["idx"]
			v.append_array(Transform3D(basis, (p["pos"] as Vector3) - centre) * (m["pos"] as PackedVector3Array))
			n.append_array(Transform3D(basis, Vector3.ZERO) * (m["nrm"] as PackedVector3Array))
			uv.append_array(m["uv"])
			ix.resize(from_i + src.size())
			for i in src.size():
				ix[from_i + i] = src[i] + from_v
			# Far enough that nothing hides sooner than it did alone (measured to its own origin, range + radius).
			reach = maxf(reach, centre.distance_to(p["pos"]) + float(m["radius"]))
			p.merge({"node": key, "from_v": from_v, "verts": v.size() - from_v, "from_i": from_i, "corners": src.size()}, true)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = ix
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, list[0]["layer"]["material"])
		var mi := MeshInstance3D.new()
		mi.name = key
		mi.mesh = mesh
		mi.position = centre
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if range_end > 0.0:
			mi.visibility_range_end = range_end + reach
			mi.visibility_range_end_margin = margin
		mi.set_meta("tris", ix.size() / 3)
		parent.add_child(mi)
		zone.meshes += 1
		zone.tris += ix.size() / 3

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
		var layer := String(m["layer"])
		var bounds := AABB(pos[0], Vector3.ZERO)
		for p in pos:
			bounds = bounds.expand(p)
		var piece := String(m["piece"])
		if not out.has(piece):
			out[piece] = []
		(out[piece] as Array).append({"pos": pos, "nrm": nrm, "uv": uv, "idx": bin.slice(from, from + int(m["corners"]) * 4).to_int32_array(),
			"material": load("res://materials/depot6_props/%s%s.tres" % [set_name, "" if layer == "solid" else "_" + layer]),
			"bounds": bounds, "radius": radius, "layer": layer})
	_sets[set_name] = out
	return out
