# Depot 6 wear textures (#468): mapped colours get a world-triplanar textured material, the rest stay flat.
#   godot --headless --path godot -s res://test/depot6_wear_test.gd
# Prints "DEPOT6WEAR OK" (exit 0) or "DEPOT6WEAR FAIL: <reason>" (exit 1).
extends SceneTree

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
	if fails.is_empty():
		print("DEPOT6WEAR OK")
		quit(0)
	else:
		print("DEPOT6WEAR FAIL: ", "; ".join(fails))
		quit(1)
