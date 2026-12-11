# Runs while Godot imports a place's .glb (set in <place>.glb.import by bake_place.gd).
# 1) Palette rule: a flat-colour material (no texture) whose JS colour is EXACTLY a palette colour
#    becomes the shared godot/materials/*.tres. The JS hex is in the material name ("m12_8f8d84").
# 2) fog:false materials of the JS game (the yard seen through the windows) get disable_fog.
@tool
extends EditorScenePostImport

const NAME_RE := "^m\\d+_([0-9a-f]{6})(\\|nofog)?$"

var _palette: Dictionary = {}  # "8f8d84" -> StandardMaterial3D from res://materials
var _re := RegEx.new()
var _swapped := 0
var _nofog := 0

func _post_import(scene: Node) -> Object:
	_re.compile(NAME_RE)
	var dir := DirAccess.open("res://materials")
	if dir != null:
		for file in dir.get_files():
			if file.get_extension() != "tres":
				continue
			var m := load("res://materials/" + file) as StandardMaterial3D
			if m != null:
				_palette[m.albedo_color.to_html(false)] = m
	_walk(scene)
	print("place_post_import: %d surfaces use a palette material, %d materials without fog" % [_swapped, _nofog])
	return scene

func _walk(node: Node) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh is ArrayMesh:
		var mesh := (node as MeshInstance3D).mesh as ArrayMesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as StandardMaterial3D
			if mat == null or mat.resource_path.begins_with("res://materials/"):
				continue
			var hit := _re.search(mat.resource_name)
			if hit == null:
				continue
			if hit.get_string(2) != "":
				mat.disable_fog = true
				_nofog += 1
			var plain := mat.albedo_texture == null and mat.normal_texture == null and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
				and mat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and not mat.vertex_color_use_as_albedo \
				and not mat.emission_enabled and mat.metallic < 0.05
			if plain and _palette.has(hit.get_string(1)):
				mesh.surface_set_material(i, _palette[hit.get_string(1)])
				_swapped += 1
	for child in node.get_children():
		_walk(child)
