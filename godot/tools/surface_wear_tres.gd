# Writes the .tres of a surface-wear material (#588): shaders/surface_wear.gdshader on a calm tile, numbers from
# data/wear_layers.json "surface" (common block + "kinds" override), colours by Palette name. Shared by the bakers
# (bake_js_ground.gd, bake_js_metal.gd, bake_js_fence.gd, bake_ps1_pack.gd) so every material is written the same way.
class_name SurfaceWearTres
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SKIP := ["_comment", "kinds", "wearByStep", "tileM"]

# kind = key in "surface"."kinds" (e.g. "js_concrete"), tex_path = the calm tile, tile_m = metres one tile covers,
# step = "_light" / "" / "_heavy" (picks wear from wearByStep, or pass `wear` to set it directly), note = comment line for the .tres.
static func write(out_path: String, kind: String, tex_path: String, tile_m: float, step: String, note: String, wear := -1.0) -> void:
	var s: Dictionary = GameData.load_data("wear_layers")["surface"]
	var pal := (Palette.new().get_script() as GDScript).get_script_constant_map()
	var vals := {}
	for key in s:
		if key not in SKIP:
			vals[key] = s[key]
	var kd: Dictionary = (s["kinds"] as Dictionary)[kind]
	for key in kd:
		if key not in SKIP:
			vals[key] = kd[key]
	var tm := float(kd.get("tileM", tile_m))
	var t := "[gd_resource type=\"ShaderMaterial\" format=3]\n\n"
	t += "[ext_resource type=\"Shader\" path=\"res://shaders/surface_wear.gdshader\" id=\"1_sh\"]\n"
	t += "[ext_resource type=\"Texture2D\" path=\"%s\" id=\"2_tex\"]\n" % tex_path
	t += "[ext_resource type=\"Texture2D\" path=\"res://materials/layers/tex/layer_noise.png\" id=\"3_noise\"]\n\n"
	t += "; %s Surface wear (#588): calm tile + wear by world position. Baked by tools/surface_wear_tres.gd.\n" % note
	t += "[resource]\nshader = ExtResource(\"1_sh\")\nshader_parameter/base_tex = ExtResource(\"2_tex\")\nshader_parameter/noise_tex = ExtResource(\"3_noise\")\n"
	t += "shader_parameter/tile_m = %s\n" % str(tm)
	t += "shader_parameter/wear = %s\n" % str(wear if wear >= 0.0 else float((s["wearByStep"] as Dictionary)[step]))
	for key in vals:
		var v: Variant = vals[key]
		var u := (key as String).to_snake_case()
		if v is String:
			var c: Color = pal[v]
			t += "shader_parameter/%s = Color(%f, %f, %f, 1)\n" % [u, c.r, c.g, c.b]
		else:
			t += "shader_parameter/%s = %s\n" % [u, str(float(v))]
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(t)
	f.close()
