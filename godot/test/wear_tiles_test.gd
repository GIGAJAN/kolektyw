# Headless test of the tiling wear textures (scripts/wear_tiles.gd) and the baked material files (#445).
#   godot --headless --path godot -s res://test/wear_tiles_test.gd
# Prints "WEAR_TILES OK" (exit 0) or "WEAR_TILES FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

func _initialize() -> void:
	var cfg := GameData.load_data("wear_materials")["WEAR"] as Dictionary
	var mats := cfg["materials"] as Dictionary
	if mats.size() != 20:
		return _fail("expected 20 materials in wear_materials.json, got %d" % mats.size())
	for name in mats:
		var m := mats[name] as Dictionary
		var a := WearTiles.bake(String(m["kind"]), 64, int(m["seed"]), float(m["contrast"]), float(m["mean"]))
		var b := WearTiles.bake(String(m["kind"]), 64, int(m["seed"]), float(m["contrast"]), float(m["mean"]))
		if a.get_data() != b.get_data():
			return _fail("%s: same seed gave different pixels" % name)
		var lo := 1.0
		var hi := 0.0
		var sum := 0.0
		for y in 64:
			for x in 64:
				var v := a.get_pixel(x, y).get_luminance()
				lo = minf(lo, v)
				hi = maxf(hi, v)
				sum += v
		if hi - lo < 0.1:
			return _fail("%s is nearly flat (spread %.3f)" % [name, hi - lo])
		# uniformLift materials (sooty brick) are meant to be darker and greyer; the bake's lift brings the brightness back.
		if sum / 4096.0 < (0.7 if bool(m.get("uniformLift", false)) else 0.8):
			return _fail("%s is too dark on average (%.3f): the wall colour would change" % [name, sum / 4096.0])
		# Seamless: the step across the wrap-around must be about as small as the steps inside (patterned kinds have crisp lines, hence the slack).
		var edge := 0.0
		var inner := 0.0
		for y in 64:
			edge += absf(a.get_pixel(63, y).v - a.get_pixel(0, y).v) + absf(a.get_pixel(y, 63).v - a.get_pixel(y, 0).v)
			for x in 63:
				inner += absf(a.get_pixel(x, y).v - a.get_pixel(x + 1, y).v) + absf(a.get_pixel(y, x).v - a.get_pixel(y, x + 1).v)
		var ratio := (edge / 128.0) / maxf(inner / (128.0 * 63.0), 0.0001)
		if ratio > 14.0:
			return _fail("%s has a visible seam (edge/inner %.1f)" % [name, ratio])
		var mat := load("res://materials/%s.tres" % name) as StandardMaterial3D
		if mat == null or mat.albedo_texture == null or not mat.uv1_triplanar or not mat.uv1_world_triplanar:
			return _fail("%s.tres has no world-triplanar texture (run tools/bake_wear_materials.gd)" % name)
		if mat.get_meta("palette_hex", "") == "":
			return _fail("%s.tres lost its palette_hex metadata" % name)
	print("WEAR_TILES OK: %d materials" % mats.size())
	quit(0)

func _fail(msg: String) -> void:
	print("WEAR_TILES FAIL: " + msg)
	quit(1)
