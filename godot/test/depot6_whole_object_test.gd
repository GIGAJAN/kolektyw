# Depot 6 whole-object guard (#634): every surface material of the built map must be a whole-object look, never a small tile with
# dirt baked in (that repeats, and the repeat shows as a grid on a long wall).
#   - ShaderMaterial with a `proc` uniform: OK only if proc >= 1; with `style`: OK only if style >= 1.
#   - ShaderMaterial with neither: OK only if its shader is on the exception list (data/depot6/whole_object_exceptions.json).
#   - StandardMaterial3D with an albedo texture: FAIL, unless the texture is a UV-mapped one-off picture (material_allowlist
#     "texturePrefixes") or on the exception list. Without a texture (flat colour): OK, nothing can repeat.
# The exception lists are pinned by length: a person must approve any change in the PR, then update the numbers here.
# A built-in negative proof runs every time: a ps1 brick tile and a proc/style = 0 shader must be flagged, or the guard is dead.
#   godot --headless --path godot -s res://test/depot6_whole_object_test.gd
# Prints "DEPOT6_WHOLE_OBJECT OK" (exit 0) or FLAG lines and "DEPOT6_WHOLE_OBJECT FAIL" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const EXCEPTIONS_EXPECTED := 4
const NODE_PREFIXES_EXPECTED := 1
const TEXTURE_PREFIXES_EXPECTED := 2
const ALLOW_MATERIALS_EXPECTED := 0
const TILE_TEXTURES_EXPECTED := 12
const TILE_SKIP_EXPECTED := 1

var _exc: Array = []
var _tex_ok: Array = []
var _census := {}

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _run() -> void:
	var fails: Array[String] = []
	var ed := GameData.load_data("depot6/whole_object_exceptions")
	var al := GameData.load_data("depot6/material_allowlist")
	var ta := GameData.load_data("depot6/tile_allowlist")
	_exc = ed.get("entries", [])
	_tex_ok = al.get("texturePrefixes", [])
	var changed := "exception list changed: a person must approve this in the PR, then update EXPECTED in this test"
	for pair in [["whole_object_exceptions entries", _exc.size(), EXCEPTIONS_EXPECTED], ["material_allowlist nodePrefixes", al.get("nodePrefixes", []).size(), NODE_PREFIXES_EXPECTED],
			["material_allowlist texturePrefixes", _tex_ok.size(), TEXTURE_PREFIXES_EXPECTED], ["material_allowlist materials", al.get("materials", []).size(), ALLOW_MATERIALS_EXPECTED],
			["tile_allowlist textures", ta.get("textures", {}).size(), TILE_TEXTURES_EXPECTED], ["tile_allowlist skipPrefixes", ta.get("skipPrefixes", []).size(), TILE_SKIP_EXPECTED]]:
		if pair[1] != pair[2]:
			fails.append("FLAG %s has %d entries, expected %d: %s" % [pair[0], pair[1], pair[2], changed])
	var packed := load("res://scenes/places/depot6.tscn") as PackedScene
	var builder := packed.instantiate()
	root.add_child(builder)
	await physics_frame
	await physics_frame
	var skip_nodes: Array = al.get("nodePrefixes", [])
	var seen := {}
	var brick_mi: MeshInstance3D = null
	var brick_s := 0
	var shader_mat: Array = []  # [material] with a proc / style uniform, for the negative proof
	for mi in builder.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var path := String(builder.get_path_to(m))
		if skip_nodes.any(func(p): return path.begins_with(String(p))):
			continue
		for s in m.mesh.get_surface_count():
			var mat: Material = m.get_surface_override_material(s)
			if mat == null:
				mat = m.mesh.surface_get_material(s)
			var why := classify(mat)
			if why == "":
				continue
			var key := (mat.resource_path if mat.resource_path != "" else str(mat.get_instance_id())) + "|" + why
			if seen.has(key):
				seen[key][1] += 1
				continue
			seen[key] = [path, 1, why, mat]
		if brick_mi == null and path.to_lower().contains("wall"):
			for s in m.mesh.get_surface_count():
				var mt: Material = m.get_surface_override_material(s)
				if mt == null:
					mt = m.mesh.surface_get_material(s)
				if mt is ShaderMaterial and (mt as ShaderMaterial).shader != null and _has_uniform((mt as ShaderMaterial).shader, "proc"):
					brick_mi = m
					brick_s = s
					break
	for k in seen:
		var e: Array = seen[k]
		var mp: String = (e[3] as Material).resource_path
		fails.append("FLAG %s on %s (x%d): %s" % [mp if mp != "" else (e[3] as Material).get_class(), e[0], e[1], e[2]])
	var cen := []
	for c in _census:
		cen.append("%s=%d" % [c, _census[c]])
	cen.sort()
	print("DEPOT6_WHOLE_OBJECT census: " + ", ".join(cen))
	# Negative proof: the guard must bite on a baked-dirt brick tile and on proc/style = 0.
	var bad := load("res://materials/ps1/brick_red_sooty.tres") as Material
	var w := classify(bad)
	print("DEPOT6_WHOLE_OBJECT negative proof brick_red_sooty.tres: %s" % ("FLAGGED (" + w + ")" if w != "" else "NOT FLAGGED"))
	if w == "":
		fails.append("FLAG guard does not bite: ps1 brick_red_sooty.tres was not flagged")
	if brick_mi != null:  # also the real wall surface with the tile swapped in
		brick_mi.set_surface_override_material(brick_s, bad)
		var mt: Material = brick_mi.get_surface_override_material(brick_s)
		if classify(mt) == "":
			fails.append("FLAG guard does not bite: wall surface override with brick_red_sooty.tres was not flagged")
	var n_bite := 0
	for p in ["proc", "style"]:
		var src := _find_shader_material(builder, p)
		if src == null:
			continue
		var dup := src.duplicate() as ShaderMaterial
		dup.set_shader_parameter(p, 0)
		var w2 := classify(dup)
		print("DEPOT6_WHOLE_OBJECT negative proof %s=0 (%s): %s" % [p, src.shader.resource_path.get_file(), "FLAGGED" if w2 != "" else "NOT FLAGGED"])
		if w2 == "":
			fails.append("FLAG guard does not bite: %s = 0 was not flagged" % p)
		n_bite += 1
	if n_bite < 2:
		fails.append("FLAG guard test could not find both a proc and a style material in depot 6")
	builder.queue_free()
	if fails.is_empty():
		print("DEPOT6_WHOLE_OBJECT OK")
		quit(0)
	else:
		for f in fails:
			print(f)
		print("DEPOT6_WHOLE_OBJECT FAIL: %d flags" % fails.size())
		quit(1)

