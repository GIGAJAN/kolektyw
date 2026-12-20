# Depot 6 wear textures (#468): mapped colours get a world-triplanar textured material, the rest stay flat.
#   godot --headless --path godot -s res://test/depot6_wear_test.gd
# Prints "DEPOT6WEAR OK" (exit 0) or "DEPOT6WEAR FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

func _initialize() -> void:
	var fails: Array[String] = []
	for c in ["BRICK_RED", "BRICK_DARK", "SILICATE", "CONCRETE", "CONCRETE_DARK", "ASPHALT", "BALLAST", "WOOD", "WOOD_DARK", "RUST", "STEEL_DARK", "DIRT", "MUD", "GRASS_DULL", "PLASTER", "LOCO_GREEN"]:
		var m := Depot6Merge.material(c)
		if m.albedo_texture == null or not m.uv1_triplanar or not m.uv1_world_triplanar:
			fails.append("%s not textured/triplanar" % c)
		if Depot6Merge.material(c) != m:
			fails.append("%s material not cached" % c)
	for c in ["TAR", "GLASS_DIRTY", "COPPER", "ALUMINIUM", "COAL"]:
		if Depot6Merge.material(c).albedo_texture != null:
			fails.append("%s should stay flat" % c)
	# #552: plaster / concrete WALLS use the wall wear shader; props and trim in the same colours use the surface_wear material (#588).
	var shells := (GameData.load_data("depot6/shells") as Dictionary)
	var zone := Depot6Zone.new("t", shells, 0.0)
	zone.wall_seed = 0.3
	zone.wall("x", 0.0, 4.0, 0.0, 0.4, 3.0, "plaster")
	zone.wall("x", 0.0, 4.0, 5.0, 5.4, 3.0, "concrete")
	zone.wall("x", 0.0, 4.0, 8.0, 8.4, 3.0, "darkConcrete")
	zone.box(10.0, 11.0, 0.0, 1.0, 0.0, 1.0, "plaster")
	zone.box(12.0, 13.0, 0.0, 1.0, 0.0, 1.0, "concrete")
	zone.box(14.0, 15.0, 0.0, 1.0, 0.0, 1.0, "darkConcrete")
	var holder := Node3D.new()
	var wall_ok := 0
	var prop_ok := 0
	for mi in zone.merge.build(holder, 0.0, 0.0, false):
		var mat := (mi as MeshInstance3D).mesh.surface_get_material(0)
		var uv2 = (mi.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]  # Nil on flat props
		if mat is ShaderMaterial and (mat as ShaderMaterial).shader.resource_path.ends_with("wall_wear.gdshader"):
			wall_ok += 1
			if uv2 == null or not (uv2 as PackedVector2Array).has(Vector2(3.0, 0.3)):
				fails.append("wall shader mesh has no UV2 (top, seed)")
		elif mat is ShaderMaterial and (mat as ShaderMaterial).shader.resource_path.ends_with("surface_wear.gdshader"):  # #588: props use surface_wear now
			prop_ok += 1
	holder.free()
	if wall_ok != 3 or prop_ok != 3:
		fails.append("plaster/concrete: %d wall shader meshes (want 3), %d surface_wear prop meshes (want 3)" % [wall_ok, prop_ok])
	for n in ["js_plaster_wall", "js_concrete_wall", "js_concrete_dark_wall"]:
		var sm := Depot6Merge.material("js:%s" % n) as ShaderMaterial
		if sm == null or sm.shader == null or not sm.shader.resource_path.ends_with("wall_wear.gdshader") or int(sm.get_shader_parameter("kind")) == 0:
			fails.append("%s is not a wall_wear plaster/concrete material (run tools/bake_js_walls.gd)" % n)
		elif sm.get_shader_parameter("base_tex") != null or sm.get_shader_parameter("brick_tex") != null:
			fails.append("%s still carries a tile texture: depot 6 walls are drawn whole-object in the shader (#616)" % n)
	# #588: every tiled depot 6 surface is the calm tile + surface_wear.gdshader (wear by world position, no 4-6 m repeat)
	var surf := ["js_concrete", "js_concrete_dark", "js_plaster", "js_fence", "js_roof_rust", "js_roof_rust_light", "js_roof_rust_heavy", "js_tar", "js_rust", "js_steel_dark", "js_wagon_red", "js_loco_green", "js_wood", "js_wood_dark_heavy"]
	for n in surf:
		var sm := Depot6Merge.material("js:%s" % n) as ShaderMaterial
		if sm == null or sm.shader == null or not sm.shader.resource_path.ends_with("surface_wear.gdshader") or sm.get_shader_parameter("base_tex") != null:
			fails.append("js:%s is not a tile-free surface_wear material (#616)" % n)
	for n in ["sheet_galvanized", "sheet_galvanized_light", "grating_deck", "grating_deck_heavy"]:
		var sm := Depot6Merge.material("ps1:%s" % n) as ShaderMaterial
		if sm == null or sm.shader == null or not sm.shader.resource_path.ends_with("surface_wear.gdshader") or float(sm.get_shader_parameter("sf_rust")) <= 0.0:
			fails.append("ps1:%s is not a surface_wear material with rust" % n)
	if fails.is_empty():
		print("DEPOT6WEAR OK")
		quit(0)
	else:
		print("DEPOT6WEAR FAIL: ", "; ".join(fails))
		quit(1)
