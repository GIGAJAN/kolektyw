# Depot 6 garages and fences (#555): sheet-metal garage walls and concrete fences use the photo shaders (#692, #714);
# the generic RUST / FENCE_GREY / CONCRETE things (gutters, barrels, wagons) keep their old materials.
#   godot --headless --path godot -s res://test/depot6_sheds_wear_test.gd
# Prints "DEPOT6_SHEDS_WEAR OK" (exit 0) or "DEPOT6_SHEDS_WEAR FAIL: <reason>" (exit 1).
extends SceneTree

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _is_shed(m: Material) -> bool:
	return m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.ends_with("shed_photo.gdshader")

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)

func _run() -> void:
	var d := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(d)
	await process_frame
	var all := []
	_meshes(d, all)
	var tris := {}
	var generic_rust := 0
	for mi in all:
		var m: Material = (mi as MeshInstance3D).mesh.surface_get_material(0)
		if m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.ends_with("shed_photo.gdshader"):
			var k := "sheet"
			tris[k] = int(tris.get(k, 0)) + int(mi.get_meta("tris", 0))
		elif m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.ends_with("fence_photo.gdshader"):  # concrete from photos (#692)
			var pk := "post" if (m as ShaderMaterial).get_shader_parameter("post") else "fence"
			tris[pk] = int(tris.get(pk, 0)) + int(mi.get_meta("tris", 0))
		elif m == Depot6PropPhoto.material():  # everyday RUST is photo metal since #896
			generic_rust += 1
	for k in ["sheet", "fence", "post"]:
		_check(tris.has(k), "no %s mesh uses its wear shader: %s" % [k, tris.keys()])
		var sm := Depot6Sheds.material(k)
		for prm in sm.shader.get_shader_uniform_list():  # only the photo pictures and masks (#692, #714)
			_check(prm["type"] != TYPE_OBJECT or String(prm["name"]) in ["pics", "masks"], "%s has a texture input: %s" % [k, prm["name"]])
	_check(Depot6Sheds.material("sheet") == Depot6Sheds.material("sheet"), "one shared material per kind")
	var sheets := Depot6Sheds.material("sheet").get_shader_parameter("pics") as Texture2DArray
	_check(sheets != null and sheets.get_layers() == Depot6Sheds.PHOTOS.size() * 4 and sheets.has_mipmaps(), "four states of every sheet and board picture")
	var states := Depot6Sheds.material("fence").get_shader_parameter("pics") as Texture2DArray
	_check(states != null and states.get_layers() == Depot6Sheds.FENCE_STATES.size() and states.has_mipmaps(), "one fence picture per state")
	# Since #588 js_rust / the fence tile are surface_wear ShaderMaterials; what matters is that they are not the shed shader.
	_check(String(Depot6PropPhoto.depot()["RUST"]).begins_with("prop:") and not _is_shed(Depot6PropPhoto.material()), "generic RUST must not get the shed shader")
	_check(not _is_shed(Depot6Merge.material("FENCE_GREY")), "generic FENCE_GREY must not get the shed shader")
	_check(generic_rust > 0, "something other than a garage should still use RUST (%d)" % generic_rust)
	if _fails.is_empty():
		print("DEPOT6_SHEDS_WEAR OK (triangles %s, other RUST meshes %d)" % [tris, generic_rust])
		quit(0)
	else:
		print("DEPOT6_SHEDS_WEAR FAIL: ", "; ".join(_fails))
		quit(1)
