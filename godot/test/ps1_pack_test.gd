# Headless test of the PS1 texture pack (#472): scripts/ps1_tiles.gd + data/ps1_pack.json + the baked files in materials/ps1/.
#   godot --headless --path godot -s res://test/ps1_pack_test.gd
# Prints "PS1_PACK OK" (exit 0) or "PS1_PACK FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Bake := preload("res://tools/bake_ps1_pack.gd")

func _initialize() -> void:
	var cfg := GameData.load_data("ps1_pack")["PS1"] as Dictionary
	var texs := cfg["textures"] as Dictionary
	var dither := float(cfg["dither"])
	if texs.size() != 25:
		return _fail("expected 25 textures in ps1_pack.json (stages 1 and 2a), got %d" % texs.size())
	for name in texs:
		var e := texs[name] as Dictionary
		var size := int(e["size"])
		if size != 64 and size != 128:
			return _fail("%s: size %d is not 64 or 128" % [name, size])
		var a := Ps1Tiles.bake(String(name), e, dither)
		var b := Ps1Tiles.bake(String(name), e, dither)
		if a.get_data() != b.get_data():
			return _fail("%s: same seed gave different pixels" % name)
		if Ps1Tiles.bake(String(name), e, dither, int(e["seed"]) + 1).get_data() == a.get_data():
			return _fail("%s: another seed gave the same pixels" % name)
		if a.get_width() != size or a.get_height() != size:
			return _fail("%s: image is %dx%d, json says %d" % [name, a.get_width(), a.get_height(), size])
		var names := e["palette"] as Array
		if names.size() > 16:
			return _fail("%s: %d palette colours, at most 16" % [name, names.size()])
		var allowed := {}
		for c in Ps1Tiles.palette_colours(names):
			if c == Color.MAGENTA:
				return _fail("%s: unknown palette name in %s" % [name, names])
			allowed[c.to_html(false)] = true
		var used := Bake.colour_count(a)
		if used > 16:
			return _fail("%s uses %d colours" % [name, used])
		for y in size:
			for x in size:
				var hex := a.get_pixel(x, y).to_html(false)
				if not allowed.has(hex):
					return _fail("%s: pixel %d,%d is #%s, not one of its palette colours" % [name, x, y, hex])
		# Seamless: the step across the wrap-around must be about as small as the steps inside (crisp lines give some slack).
		if Bake.seam_ratio(a, false) > 4.0:
			return _fail("%s has a visible left/right seam (%.1f)" % [name, Bake.seam_ratio(a, false)])
		if bool(e.get("seamlessY", true)) and Bake.seam_ratio(a, true) > 4.0:
			return _fail("%s has a visible top/bottom seam (%.1f)" % [name, Bake.seam_ratio(a, true)])
		# The committed files are what the generator makes now, so the pack and the code cannot drift apart.
		var png := Image.load_from_file(ProjectSettings.globalize_path("res://materials/ps1/tex/%s.png" % name))
		if png == null:
			return _fail("%s.png is missing (run tools/bake_ps1_pack.gd)" % name)
		png.convert(Image.FORMAT_RGB8)
		if png.get_data() != a.get_data():
			return _fail("%s.png differs from a fresh bake (run tools/bake_ps1_pack.gd)" % name)
		var mat := load("res://materials/ps1/%s.tres" % name) as StandardMaterial3D
		if mat == null or mat.albedo_texture == null:
			return _fail("%s.tres is missing or has no texture (run the bake, then godot --import)" % name)
		if not mat.uv1_triplanar or not mat.uv1_world_triplanar:
			return _fail("%s.tres is not world triplanar" % name)
		if mat.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS:
			return _fail("%s.tres texture_filter is %d, expected 2 (nearest with mipmaps)" % [name, mat.texture_filter])
		if absf(mat.uv1_scale.x - 1.0 / float(e["metres"])) > 0.001:
			return _fail("%s.tres uv1_scale %.4f, expected 1/%s" % [name, mat.uv1_scale.x, e["metres"]])
		if mat.albedo_color != Color.WHITE:
			return _fail("%s.tres albedo_color is not white" % name)
	print("PS1_PACK OK: %d textures" % texs.size())
	quit(0)

func _fail(msg: String) -> void:
	print("PS1_PACK FAIL: " + msg)
	quit(1)
