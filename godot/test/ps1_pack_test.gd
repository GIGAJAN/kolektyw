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
	if texs.size() != 69:
		return _fail("expected 69 textures in ps1_pack.json (stages 1, 2a, 2b, the depot slab road 2d stage 3 railway and pipes + soot), got %d" % texs.size())
	var items := Ps1Tiles.entries(cfg)
	var baked := {}  # name -> image, for the light / base / heavy comparison
	for it in items:
		var name := String(it["name"])
		var kind := String(it["base"])
		var wear := float(it["wear"])
		var e := it["entry"] as Dictionary
		var size := int(e["size"])
		if size != 64 and size != 128:
			return _fail("%s: size %d is not 64 or 128" % [name, size])
		var a := Ps1Tiles.bake(kind, e, dither, -1, wear)
		var b := Ps1Tiles.bake(kind, e, dither, -1, wear)
		if a.get_data() != b.get_data():
			return _fail("%s: same seed gave different pixels" % name)
		baked[name] = a
		if Ps1Tiles.bake(kind, e, dither, int(e["seed"]) + 1, wear).get_data() == a.get_data():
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
		var seam_max := float(e.get("seamMax", 4.0))
		if Bake.seam_ratio(a, false) > seam_max:
			return _fail("%s has a visible left/right seam (%.1f)" % [name, Bake.seam_ratio(a, false)])
		if bool(e.get("seamlessY", true)) and Bake.seam_ratio(a, true) > seam_max:
			return _fail("%s has a visible top/bottom seam (%.1f)" % [name, Bake.seam_ratio(a, true)])
		# The committed files are what the generator makes now, so the pack and the code cannot drift apart.
		var png := Image.load_from_file(ProjectSettings.globalize_path("res://materials/ps1/tex/%s.png" % name))
		if png == null:
			return _fail("%s.png is missing (run tools/bake_ps1_pack.gd)" % name)
		png.convert(Image.FORMAT_RGB8)
		if png.get_data() != a.get_data():
			return _fail("%s.png differs from a fresh bake (run tools/bake_ps1_pack.gd)" % name)
		if bool(e.get("shaderWear", false)):  # #588: calm tile + surface_wear shader; light / heavy are only the `wear` number
			var sm := load("res://materials/ps1/%s.tres" % name) as ShaderMaterial
			if sm == null or sm.shader == null or not sm.shader.resource_path.ends_with("surface_wear.gdshader") or sm.get_shader_parameter("base_tex") == null or sm.get_shader_parameter("noise_tex") == null:
				return _fail("%s.tres must be a surface_wear ShaderMaterial (run tools/bake_ps1_pack.gd)" % name)
			if absf(float(sm.get_shader_parameter("tile_m")) - float(e["metres"])) > 0.001 or absf(float(sm.get_shader_parameter("wear")) - wear) > 0.001:
				return _fail("%s.tres tile_m / wear do not match ps1_pack.json" % name)
			if float(sm.get_shader_parameter("rust_strength")) <= 0.0 and kind == "grating_deck":
				return _fail("%s.tres has no rust layer: the rust now comes from the shader" % name)
			continue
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
	# Light, base and heavy differ, and the damage grows: more pixels differ from the light one the more worn it is.
	# Only the damage changes, never the pattern, so the three share most of their pixels.
	for base in texs:
		if not Ps1Tiles.has_wear(String(base)):
			continue
		if bool((texs[base] as Dictionary).get("shaderWear", false)):  # #588: the three files are the same calm tile
			if baked["%s_light" % base].get_data() != baked[base].get_data() or baked["%s_heavy" % base].get_data() != baked[base].get_data():
				return _fail("%s: shaderWear tiles must be identical, the wear is a shader number" % base)
			continue
		var light: Image = baked["%s_light" % base]
		var mid: Image = baked[base]
		var heavy: Image = baked["%s_heavy" % base]
		var d_lm := _differing(light, mid)
		var d_lh := _differing(light, heavy)
		var d_mh := _differing(mid, heavy)
		if d_lm == 0 or d_mh == 0:
			return _fail("%s: light, base and heavy are not three different pictures (%d, %d pixels differ)" % [base, d_lm, d_mh])
		if not d_lm < d_lh:
			return _fail("%s: heavy is not more worn than base (light vs base %d px, light vs heavy %d px)" % [base, d_lm, d_lh])
		var total := mid.get_width() * mid.get_height()
		if d_lh > total * 0.9:
			return _fail("%s: light and heavy share almost no pixels (%d of %d differ), the pattern must stay" % [base, d_lh, total])
	print("PS1_PACK OK: %d textures (%d base, %d wear variants)" % [items.size(), texs.size(), items.size() - texs.size()])
	quit(0)

static func _differing(a: Image, b: Image) -> int:
	var da := a.get_data()
	var db := b.get_data()
	var count := 0
	for i in a.get_width() * a.get_height():
		if da[i * 3] != db[i * 3] or da[i * 3 + 1] != db[i * 3 + 1] or da[i * 3 + 2] != db[i * 3 + 2]:
			count += 1
	return count

func _fail(msg: String) -> void:
	print("PS1_PACK FAIL: " + msg)
	quit(1)
