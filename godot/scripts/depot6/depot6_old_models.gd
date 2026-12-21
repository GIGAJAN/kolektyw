# Depot 6: an OLD building of the JS depot placed as its own model (#461) instead of a grey box.
# The model + its colliders come from tools/godot-export (`run_export.mjs depot --building <name>`), centred at x/z = 0 with the floor
# at y = 0. Here it is turned by a multiple of 90 degrees and stretched in x/z ONLY, so its body fills a rectangle of buildings.json
# (height is never scaled: doors, steps and the raised floor stay as they were). Colliders get the same turn and stretch.
class_name Depot6OldModels
extends RefCounted

# cfg["oldModels"]: id -> { "model": res path without extension, "rot": degrees (multiple of 90), "fitPart": index into the item's parts } or, instead of fitPart, "at": [x, z] to place it unstretched at its JS spot.
# Returns what was built per id: { "node": Node3D, "colliders": int, "rect": Rect2 (plan footprint of the body), "scale": Vector2, "meshes": int }.
static func build(parent: Node3D, items: Array, cfg: Dictionary) -> Dictionary:
	var out := {}
	var models: Dictionary = cfg.get("oldModels", {})
	for id in models:
		if String(id).begins_with("_"):
			continue
		var item: Variant = null
		for it in items:
			if it["id"] == id:
				item = it
		var spec: Dictionary = models[id]
		if item == null and not spec.has("at"):
			push_error("depot6: oldModels names %s, which is not in buildings.json" % id)
			continue
		# An "at" model may stand on its own without a buildings.json item (the wagon graveyard, #558): no rectangle to fit.
		var parts: Array = [{"x0": 0.0, "x1": 0.0, "z0": 0.0, "z1": 0.0}] if item == null else item.get("parts", [item["rect"]])
		var part: Dictionary = parts[int(spec.get("fitPart", 0))]
		out[id] = _place(parent, String(id), spec, part, cfg)
	return out

static func _place(parent: Node3D, id: String, spec: Dictionary, part: Dictionary, cfg: Dictionary) -> Dictionary:
	var base := String(spec["model"])
	var data := JSON.parse_string(FileAccess.get_file_as_string(base + ".place.json")) as Dictionary
	var packed := load(base + ".glb") as PackedScene
	if data.is_empty() or packed == null:
		push_error("depot6: cannot load the old model %s (run the export, then import the project)" % base)
		return {}
	var body: Dictionary = data["building"]["body"]
	var rot := deg_to_rad(float(spec.get("rot", 0.0)))
	var swapped := int(roundf(absf(float(spec.get("rot", 0.0)) / 90.0))) % 2 == 1
	var w := float(part["x1"]) - float(part["x0"])  # plan size of the part the body must fill
	var d := float(part["z1"]) - float(part["z0"])
	var sx := (d if swapped else w) / (2.0 * float(body["halfX"]))  # stretch along the model's own x
	var sz := (w if swapped else d) / (2.0 * float(body["halfZ"]))  # and its own z
	var pos := Vector3((float(part["x0"]) + float(part["x1"])) * 0.5, 0.0, (float(part["z0"]) + float(part["z1"])) * 0.5)
	if spec.has("at"):  # "at": [x, z] = no fit: the model keeps its JS size and stands where the JS depot had it (#554: tower, hut, signal box, station)
		sx = 1.0
		sz = 1.0
		pos = Vector3(float(spec["at"][0]), 0.0, float(spec["at"][1]))
	var basis := Basis(Vector3.UP, rot) * Basis.from_scale(Vector3(sx, 1.0, sz))
	var xf := Transform3D(basis, pos)

	var node := Node3D.new()
	node.name = "Old_" + id
	parent.add_child(node)
	var look := packed.instantiate() as Node3D
	var meshes := _merge(look, Transform3D(basis, Vector3.ZERO), pos, node, cfg)
	look.free()

	# Axis-aligned boxes stay axis-aligned under a 90-degree turn: map centre and size by hand, no scaled shapes.
	var abs_b := Basis(basis.x.abs(), basis.y.abs(), basis.z.abs())
	var holder := StaticBody3D.new()
	holder.name = "Colliders"
	node.add_child(holder)
	var shapes := {}
	var boxes := []  # [Rect2 footprint, y0, y1] in world coordinates, for props placed inside (#508)
	for c in data["colliders"]:
		var ctr := Vector3(c["center"][0], c["center"][1], c["center"][2])
		var size := abs_b * Vector3(c["size"][0], c["size"][1], c["size"][2])
		var key := "%.3f|%.3f|%.3f" % [size.x, size.y, size.z]
		if not shapes.has(key):
			var bs := BoxShape3D.new()
			bs.size = size
			shapes[key] = bs
		var cs := CollisionShape3D.new()
		cs.shape = shapes[key]
		cs.position = xf * ctr
		holder.add_child(cs)
		boxes.append([Rect2(cs.position.x - size.x / 2.0, cs.position.z - size.z / 2.0, size.x, size.z), cs.position.y - size.y / 2.0, cs.position.y + size.y / 2.0])
	var half := abs_b * Vector3(body["halfX"], 0.0, body["halfZ"])
	return {"node": node, "colliders": (data["colliders"] as Array).size(), "rect": Rect2(pos.x - half.x, pos.z - half.z, half.x * 2.0, half.z * 2.0),
		"scale": Vector2(sx, sz), "meshes": meshes, "boxes": boxes}

