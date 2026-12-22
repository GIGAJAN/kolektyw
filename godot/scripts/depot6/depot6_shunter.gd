# Depot 6 JS rolling-stock models (#562 shunter, #565 covered wagons boxWagon1..3; godot/places/depot6_old/*.glb, from tools/export_place.js) as ONE mesh
# with one surface per material, so its 136 small meshes cost about ten draw calls. Paint and texture materials become photo paint
# (Depot6RollingLook, #699); the cab glass stays as the model has it. The model runs along +z, rails at y = 0.
class_name Depot6Shunter
extends RefCounted

const GLASS := ["1a1f22", "080807", "0c0b09"]  # material names of the cab glass, the smashed pane and the dark ajar-door gap: no wear on these

static var _cache := {}  # model path -> { mesh, lo, hi, radius, tris }

# Returns { mesh: ArrayMesh, lo: Vector3, hi: Vector3 (model frame), radius: float, tris: int } or {} when the glb is missing.
static func model(path: String) -> Dictionary:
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
					st.set_material(_worn(mat, Depot6RollingLook.covered_kind(path) if box_wagon else "shunter"))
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
		Depot6BoxDoor.add(mesh, sides)
	var tris := 0
	for i in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(i)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		tris += (idx.size() if idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	var out := {"mesh": mesh, "lo": lo, "hi": hi, "radius": (hi - lo).length() * 0.5, "tris": tris}
	_cache[path] = out
	return out

# A paint / texture material -> its photo paint; glass and anything that is not a StandardMaterial3D stays.
static func _worn(mat: Material, kind: String) -> Material:
	var sm := mat as StandardMaterial3D
	if sm == null:
		return mat
	for g in GLASS:
		if String(sm.resource_name).contains(g):
			return mat
	var m := Depot6RollingLook.for_model(kind, sm)
	if m == null:
		return mat
	if kind.begins_with("covered"):
		Depot6BoxDoor.place(m)  # the side knows its door: posts beside it, rust under its rail
	return m
