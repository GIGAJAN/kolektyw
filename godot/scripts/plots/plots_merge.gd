# Many small textured meshes into one mesh of two surfaces (bare metal, and the rest), their pictures laid side by side in one
# sheet: each mesh was a draw call of its own, and the allotments at night have none to spare (#836). The look stays; only
# the shine is one value per surface. For still things whose materials differ in albedo picture and metal only.
extends RefCounted

static func merge(prop: Node3D) -> MeshInstance3D:
	var parts: Array = prop.find_children("*", "MeshInstance3D", true, false)
	if parts.size() == 1:  # already one mesh on one sheet (the anvil since #1050)
		return parts[0]
	var out := ArrayMesh.new()
	for metal: bool in [true, false]:
		var group := parts.filter(func(m: MeshInstance3D) -> bool: return ((m.material_override as StandardMaterial3D).metallic > 0.0) == metal)
		if not group.is_empty():
			_surface(out, prop, group)
	for m: MeshInstance3D in parts:
		m.free()
	var one := MeshInstance3D.new()
	one.name = "Merged"
	one.mesh = out
	prop.add_child(one)
	return one

static func _surface(out: ArrayMesh, prop: Node3D, group: Array) -> void:
	var mats: Array = []
	for m: MeshInstance3D in group:
		if not mats.has(m.material_override):
			mats.append(m.material_override)
	var side: int = (mats[0] as StandardMaterial3D).albedo_texture.get_width()
	var sheet := Image.create(side * mats.size(), side, false, Image.FORMAT_RGB8)
	var metal := 0.0
	for i in mats.size():
		var img := (mats[i] as StandardMaterial3D).albedo_texture.get_image()
		img.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(0, 0, side, side), Vector2i(i * side, 0))
		metal += (mats[i] as StandardMaterial3D).metallic / mats.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for m: MeshInstance3D in group:
		var at := m.transform
		var up := m.get_parent() as Node3D
		while up != prop:
			at = up.transform * at
			up = up.get_parent() as Node3D
		var a := m.mesh.surface_get_arrays(0)
		var tile := mats.find(m.material_override)
		# a mesh built without an index list (SurfaceTool without index()) has none: its vertices are already in triangle order
		var order: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
		for i: int in order:
			var uv: Vector2 = a[Mesh.ARRAY_TEX_UV][i]
			# half a pixel in from the tile's edge, so the neighbour's picture never shows
			st.set_uv(Vector2((tile + clampf(uv.x, 0.5 / side, 1.0 - 0.5 / side)) / mats.size(), uv.y))
			st.set_normal((at.basis * (a[Mesh.ARRAY_NORMAL][i] as Vector3)).normalized())
			st.add_vertex(at * (a[Mesh.ARRAY_VERTEX][i] as Vector3))
	st.generate_tangents()
	st.commit(out)
	var mat := (mats[0] as StandardMaterial3D).duplicate() as StandardMaterial3D
	mat.albedo_texture = ImageTexture.create_from_image(sheet)
	mat.metallic = metal
	out.surface_set_material(out.get_surface_count() - 1, mat)
