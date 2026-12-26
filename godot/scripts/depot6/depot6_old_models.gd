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
	var brick: Material = null  # the station's own photo brick (#648)
	if spec.has("photoBrick"):
		brick = StationPhoto.material(StationPhoto.BRICK, pos - Vector3(float(spec["photoBrick"][0]), 0.0, float(spec["photoBrick"][1])))
	var skin := String(spec.get("photoLook", ""))  # everything else from photos too (#713, depot6_old_skin.gd)
	var meshes := 0
	if skin == "graveyard":  # the wagons, the loco and the stacks are drawn part by part, and so is what stops the player (Depot6Wrecks.solids)
		var st_cfg: Dictionary = cfg["streaming"]
		meshes = Depot6Wrecks.place(node, float(cfg["tracks"]["railTop"]), float((st_cfg["zoneRange"] as Dictionary).get("yard", st_cfg["range"])), float(st_cfg["margin"]))
	else:
		meshes = _merge(look, Transform3D(basis, Vector3.ZERO), pos, node, cfg, brick, String(spec.get("photoWall", "")), skin, spec.get("tiles", {}))
	look.free()

	# Axis-aligned boxes stay axis-aligned under a 90-degree turn: map centre and size by hand, no scaled shapes.
	var abs_b := Basis(basis.x.abs(), basis.y.abs(), basis.z.abs())
	var holder := StaticBody3D.new()
	holder.name = "Colliders"
	node.add_child(holder)
	var shapes := {}
	var boxes := []  # [Rect2 footprint, y0, y1] in world coordinates, for props placed inside (#508)
	var made: Array = Depot6Wrecks.solids() if skin == "graveyard" else []
	for m: Dictionary in made:
		var bs := BoxShape3D.new()
		bs.size = m["size"]
		var cs := CollisionShape3D.new()
		cs.shape = bs
		cs.transform = m["xf"]
		holder.add_child(cs)
		var bb: AABB = (m["xf"] as Transform3D) * AABB(bs.size * -0.5, bs.size)
		boxes.append([Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z), bb.position.y, bb.end.y])
	for c in (data["colliders"] if made.is_empty() else []):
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
	return {"node": node, "colliders": boxes.size(), "rect": Rect2(pos.x - half.x, pos.z - half.z, half.x * 2.0, half.z * 2.0),
		"scale": Vector2(sx, sz), "meshes": meshes, "boxes": boxes}

# The old models were exported with the old 1.5 m tiles (res://materials/tex/<name>.png, baked dirt, they repeat and show seams, #599).
# Swap each of them for the shared wear material named in data/wear_materials.json DEPOT6 "oldTiles" (a "js:" shader material, or
# "flat:<PALETTE>" for small trim kinds). Textures embedded in the glb are one-off pictures (signs, labels, painted facades, UV-mapped
# for that object) and stay, EXCEPT the few that the export repeated with a UV scale above 1 (#601): those are tiles too (a rust band,
# a brick course, boards) and show their seam and their baked stains again and again. "oldEmbedTiles" maps "<model>.glb::<texture id>"
# to a material name for each of them; test/test_depot6_materials.gd fails on a repeated embedded texture that is not listed.
static func _retex(mat: Material, brick: Material = null, own: Dictionary = {}) -> Material:
	var sm := mat as StandardMaterial3D
	if sm == null or sm.albedo_texture == null:
		return mat
	var tp := sm.albedo_texture.resource_path
	var to: Variant = null
	if brick != null and tp == "res://materials/tex/brick.png":
		return brick
	if tp.begins_with("res://materials/tex/"):
		var tile := tp.get_file().get_basename()
		to = own.get(tile, Depot6Merge._d6().get("oldTiles", {}).get(tile))  # `own`: this model's choice (shells.json "tiles")
	elif tp.contains(".glb::") and tp.begins_with("res://places/depot6_old/"):
		to = Depot6Merge._d6().get("oldEmbedTiles", {}).get(tp.get_file())
	if to == null:
		return mat
	var made := Depot6Merge.material(String(to))
	return Depot6CastSkin.trim() if Depot6CastSkin.is_model_concrete(made) else _sooty(made)  # photo concrete (#1020)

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