# The old models were exported with the old 1.5 m tiles (res://materials/tex/<name>.png, baked dirt, they repeat and show seams, #599).
# Swap each of them for the shared wear material named in data/wear_materials.json DEPOT6 "oldTiles" (a "js:" shader material, or
# "flat:<PALETTE>" for small trim kinds). Textures embedded in the glb are one-off pictures (signs, labels, painted facades, UV-mapped
# for that object) and stay, EXCEPT the few that the export repeated with a UV scale above 1 (#601): those are tiles too (a rust band,
# a brick course, boards) and show their seam and their baked stains again and again. "oldEmbedTiles" maps "<model>.glb::<texture id>"
# to a material name for each of them; test/test_depot6_materials.gd fails on a repeated embedded texture that is not listed.
static func _retex(mat: Material) -> Material:
	var sm := mat as StandardMaterial3D
	if sm != null and sm.albedo_texture == null:  # flat-coloured facade (modelled bricks): "oldFlat" colour hex -> wear material (#616)
		var fl: Variant = Depot6Merge._d6().get("oldFlat", {}).get(sm.albedo_color.to_html(false))
		return _sooty(Depot6Merge.material(String(fl))) if fl != null else mat
	if sm == null:
		return mat
	if sm.albedo_texture != null and Depot6Merge._d6().get("oldFacadePics", []).has(sm.albedo_texture.resource_path.get_file()):
		return _facade_material(sm)
	var tp := sm.albedo_texture.resource_path
	var to: Variant = null
	if tp.begins_with("res://materials/tex/"):
		var tname := tp.get_file().get_basename()
		# glass is not a wall surface: window panes the export textured with floor_dark.png (tint = dirty glass) stay a flat glass colour
		to = Depot6Merge._d6().get("oldTileTints", {}).get("%s|%s" % [tname, sm.albedo_color.to_html(false)])
		if to == null:
			to = Depot6Merge._d6().get("oldTiles", {}).get(tname)
	elif tp.contains(".glb::") and tp.begins_with("res://places/depot6_old/"):
		to = Depot6Merge._d6().get("oldEmbedTiles", {}).get(tp.get_file())
	if to == null:
		return mat
	return _sooty(Depot6Merge.material(String(to)))

static var _facade_cache := {}  # picture path + UV mapping -> its old_facade material (one per picture)

# A facade picture (data "oldFacadePics") becomes a CUT-OUT MASK only (#616): its alpha cuts the window holes and the gate arch, and the
# colour is the procedural wall of the whole building (shaders/old_facade.gdshader = wall_wear + mask). Which wall: data "oldFacadeKind"
# (picture -> a js: wall_wear material, brick or limewashed plaster), default js:js_brick_red; every number is copied from its sooty copy.
static func _facade_material(sm: StandardMaterial3D) -> Material:
	var key := "%s|%s|%s" % [sm.albedo_texture.resource_path, sm.uv1_scale, sm.uv1_offset]
	if not _facade_cache.has(key):
		var kind := String(Depot6Merge._d6().get("oldFacadeKind", {}).get(sm.albedo_texture.resource_path.get_file(), "js:js_brick_red"))
		var src := _sooty(Depot6Merge.material(kind)) as ShaderMaterial
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/old_facade.gdshader") as Shader
		for u in m.shader.get_shader_uniform_list():
			var nm := String(u["name"])
			if src.get_shader_parameter(nm) != null:
				m.set_shader_parameter(nm, src.get_shader_parameter(nm))
		# the inner walls are older and dirtier than the outside (no rain, decades of goods and soot): data "oldFacadeOver" per kind,
		# numbers as they are, colours as Palette names
		var over: Dictionary = Depot6Merge._d6().get("oldFacadeOver", {}).get(kind, {})
		for k in over:
			var v: Variant = over[k]
			if v is String:
				v = (Palette.new().get_script() as GDScript).get_script_constant_map()[v]
			m.set_shader_parameter(String(k), v)
		m.set_shader_parameter("pic", sm.albedo_texture)  # alpha only
		m.set_shader_parameter("pic_scale", Vector2(sm.uv1_scale.x, sm.uv1_scale.y))  # the mask keeps the glb material's UV mapping (gate and gable pictures use 0.1)
		m.set_shader_parameter("pic_offset", Vector2(sm.uv1_offset.x, sm.uv1_offset.y))
		_facade_cache[key] = m
	return _facade_cache[key]

