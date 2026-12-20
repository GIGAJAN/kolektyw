# Bakes JS-depot style ground textures (#483 stage 3): concrete slabs, the hall floor (js_floor: calm poured concrete tile; its dirt comes
# from shaders/floor_wear.gdshader by world position, #488), fence panels, plaster, asphalt, ballast gravel, wood boards, dirt, mud, three grasses. Painted in code like src/raid/depotGround.js, depotRoad.js
# (slab joints, cracks, oil stains), depotFence.js, depotWarehouseInside.js (floorTexture, crateTexture) with PS1-pack
# detail (chips, grain, recessed joints). 40 px/m, hard pixels, tileable both ways. The average is scaled to the palette colour.
#   godot --headless --path godot -s res://tools/bake_js_ground.gd      then --import
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const SurfaceWear := preload("res://tools/surface_wear_tres.gd")
const DIR := "res://materials/js/"
const PX_PER_M := 40.0
# name -> palette colour it stands in for, base paint, pattern, size in px (4 m = 160, 3.2 m = 128), light/base/heavy variants
const KINDS := {
	"js_concrete": {"pal": "CONCRETE", "base": "#8f8d84", "pattern": "slabs", "n": 160, "slab": 80, "cracks": 5},
	"js_concrete_dark": {"pal": "CONCRETE_DARK", "base": "#5f5d56", "pattern": "slabs", "n": 160, "slab": 80, "cracks": 5},
	"js_plaster": {"pal": "PLASTER", "base": "#b5b1a0", "pattern": "slabs", "n": 160, "slab": 80, "cracks": 3},
	# js_fence is baked by tools/bake_js_fence.gd (plain concrete for the PO-2 panel geometry, #487)
	"js_asphalt": {"pal": "ASPHALT", "base": "#3e3e3a", "pattern": "asphalt", "n": 160, "cracks": 3},
	"js_ballast": {"pal": "BALLAST", "base": "#3a3d36", "pattern": "gravel", "n": 128},
	"js_wood": {"pal": "WOOD", "base": "#5a4632", "pattern": "boards", "n": 128, "grime": true},
	"js_wood_dark": {"pal": "WOOD_DARK", "base": "#41352a", "pattern": "boards", "n": 128, "grime": true},
	"js_dirt": {"pal": "DIRT", "base": "#5b5443", "pattern": "dirt", "n": 160},
	"js_mud": {"pal": "MUD", "base": "#2b2520", "pattern": "mud", "n": 160},
	"js_grass_dull": {"pal": "GRASS_DULL", "base": "#3d4232", "pattern": "grass", "n": 160},
	"js_grass_dark": {"pal": "GRASS_DARK", "base": "#383d2e", "pattern": "grass", "n": 160},
	"js_grass_light": {"pal": "GRASS_LIGHT", "base": "#434934", "pattern": "grass", "n": 160},
	"js_floor": {"pal": "CONCRETE_DARK", "base": "#5f5d56", "pattern": "poured", "n": 160, "cracks": 3, "grime": true},
}
# Outdoor ground (#587): calm tile + shaders/js_ground_wear.gdshader (patches, wet spots, bare spots by world position).
# Slabs, plaster and wood (#588): calm tile + shaders/surface_wear.gdshader (cracks, stains, streaks, damp by world position).
# Wood keeps its _light / _heavy files, but they are only a `wear` number on the same tile.
const SURFACE_KINDS := ["js_concrete", "js_concrete_dark", "js_plaster", "js_wood", "js_wood_dark"]
const GROUND_KINDS := ["js_asphalt", "js_ballast", "js_dirt", "js_mud", "js_grass_dull", "js_grass_dark", "js_grass_light"]
const GRIME := {"_light": {"k": 0.5, "seed": 3}, "": {"k": 1.0, "seed": 7}, "_heavy": {"k": 1.6, "seed": 13}}
var _s := 1
var N := 160

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "tex"))
	var pal := (Palette.new().get_script() as GDScript).get_script_constant_map()
	for kind in KINDS:
		var kd: Dictionary = KINDS[kind]
		var is_surface := SURFACE_KINDS.has(kind)
		if GROUND_KINDS.has(kind):  # outdoor ground is drawn whole-object in the shader (#616): no tile PNG at all
			_write_ground_material(kind)
			print("%-22s shader only" % kind)
			continue
		for suffix in (["", "_light", "_heavy"] if is_surface and kd.get("grime", false) else (GRIME.keys() if kd.get("grime", false) else [""])):
			var name: String = kind + suffix
			N = kd["n"]
			var img: Image = null
			if is_surface and suffix != "":  # same calm tile as the base file, only `wear` differs
				img = Image.load_from_file(ProjectSettings.globalize_path(DIR + "tex/%s.png" % kind))
			else:
				img = bake(kd, GRIME[suffix], int(hash(kind)) & 0xFFFF)
				_normalise(img, (pal[kd["pal"]] as Color).get_luminance() * 1.05)
				img.save_png(ProjectSettings.globalize_path(DIR + "tex/%s.png" % name))
			if is_surface:
				SurfaceWear.write(DIR + "%s.tres" % name, kind, "%stex/%s.png" % [DIR, kind], N / PX_PER_M, suffix, "Calm %s tile, one tile = %.1f m." % [kind, N / PX_PER_M])
			elif kind == "js_floor":
				_write_floor_material(name, suffix)
			elif GROUND_KINDS.has(kind):
				_write_ground_material(name)
			else:
				_write_material(name)
			print("%-22s avg %s" % [name, _avg(img).to_html(false)])
	print("BAKE_JS_GROUND OK")
	quit()

