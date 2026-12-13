# Bakes the dirty tiling textures of the shared place materials (#445). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_wear_materials.gd
#   godot --headless --path godot -s res://tools/bake_wear_materials.gd -- preview <dir>   (also a 3x3 tiled PNG per material in <dir>)
# Reads data/wear_materials.json; writes godot/materials/tex/<name>.png (scripts/wear_tiles.gd) and rewrites godot/materials/<name>.tres:
# the palette colour, plus the texture mapped in world space (triplanar), one tile = `metres` metres.
# The texture darkens on average (stains), so albedo_color is the palette colour LIFTED by 1/(mean of the texture in linear light):
# palette colour x texture then averages out to the palette colour you know, and a lit wall is as bright as before. The exact
# palette hex stays in the metadata "palette_hex" (tools/place_post_import.gd matches glb colours by it) and the lift in "lift".
# Afterwards: `godot --headless --path godot --import`, then re-run tools/bake_place.gd for each place so the glbs re-import (stamp).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const TEX_DIR := "res://materials/tex/"

func _initialize() -> void:
	var cfg := GameData.load_data("wear_materials")["WEAR"] as Dictionary
	var args := OS.get_cmdline_user_args()
	var preview := "" if args.size() < 2 or args[0] != "preview" else String(args[1])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEX_DIR))
	var mats := cfg["materials"] as Dictionary
	for name in mats:
		var m := mats[name] as Dictionary
		var size := int(m["size"])
		var img := WearTiles.bake(String(m["kind"]), size, int(m["seed"]), float(m["contrast"]), float(m["mean"]))
		img.save_png(ProjectSettings.globalize_path(TEX_DIR + "%s.png" % name))
		var lift := _lift(img)
		if bool(m.get("uniformLift", false)):
			# Lift brightness only, not hue: the texture's own tints (soot greying a red wall) stay visible on average,
			# instead of being undone by making the clean bricks louder.
			var l := 1.0 / (0.2126 / lift.x + 0.7152 / lift.y + 0.0722 / lift.z)
			lift = Vector3(l, l, l)
		_write_material(String(name), m, cfg, lift)
		var avg := 0.0
		for y in size:
			for x in size:
				avg += img.get_pixel(x, y).get_luminance()
		print("%-15s %-8s mean %.3f  lift %.2f %.2f %.2f  seam %.2f" % [name, m["kind"], avg / (size * size), lift.x, lift.y, lift.z, _seam_ratio(img)])
		if preview != "":
			var big := Image.create(size * 3, size * 3, false, Image.FORMAT_RGBA8)
			for ty in 3:
				for tx in 3:
					big.blit_rect(img, Rect2i(0, 0, size, size), Vector2i(tx * size, ty * size))
			big.save_png("%s/s2_tiles_%s.png" % [preview, name])
	print("BAKE_WEAR OK: %d materials" % mats.size())
	quit()

# How much the join between the right and left edge differs, compared with the ordinary step between two neighbours
# (1.0 = as smooth as the inside of the picture; a visible seam would be far above 1).
func _seam_ratio(img: Image) -> float:
	var n := img.get_width()
	var edge := 0.0
	var inner := 0.0
	for y in n:
		edge += absf(img.get_pixel(n - 1, y).v - img.get_pixel(0, y).v) + absf(img.get_pixel(y, n - 1).v - img.get_pixel(y, 0).v)
	for y in n:
		for x in n - 1:
			inner += absf(img.get_pixel(x, y).v - img.get_pixel(x + 1, y).v) + absf(img.get_pixel(y, x).v - img.get_pixel(y, x + 1).v)
	return (edge / (2.0 * n)) / maxf(inner / (2.0 * n * (n - 1)), 0.0001)

# 1 / (mean of each colour channel in linear light), so palette colour x lift x texture averages to the palette colour.
func _lift(img: Image) -> Vector3:
	var sum := Vector3.ZERO
	var n := img.get_width() * img.get_height()
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y).srgb_to_linear()
			sum += Vector3(c.r, c.g, c.b)
	return Vector3(n / sum.x, n / sum.y, n / sum.z)

# Keeps the first comment line and the palette colour of the existing .tres; everything else is written fresh.
func _write_material(name: String, m: Dictionary, cfg: Dictionary, lift: Vector3) -> void:
	var path := "res://materials/%s.tres" % name
	var old := FileAccess.get_file_as_string(path)
	var comment := ""
	var colour := ""
	var hex := ""
	var spec := "0.2"
	for line in old.split("\n"):
		var l := line.strip_edges()
		if l.begins_with(";") and comment == "":
			comment = l
		elif l.begins_with("metadata/palette_hex"):
			hex = l.get_slice("\"", 1)
		elif l.begins_with("albedo_color") and hex == "":
			colour = l  # only the first bake sees the plain palette colour; later bakes use the stored hex
		elif l.begins_with("metallic_specular"):
			spec = l.get_slice("=", 1).strip_edges()
	if hex == "":
		var parts := colour.get_slice("(", 1).get_slice(")", 0).split(",")
		hex = Color(float(parts[0]), float(parts[1]), float(parts[2])).to_html(false)
	if comment == "":
		push_error("cannot read the comment of %s" % path)
		return
	var lin := Color(hex).srgb_to_linear()
	var lifted := Color(lin.r * lift.x, lin.g * lift.y, lin.b * lift.z).linear_to_srgb()  # may go above 1 (a HDR colour), that is fine
	comment = comment.get_slice(" Palette colour x dirty", 0).replace("Flat colour, no texture.", "").strip_edges()  # the sentence below is rewritten on every bake
	var k := 1.0 / float(m["metres"])
	var text := "[gd_resource type=\"StandardMaterial3D\" format=3]\n\n"
	text += "[ext_resource type=\"Texture2D\" path=\"%s%s.png\" id=\"1_tex\"]\n\n" % [TEX_DIR, name]
	text += comment + " Palette colour x dirty tiling texture (%s, %s m per tile; data/wear_materials.json).\n" % [m["kind"], m["metres"]]
	text += "[resource]\n"
	text += "albedo_color = Color(%.4f, %.4f, %.4f, 1)\n" % [lifted.r, lifted.g, lifted.b]
	text += "metadata/palette_hex = \"%s\"\n" % hex
	text += "metadata/lift = Vector3(%.4f, %.4f, %.4f)\n" % [lift.x, lift.y, lift.z]
	text += "albedo_texture = ExtResource(\"1_tex\")\n"
	text += "roughness = %s\n" % cfg["roughness"]
	text += "metallic_specular = %s\n" % spec
	text += "uv1_scale = Vector3(%s, %s, %s)\n" % [k, k, k]
	text += "uv1_triplanar = true\n"
	text += "uv1_triplanar_sharpness = %s\n" % cfg["triplanarSharpness"]
	text += "uv1_world_triplanar = true\n"
	text += "texture_filter = %d\n" % int(cfg["textureFilter"])
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
