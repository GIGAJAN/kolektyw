# Wear-layer base textures + materials, the chosen brick, brick_weathered (#481).
#   godot --headless --path godot -s res://test/wear_layers_test.gd
# Prints "WEAR_LAYERS OK" (exit 0) or "WEAR_LAYERS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const MAX_LUM_STD := 0.06  # default low-contrast cap; a variant may set its own "lumStdMax" in the json

func _initialize() -> void:
	var fails: Array[String] = []
	var cfg := GameData.load_data("wear_layers")
	var texs := cfg["textures"] as Dictionary
	for want in ["brick_weathered", "plaster", "concrete", "concrete_floor", "sheet_metal", "planks", "planks_dark", "tiles", "tar_paper", "earth", "silicate_brick", "brick_dark"]:
		if not texs.has(want):
			fails.append("missing texture %s" % want)
	# Every "layer:" name that depot 6 data points at must have a baked material.
	for f in ["wear_materials", "depot6/interiors", "depot6/shells"]:
		var fa := FileAccess.open("res://data/%s.json" % f, FileAccess.READ)
		var rx := RegEx.create_from_string("layer:([a-z_]+)")
		for mt in rx.search_all(fa.get_as_text()):
			if not ResourceLoader.exists("res://materials/layers/%s.tres" % mt.get_string(1)):
				fails.append("%s.json: no material layer:%s" % [f, mt.get_string(1)])
	var all_data := {}
	for name in texs:
		var e := texs[name] as Dictionary
		var a := LayerBases.bake(name, e)
		var b := LayerBases.bake(name, e)
		if a.get_data() != b.get_data():
			fails.append("%s: same seed gave different images" % name)
		var sz := int(e["size"])
		if a.get_width() != sz or a.get_height() != sz:
			fails.append("%s: not %dx%d" % [name, sz, sz])
		var e2 := e.duplicate()
		e2["seed"] = int(e["seed"]) + 1
		if LayerBases.bake(name, e2).get_data() == a.get_data():
			fails.append("%s: another seed gave the same image" % name)
		var n := LayerBases.distinct_colours(a)
		if n <= 150:
			fails.append("%s: only %d colours" % [name, n])
		var sd := LayerBases.luminance_std(a)
		if sd > float(e.get("lumStdMax", MAX_LUM_STD)):
			fails.append("%s: contrast too high: luminance std %.3f" % [name, sd])
		all_data[name] = a.get_data()
		# Seamless: the step across the tile edge must be about as big as the same kind of step (same direction, joint-to-brick
		# or brick-to-joint) between neighbouring pixels inside the tile. A broken wrap gives a much bigger or a different step.
		var sx := 0.0
		var sy := 0.0
		for k in sz:
			sx += a.get_pixel(0, k).get_luminance() - a.get_pixel(sz - 1, k).get_luminance()
			sy += a.get_pixel(k, 0).get_luminance() - a.get_pixel(k, sz - 1).get_luminance()
		if String(e.get("kind", "brick")) == "brick":
			var gx := signf(sx)
			var gy := signf(sy)
			var ix := 0.0
			var iy := 0.0
			var nix := 0
			var niy := 0
			for k in sz:
				for j in sz - 1:
					var dx := (a.get_pixel(j + 1, k).get_luminance() - a.get_pixel(j, k).get_luminance()) * gx
					var dy := (a.get_pixel(k, j + 1).get_luminance() - a.get_pixel(k, j).get_luminance()) * gy
					if dx > 0.03:
						ix += dx
						nix += 1
					if dy > 0.03:
						iy += dy
						niy += 1
			var ex := absf(sx) / sz
			var ey := absf(sy) / sz
			var mx := ix / maxf(nix, 1)
			var my := iy / maxf(niy, 1)
			if ex > 1.6 * mx or ey > 1.6 * my:
				fails.append("%s: seam visible (x %.3f vs %.3f, y %.3f vs %.3f)" % [name, ex, mx, ey, my])
		else:
			# Calm textures: the mean step across the tile edge must not be bigger than the biggest mean step between any two
			# inner neighbour columns / rows (a feature line on the edge wraps to an equal step; a broken wrap gives a bigger one).
			var ed := 0.0
			var inn := 0.0
			for j in sz - 1:
				var cx := 0.0
				var cy := 0.0
				for k in sz:
					cx += absf(a.get_pixel(j + 1, k).get_luminance() - a.get_pixel(j, k).get_luminance())
					cy += absf(a.get_pixel(k, j + 1).get_luminance() - a.get_pixel(k, j).get_luminance())
				inn = maxf(inn, maxf(cx, cy) / sz)
			var exs := 0.0
			var eys := 0.0
			for k in sz:
				exs += absf(a.get_pixel(0, k).get_luminance() - a.get_pixel(sz - 1, k).get_luminance())
				eys += absf(a.get_pixel(k, 0).get_luminance() - a.get_pixel(k, sz - 1).get_luminance())
			ed = maxf(exs, eys) / sz
			if ed > 1.5 * inn + 0.002:
				fails.append("%s: seam visible (edge step %.4f vs biggest inner %.4f)" % [name, ed, inn])
		var m := load("res://materials/layers/%s.tres" % name) as ShaderMaterial
		if m == null:
			fails.append("%s.tres is not a ShaderMaterial" % name)
		elif m.get_shader_parameter("base_tex") == null or m.get_shader_parameter("noise_tex") == null:
			fails.append("%s: textures not set on the material" % name)
		var d := Depot6Merge.material("layer:%s" % name)
		if not (d is ShaderMaterial) or Depot6Merge.material("layer:%s" % name) != d:
			fails.append("%s: Depot6Merge layer material not a cached ShaderMaterial" % name)
	# Depot 6 BRICK_RED walls use the calm JS brick + wall_wear shader (#483, #501): ONE material, a ShaderMaterial; the layer material stays for other places.
	var wm := GameData.load_data("wear_materials")
	if wm["DEPOT6"]["variants"]["BRICK_RED"] != ["js:js_brick_red"]:
		fails.append("wear_materials.json must point BRICK_RED at the single js:js_brick_red (#501)")
	if not (Depot6Merge.material("js:js_brick_red") is ShaderMaterial):
		fails.append("js:js_brick_red is not a ShaderMaterial (#501)")
	if fails.is_empty():
		print("WEAR_LAYERS OK")
		quit(0)
	else:
		print("WEAR_LAYERS FAIL: ", "; ".join(fails))
		quit(1)
