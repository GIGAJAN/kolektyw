# Wear-layer base textures + material (#481).
#   godot --headless --path godot -s res://test/wear_layers_test.gd
# Prints "WEAR_LAYERS OK" (exit 0) or "WEAR_LAYERS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const MAX_LUM_STD := 0.06  # low contrast: the baked brick is calm, dirt comes from the shader

func _initialize() -> void:
	var fails: Array[String] = []
	var cfg := GameData.load_data("wear_layers")
	var e := cfg["textures"]["brick_red"] as Dictionary
	var a := LayerBases.bake("brick_red", e)
	var b := LayerBases.bake("brick_red", e)
	if a.get_data() != b.get_data():
		fails.append("same seed gave different images")
	if a.get_width() != 256 or a.get_height() != 256:
		fails.append("not 256x256")
	var e2 := e.duplicate()
	e2["seed"] = int(e["seed"]) + 1
	if LayerBases.bake("brick_red", e2).get_data() == a.get_data():
		fails.append("another seed gave the same image")
	var n := LayerBases.distinct_colours(a)
	if n <= 150:
		fails.append("only %d colours" % n)
	var sd := LayerBases.luminance_std(a)
	if sd > MAX_LUM_STD:
		fails.append("contrast too high: luminance std %.3f" % sd)
	# Seamless: the join between far and near edge must look like the same brick-to-joint step found inside the tile
	# (steps at the same phase: every brick height down, every brick width along, odd rows shifted half a brick).
	var bw := int((e["brickPx"] as Array)[0])
	var bh := int((e["brickPx"] as Array)[1])
	var ev := 0.0
	var rv := 0.0
	for k in 256:
		ev += absf(a.get_pixel(k, 255).get_luminance() - a.get_pixel(k, 0).get_luminance())
		for j in range(bh - 1, 255, bh):
			rv += absf(a.get_pixel(k, j).get_luminance() - a.get_pixel(k, j + 1).get_luminance()) / float(256 / bh - 1)
	var eh := 0.0
	var rh := 0.0
	for k in 256:
		var off := (bw / 2) if (k / bh) % 2 == 1 else 0
		eh += absf(a.get_pixel(255, k).get_luminance() - a.get_pixel(0, k).get_luminance())
		var edge_x := (off + bw - 1) % bw  # a step of this row at the same phase as the join (x = 255 is brick end when off = 0)
		for j in range(256 / bw):
			var x := (edge_x + j * bw) % 256
			if x != 255:
				rh += absf(a.get_pixel(x, k).get_luminance() - a.get_pixel(x + 1, k).get_luminance()) / float(256 / bw - 1)
	if ev / rv > 2.0 or eh / rh > 2.0:
		fails.append("seam visible (vertical join/inner %.2f, horizontal %.2f)" % [ev / rv, eh / rh])
	var m := load("res://materials/layers/brick_red.tres") as ShaderMaterial
	if m == null:
		fails.append("brick_red.tres is not a ShaderMaterial")
	elif m.get_shader_parameter("base_tex") == null or m.get_shader_parameter("noise_tex") == null:
		fails.append("textures not set on the material")
	var d := Depot6Merge.material("layer:brick_red")
	if not (d is ShaderMaterial) or Depot6Merge.material("layer:brick_red") != d:
		fails.append("Depot6Merge layer material not a cached ShaderMaterial")
	if fails.is_empty():
		print("WEAR_LAYERS OK")
		quit(0)
	else:
		print("WEAR_LAYERS FAIL: ", "; ".join(fails))
		quit(1)
