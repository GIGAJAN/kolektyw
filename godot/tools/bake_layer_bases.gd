# Bakes the wear-layer base textures and their ShaderMaterials (#481). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_layer_bases.gd
# Reads data/wear_layers.json; writes materials/layers/tex/<name>.png, tex/layer_noise.png and materials/layers/<name>.tres.
# Afterwards run `godot --headless --path godot --import` so the .import files exist.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const DIR := "res://materials/layers/"

func _initialize() -> void:
	var cfg := GameData.load_data("wear_layers")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "tex"))
	LayerBases.noise_image(cfg["noise"]).save_png(ProjectSettings.globalize_path(DIR + "tex/layer_noise.png"))
	for name in (cfg["textures"] as Dictionary):
		var e := cfg["textures"][name] as Dictionary
		var img := LayerBases.bake(name, e)
		img.save_png(ProjectSettings.globalize_path(DIR + "tex/%s.png" % name))
		_write_material(name, e, LayerBases.shader_for(cfg, name))
		print("%-12s %d px  %d colours  luminance std %.3f" % [name, img.get_width(), LayerBases.distinct_colours(img), LayerBases.luminance_std(img)])
	print("BAKE_LAYERS OK")
	quit()

func _write_material(name: String, e: Dictionary, s: Dictionary) -> void:
	var t := "[gd_resource type=\"ShaderMaterial\" format=3]\n\n"
	t += "[ext_resource type=\"Shader\" path=\"res://shaders/wear_layers.gdshader\" id=\"1_sh\"]\n"
	t += "[ext_resource type=\"Texture2D\" path=\"%stex/%s.png\" id=\"2_base\"]\n" % [DIR, name]
	t += "[ext_resource type=\"Texture2D\" path=\"%stex/layer_noise.png\" id=\"3_noise\"]\n\n" % DIR
	t += "; Wear layers (#481): calm %s base + dirt by position. Baked from data/wear_layers.json by tools/bake_layer_bases.gd.\n" % name
	t += "[resource]\nshader = ExtResource(\"1_sh\")\n"
	t += "shader_parameter/base_tex = ExtResource(\"2_base\")\nshader_parameter/noise_tex = ExtResource(\"3_noise\")\n"
	t += "shader_parameter/tile_m = %s\n" % float(e["metres"])
	for pair in [["roughness", "roughness"], ["specular", "specular"], ["floorY", "floor_y"], ["macroScale", "macro_scale"], ["macroAmount", "macro_amount"],
			["macroWarm", "macro_warm"], ["grimeHeight", "grime_height"], ["grimeNoise", "grime_noise"], ["grimeStrength", "grime_strength"],
			["streakScale", "streak_scale"], ["streakStretch", "streak_stretch"], ["streakDensity", "streak_density"], ["streakStrength", "streak_strength"]]:
		t += "shader_parameter/%s = %s\n" % [pair[1], float(s[pair[0]])]
	var g := s["grimeTint"] as Array
	t += "shader_parameter/grime_tint = Vector3(%s, %s, %s)\n" % [float(g[0]), float(g[1]), float(g[2])]
	t += "metadata/layer_name = \"%s\"\n" % name
	var f := FileAccess.open(DIR + "%s.tres" % name, FileAccess.WRITE)
	f.store_string(t)
	f.close()
