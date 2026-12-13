# Bakes the PS1 texture pack (#472, docs/PS1_TEXTURES.md). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_ps1_pack.gd
#   godot --headless --path godot -s res://tools/bake_ps1_pack.gd -- catalog   (also rewrites docs/img/ps1_pack.png, needs python3 + Pillow)
# Reads data/ps1_pack.json; writes godot/materials/ps1/tex/<name>.png and godot/materials/ps1/<name>.tres (world triplanar,
# one tile = `metres` metres, nearest filter). Afterwards run `godot --headless --path godot --import` so the .import files exist.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const DIR := "res://materials/ps1/"

func _initialize() -> void:
	var cfg := GameData.load_data("ps1_pack")["PS1"] as Dictionary
	var texs := cfg["textures"] as Dictionary
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "tex"))
	for name in texs:
		var e := texs[name] as Dictionary
		var img := Ps1Tiles.bake(String(name), e, float(cfg["dither"]))
		img.save_png(ProjectSettings.globalize_path(DIR + "tex/%s.png" % name))
		_write_material(String(name), e, cfg)
		print("%-24s %3d px  %2d colours  seam x %.2f y %.2f" % [name, img.get_width(), colour_count(img), seam_ratio(img, false), seam_ratio(img, true)])
	print("BAKE_PS1 OK: %d textures" % texs.size())
	if OS.get_cmdline_user_args().has("catalog"):
		var py := ProjectSettings.globalize_path("res://tools/ps1_catalog.py")
		var out := []
		var code := OS.execute("python3", [py], out, true)
		print("".join(out).strip_edges())
		if code != 0:
			push_error("catalog failed (python3 + Pillow needed)")
	quit()

static func colour_count(img: Image) -> int:
	var seen := {}
	for y in img.get_height():
		for x in img.get_width():
			seen[img.get_pixel(x, y).to_html(false)] = true
	return seen.size()

# How much the join between the far edge and the near edge differs, compared with the ordinary step between two
# neighbours (1.0 = as smooth as the inside; a visible seam is far above that). `vertical` = the top/bottom join.
static func seam_ratio(img: Image, vertical: bool) -> float:
	var n := img.get_width()
	var edge := 0.0
	var inner := 0.0
	for k in n:
		if vertical:
			edge += absf(img.get_pixel(k, n - 1).get_luminance() - img.get_pixel(k, 0).get_luminance())
			for j in n - 1:
				inner += absf(img.get_pixel(k, j).get_luminance() - img.get_pixel(k, j + 1).get_luminance())
		else:
			edge += absf(img.get_pixel(n - 1, k).get_luminance() - img.get_pixel(0, k).get_luminance())
			for j in n - 1:
				inner += absf(img.get_pixel(j, k).get_luminance() - img.get_pixel(j + 1, k).get_luminance())
	return (edge / n) / maxf(inner / (n * (n - 1)), 0.0001)

func _write_material(name: String, e: Dictionary, cfg: Dictionary) -> void:
	var k := 1.0 / float(e["metres"])
	var text := "[gd_resource type=\"StandardMaterial3D\" format=3]\n\n"
	text += "[ext_resource type=\"Texture2D\" path=\"%stex/%s.png\" id=\"1_tex\"]\n\n" % [DIR, name]
	text += "; PS1 pack (#472): %s. One tile = %s m, mapped in world space (triplanar). Baked from data/ps1_pack.json by tools/bake_ps1_pack.gd.\n" % [e["use"], e["metres"]]
	text += "[resource]\n"
	text += "albedo_color = Color(1, 1, 1, 1)\n"
	text += "metadata/ps1_name = \"%s\"\n" % name
	text += "metadata/metres = %s\n" % e["metres"]
	text += "albedo_texture = ExtResource(\"1_tex\")\n"
	text += "roughness = %s\n" % cfg["roughness"]
	text += "metallic_specular = %s\n" % cfg["metallicSpecular"]
	text += "uv1_scale = Vector3(%.6f, %.6f, %.6f)\n" % [k, k, k]
	text += "uv1_triplanar = true\n"
	text += "uv1_triplanar_sharpness = %s\n" % cfg["triplanarSharpness"]
	text += "uv1_world_triplanar = true\n"
	text += "texture_filter = %d\n" % int(cfg["textureFilter"])
	var f := FileAccess.open(DIR + "%s.tres" % name, FileAccess.WRITE)
	f.store_string(text)
	f.close()