func _rnd() -> float:  # JS xorshift (depotTextures.js l.11)
	_s = (_s ^ (_s << 13)) & 0xFFFFFFFF
	_s = _s ^ (_s >> 17)
	_s = (_s ^ (_s << 5)) & 0xFFFFFFFF
	return float(_s) / 4294967296.0

func bake(kd: Dictionary, grime: Dictionary, salt: int) -> Image:
	_s = int(grime["seed"]) * 977 + salt + 1
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var base := Color.html(kd["base"])
	var k: float = grime["k"]
	match kd["pattern"]:
		"slabs": _slabs(img, base, kd["slab"], int(kd["cracks"] * k), k)
		"poured": _poured(img, base, int(kd["cracks"] * k), k)
		"fence": _fence(img, base, int(kd["cracks"] * k), k)
		"asphalt": _asphalt(img, base, int(kd["cracks"] * k))
		"gravel": _gravel(img, base)
		"boards": _boards(img, base, k)
		"dirt": _dirt(img, base)
		"mud": _mud(img, base)
		"grass": _grass(img, base)
	return img

func _blend(img: Image, x: int, y: int, c: Color, a: float) -> void:
	x = posmod(x, N)
	y = posmod(y, N)
	img.set_pixel(x, y, img.get_pixel(x, y).lerp(c, minf(a, 1.0)))

func _grain(img: Image, base: Color, amt: float) -> void:
	for y in N:
		for x in N:
			img.set_pixel(x, y, base * (1.0 + (_rnd() - 0.5) * amt))

# Hard-edged ellipse blotch (JS stain), wrapping at the tile edge.
func _blob(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color, a: float) -> void:
	var ang := _rnd() * 3.0
	var cs := cos(ang)
	var sn := sin(ang)
	var ext := int(maxf(rx, ry)) + 1
	for dy in range(-ext, ext + 1):
		for dx in range(-ext, ext + 1):
			var u := (dx * cs + dy * sn) / rx
			var v := (-dx * sn + dy * cs) / ry
			if u * u + v * v <= 1.0:
				_blend(img, int(cx) + dx, int(cy) + dy, c, a)

func _streak(img: Image, x: int, y: int, length: float, width: int, alpha: float, c: Color) -> void:
	for dy in int(length):
		for dx in width:
			_blend(img, x + dx, y + dy, c, alpha * (1.0 - dy / length))

# Hairline crack: a random walk that wraps; a lighter pixel beside it makes the edge chipped.
func _crack(img: Image, x: float, y: float, steps: int, dark: Color, lite: Color) -> void:
	var dx := _rnd() - 0.5
	var dy := 0.3 + _rnd()
	for i in steps:
		_blend(img, int(x), int(y), dark, 0.85)
		_blend(img, int(x) + 1, int(y), lite, 0.3)
		dx = clampf(dx + (_rnd() - 0.5) * 0.7, -1.2, 1.2)
		x += dx
		y += dy
		if _rnd() < 0.04:
			dy = 0.2 + _rnd()
			dx = (_rnd() - 0.5) * 2.0

