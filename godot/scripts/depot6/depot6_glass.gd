class_name Depot6Glass
extends RefCounted

# Depot 6 window glass, skylight glass and glass blocks (#616): one shared shader material (shaders/glass_proc.gdshader), no texture.
# Every glass vertex carries the frame of its WHOLE window (or glazing strip) in CUSTOM0 / CUSTOM1, so the dirt follows the window.
# Numbers: data/wear_layers.json "glassProc" (colours are palette names).

const FORMAT_CUSTOM := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
static var _mat: ShaderMaterial

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/glass_proc.gdshader") as Shader
		var f := FileAccess.open("res://data/wear_layers.json", FileAccess.READ)
		var d: Dictionary = (JSON.parse_string(f.get_as_text()) as Dictionary).get("glassProc", {})
		var pal: Dictionary = (Palette.new().get_script() as GDScript).get_script_constant_map()
		for k in d:
			if String(k).begins_with("_"):
				continue
			if k == "colors":
				for ck in d[k]:
					_mat.set_shader_parameter(String(ck), pal[String(d[k][ck])])
			else:
				_mat.set_shader_parameter(String(k), float(d[k]))
	return _mat

# frame = [lo Vector3, hi Vector3, seed 0..1, pane pitch m] -> the two per-vertex colours (used as float custom data).
static func frame_pair(lo: Vector3, hi: Vector3, seed01: float, pitch: float) -> Array:
	var a := lo.min(hi)
	var b := lo.max(hi)
	return [Color(a.x, a.y, a.z, seed01), Color(b.x, b.y, b.z, pitch)]

# Adds the custom arrays to `arrays`. c0 / c1 are per vertex (Color holds 4 floats).
static func add_custom(arrays: Array, c0: Array, c1: Array) -> void:
	var f0 := PackedFloat32Array()
	var f1 := PackedFloat32Array()
	for c in c0:
		f0.append_array([c.r, c.g, c.b, c.a])
	for c in c1:
		f1.append_array([c.r, c.g, c.b, c.a])
	arrays[Mesh.ARRAY_CUSTOM0] = f0
	arrays[Mesh.ARRAY_CUSTOM1] = f1
