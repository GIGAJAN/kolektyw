# JS-style painted metal (#483 stage 2): textures exist, tile without a seam, average near the palette colour.
#   godot --headless --path godot -s res://test/js_metal_test.gd      prints "JS_METAL OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

func _initialize() -> void:
	var fails: Array[String] = []
	var pal := {"js_roof_rust": "RUST", "js_tar": "TAR", "js_wagon_red": "OXIDE_RED", "js_steel_dark": "STEEL_DARK", "js_loco_green": "LOCO_GREEN", "js_rust": "RUST"}
	var consts := (Palette.new().get_script() as GDScript).get_script_constant_map()
	var steps := {"js_roof_rust": [""], "js_tar": [""], "js_steel_dark": ["_light", ""]}  # same as STEPS in tools/bake_js_metal.gd
	for base in pal:
		for suffix in steps.get(base, ["_light", "", "_heavy"]):
			var name: String = base + suffix
			var tex := load("res://materials/js/tex/%s.png" % base) as Texture2D  # the _light / _heavy files share the base tile (#588)
			if tex == null:
				fails.append("%s.png missing" % name)
				continue
			var img := tex.get_image()
			if img.is_compressed():
				img.decompress()
			var n := img.get_width()
			# plain ribs/planks/seams make the join test unfair, so compare the join with the inner average step
			# the wrap step must look like the same step inside (a pattern line every 32/64/128 px sits at the wrap)
			var ex := 0.0
			var ey := 0.0
			for k in n:
				ex += absf(img.get_pixel(n - 1, k).get_luminance() - img.get_pixel(0, k).get_luminance()) / n
				ey += absf(img.get_pixel(k, n - 1).get_luminance() - img.get_pixel(k, 0).get_luminance()) / n
			var ix := 0.0
			var iy := 0.0
			for per in [32, 64, 128]:
				var sx := 0.0
				var sy := 0.0
				var cnt := 0
				for j in range(per - 1, n - 1, per):
					for k in n:
						sx += absf(img.get_pixel(j, k).get_luminance() - img.get_pixel(j + 1, k).get_luminance())
						sy += absf(img.get_pixel(k, j).get_luminance() - img.get_pixel(k, j + 1).get_luminance())
						cnt += 1
				ix = maxf(ix, sx / cnt)
				iy = maxf(iy, sy / cnt)
			if ex > ix * 2.0 + 0.004 or ey > iy * 2.0 + 0.004:
				fails.append("%s seam x %.3f/%.3f y %.3f/%.3f" % [name, ex, ix, ey, iy])
			# #588: surface_wear shader on the calm tile; the three files differ only in `wear`, rust comes from the shader
			var sm := Depot6Merge.material("js:%s" % name) as ShaderMaterial
			if sm == null or sm.shader == null or not sm.shader.resource_path.ends_with("surface_wear.gdshader") or sm.get_shader_parameter("base_tex") == null or sm.get_shader_parameter("noise_tex") == null:
				fails.append("%s must be a surface_wear ShaderMaterial (wear by world position)" % name)
			else:
				var want_wear: float = {"_light": 0.5, "": 1.0, "_heavy": 1.6}[suffix]
				if absf(float(sm.get_shader_parameter("wear")) - want_wear) > 0.001:
					fails.append("%s wear %.2f, want %.2f" % [name, float(sm.get_shader_parameter("wear")), want_wear])
				if base != "js_tar" and float(sm.get_shader_parameter("rust_strength")) <= 0.0:
					fails.append("%s has no rust layer in the shader" % name)
				if sm.get_shader_parameter("base_tex") != tex:
					fails.append("%s does not use the calm base tile" % name)
			if suffix == "":
				var t := Color(0, 0, 0)
				for y in n:
					for x in n:
						t += img.get_pixel(x, y)
				var avg := (t / float(n * n)).get_luminance()
				var want: float = (consts[pal[base]] as Color).get_luminance()
				if avg < want * 0.8 or avg > want * 1.2:
					fails.append("%s average %.3f vs palette %.3f" % [name, avg, want])
	var v: Dictionary = GameData.load_data("wear_materials")["DEPOT6"]["variants"]
	for c in ["TAR", "RUST", "OXIDE_RED", "STEEL_DARK", "LOCO_GREEN"]:
		if not JSON.stringify(v.get(c, "")).contains("js:"):
			fails.append("%s not pointed at js: materials" % c)
	if fails.is_empty():
		print("JS_METAL OK")
		quit(0)
	else:
		print("JS_METAL FAIL: ", "; ".join(fails))
		quit(1)