# Concrete slabs, CALM (#599): grain, chips and pits only. The slab joints used to be painted here every 2 m, which made a big dark
# grid on yards, ceilings and plaster walls. Now shaders/surface_wear.gdshader lays real slab joints out by world position
# (staggered rows, some missing) on horizontal surfaces of concrete, and plaster / concrete walls stay joint-free. `slab` stays in
# the KINDS table only as documentation of the old size.
func _slabs(img: Image, base: Color, _slab: int, _cracks: int, k: float) -> void:
	_grain(img, base, 0.1)
	for i in int(70 * k):  # chips and pits
		_blend(img, int(_rnd() * N), int(_rnd() * N), base.lightened(0.18) if _rnd() < 0.5 else base.darkened(0.3), 0.8)

# Hall floor (#488): calm poured concrete, no joints, no rebar: grain, cloudy patches, pits and hairline cracks only.
# The dirt (dust, worn patches, oil, rust run-off, soot) is NOT painted here: shaders/floor_wear.gdshader adds it by position.
func _poured(img: Image, base: Color, cracks: int, k: float) -> void:
	_grain(img, base, 0.1)
	for i in 14:  # soft cloudy patches and trowel swirls
		_blob(img, _rnd() * N, _rnd() * N, 12 + _rnd() * 22, 10 + _rnd() * 18, base.lightened(0.07) if i % 2 == 0 else base.darkened(0.1), 0.18)
	for i in 6:  # a few eroded / skin tone patches (the big ones come from the shader)
		_blob(img, _rnd() * N, _rnd() * N, 10 + _rnd() * 16, 8 + _rnd() * 14, base.darkened(0.16) if i % 2 == 0 else base.lightened(0.1), 0.22)
	for i in int(520 * k):  # fine aggregate: 1 px stones in several tones, 1 px dark pits
		var c := base.lightened(0.12 + _rnd() * 0.22) if _rnd() < 0.6 else base.darkened(0.2 + _rnd() * 0.25)
		c = c * Color(1.04, 1.0, 0.94) if _rnd() < 0.5 else c  # some stones beige
		_blend(img, int(_rnd() * N), int(_rnd() * N), c, 0.7)
	for i in int(60 * k):  # chips and pits
		_blend(img, int(_rnd() * N), int(_rnd() * N), base.lightened(0.18) if _rnd() < 0.5 else base.darkened(0.3), 0.8)
	for i in cracks:
		_crack(img, _rnd() * N, _rnd() * N, 12 + int(_rnd() * 40), base.darkened(0.55), base.lightened(0.15))

# Fence panels: 2 m posts, 1 m panels with grooves, bolt pairs, hairline cracks, rain streaks (depotFence).
func _fence(img: Image, base: Color, cracks: int, k: float) -> void:
	_grain(img, base, 0.1)
	for y in N:
		for x in N:
			var px := x % 80
			var py := y % 40
			if px < 2:
				img.set_pixel(x, y, base.darkened(0.45 if px == 0 else 0.25))
			elif px == 2:
				img.set_pixel(x, y, base.lightened(0.1))
			elif py == 0:
				img.set_pixel(x, y, base.darkened(0.3))
			elif py == 1:
				img.set_pixel(x, y, base.lightened(0.08))
			elif py == 20 and (px == 10 or px == 70):
				img.set_pixel(x, y, base.darkened(0.55))  # bolt hole
	for i in cracks:
		_crack(img, _rnd() * N, _rnd() * N, 10 + int(_rnd() * 25), base.darkened(0.55), base.lightened(0.15))
	for i in int(8 * k):
		_streak(img, int(_rnd() * N), int(_rnd() * N), 20 + _rnd() * 60, 1 + int(_rnd() * 3), 0.1 + _rnd() * 0.2, Color.html("#1c1b17"))
	for i in int(3 * k):
		_blob(img, _rnd() * N, _rnd() * N, 5 + _rnd() * 8, 3 + _rnd() * 6, Color.html("#4f5438"), 0.18)  # algae

# Cracked dark tarmac: aggregate speckle, patched rectangles, many cracks, oil.
func _asphalt(img: Image, base: Color, cracks: int) -> void:
	_grain(img, base, 0.16)
	for i in 0:  # repair patches: now by position in the shader (#587)
		var w := 12 + int(_rnd() * 30)
		var h := 10 + int(_rnd() * 24)
		var x0 := int(_rnd() * N)
		var y0 := int(_rnd() * N)
		var t := base.lightened(0.08) if _rnd() < 0.5 else base.darkened(0.14)
		for yy in h:
			for xx in w:
				var edge := xx == 0 or yy == 0 or xx == w - 1 or yy == h - 1
				_blend(img, x0 + xx, y0 + yy, base.darkened(0.4) if edge else t, 0.9 if edge else 0.6)
	for i in 110:  # light stones in the mix
		_blend(img, int(_rnd() * N), int(_rnd() * N), base.lightened(0.18 + _rnd() * 0.12), 0.7)
	for i in cracks:
		_crack(img, _rnd() * N, _rnd() * N, 20 + int(_rnd() * 60), Color.html("#15150f"), base.lightened(0.12))

