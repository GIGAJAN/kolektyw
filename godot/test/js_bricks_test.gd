# JS-style bricks (#483, #501): calm textures exist (no painted soot), tile without a seam, average colour near the palette;
# the materials are wall_wear ShaderMaterials with the "wall" block of wear_layers.json baked in; one material per wall kind.
#   godot --headless --path godot -s res://test/js_bricks_test.gd      prints "JS_BRICKS OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

func _initialize() -> void:
	var fails: Array[String] = []
	var pal := {"js_brick_red": "BRICK_RED", "js_brick_dark": "BRICK_DARK", "js_silicate": "SILICATE"}
	var wall: Dictionary = GameData.load_data("wear_layers")["wall"]
	var consts := (Palette.new().get_script() as GDScript).get_script_constant_map()
	for base in pal:
		for suffix in [""]:
			var name: String = base + suffix
			var tex := load("res://materials/js/tex/%s.png" % name) as Texture2D
			if tex == null:
				fails.append("%s.png missing" % name)
				continue
			var img := tex.get_image()
			if img.is_compressed():
				img.decompress()
			var sx := _seam(img, false)
			var sy := _seam(img, true)
			if sx > 2.2 or sy > 2.2:
				fails.append("%s seam x %.2f y %.2f" % [name, sx, sy])
			var m := Depot6Merge.material("js:%s" % name)
			var sm := m as ShaderMaterial
			if sm == null or sm.shader == null or not sm.shader.resource_path.ends_with("wall_wear.gdshader") or sm.get_shader_parameter("base_tex") == null:
				fails.append("%s material is not a wall_wear ShaderMaterial" % name)
			elif absf(float(sm.get_shader_parameter("grime_height")) - float(wall["grimeHeight"])) > 0.001 or absf(float(sm.get_shader_parameter("streak_chance")) - float(wall["streakChance"])) > 0.001:
				fails.append("%s: the wall block of wear_layers.json is not baked into the material (run tools/bake_js_bricks.gd)" % name)
			# Calm base: the dirt comes from the shader, so no painted soot (near black) pixels. The tile is a little brighter than the
			# palette colour because the shader dirt only darkens it.
			var dark := 0
			for y in img.get_height():
				for x in img.get_width():
					if img.get_pixel(x, y).get_luminance() < 0.1:
						dark += 1
			if dark > 0:
				fails.append("%s has %d near-black (painted soot) pixels" % [name, dark])
			var avg := _average(img).get_luminance()
			var want: float = (consts[pal[base]] as Color).get_luminance()
			if avg < want * 0.85 or avg > want * 1.15:
				fails.append("%s average %.2f vs palette %.2f" % [name, avg, want])
	for c in ["BRICK_RED", "BRICK_DARK", "SILICATE"]:
		var vl: Array = GameData.load_data("wear_materials")["DEPOT6"]["variants"][c]
		if vl.size() != 1 or not String(vl[0]).begins_with("js:"):
			fails.append("%s must point at ONE js: material (no per-piece variants, #501)" % c)
		if Depot6Merge.material(vl[0]) != Depot6Merge.material(vl[0]):
			fails.append("%s material not shared" % c)
	# Wall pieces carry UV2 = (wall top y, building seed) for the shader; without wall data the piece top is used.
	var mm := Depot6Merge.new()
	mm.wall_data = Vector2(7.5, 0.25)
	mm.box(0, 4, 0, 3, 0, 0.3, "js:js_brick_red")
	mm.wall_data = Vector2(INF, 0.5)
	mm.box(10, 14, 0, 3, 0, 0.3, "js:js_brick_red")
	var holder := Node3D.new()
	var uvs := PackedVector2Array()
	for mi in mm.build(holder, 0.0, 0.0, false):
		uvs = (mi.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	if uvs.is_empty() or not uvs.has(Vector2(7.5, 0.25)) or not uvs.has(Vector2(3.0, 0.5)):
		fails.append("wall meshes do not carry UV2 (top, seed)")
	holder.free()
	if fails.is_empty():
		print("JS_BRICKS OK")
		quit(0)
	else:
		print("JS_BRICKS FAIL: ", "; ".join(fails))
		quit(1)

# Join step between the far and near edge compared with ordinary steps inside at the same brick phase
# (a brick pattern has a joint every few pixels, so a plain average over all pairs would be unfair). 1 = seamless.
func _seam(img: Image, vertical: bool) -> float:
	var n := img.get_width()
	var period := 6 if vertical else 22
	var edge := 0.0
	var inner := 0.0
	var cnt := 0
	for k in n:
		edge += absf(_px(img, k, n - 1, vertical) - _px(img, k, 0, vertical))
		for j in range(n - 1 - period, 0, -period):
			inner += absf(_px(img, k, j, vertical) - _px(img, k, j + 1, vertical))
			cnt += 1
	return (edge / n) / maxf(inner / cnt, 0.0001)

func _px(img: Image, k: int, j: int, vertical: bool) -> float:
	return (img.get_pixel(k, j) if vertical else img.get_pixel(j, k)).get_luminance()

func _average(img: Image) -> Color:
	var t := Color(0, 0, 0)
	for y in img.get_height():
		for x in img.get_width():
			t += img.get_pixel(x, y)
	return t / float(img.get_width() * img.get_height())
