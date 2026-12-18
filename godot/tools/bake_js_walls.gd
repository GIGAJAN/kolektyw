# Bakes the CALM base tiles of the depot 6 plaster and concrete walls (#552) and writes their materials: the same
# shaders/wall_wear.gdshader as the brick walls (kind 1 = plaster with flakes, kind 2 = concrete formwork). The tile only has fine
# grain and a few specks (6.6 m = 264 px at 40 px/m, hard pixels, seamless because every pixel is independent); no soot, no
# streaks, no joints: everything else comes from the shader by world position. Numbers: "wallPlaster" / "wallConcrete" in data/wear_layers.json.
#   godot --headless --path godot -s res://tools/bake_js_walls.gd      then --import
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const DIR := "res://materials/js/"
const N := 264
const SKIP := ["_comment", "tileM", "texelsPerM", "wearByKind", "kind", "tex"]  # keys of the wall blocks that are not shader uniforms

var _s := 1

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "tex"))
	var wl: Dictionary = GameData.load_data("wear_layers")
	var pal := (Palette.new().get_script() as GDScript).get_script_constant_map()
	var plaster: Dictionary = wl["wallPlaster"]
	_bake("js_plaster_wall", plaster, plaster["tex"], float(plaster["wearByKind"]), wl, pal)
	var conc: Dictionary = wl["wallConcrete"]
	for name in conc["tex"]:
		_bake(name, conc, conc["tex"][name], float(conc["wearByKind"][name]), wl, pal)
	print("BAKE_JS_WALLS OK")
	quit()

func _rnd() -> float:  # xorshift like the other bakers
	_s = (_s ^ (_s << 13)) & 0xFFFFFFFF
	_s = _s ^ (_s >> 17)
	_s = (_s ^ (_s << 5)) & 0xFFFFFFFF
	return float(_s) / 4294967296.0

func _bake(name: String, block: Dictionary, tex: Dictionary, wear: float, wl: Dictionary, pal: Dictionary) -> void:
	_s = (int(hash(name)) & 0xFFFF) * 977 + 5
	var base: Color = (pal[tex["pal"]] as Color)
	var lift := float(tex["lift"])
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var k := lift * (1.0 + (_rnd() - 0.5) * 2.0 * float(tex["grain"]))
			if _rnd() < float(tex["speck"]):  # a pore / grain of sand, one pixel
				k *= 0.9 if _rnd() < 0.7 else 1.07
			img.set_pixel(x, y, Color(base.r * k, base.g * k, base.b * k))
	img.save_png(ProjectSettings.globalize_path(DIR + "tex/%s.png" % name))
	_write_material(name, block, wear, wl, pal)
	print("%-22s avg lum %.3f (palette %.3f)" % [name, _avg(img), base.get_luminance()])

func _avg(img: Image) -> float:
	var t := 0.0
	for y in N:
		for x in N:
			t += img.get_pixel(x, y).get_luminance()
	return t / float(N * N)

func _write_material(name: String, block: Dictionary, wear: float, wl: Dictionary, pal: Dictionary) -> void:
	var w: Dictionary = wl["wall"].duplicate()
	for key in block:
		if not key in SKIP:
			w[key] = block[key]
	var t := "[gd_resource type=\"ShaderMaterial\" format=3]\n\n"
	t += "[ext_resource type=\"Shader\" path=\"res://shaders/wall_wear.gdshader\" id=\"1_sh\"]\n"
	t += "[ext_resource type=\"Texture2D\" path=\"%stex/%s.png\" id=\"2_tex\"]\n" % [DIR, name]
	t += "[ext_resource type=\"Texture2D\" path=\"res://materials/layers/tex/layer_noise.png\" id=\"3_noise\"]\n"
	t += "[ext_resource type=\"Texture2D\" path=\"%stex/js_brick_red.png\" id=\"4_brick\"]\n\n" % DIR
	t += "; Depot 6 plaster / concrete wall (#552): calm tile + wall_wear shader by world position. Baked by tools/bake_js_walls.gd.\n"
	t += "[resource]\nshader = ExtResource(\"1_sh\")\nshader_parameter/base_tex = ExtResource(\"2_tex\")\nshader_parameter/noise_tex = ExtResource(\"3_noise\")\nshader_parameter/brick_tex = ExtResource(\"4_brick\")\n"
	t += "shader_parameter/kind = %d\n" % int(block["kind"])
	t += "shader_parameter/wear = %s\n" % str(wear)
	t += "shader_parameter/tile_m = %s\nshader_parameter/texels_per_m = %s\n" % [str(N / float(wl["wall"]["texelsPerM"])), str(float(wl["wall"]["texelsPerM"]))]
	for key in w:
		if key in ["_comment", "tileM", "texelsPerM", "wearByKind"]:
			continue
		var v: Variant = w[key]
		var u := (key as String).to_snake_case()
		if v is String:
			var c: Color = pal[v]
			t += "shader_parameter/%s = Color(%f, %f, %f, 1)\n" % [u, c.r, c.g, c.b]
		else:
			t += "shader_parameter/%s = %s\n" % [u, str(float(v))]
	var f := FileAccess.open(DIR + "%s.tres" % name, FileAccess.WRITE)
	f.store_string(t)
	f.close()