# Ballast: tightly packed angular stones with a shadow edge.
func _gravel(img: Image, base: Color) -> void:
	_grain(img, base.darkened(0.25), 0.12)
	for i in 800:
		var cx := _rnd() * N
		var cy := _rnd() * N
		var r := 1.0 + _rnd() * 1.5
		var tone := 0.9 + _rnd() * 0.25
		var c := Color(base.r * tone, base.g * tone, base.b * tone * (0.95 + _rnd() * 0.1))
		_blob(img, cx + 1, cy + 1, r, r * 0.8, base.darkened(0.55), 0.8)  # shadow
		_blob(img, cx, cy, r, r * 0.8, c, 1.0)

# Boards 16 px (0.4 m) wide with soft dark gaps, grain lines and a few knots (crateTexture/floorTexture). #599: no butt joints and no
# nail heads here: they sat on the same 64 px grid in every tile, so each sleeper and crate showed the same pale specks and cuts.
func _boards(img: Image, base: Color, k: float) -> void:
	for x in N:
		var bi := x / 16
		var shade := 1.0 + (float((bi * 7919) % 13) / 13.0 - 0.5) * 0.2
		for y in N:
			var c := base * shade * (1.0 + (_rnd() - 0.5) * 0.08)
			if x % 16 == 0:
				c = base.darkened(0.32)
			elif x % 16 == 1:
				c = c.lightened(0.05)
			img.set_pixel(x, y, c)
	for i in 70:  # long grain lines
		_streak(img, int(_rnd() * N), int(_rnd() * N), 10 + _rnd() * 40, 1, 0.25, base.darkened(0.35))
	for i in 3:  # knots
		_blob(img, _rnd() * N, _rnd() * N, 2 + _rnd() * 2, 3 + _rnd() * 3, base.darkened(0.5), 0.8)
	# stains, wear and streaks: surface_wear.gdshader by world position (#588)

func _dirt(img: Image, base: Color) -> void:
	_grain(img, base, 0.14)
	for i in 160:  # pebbles
		var c := base.lightened(0.15 + _rnd() * 0.3) if _rnd() < 0.7 else base.darkened(0.4)
		_blend(img, int(_rnd() * N), int(_rnd() * N), c, 0.9)
		if _rnd() < 0.4:
			_blend(img, int(_rnd() * N) + 1, int(_rnd() * N), c, 0.9)

func _mud(img: Image, base: Color) -> void:
	_grain(img, base, 0.12)
	for i in 70:
		_blend(img, int(_rnd() * N), int(_rnd() * N), base.lightened(0.35), 0.8)

# Grass: only a calm low-contrast grain; the blades are drawn by js_ground_wear.gdshader from world texels, so they never
# repeat every 4 m (#587).
func _grass(img: Image, base: Color) -> void:
	_grain(img, base, 0.1)

func _normalise(img: Image, want_lum: float) -> void:
	var f := want_lum / maxf(_avg(img).get_luminance(), 0.001)
	for y in N:
		for x in N:
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(minf(c.r * f, 1.0), minf(c.g * f, 1.0), minf(c.b * f, 1.0)))

func _avg(img: Image) -> Color:
	var t := Color(0, 0, 0)
	for y in N:
		for x in N:
			t += img.get_pixel(x, y)
	return t / float(N * N)

func _write_material(name: String) -> void:
	var k := 1.0 / (N / PX_PER_M)
	var t := "[gd_resource type=\"StandardMaterial3D\" format=3]\n\n"
	t += "[ext_resource type=\"Texture2D\" path=\"%stex/%s.png\" id=\"1_tex\"]\n\n" % [DIR, name]
	t += "; JS-depot style ground (#483), painted in code. One tile = %.1f m, world triplanar. Baked by tools/bake_js_ground.gd.\n" % (N / PX_PER_M)
	t += "[resource]\nalbedo_color = Color(1, 1, 1, 1)\nalbedo_texture = ExtResource(\"1_tex\")\n"
	t += "roughness = 0.9\nmetallic_specular = 0.2\n"
	t += "uv1_scale = Vector3(%.6f, %.6f, %.6f)\nuv1_triplanar = true\nuv1_triplanar_sharpness = 4.0\nuv1_world_triplanar = true\n" % [k, k, k]
	t += "texture_filter = 2\n"
	var f := FileAccess.open(DIR + "%s.tres" % name, FileAccess.WRITE)
	f.store_string(t)
	f.close()

