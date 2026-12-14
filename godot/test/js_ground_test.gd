# JS-style painted ground (#483 stage 3): textures exist, tile without a seam, average near the palette colour.
#   godot --headless --path godot -s res://test/js_ground_test.gd      prints "JS_GROUND OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

func _initialize() -> void:
	var fails: Array[String] = []
	var pal := {"js_grass": "GRASS_DULL", "js_grass_dark": "GRASS_DARK", "js_grass_light": "GRASS_LIGHT", "js_dirt": "DIRT", "js_mud": "MUD", "js_asphalt": "ASPHALT", "js_ballast": "BALLAST", "js_fence": "FENCE_GREY", "js_floor": "CONCRETE_DARK"}
	var consts := (Palette.new().get_script() as GDScript).get_script_constant_map()
	for base in pal:
		for suffix in (["_light", "", "_heavy"] if base == "js_floor" else [""]):
			var name: String = base + suffix
			var tex := load("res://materials/js/tex/%s.png" % name) as Texture2D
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
			var m := Depot6Merge.material("js:%s" % name)
			if not (m is StandardMaterial3D) or (m as StandardMaterial3D).albedo_texture == null or not (m as StandardMaterial3D).uv1_world_triplanar:
				fails.append("%s material not a textured world-triplanar one" % name)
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
	for c in ["GRASS_DULL", "GRASS_DARK", "GRASS_LIGHT", "DIRT", "MUD", "ASPHALT", "BALLAST", "FENCE_GREY"]:
		if not JSON.stringify(v.get(c, "")).contains("js:"):
			fails.append("%s not pointed at js: materials" % c)
	var hf: Dictionary = GameData.load_data("depot6/shells")["hallFloor"]
	if not JSON.stringify(hf).contains("js:js_floor_heavy"):
		fails.append("hall floors not pointed at js_floor")
	if fails.is_empty():
		print("JS_GROUND OK")
		quit(0)
	else:
		print("JS_GROUND FAIL: ", "; ".join(fails))
		quit(1)
