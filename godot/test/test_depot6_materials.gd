# Depot 6 material audit (#599): walks every MeshInstance3D surface of the built map and fails on
#   1. a StandardMaterial3D with an albedo texture (an old tile with baked wear: it repeats and shows seams), or a ShaderMaterial that is
#      not one of the approved world-position wear shaders (flat untextured materials, glass, glow, flat: are fine);
#   (#601) an embedded old-model picture that is repeated (uv scale above 1) counts as a tile and is an offence too;
#   2. a thin box (< Depot6Merge.THIN on any axis) of a brick colour that still gets a patterned tile instead of a flat palette colour.
# Exceptions live in data/depot6/material_allowlist.json (ideally empty).
#   godot --headless --path godot -s res://test/test_depot6_materials.gd
# Prints "DEPOT6MATERIALS OK" (exit 0) or the offenders and "DEPOT6MATERIALS FAIL" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const APPROVED := ["surface_wear", "wall_wear", "floor_wear", "js_ground_wear", "ground_wear", "roof_wear", "shed_wear", "fence_photo", "rolling_wear", "track_photo", "wear_layers", "station_photo", "wall_photo", "hall_floor_photo", "hall_wall_photo", "hall_concrete_photo", "gallery_photo", "gallery_glass_photo", "old_photo", "growth_photo", "poplar", "forest_wall", "wall_shared_photo", "warehouse_photo", "shed_photo", "roof_photo", "yard_slabs", "ramp_wear", "hut_boards", "catenary_photo", "lit_window"]

var _builder: Node3D
var _allow_nodes: Array = []
var _allow_mats: Array = []
var _allow_tex: Array = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var al := GameData.load_data("depot6/material_allowlist")
	_allow_nodes = al.get("nodePrefixes", [])
	_allow_mats = al.get("materials", [])
	_allow_tex = al.get("texturePrefixes", [])
	_run()

func _run() -> void:
	var fails: Array[String] = []
	var packed := load("res://scenes/places/depot6.tscn") as PackedScene
	_builder = packed.instantiate()
	root.add_child(_builder)
	await physics_frame
	await physics_frame
	var seen := {}
	var n_surf := 0
	for mi in _builder.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var path := String(_builder.get_path_to(m))
		if _allow_nodes.any(func(p): return path.begins_with(String(p))):
			continue
		for s in m.mesh.get_surface_count():
			n_surf += 1
			var mat: Material = m.get_surface_override_material(s)
			if mat == null:
				mat = m.mesh.surface_get_material(s)
			var why := _offence(mat)
			if why == "":
				continue
			var key := path + "|" + why
			if seen.has(key):
				continue
			seen[key] = true
			var p := m.global_transform * m.get_aabb().get_center()
			fails.append("%s at (%.0f, %.0f, %.0f): %s" % [path, p.x, p.y, p.z, why])
	# 2. thin brick boxes must be flat
	for c in Depot6Merge.THIN_FLAT:
		for dims in [Vector3(0.1, 2.0, 1.0), Vector3(2.0, 0.1, 1.0), Vector3(1.0, 2.0, 0.1)]:
			var merge := Depot6Merge.new()
			merge.cell = 0.0
			merge.box(0.0, dims.x, 0.0, dims.y, 0.0, dims.z, c)
			var hold := Node3D.new()
			for mi in merge.build(hold, 0.0, 0.0, false):
				var mat := (mi as MeshInstance3D).mesh.surface_get_material(0)
				if mat is ShaderMaterial or (mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture != null):
					fails.append("thin box %s %s has a patterned material (%s)" % [c, dims, mat.resource_path])
			hold.free()
	print("DEPOT6MATERIALS surfaces checked: %d" % n_surf)
	_builder.queue_free()
	if fails.is_empty():
		print("DEPOT6MATERIALS OK")
		quit(0)
	else:
		for f in fails:
			print("OFFENDER: " + f)
		print("DEPOT6MATERIALS FAIL: %d offenders" % fails.size())
		quit(1)

# "" = fine, else the reason.
func _offence(mat: Material) -> String:
	if mat == null:
		return ""
	if _allow_mats.has(mat.resource_path):
		return ""
	var nm := mat.resource_path if mat.resource_path != "" else mat.get_class()
	if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture != null:
		var tp := (mat as StandardMaterial3D).albedo_texture.resource_path
		if _allow_tex.any(func(p): return tp.begins_with(String(p))):
			# one-off pictures may be UV-mapped, but one that the export REPEATS (uv scale above 1) is a tile in disguise (#601)
			var sc := (mat as StandardMaterial3D).uv1_scale
			if tp.begins_with("res://places/") and (sc.x > 1.01 or sc.y > 1.01):
				return "embedded texture repeated %.1f x %.1f times (a tile with its seam and baked stains): list it in wear_materials.json oldEmbedTiles: %s" % [sc.x, sc.y, tp]
			return ""
		return "textured StandardMaterial3D (old tile, no world-position wear): %s" % nm
	if mat is ShaderMaterial:
		var sh := (mat as ShaderMaterial).shader
		var sp := sh.resource_path if sh != null else ""
		for a in APPROVED:
			if sp.ends_with("%s.gdshader" % a):
				return ""
		if sp.contains("retro") or sp.contains("sky"):
			return ""
		if (mat as ShaderMaterial).get_shader_parameter("atlas") != null or nm.contains("/obj/"):
			return ""
		return "ShaderMaterial with unapproved shader %s: %s" % [sp, nm]
	if not (mat is BaseMaterial3D) and not (mat is ShaderMaterial):
		return "unknown material class %s" % mat.get_class()
	return ""