# Hall floor material (#488): floor_wear shader on the calm tile; numbers from data/wear_layers.json "floor", colours by Palette name.
func _write_floor_material(name: String, suffix: String) -> void:
	var fl: Dictionary = GameData.load_data("wear_layers")["floor"]
	var pal := (Palette.new().get_script() as GDScript).get_script_constant_map()
	var t := "[gd_resource type=\"ShaderMaterial\" format=3]\n\n"
	t += "[ext_resource type=\"Shader\" path=\"res://shaders/floor_wear.gdshader\" id=\"1_sh\"]\n"
	t += "[ext_resource type=\"Texture2D\" path=\"%stex/%s.png\" id=\"2_tex\"]\n" % [DIR, name]
	t += "[ext_resource type=\"Texture2D\" path=\"res://materials/layers/tex/layer_noise.png\" id=\"3_noise\"]\n\n"
	t += "; Hall floor (#488): calm poured tile + dirt by world position. Baked by tools/bake_js_ground.gd.\n"
	t += "[resource]\nshader = ExtResource(\"1_sh\")\nshader_parameter/base_tex = ExtResource(\"2_tex\")\nshader_parameter/noise_tex = ExtResource(\"3_noise\")\n"
	t += "shader_parameter/wear = %s\n" % str(float(fl["wearByStep"][suffix]))
	t += "shader_parameter/tile_m = %s\nshader_parameter/texels_per_m = %s\n" % [str(N / PX_PER_M), str(float(fl["texelsPerM"]))]
	for key in fl:
		if key in ["_comment", "tileM", "texelsPerM", "wearByStep"]:
			continue
		var v: Variant = fl[key]
		var u := (key as String).to_snake_case()
		if v is String:
			var c: Color = pal[v]
			if key == "dustColor":
				c = c.lightened(float(fl["dustLighten"]))
			t += "shader_parameter/%s = Color(%f, %f, %f, 1)\n" % [u, c.r, c.g, c.b]
		elif key != "dustLighten":
			t += "shader_parameter/%s = %s\n" % [u, str(float(v))]
	var f := FileAccess.open(DIR + "%s.tres" % name, FileAccess.WRITE)
	f.store_string(t)
	f.close()

# Outdoor ground material (#587): js_ground_wear shader on the calm tile; common numbers + per-kind overrides from
# data/wear_layers.json "ground"; colours by Palette name.
func _write_ground_material(name: String) -> void:
	var gd: Dictionary = GameData.load_data("wear_layers")
	var g: Dictionary = gd["ground"]
	var pal := (Palette.new().get_script() as GDScript).get_script_constant_map()
	var k: Dictionary = g["kinds"][name]
	var t := "[gd_resource type=\"ShaderMaterial\" format=3]\n\n"
	t += "[ext_resource type=\"Shader\" path=\"res://shaders/js_ground_wear.gdshader\" id=\"1_sh\"]\n\n"
	t += "; Outdoor ground (#587, whole-object #616): drawn in the shader from the world position and the shape of the piece, no texture. Baked by tools/bake_js_ground.gd.\n"
	t += "[resource]\nshader = ExtResource(\"1_sh\")\n"
	t += "shader_parameter/kind = %d\n" % int(k["gkind"])
	t += "shader_parameter/seed = %s\n" % str(float(k["seed"]))
	t += "shader_parameter/macro_amount = %s\n" % str(float(k["macroAmount"]))
	for pair in [["base_col", k["base"]], ["dirt_col", g["dirt"]], ["mud_col", g["mud"]], ["weed_col", g["weed"]], ["fade_col", g["fade"]]]:
		var c: Color = pal[pair[1]]
		t += "shader_parameter/%s = Color(%f, %f, %f, 1)\n" % [pair[0], c.r, c.g, c.b]
	var gp: Dictionary = gd["groundProc"]
	for key in gp:
		if not (key as String).begins_with("_"):
			t += "shader_parameter/gr_%s = %s\n" % [(key as String).to_snake_case(), str(float(gp[key]))]
	var f := FileAccess.open(DIR + "%s.tres" % name, FileAccess.WRITE)
	f.store_string(t)
	f.close()
