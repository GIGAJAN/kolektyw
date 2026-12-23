# No code-painted concrete is left in depot 6 (#1020): every mesh surface that still wears one of the old materials is listed with its
# place and triangle count, and fails the test unless it stands on the short list of exceptions below.
#   godot --headless --path godot -s res://test/depot6_old_concrete_test.gd      prints "DEPOT6 OLD CONCRETE OK"
extends SceneTree

const OLD := ["js_concrete", "js_floor"]  # beginnings of the names: js_concrete_dark, js_concrete_wall, js_floor_heavy ... count too
# node path begins with, material -> why it may stay
const KEEP := {
	"Old_magazyn/|js_floor": "not concrete: near-black fittings of the exported model (its colour #3a3d36 borrows this tile)",
	"Old_dworzec/|js_floor": "not concrete: lino and dark woodwork of the station model",
	"Old_wieza/|js_floor": "not concrete: the black roof felt and ladder steps of the water tower",
	"Old_budka/|js_floor": "not concrete: dark fittings of the crossing keeper's hut",
}

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

# The old material a surface wears, by its file or by the picture it shows (copies of a material have no file); "" = none.
static func old_name(mat: Material) -> String:
	if mat == null:
		return ""
	var names := [mat.resource_path.get_file().get_basename()]
	if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture != null:
		names.append((mat as StandardMaterial3D).albedo_texture.resource_path.get_file().get_basename())
	elif mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
		var pic: Variant = (mat as ShaderMaterial).get_shader_parameter("base_tex")
		if pic is Texture2D:
			names.append((pic as Texture2D).resource_path.get_file().get_basename())
	for n: String in names:
		for o: String in OLD:
			if n.begins_with(o):
				return n
	return ""

func _run() -> void:
	var map := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(map)
	await physics_frame
	await physics_frame
	var left := {}  # material -> [surfaces, triangles]
	var kept := {}  # exception -> triangles
	var photo := 0
	for m: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			var name := old_name(mat)
			var a := m.mesh.surface_get_arrays(s)
			var n: int = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			if name == "":
				if mat != null and mat.resource_name.begins_with("layer:cast_"):
					photo += n
				continue
			var path := String(map.get_path_to(m))
			var why := ""
			for k: String in KEEP:
				if path.begins_with(k.get_slice("|", 0)) and name == k.get_slice("|", 1):
					why = k
			if why != "":
				kept[why] = int(kept.get(why, 0)) + n
				continue
			var box := m.global_transform * m.mesh.get_aabb()
			print("LEFT %s  %s  %d triangles  %s .. %s" % [name, path, n, box.position.snapped(Vector3.ONE * 0.1), box.end.snapped(Vector3.ONE * 0.1)])
			var sum: Array = left.get_or_add(name, [0, 0])
			sum[0] += 1
			sum[1] += n
	var surfaces := 0
	var tris := 0
	for k: String in left:
		print("%s: %d surfaces, %d triangles" % [k, left[k][0], left[k][1]])
		surfaces += left[k][0]
		tris += left[k][1]
	print("old concrete left: %d surfaces, %d triangles; photo concrete in its place: %d triangles" % [surfaces, tris, photo])
	for k: String in KEEP:
		print("stays: %s, %d triangles: %s" % [k, kept.get(k, 0), KEEP[k]])
	var ok := surfaces == 0 and photo > 5000 and kept.size() == KEEP.size()  # an exception nobody needs any more goes off the list
	print("DEPOT6 OLD CONCRETE OK" if ok else "DEPOT6 OLD CONCRETE FAIL")
	map.queue_free()
	await process_frame
	quit(0 if ok else 1)
