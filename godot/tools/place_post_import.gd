# Runs while Godot imports a place's .glb (set in <place>.glb.import by bake_place.gd).
# 1) Palette rule: a flat-colour material (no texture) whose JS colour is EXACTLY a palette colour
#    becomes the shared godot/materials/*.tres. The JS hex is in the material name ("m12_8f8d84").
#    The shared materials carry a dirty tiling texture (#445, data/wear_materials.json). A flat colour that is NOT exactly a
#    palette colour but lies close to one (RGB distance below "nearestPaletteDistance") gets a copy of that palette material
#    with the glb's OWN colour, so walls in off-palette greys and browns are dirty too and keep the colour they had.
#    One copy per hex, shared by every surface of that colour.
# 2) fog:false materials of the JS game (the yard seen through the windows) get disable_fog.
@tool
extends EditorScenePostImport

const NAME_RE := "^m\\d+_([0-9a-f]{6})(\\|nofog)?$"

var _palette: Dictionary = {}  # "8f8d84" -> StandardMaterial3D from res://materials
var _re := RegEx.new()
const GameData := preload("res://scripts/game_data.gd")

var _family: Dictionary = {}  # "85837b" -> copy of the nearest palette material in that colour (null = none is close enough)
var _max_dist := 0.12
var _skip: Array = []  # palette materials that must not lend their texture to other colours (a tile grid on a fence)
var _swapped := 0
var _textured := 0
var _flat := 0
var _nofog := 0

func _post_import(scene: Node) -> Object:
	_re.compile(NAME_RE)
	var cfg := GameData.load_data("wear_materials")["WEAR"] as Dictionary
	_max_dist = float(cfg["nearestPaletteDistance"])
	_skip = cfg["nearestSkip"] as Array
	var dir := DirAccess.open("res://materials")
	if dir != null:
		for file in dir.get_files():
			if file.get_extension() != "tres":
				continue
			var m := load("res://materials/" + file) as StandardMaterial3D
			if m != null:
				_palette[String(m.get_meta("palette_hex", m.albedo_color.to_html(false)))] = m  # albedo_color itself is lifted, see bake_wear_materials.gd
	_walk(scene)
	print("place_post_import %s: %d surfaces use a palette material, %d the textured copy of a near palette colour (%d colours), %d stay flat, %d materials without fog" % [get_source_file().get_file(), _swapped, _textured, _family.size(), _flat, _nofog])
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
			if not plain:
				continue
			var hex := hit.get_string(1)
			if _palette.has(hex):
				mesh.surface_set_material(i, _palette[hex])
				_swapped += 1
				continue
			var near := _near_copy(hex, mat)
			if near != null:
				mesh.surface_set_material(i, near)
				_textured += 1
			else:
				_flat += 1
	for child in node.get_children():
		_walk(child)

# The nearest palette material to this colour, copied with the glb's own colour; null if nothing is close or the colour is white.
func _near_copy(hex: String, mat: StandardMaterial3D) -> StandardMaterial3D:
	if _family.has(hex):
		return _family[hex]
	var best: StandardMaterial3D = null
	var best_d := _max_dist
	if hex != "ffffff":
		for key in _palette:
			var pm := _palette[key] as StandardMaterial3D
			if pm.resource_path.get_file().get_basename() in _skip:
				continue
			# RGB distance plus how different the colourfulness is: dark steel must not borrow plank grain, silicate brick no moss.
			var pc := Color(String(pm.get_meta("palette_hex", "ffffff")))
			var dist := Vector3(pc.r - mat.albedo_color.r, pc.g - mat.albedo_color.g, pc.b - mat.albedo_color.b).length() \
				+ 1.5 * absf(_chroma(pc) - _chroma(mat.albedo_color))
			if dist < best_d:
				best_d = dist
				best = pm
	var copy: StandardMaterial3D = null
	if best != null:
		copy = best.duplicate() as StandardMaterial3D
		var lin := mat.albedo_color.srgb_to_linear()  # the glb's colour, lifted like the palette material's (the texture is darker on average)
		var lift := best.get_meta("lift", Vector3.ONE) as Vector3
		copy.albedo_color = Color(lin.r * lift.x, lin.g * lift.y, lin.b * lift.z).linear_to_srgb()
		copy.cull_mode = mat.cull_mode
		copy.resource_name = mat.resource_name
	_family[hex] = copy
	return copy

func _chroma(c: Color) -> float:
	return maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
