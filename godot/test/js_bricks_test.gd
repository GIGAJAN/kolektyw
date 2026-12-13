# JS-style painted bricks (#483): textures exist, tile without a seam, average colour near the palette.
#   godot --headless --path godot -s res://test/js_bricks_test.gd      prints "JS_BRICKS OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

func _initialize() -> void:
	var fails: Array[String] = []
	var pal := {"js_brick_red": "BRICK_RED", "js_brick_dark": "BRICK_DARK", "js_silicate": "SILICATE"}
	var consts := (Palette.new().get_script() as GDScript).get_script_constant_map()
	for base in pal:
		for suffix in ["", "_heavy"] + (["_light"] if base != "js_brick_dark" else []):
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
			if not (m is StandardMaterial3D) or (m as StandardMaterial3D).albedo_texture == null or not (m as StandardMaterial3D).uv1_world_triplanar:
				fails.append("%s material not a textured world-triplanar one" % name)
			if suffix == "":
				var avg := _average(img).get_luminance()
				var want: float = (consts[pal[base]] as Color).get_luminance()
				if avg < want * 0.8 or avg > want * 1.2:
					fails.append("%s average %.2f vs palette %.2f" % [name, avg, want])
	for c in ["BRICK_RED", "BRICK_DARK", "SILICATE"]:
		if not JSON.stringify(GameData.load_data("wear_materials")["DEPOT6"]["variants"][c]).contains("js:"):
			fails.append("%s not pointed at js: materials" % c)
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
