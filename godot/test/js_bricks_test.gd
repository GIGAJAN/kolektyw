# Depot 6 walls (#483, #501, #616): the six wall materials are wall_wear ShaderMaterials with NO tile texture (brick, plaster and concrete are
# drawn in the shader from world position and the box of the whole wall), their numbers come from the "wallProc" block of wear_layers.json
# (baked by tools/bake_js_bricks.gd / bake_js_walls.gd), the palette colours are the ones the block names, and wall pieces carry
# UV2 = (wall top y, building seed) plus the whole-object frame (CUSTOM2/3).
#   godot --headless --path godot -s res://test/js_bricks_test.gd      prints "JS_BRICKS OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

func _initialize() -> void:
	var fails: Array[String] = []
	var wp: Dictionary = GameData.load_data("wear_layers")["wallProc"]
	var consts := (Palette.new().get_script() as GDScript).get_script_constant_map()
	for name in wp["kinds"]:
		var k: Dictionary = wp["kinds"][name]
		var sm := Depot6Merge.material("js:%s" % name) as ShaderMaterial
		if sm == null or sm.shader == null or not sm.shader.resource_path.ends_with("wall_wear.gdshader"):
			fails.append("%s material is not a wall_wear ShaderMaterial" % name)
			continue
		for tex in ["base_tex", "brick_tex", "albedo_tex", "noise_tex"]:
			if sm.get_shader_parameter(tex) != null:
				fails.append("%s still has %s: depot 6 walls use no tile (#616)" % [name, tex])
		if int(sm.get_shader_parameter("kind")) != int(k["kind"]):
			fails.append("%s kind %s, data says %d (run the bakers)" % [name, str(sm.get_shader_parameter("kind")), int(k["kind"])])
		var common: Dictionary = wp["common"]
		var want := float(k.get("opGrimeH", common["opGrimeH"]))
		if absf(float(sm.get_shader_parameter("op_grime_h")) - want) > 0.001:
			fails.append("%s: wallProc is not baked into the material (op_grime_h, run tools/bake_js_bricks.gd and bake_js_walls.gd)" % name)
		if k.has("colors"):
			var c0: Color = consts[k["colors"][0]]
			var got: Color = sm.get_shader_parameter("pb_c0")
			if absf(got.r - c0.r) > 0.01 or absf(got.g - c0.g) > 0.01:
				fails.append("%s: pb_c0 is not the palette colour %s" % [name, k["colors"][0]])
	for c in ["BRICK_RED", "BRICK_DARK", "SILICATE"]:
		var vl: Array = GameData.load_data("wear_materials")["DEPOT6"]["variants"][c]
		if vl.size() != 1 or not String(vl[0]).begins_with("js:"):
			fails.append("%s must point at ONE js: material (no per-piece variants, #501)" % c)
	# Wall pieces carry UV2 = (wall top y, building seed) and the object frame in CUSTOM2/3.
	var mm := Depot6Merge.new()
	mm.wall_data = Vector2(7.5, 0.25)
	mm.box(0, 4, 0, 3, 0, 0.3, "js:js_brick_red")
	mm.wall_data = Vector2(INF, 0.5)
	mm.box(10, 14, 0, 3, 0, 0.3, "js:js_brick_red")
	var holder := Node3D.new()
	var uvs := PackedVector2Array()
	for mi in mm.build(holder, 0.0, 0.0, false):
		uvs = (mi.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	if uvs.is_empty() or not uvs.has(Vector2(7.5, 0.25)) or not uvs.has(Vector2(3.0, 0.5)):
		fails.append("wall meshes do not carry UV2 (top, seed)")
	holder.free()
	if fails.is_empty():
		print("JS_BRICKS OK")
		quit(0)
	else:
		print("JS_BRICKS FAIL: ", "; ".join(fails))
		quit(1)