static var _sooty_cache := {}  # wall material -> its sootier copy for the old buildings (one shared copy per material, #603)

# Old buildings stood next to the steam shed for decades: their brick gets more soot than the halls (numbers: wear_materials.json
# DEPOT6 "oldBrickSoot"). Only wall_wear materials change; the halls keep the original material.
static func _sooty(mat: Material) -> Material:
	if not _is_wall(mat):
		return mat
	if not _sooty_cache.has(mat):
		var m := (mat as ShaderMaterial).duplicate() as ShaderMaterial
		var over: Dictionary = Depot6Merge._d6().get("oldBrickSoot", {})
		for k in over:
			m.set_shader_parameter(String(k), float(over[k]))
		_sooty_cache[mat] = m
	return _sooty_cache[mat]

# True for a wall_wear material (it reads UV2 = wall top, building seed).
static func _is_wall(mat: Material) -> bool:
	var sh := (mat as ShaderMaterial).shader if mat is ShaderMaterial else null
	return sh != null and (sh.resource_path.ends_with("wall_wear.gdshader") or sh.resource_path.ends_with("old_facade.gdshader"))

# The glb is ~1100 small meshes: far too many draw calls. All of them go into ONE mesh with one surface per material,
# already turned and stretched (xf), the mesh node sits at the body's centre `pos` (Godot measures the distance switch to the node's origin). Returns the number of surfaces (= draw calls). The glb's own nodes are freed by the caller.
static func _merge(look: Node3D, xf: Transform3D, pos: Vector3, parent: Node3D, cfg: Dictionary) -> int:
	var tools := {}  # material -> SurfaceTool
	var order: Array[Material] = []
	var stack: Array = [[look, Transform3D.IDENTITY]]
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	while not stack.is_empty():
		var top: Array = stack.pop_back()
		var n: Node = top[0]
		var local: Transform3D = top[1]
		if n != look:
			local = local * (n as Node3D).transform
		if n is Node3D and not (n as Node3D).visible:
			continue
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var mi := n as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				var mat := _retex(mi.get_active_material(s))
				if not tools.has(mat):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					st.set_material(mat)
					tools[mat] = st
					order.append(mat)
				(tools[mat] as SurfaceTool).append_from(mi.mesh, s, xf * local)
			var bb := (xf * local) * mi.get_aabb()
			lo = lo.min(bb.position)
			hi = hi.max(bb.end)
		for ch in n.get_children():
			stack.append([ch, local])
	var mesh := ArrayMesh.new()
	var wall_top := -1e9  # top of the WALL surfaces only: the roof and chimney must not push the 'top of the object' above the eaves
	var seed01 := float(absi(String(parent.name).hash()) % 1000) / 1000.0  # one tone shift per old building (wall_wear reads it from UV2.y)
	for mat in order:
		if _is_wall(mat):  # brick / plaster of the old models: wall_wear gets the wall top and the building seed per vertex (#601)
			var arr := (tools[mat] as SurfaceTool).commit_to_arrays()
			for v in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				wall_top = maxf(wall_top, v.y)
			var u2 := PackedVector2Array()
			u2.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
			u2.fill(Vector2(0.0, seed01))  # top y 0 = the shader takes the top of the frame below
			arr[Mesh.ARRAY_TEX_UV2] = u2
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		else:
			(tools[mat] as SurfaceTool).commit(mesh)
	var mi := MeshInstance3D.new()
	mi.name = "Look"
	mi.mesh = mesh
	mi.position = pos
	var st_cfg: Dictionary = cfg["streaming"]
	var range_end := float((st_cfg["zoneRange"] as Dictionary).get("yard", st_cfg["range"]))
	mi.visibility_range_end = range_end + (hi - lo).length() * 0.5
	mi.visibility_range_end_margin = float(st_cfg["margin"])
	parent.add_child(mi)
	# #616: wall_wear shapes its dirt by the box of the WHOLE building: world AABB + seed as instance uniforms (these meshes have no CUSTOM2/3)
	var wb := (parent.global_transform if parent.is_inside_tree() else parent.transform) * mi.transform * AABB(lo, Vector3(hi.x, wall_top if wall_top > lo.y else hi.y, hi.z) - lo)
	mi.set_instance_shader_parameter("obj_lo_seed", Vector4(wb.position.x, wb.position.y, wb.position.z, seed01))
	mi.set_instance_shader_parameter("obj_hi_tag", Vector4(wb.end.x, wb.end.y, wb.end.z, 0.0))
	return mesh.get_surface_count()
