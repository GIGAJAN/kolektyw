# Depot 6: no surface is painted from an IMAGE any more (#616, CLAUDE.md "Textures: never the old way").
# Builds depot6.tscn and walks every GeometryInstance3D: material_override, every surface override and every mesh material.
# It fails on
#   - a StandardMaterial3D with an albedo_texture (an old tile or a baked picture of a wall, a floor, a crate, a sheet),
#   - a ShaderMaterial whose texture parameter is an image,
# unless the texture is on ALLOW below (path prefix + the reason), or the parameter is on MASKS (an image used only as a cut-out mask:
# the shader reads its alpha, never its colour). Only Godot's NoiseTexture2D / GradientTexture are not images.
#   godot --headless --path godot -s res://test/depot6_no_image_tex_test.gd
# Prints "DEPOT6_NO_IMAGE_TEX OK" (exit 0) or one OFFENDER line per material and "DEPOT6_NO_IMAGE_TEX FAIL" (exit 1).
extends SceneTree

# Texture path prefix -> why it may stay an image. Keep this list SHORT: only lettering, sprites and the player's own kit.
const ALLOW := {
	"res://places/depot6_old/station.glb::ImageTexture_cvsg8": "station signs (КАССА, ЗАЛ ОЖИДАНИЯ, timetable, clock, track diagram): lettering decals",
	"res://places/depot6_old/signalBox.glb::ImageTexture_4vikd": "signal box name plate and track diagram: lettering decals (same sheet as the station)",
	"res://places/depot6_old/guardHut.glb::ImageTexture_c2f2m": "ОХРАНА plate over the guard hut door: lettering decal",
	"res://materials/rolling/boxWagon": "the same lettering and graffiti, cleaned of the old picture's planks, door and rust (tools/bake_boxwagon_letters.gd)",
	"res://materials/foliage/bush_atlas.png": "bush and weed sprites: every card is its own picture, nothing is a surface fill",
	"res://props/fp_arms/": "first-person arms of the player, not a map surface",
	"res://materials/layers/tex/layer_noise.png": "generated noise LUT that wear_layers reads for its stains (no picture of anything)",
	"res://materials/obj/hall_props.png": "#616 other worker: the hall prop atlas is being made procedural in its own branch",
}
# "<shader file>:<parameter>" (a trailing * = any parameter starting so) -> why the texture is allowed there: masks and data maps only,
# the colour always comes from the procedural shader.
const MASKS := {
	"old_facade.gdshader:pic": "warehouse inner-wall outline: only its alpha is read (window holes, gate arch), brick / plaster is procedural",
	"ground_wear.gdshader:map_*": "ground maps made in code from the layout (where asphalt, ballast, mud, oil... lie): 0..1 coverage per cell, no picture",
}
# Node path prefixes (from the place root) that are not map surfaces.
const SKIP_NODES := {
	"Player": "the player's own torch and arms (first-person kit), not part of the depot",
}

var _fails := {}

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var scene := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var n := 0
	for g in scene.find_children("*", "GeometryInstance3D", true, false):
		var path := String(scene.get_path_to(g))
		if SKIP_NODES.keys().any(func(p): return path.begins_with(String(p))):
			continue
		var gi := g as GeometryInstance3D
		var mats: Array = [gi.material_override]
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			var mi := gi as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				mats.append(mi.get_surface_override_material(s))
				mats.append(mi.mesh.surface_get_material(s))
		for m in mats:
			n += 1
			_check(m as Material, path)
	print("DEPOT6_NO_IMAGE_TEX materials checked: %d" % n)
	scene.queue_free()
	if _fails.is_empty():
		print("DEPOT6_NO_IMAGE_TEX OK")
		quit(0)
		return
	var keys := _fails.keys()
	keys.sort()
	for k in keys:
		print("OFFENDER: %s  (%d x, e.g. %s)" % [k, (_fails[k] as Array)[0], (_fails[k] as Array)[1]])
	print("DEPOT6_NO_IMAGE_TEX FAIL: %d image textures" % keys.size())
	quit(1)

func _check(m: Material, where: String) -> void:
	if m == null:
		return
	if m is StandardMaterial3D:
		var t := (m as StandardMaterial3D).albedo_texture
		if t != null and not _allowed(t):
			_fail("StandardMaterial3D albedo %s" % _name(t), where)
	elif m is ShaderMaterial and (m as ShaderMaterial).shader != null:
		var sm := m as ShaderMaterial
		var sh := sm.shader.resource_path.get_file()
		for u in sm.shader.get_shader_uniform_list():
			var v: Variant = sm.get_shader_parameter(u["name"])
			if v is Texture2D and not _allowed(v) and not _mask("%s:%s" % [sh, u["name"]]):
				_fail("%s %s = %s" % [sh, u["name"], _name(v)], where)
	if m.next_pass != null:
		_check(m.next_pass, where)

# Every texture counts as an image (a PNG, one embedded in a glb, or a picture painted into an ImageTexture in code), except
# Godot's own generated noise and gradients.
func _allowed(t: Texture2D) -> bool:
	if t is NoiseTexture2D or t is GradientTexture1D or t is GradientTexture2D:
		return true
	var p := t.resource_path
	return ALLOW.keys().any(func(a): return p.begins_with(String(a)))

func _mask(key: String) -> bool:
	return MASKS.keys().any(func(k): return key == k or (String(k).ends_with("*") and key.begins_with(String(k).trim_suffix("*"))))

func _name(t: Texture2D) -> String:
	return t.resource_path if t.resource_path != "" else "<%s %dx%d made in code>" % [t.get_class(), t.get_width(), t.get_height()]

func _fail(key: String, where: String) -> void:
	if not _fails.has(key):
		_fails[key] = [0, where]
	_fails[key][0] += 1
