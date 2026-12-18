# Bakes the PS1 texture pack (#472, docs/PS1_TEXTURES.md). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_ps1_pack.gd
#   godot --headless --path godot -s res://tools/bake_ps1_pack.gd -- catalog   (also rewrites docs/img/ps1_pack.png, needs python3 + Pillow)
# Reads data/ps1_pack.json; writes godot/materials/ps1/tex/<name>.png and godot/materials/ps1/<name>.tres (world triplanar,
# one tile = `metres` metres, nearest filter). Afterwards run `godot --headless --path godot --import` so the .import files exist.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const SurfaceWear := preload("res://tools/surface_wear_tres.gd")
const DIR := "res://materials/ps1/"

func _initialize() -> void:
	var cfg := GameData.load_data("ps1_pack")["PS1"] as Dictionary
	var items := Ps1Tiles.entries(cfg)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "tex"))
	for it in items:
		var name := String(it["name"])
		var e := it["entry"] as Dictionary
		var img := Ps1Tiles.bake(String(it["base"]), e, float(cfg["dither"]), -1, float(it["wear"]))
		img.save_png(ProjectSettings.globalize_path(DIR + "tex/%s.png" % name))
		_write_material(name, e, cfg, float(it["wear"]), String(it["base"]))
		print("%-30s %3d px  wear %.2f  %2d colours  seam x %.2f y %.2f" % [name, img.get_width(), it["wear"], colour_count(img), seam_ratio(img, false), seam_ratio(img, true)])
	print("BAKE_PS1 OK: %d textures (%d base)" % [items.size(), (cfg["textures"] as Dictionary).size()])
	if OS.get_cmdline_user_args().has("catalog"):
		for arg in [[], ["wear"]]:  # docs/img/ps1_pack.png (base only) and ps1_pack_wear.png (light | base | heavy)
			var out := []
			var code := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/ps1_catalog.py")] + arg, out, true)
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

func _write_material(name: String, e: Dictionary, cfg: Dictionary, wear: float, base: String) -> void:
	if bool(e.get("shaderWear", false)):  # #588: calm tile + surface_wear.gdshader, light / heavy = the `wear` uniform
		SurfaceWear.write(DIR + "%s.tres" % name, base, "%stex/%s.png" % [DIR, name], float(e["metres"]), "", "PS1 pack (#472): %s." % e["use"], wear)
		return
	var k := 1.0 / float(e["metres"])
	var text := "[gd_resource type=\"StandardMaterial3D\" format=3]\n\n"
	text += "[ext_resource type=\"Texture2D\" path=\"%stex/%s.png\" id=\"1_tex\"]\n\n" % [DIR, name]
	var worn := "" if wear == 1.0 else " Wear variant of %s (wear %s: %s)." % [base, wear, "less damage" if wear < 1.0 else "more damage"]
	text += "; PS1 pack (#472): %s.%s One tile = %s m, mapped in world space (triplanar). Baked from data/ps1_pack.json by tools/bake_ps1_pack.gd.\n" % [e["use"], worn, e["metres"]]
	text += "[resource]\n"
	text += "albedo_color = Color(1, 1, 1, 1)\n"
	text += "metadata/ps1_name = \"%s\"\n" % name
	text += "metadata/metres = %s\n" % e["metres"]
	if wear != 1.0:
		text += "metadata/ps1_base = \"%s\"\n" % base
		text += "metadata/ps1_wear = %s\n" % wear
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
