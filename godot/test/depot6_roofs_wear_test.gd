# Depot 6 roofs (#553): tar and rusty roofs use the procedural roof shader (no tile textures), other RUST things keep their material.
#   godot --headless --path godot -s res://test/depot6_roofs_wear_test.gd
# Prints "DEPOT6_ROOFS_WEAR OK" (exit 0) or "DEPOT6_ROOFS_WEAR FAIL: <reason>" (exit 1).
extends SceneTree

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

# Since #588 js_rust / js_tar are surface_wear ShaderMaterials; what matters is that they are not the roof shader.
func _is_roof(m: Material) -> bool:
	return m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.ends_with("roof_wear.gdshader")

func _meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)

func _run() -> void:
	var packed := load("res://scenes/places/depot6.tscn") as PackedScene
	var d := packed.instantiate()
	root.add_child(d)
	await process_frame
	var all := []
	_meshes(d, all)
	var seen := {}
	var rust_other := 0
	var tris := {}
	for mi in all:
		var m: Material = (mi as MeshInstance3D).mesh.surface_get_material(0)
		if m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.ends_with("roof_wear.gdshader"):
			var kind := "rust" if (m as ShaderMaterial).get_shader_parameter("rust_roof") == 1.0 else "tar"
			seen[kind] = true
			tris[kind] = int(tris.get(kind, 0)) + int(mi.get_meta("tris", 0))
		elif m is Material and Depot6Merge.material("js:js_rust") == m:
			rust_other += 1
	_check(seen.has("tar") and seen.has("rust"), "both a tar and a rusty roof should exist: %s" % [seen.keys()])
	for kind in ["tar", "rust"]:
		var sm := Depot6Roofs.material(kind)
		for prm in sm.shader.get_shader_uniform_list():  # no sampler at all: nothing to tile
			_check(prm["type"] != TYPE_OBJECT, "roof shader has a texture input: %s" % prm["name"])
		_check(sm.get_shader_parameter("rust_roof") == (1.0 if kind == "rust" else 0.0), "%s flag" % kind)
	_check(not _is_roof(Depot6Merge.material("js:js_rust")), "drums/wagons in RUST must not get the roof shader")
	_check(rust_other > 0, "something other than a roof should still use RUST (%d)" % rust_other)
	_check(not _is_roof(Depot6Merge.material("js:js_tar")), "plain TAR must not get the roof shader")
	for pname in ["OXIDE_RED", "LOCO_GREEN"]:  # rolling stock is whole-object procedural (#616): rolling_wear shader, no texture, no tile
		var rm := Depot6Merge.material("roll:" + pname) as ShaderMaterial
		_check(rm != null and rm.shader.resource_path.ends_with("rolling_wear.gdshader") and rm.get_shader_parameter("albedo_tex") == null and rm.get_shader_parameter("use_tex") == null, "roll:%s must be procedural rolling_wear without a texture" % pname)
	if _fails.is_empty():
		print("DEPOT6_ROOFS_WEAR OK (roof triangles %s)" % [tris])
		quit(0)
	else:
		print("DEPOT6_ROOFS_WEAR FAIL: ", "; ".join(_fails))
		quit(1)
