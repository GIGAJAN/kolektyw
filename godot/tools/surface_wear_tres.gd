# Writes the .tres of a depot 6 surface material (#616): shaders/surface_wear.gdshader draws slabs, plates, boards, grating... itself from the
# world position and the box of the whole object (shaders/obj_proc.gdshaderinc), so the material has NO texture, only numbers. Numbers: data/wear_layers.json
# "surfaceProc" ("common" + the block of the material under "kinds", which may override any common key). Colours are Palette names.
# Shared by the bakers (bake_js_ground.gd, bake_js_metal.gd, bake_js_fence.gd, bake_ps1_pack.gd) so every material is written the same way.
# The old arguments tex_path / tile_m are kept so the callers did not change; they are not used any more (no tile).
class_name SurfaceWearTres
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SPECIAL := ["_comment", "fam", "c0", "c1", "c2", "lift", "cell", "jit", "rowrand", "stagger"]  # not plain uniforms

static func _col(pal: Dictionary, name: String, k := 1.0) -> String:
	var c: Color = pal[name]
	return "Color(%f, %f, %f, 1)" % [minf(c.r * k, 1.0), minf(c.g * k, 1.0), minf(c.b * k, 1.0)]

# kind = key in "surfaceProc"."kinds" (e.g. "js_concrete"), step = "_light" / "" / "_heavy" (picks wear from wearByStep, or pass `wear` to set it directly),
# note = comment line for the .tres.
static func write(out_path: String, kind: String, _tex_path: String, _tile_m: float, step: String, note: String, wear := -1.0) -> void:
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(material_text(kind, step, note, wear))
	f.close()

static func material_text(kind: String, step: String, note: String, wear := -1.0) -> String:
	var sp: Dictionary = GameData.load_data("wear_layers")["surfaceProc"]
	var pal := (Palette.new().get_script() as GDScript).get_script_constant_map()
	var nums: Dictionary = (sp["common"] as Dictionary).duplicate()
	var kd: Dictionary = (sp["kinds"] as Dictionary)[kind]
	for key in kd:
		if key not in SPECIAL:
			nums[key] = kd[key]
	var t := "[gd_resource type=\"ShaderMaterial\" format=3]\n\n"
	t += "[ext_resource type=\"Shader\" path=\"res://shaders/surface_wear.gdshader\" id=\"1_sh\"]\n\n"
	t += "; %s Whole-object surface (#616): drawn in the shader by world position and the box of the object, no texture. Baked by tools/surface_wear_tres.gd.\n" % note
	t += "[resource]\nshader = ExtResource(\"1_sh\")\n"
	t += "shader_parameter/fam = %d\n" % int(kd["fam"])
	t += "shader_parameter/wear = %s\n" % str(wear if wear >= 0.0 else float((sp["wearByStep"] as Dictionary)[step]))
	var lift := float(kd.get("lift", 1.0))
	t += "shader_parameter/sf_c0 = %s\n" % _col(pal, String(kd["c0"]), lift)
	for i in [1, 2]:
		if kd.has("c%d" % i):
			t += "shader_parameter/sf_c%d = %s\n" % [i, _col(pal, String(kd["c%d" % i]))]
	if kd.has("cell"):
		t += "shader_parameter/sf_cell = Vector2(%s, %s)\n" % [str(float(kd["cell"][0])), str(float(kd["cell"][1]))]
	if kd.has("jit"):
		t += "shader_parameter/sf_jit = Vector2(%s, %s)\n" % [str(float(kd["jit"][0])), str(float(kd["jit"][1]))]
	if kd.has("rowrand"):
		t += "shader_parameter/sf_rowrand = %s\n" % str(float(kd["rowrand"]))
	if kd.has("stagger"):
		t += "shader_parameter/sf_stagger = %s\n" % str(float(kd["stagger"]))
	for key in nums:
		var v: Variant = nums[key]
		var u := (key as String).to_snake_case()
		if v is String:
			t += "shader_parameter/%s = %s\n" % [u, _col(pal, v)]
		elif key == "opPatchN":
			t += "shader_parameter/%s = %d\n" % [u, int(v)]
		else:
			t += "shader_parameter/%s = %s\n" % [u, str(float(v))]
	return t
