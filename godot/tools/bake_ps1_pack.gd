# Bakes the two code-drawn metal tiles of depot 6 (#472, docs/PS1_TEXTURES.md). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_ps1_pack.gd
# Reads data/ps1_pack.json; writes godot/materials/ps1/tex/<name>.png and godot/materials/ps1/<name>.tres (surface_wear shader,
# one tile = `metres` metres). Afterwards run `godot --headless --path godot --import` so the .import files exist.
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
		# #588: calm tile + surface_wear.gdshader, light / heavy = the `wear` uniform
		SurfaceWear.write(DIR + "%s.tres" % name, String(it["base"]), "%stex/%s.png" % [DIR, name], float(e["metres"]), "", "PS1 pack (#472): %s." % e["use"], float(it["wear"]))
		print("%-30s %3d px  wear %.2f  %2d colours  seam x %.2f y %.2f" % [name, img.get_width(), it["wear"], colour_count(img), seam_ratio(img, false), seam_ratio(img, true)])
	print("BAKE_PS1 OK: %d textures (%d base)" % [items.size(), (cfg["textures"] as Dictionary).size()])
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