func _find_shader_material(builder: Node, uniform: String) -> ShaderMaterial:
	for mi in builder.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var mat: Material = m.get_surface_override_material(s)
			if mat == null:
				mat = m.mesh.surface_get_material(s)
			if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null and _has_uniform((mat as ShaderMaterial).shader, uniform):
				return mat
	return null

static func _has_uniform(sh: Shader, uname: String) -> bool:
	for u in sh.get_shader_uniform_list():
		if String(u["name"]) == uname:
			return true
	return false

func _param(mat: ShaderMaterial, uname: String) -> float:
	var v: Variant = mat.get_shader_parameter(uname)
	if v == null:
		v = RenderingServer.shader_get_parameter_default(mat.shader.get_rid(), uname)
	return float(v) if v != null else 0.0

func _count(c: String) -> void:
	_census[c] = int(_census.get(c, 0)) + 1

func _excepted(path: String) -> bool:
	return path != "" and _exc.any(func(e): return path.begins_with(String(e.get("match", "@"))))

# "" = whole-object (fine), else the reason.
func classify(mat: Material) -> String:
	if mat == null:
		return ""
	if _excepted(mat.resource_path):
		_count("excepted")
		return ""
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		var sh := sm.shader
		if sh == null:
			return ""
		if _excepted(sh.resource_path):
			_count("excepted")
			return ""
		if _has_uniform(sh, "triplanar") and not bool(sm.get_shader_parameter("triplanar")):
			_count("uv_mapped")  # rolling stock model in uv mode: its own one-off picture, proc does not apply
			return ""
		if _has_uniform(sh, "use_tex") and not bool(sm.get_shader_parameter("use_tex")):
			_count("flat")  # rolling stock colour without a paint tile: one flat colour, nothing can repeat
			return ""
		var has_proc := _has_uniform(sh, "proc")
		var has_style := _has_uniform(sh, "style")
		if (has_proc or has_style) and Depot6WholeObject.SWITCH.get(sh.resource_path, "") != ("proc" if has_proc else "style"):
			return "%s has a %s switch but is missing from Depot6WholeObject.SWITCH, so depot 6 would not switch it on by default" % [sh.resource_path, "proc" if has_proc else "style"]
		if not has_proc and not has_style:
			return "ShaderMaterial %s has no proc/style switch and is not on the exception list" % sh.resource_path
		if has_proc and _param(sm, "proc") < 1.0:
			return "proc = 0 (old tile mode) in %s" % sh.resource_path.get_file()
		if has_style and _param(sm, "style") < 1.0:
			return "style = 0 (old look) in %s" % sh.resource_path.get_file()
		_count("shader_whole")
		return ""
	if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture != null:
		var tp := (mat as BaseMaterial3D).albedo_texture.resource_path
		if _tex_ok.any(func(p): return tp.begins_with(String(p))) or _excepted(tp):
			_count("one_off_picture")
			return ""
		return "textured StandardMaterial3D (a tile with baked dirt): %s" % tp
	_count("flat")
	return ""
