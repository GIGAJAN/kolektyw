# JS-style painted ground (#483 stage 3): textures exist, tile without a seam, average near the palette colour,
# and the depot 6 colours point at them.
#   godot --headless --path godot -s res://test/js_ground_test.gd      prints "JS_GROUND OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

func _initialize() -> void:
	var fails: Array[String] = []
	var pal := {"js_concrete": "CONCRETE", "js_concrete_dark": "CONCRETE_DARK", "js_plaster": "PLASTER", "js_fence": "FENCE_GREY", "js_asphalt": "ASPHALT", "js_ballast": "BALLAST", "js_wood": "WOOD", "js_wood_dark": "WOOD_DARK", "js_dirt": "DIRT", "js_mud": "MUD", "js_grass_dull": "GRASS_DULL", "js_grass_dark": "GRASS_DARK", "js_grass_light": "GRASS_LIGHT", "js_floor": "CONCRETE_DARK"}
	var consts := (Palette.new().get_script() as GDScript).get_script_constant_map()
	for base in pal:
		for suffix in (["_light", "", "_heavy"] if base in ["js_wood", "js_wood_dark", "js_floor"] else [""]):
			var name: String = base + suffix
			if base in ["js_asphalt", "js_ballast", "js_dirt", "js_mud", "js_grass_dull", "js_grass_dark", "js_grass_light"]:  # outdoor ground: whole-object shader, NO tile texture (#616)
				var gm := Depot6Merge.material("js:%s" % name) as ShaderMaterial
				if gm == null or gm.shader == null or not gm.shader.resource_path.ends_with("js_ground_wear.gdshader"):
					fails.append("%s must be a js_ground_wear ShaderMaterial" % name)
				else:
					for pn in ["base_tex", "noise_tex", "albedo_tex"]:
						if gm.get_shader_parameter(pn) != null:
							fails.append("%s still has the tile sampler %s" % [name, pn])
					if float(gm.get_shader_parameter("gr_seam_w")) <= 0.0:
						fails.append("%s misses the ground kit numbers (gr_*)" % name)
				continue
			var tex := load("res://materials/js/tex/%s.png" % (base if base in ["js_wood", "js_wood_dark"] else name)) as Texture2D  # wood variants share the calm tile (#588)
			if tex == null:
				fails.append("%s.png missing" % name)
				continue
			var img := tex.get_image()
			if img.is_compressed():
				img.decompress()
			var n := img.get_width()
			if (n < 120 or n > 200) and base != "js_fence":  # js_fence: 256 px, own baker (bake_js_fence.gd, PO-2 geometry #487)
				fails.append("%s tile %d px is not 3-5 m" % [name, n])
			# the wrap step must look like a step inside the tile (joints sit on 16/40/80 px lines)
			var ex := 0.0
			var ey := 0.0
			for k in n:
				ex += absf(img.get_pixel(n - 1, k).get_luminance() - img.get_pixel(0, k).get_luminance()) / n
				ey += absf(img.get_pixel(k, n - 1).get_luminance() - img.get_pixel(k, 0).get_luminance()) / n
			var inner := 0.0
			for j in range(1, n - 2):
				var s := 0.0
				for k in n:
					s += absf(img.get_pixel(j, k).get_luminance() - img.get_pixel(j + 1, k).get_luminance()) / n
				inner = maxf(inner, s)
			if ex > inner * 1.1 + 0.004 or ey > inner * 1.1 + 0.004:
				fails.append("%s seam %.3f/%.3f vs %.3f" % [name, ex, ey, inner])
			var m := Depot6Merge.material("js:%s" % name)
			if base == "js_floor":  # hall floor: floor_wear shader (dirt by world position, #488)
				var sm := m as ShaderMaterial
				if sm == null or sm.shader == null or not sm.shader.resource_path.ends_with("floor_wear.gdshader") or sm.get_shader_parameter("base_tex") == null or sm.get_shader_parameter("noise_tex") == null:
					fails.append("%s must be a floor_wear ShaderMaterial with base_tex + noise_tex" % name)
			elif base in ["js_concrete", "js_concrete_dark", "js_plaster", "js_fence", "js_wood", "js_wood_dark"]:  # surface_wear shader (#588)
				var wm := m as ShaderMaterial
				if wm == null or wm.shader == null or not wm.shader.resource_path.ends_with("surface_wear.gdshader") or wm.get_shader_parameter("base_tex") == null or wm.get_shader_parameter("noise_tex") == null or float(wm.get_shader_parameter("dark_strength")) <= 0.0 and base != "js_fence":
					fails.append("%s must be a surface_wear ShaderMaterial (wear by world position)" % name)
				elif float(wm.get_shader_parameter("streak_strength")) <= 0.0 or float(wm.get_shader_parameter("wear")) != {"_light": 0.5, "": 1.0, "_heavy": 1.6}[suffix]:
					fails.append("%s needs streaks and the wear step %s" % [name, suffix])
			elif base in ["js_asphalt", "js_ballast", "js_dirt", "js_mud", "js_grass_dull", "js_grass_dark", "js_grass_light"]:  # outdoor ground: js_ground_wear shader (#587)
				var gm := m as ShaderMaterial
				if gm == null or gm.shader == null or not gm.shader.resource_path.ends_with("js_ground_wear.gdshader") or gm.get_shader_parameter("base_tex") == null or gm.get_shader_parameter("noise_tex") == null or float(gm.get_shader_parameter("dark_strength")) <= 0.0:
					fails.append("%s must be a js_ground_wear ShaderMaterial (wear by world position)" % name)
			elif not (m is StandardMaterial3D) or (m as StandardMaterial3D).albedo_texture == null or not (m as StandardMaterial3D).uv1_world_triplanar:
				fails.append("%s material not a textured world-triplanar one" % name)
			if suffix == "":
				var t := Color(0, 0, 0)
				for y in n:
					for x in n:
						t += img.get_pixel(x, y)
				var avg := (t / float(n * n)).get_luminance()
				var want: float = (consts[pal[base]] as Color).get_luminance()
				if avg < want * 0.85 or avg > want * 1.25:
					fails.append("%s average %.3f vs palette %.3f" % [name, avg, want])
	var v: Dictionary = GameData.load_data("wear_materials")["DEPOT6"]["variants"]
	for c in ["CONCRETE", "FENCE_GREY", "PLASTER", "CONCRETE_DARK", "ASPHALT", "BALLAST", "WOOD", "WOOD_DARK", "DIRT", "MUD", "GRASS_DULL", "GRASS_DARK", "GRASS_LIGHT"]:
		var l: Variant = v.get(c)
		if not (l is Array) or (l as Array).size() != 1 or not str(l[0]).begins_with("js:"):
			fails.append("%s must be ONE js: material outside (draw calls)" % c)
	if fails.is_empty():
		print("JS_GROUND OK")
		quit(0)
	else:
		print("JS_GROUND FAIL: ", "; ".join(fails))
		quit(1)