# Red brick of an old model (#691): the faces that look outside go into `mesh` as photo brick, the rest (rooms) comes back, or null.
# Outside = near the far end of the model's brick in the direction the face looks. body = "round" (the water tower) or flat walls.
static func _photo_wall(mesh: ArrayMesh, st: SurfaceTool, pos: Vector3, body_round: bool) -> SurfaceTool:
	st.deindex()
	var arr := st.commit_to_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var top := 0.0
	var r := 0.0
	for p in v:
		top = maxf(top, p.y)
		r = maxf(r, Vector2(p.x, p.z).length())
	var outer := SurfaceTool.new()
	var rest := SurfaceTool.new()
	outer.begin(Mesh.PRIMITIVE_TRIANGLES)
	rest.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left := false
	var reach := {}  # direction -> how far the brick goes that way
	for i in range(0, v.size(), 3):
		var d := (n[i] * 8.0).round()
		if not reach.has(d):
			var best := -INF
			for p in v:
				best = maxf(best, p.dot(n[i]))
			reach[d] = best
		var out: bool = v[i].dot(n[i]) > float(reach[d]) - 0.7
		left = left or not out
		for k in 3:
			(outer if out else rest).set_normal(n[i + k])
			(outer if out else rest).add_vertex(v[i + k])
	outer.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, WallPhoto.material(WallPhoto.round_skin(pos.x, pos.z, r, top) if body_round else WallPhoto.plain_skin(top)))
	return rest if left else null

# True for a wall_wear material (it reads UV2 = wall top, building seed).
static func _is_wall(mat: Material) -> bool:
	var sh := (mat as ShaderMaterial).shader if mat is ShaderMaterial else null
	return sh != null and sh.resource_path.ends_with("wall_wear.gdshader")

# The glb is ~1100 small meshes: far too many draw calls. All of them go into ONE mesh with one surface per material,
# already turned and stretched (xf), the mesh node sits at the body's centre `pos` (Godot measures the distance switch to the node's origin). Returns the number of surfaces (= draw calls). The glb's own nodes are freed by the caller.
static func _merge(look: Node3D, xf: Transform3D, pos: Vector3, parent: Node3D, cfg: Dictionary, brick: Material = null, photo_wall := "", skin := "", tiles: Dictionary = {}) -> int:
	var pieces := Depot6OldSkin.Pieces.new()
	var paint: Dictionary = Depot6OldSkin.look(skin)["paint"] if skin != "" else {}
	var own := {"wall": Depot6OldSkin.wall_material(skin), "cast": Depot6OldSkin.cast_material(skin)} if skin != "" else {}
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
				var made_of := Depot6OldSkin.of_model(paint, mi.get_active_material(s), (xf * local) * mi.get_aabb()) if skin != "" else ""
				if made_of != "" and not own.has(made_of):
					pieces.add_surface(mi.mesh, s, xf * local, Depot6OldSkin.family(made_of))
					continue
				var mat: Material = own[made_of] if own.has(made_of) else _retex(mi.get_active_material(s), brick, tiles)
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
	var seed01 := float(absi(String(parent.name).hash()) % 1000) / 1000.0  # one tone shift per old building (wall_wear reads it from UV2.y)
	for mat in order:
		if _is_wall(mat):  # brick / plaster of the old models: wall_wear gets the wall top and the building seed per vertex (#601)
			if photo_wall != "" and mat == _sooty(Depot6Merge.material(WallPhoto.INSIDE)):
				tools[mat] = _photo_wall(mesh, tools[mat], pos, photo_wall == "round")
				if tools[mat] == null:
					continue
			var arr := (tools[mat] as SurfaceTool).commit_to_arrays()
			var u2 := PackedVector2Array()
			u2.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
			u2.fill(Vector2(hi.y, seed01))
			arr[Mesh.ARRAY_TEX_UV2] = u2
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		elif mat == Depot6CastSkin.trim():
			Depot6CastSkin.model(mesh, tools[mat])
		else:
			(tools[mat] as SurfaceTool).commit(mesh)
	pieces.commit(mesh, skin)
	var mi := MeshInstance3D.new()
	mi.name = "Look"
	mi.mesh = mesh
	mi.position = pos
	var st_cfg: Dictionary = cfg["streaming"]
	var range_end := float((st_cfg["zoneRange"] as Dictionary).get("yard", st_cfg["range"]))
	mi.visibility_range_end = range_end + (hi - lo).length() * 0.5
	mi.visibility_range_end_margin = float(st_cfg["margin"])
	parent.add_child(mi)
	return mesh.get_surface_count()
