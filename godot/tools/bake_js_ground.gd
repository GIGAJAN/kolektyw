# Bakes JS-depot style ground textures (#483 stage 3): grass (3 shades), packed dirt, mud, asphalt with slab joints and cracks,
# ballast stones, concrete fence panels and the hall concrete floor (light / base / heavy wear). Painted in code like
# src/raid/depotGround.js, depotRoad.js (createSlabRoad), depotFence.js and depotWarehouseInside.js (floorTexture),
# 40 px/m, hard pixels, tileable both ways (every period divides 256). Colours are normalised to the palette colour they stand in for.
#   godot --headless --path godot -s res://tools/bake_js_ground.gd      then --import
extends SceneTree

const DIR := "res://materials/js/"
const PX_PER_M := 40.0
const N := 256  # 6.4 m
# kind -> palette colour it stands in for (the average is scaled to it), base paint, pattern; grime = also bake _light/_heavy
const KINDS := {
	"js_grass": {"pal": "GRASS_DULL", "base": "#444a34", "pattern": "grass"},
	"js_grass_dark": {"pal": "GRASS_DARK", "base": "#3e4430", "pattern": "grass"},
	"js_grass_light": {"pal": "GRASS_LIGHT", "base": "#4c5338", "pattern": "grass"},
	"js_dirt": {"pal": "DIRT", "base": "#5e5644", "pattern": "dirt"},
	"js_mud": {"pal": "MUD", "base": "#2d2722", "pattern": "mud"},
	"js_asphalt": {"pal": "ASPHALT", "base": "#403f3b", "pattern": "asphalt"},
	"js_ballast": {"pal": "BALLAST", "base": "#3d4038", "pattern": "ballast"},
	# js_fence has its own baker: tools/bake_js_fence.gd (normal map, 4.8 m tile)
	"js_floor": {"pal": "CONCRETE_DARK", "base": "#4e4c46", "pattern": "floor", "grime": true},
}
const GRIME := {"_light": {"k": 0.5, "seed": 3}, "": {"k": 1.0, "seed": 7}, "_heavy": {"k": 1.6, "seed": 13}}
var _s := 1

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "tex"))
	var pal := (Palette.new().get_script() as GDScript).get_script_constant_map()
	for kind in KINDS:
		for suffix in GRIME:
			if suffix != "" and not KINDS[kind].get("grime", false):
				continue
			var name: String = kind + suffix
			var img := bake(KINDS[kind], GRIME[suffix], int(hash(kind)) & 0xFFFF)
			_normalise(img, (pal[KINDS[kind]["pal"]] as Color).get_luminance() * 1.05)
			img.save_png(ProjectSettings.globalize_path(DIR + "tex/%s.png" % name))
			_write_material(name)
			print("%-22s avg %s" % [name, _avg(img).to_html(false)])
	print("BAKE_JS_GROUND OK")
	quit()

func _rnd() -> float:  # JS xorshift (depotTextures.js l.11)
	_s = (_s ^ (_s << 13)) & 0xFFFFFFFF
	_s = _s ^ (_s >> 17)
	_s = (_s ^ (_s << 5)) & 0xFFFFFFFF
	return float(_s) / 4294967296.0

func bake(kind: Dictionary, grime: Dictionary, salt: int) -> Image:
	_s = int(grime["seed"]) * 977 + salt + 1
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var base := Color.html(kind["base"])
	var k: float = grime["k"]
	match kind["pattern"]:
		"grass": _grass(img, base)
		"dirt": _dirt(img, base)
		"mud": _mud(img, base)
		"asphalt": _asphalt(img, base)
		"ballast": _ballast(img, base)
		"fence": _fence(img, base)
		_: _floor(img, base, k)
	return img

# Noise fill: every pixel a little lighter or darker than the base.
func _noise(img: Image, base: Color, amt: float) -> void:
	for y in N:
		for x in N:
			img.set_pixel(x, y, base * (1.0 + (_rnd() - 0.5) * amt))

# Big soft-looking patches (hard-edged ellipses at low alpha) break up the 6.4 m repeat.
func _patches(img: Image, count: int, rmin: float, rmax: float, c: Color, amin: float, amax: float) -> void:
	for i in count:
		_blob(img, _rnd() * N, _rnd() * N, rmin + _rnd() * (rmax - rmin), c, amin + _rnd() * (amax - amin))

func _grass(img: Image, base: Color) -> void:
	_noise(img, base, 0.12)
	_patches(img, 9, 25, 55, base.darkened(0.25), 0.15, 0.3)
	_patches(img, 8, 20, 50, base.lightened(0.15).lerp(Color.html("#6a6a3a"), 0.3), 0.1, 0.22)
	_patches(img, 4, 8, 22, Color.html("#5e5644"), 0.18, 0.3)  # bare earth showing through
	for i in 900:  # blades: short vertical strokes
		var c := base.lightened(0.1 + _rnd() * 0.25) if _rnd() < 0.55 else base.darkened(0.2 + _rnd() * 0.25)
		_rect(img, int(_rnd() * N), int(_rnd() * N), 1, 2 + int(_rnd() * 3), c, 0.55)
	for i in 14:  # dry straw tufts
		_rect(img, int(_rnd() * N), int(_rnd() * N), 1, 3 + int(_rnd() * 3), Color.html("#8a7f55"), 0.5)

func _dirt(img: Image, base: Color) -> void:
	_noise(img, base, 0.14)
	_patches(img, 10, 22, 55, base.darkened(0.25), 0.15, 0.3)
	_patches(img, 8, 20, 50, base.lightened(0.18), 0.1, 0.2)
	for i in 260:  # pebbles
		var c := base.lightened(0.2 + _rnd() * 0.3) if _rnd() < 0.6 else base.darkened(0.35)
		_rect(img, int(_rnd() * N), int(_rnd() * N), 1 + int(_rnd() * 2), 1 + int(_rnd() * 2), c, 0.8)
	for i in 4:  # dry cracks
		_crack(img, _rnd() * N, _rnd() * N, 30 + int(_rnd() * 40), base.darkened(0.5), 0.5)

func _mud(img: Image, base: Color) -> void:
	_noise(img, base, 0.1)
	_patches(img, 9, 25, 55, base.darkened(0.3), 0.2, 0.35)
	_patches(img, 7, 10, 26, Color.html("#4a4a46"), 0.16, 0.26)  # wet shine of puddle patches
	_patches(img, 6, 12, 30, Color.html("#5b5443"), 0.12, 0.22)
	for i in 120:
		_rect(img, int(_rnd() * N), int(_rnd() * N), 1 + int(_rnd() * 3), 1, base.lightened(0.3), 0.5)

# createSlabRoad: slabs 3.2 m (128 px) with a dark joint and a lit edge, cracks, patched slabs, oil.
func _asphalt(img: Image, base: Color) -> void:
	_noise(img, base, 0.14)
	for i in 4:  # a few slabs a shade different
		_rect(img, 128 * (i % 2), 128 * (i / 2), 128, 128, base.lightened(0.05) if _rnd() < 0.5 else base.darkened(0.1), 0.6)
	_patches(img, 8, 25, 55, base.darkened(0.2), 0.12, 0.25)
	_patches(img, 6, 20, 45, base.lightened(0.14), 0.1, 0.2)
	for i in 700:  # aggregate grit
		_rect(img, int(_rnd() * N), int(_rnd() * N), 1, 1, base.lightened(0.25 + _rnd() * 0.3), 0.7)
	for j in 2:
		for t in N:
			_blend(img, j * 128, t, Color.html("#17171a"), 0.9)
			_blend(img, j * 128 + 1, t, base.lightened(0.12), 0.5)
			_blend(img, t, j * 128, Color.html("#17171a"), 0.9)
			_blend(img, t, j * 128 + 1, base.lightened(0.12), 0.5)
	for i in 6:
		_crack(img, _rnd() * N, _rnd() * N, 25 + int(_rnd() * 60), Color.html("#101012"), 0.8)
	_patches(img, 3, 6, 14, Color.html("#1c1b19"), 0.25, 0.4)  # oil

func _ballast(img: Image, base: Color) -> void:
	_noise(img, base.darkened(0.3), 0.2)
	for i in 1100:  # stones: small ellipses, many shades
		var c := base.lightened((_rnd() - 0.35) * 0.7)
		_blob(img, _rnd() * N, _rnd() * N, 1.5 + _rnd() * 2.5, c, 0.9)
	_patches(img, 8, 25, 55, base.darkened(0.3), 0.1, 0.22)
	_patches(img, 6, 20, 45, Color.html("#5a5448"), 0.08, 0.16)

# createConcreteFence: Soviet PO-2 panel fence. A continuous diamond lattice relief (16 px = 0.4 m cell, light edge upper-left,
# dark lower-right, flat recessed field between), a plain border at the top and bottom of the panel band, streaks from the top,
# rust spots, damp and moss at the foot. No vertical joints: the world triplanar never lines them up, the posts split the panels.
const FENCE_FLIP := true  # triplanar maps world y to texture rows downwards (row = -y * 40)
const BAND_BOT := 4  # panel bottom: y = 0.1 m = 4 px above world 0
const BAND_H := 80  # panel height 2.0 m
const BORDER := 5  # 0.12 m plain frame

func _frow(t: int) -> int:  # texture row for t px above the panel bottom
	return posmod(251 - t if FENCE_FLIP else BAND_BOT + t, N)

func _fence(img: Image, base: Color) -> void:
	_noise(img, base, 0.07)
	_patches(img, 8, 20, 50, base.darkened(0.12), 0.08, 0.16)
	var light := base.lightened(0.28)
	var dark := base.darkened(0.38)
	for t in range(-(N - BAND_H) / 2 - 0, BAND_H + (N - BAND_H) / 2):
		var row := _frow(t)
		var in_band := t >= 0 and t < BAND_H
		var plain := in_band and (t < BORDER or t >= BAND_H - BORDER)
		if plain:
			continue
		var dy := posmod(t - BORDER, 16) - 8
		for x in N:
			var dx := posmod(x, 16) - 8
			var d := absi(dx) + absi(dy)
			var c: Color
			var a := 0.0
			if d >= 7:
				c = base.darkened(0.3); a = 0.25  # recessed field
			elif d >= 5:
				a = 0.8
				if dx < 0 and dy < 0: c = light
				elif dx >= 0 and dy >= 0: c = dark
				else: c = base.darkened(0.08)
			else:
				c = base.lightened(0.07); a = 0.35  # raised face
			_blend(img, x, row, c, a)
	# a thin dark line where the frame meets the relief
	for x in N:
		_blend(img, x, _frow(BORDER), dark, 0.5)
		_blend(img, x, _frow(BAND_H - BORDER - 1), dark, 0.5)
	for i in 24:  # rain streaks from the top of the panel
		_streak_row(img, int(_rnd() * N), BAND_H - 1 - int(_rnd() * 8), 20 + _rnd() * 50, 0.12 + _rnd() * 0.2)
	for i in 10:  # rust spots
		_blob(img, _rnd() * N, _frow(10 + int(_rnd() * 60)), 1.5 + _rnd() * 2, Color.html("#5a3a24"), 0.3)
	for x in N:  # damp and moss at the foot
		var h := 4 + int(_rnd() * 14)
		for t in h:
			_blend(img, x, _frow(t), Color.html("#4a4f3f"), 0.45 * (1.0 - float(t) / h))
		if _rnd() < 0.4:
			for t in 1 + int(_rnd() * 5):
				_blend(img, x, _frow(t), Color.html("#8a9174"), 0.3)
	for i in 3:
		_crack(img, _rnd() * N, float(_frow(10 + int(_rnd() * 60))), 12 + int(_rnd() * 18), Color.html("#201f1c"), 0.5)

# A streak going down the wall from panel height t0 (down = texture row direction away from the top).
func _streak_row(img: Image, x: int, t0: int, length: float, alpha: float) -> void:
	for i in int(length):
		_blend(img, x, _frow(t0 - i), Color.html("#2c2a24"), alpha * (1.0 - i / length))

# floorTexture: #4e4c46 base, 3.2 m slabs, blotches, oil stains, cracks; k = wear (light 0.5, heavy 1.6).
func _floor(img: Image, base: Color, k: float) -> void:
	_noise(img, base, 0.12)
	for i in 4:
		_rect(img, 128 * (i % 2), 128 * (i / 2), 128, 128, base.lightened(0.05) if _rnd() < 0.5 else base.darkened(0.08), 0.55)
	_patches(img, int(7 + 6 * k), 25, 55, base.darkened(0.25), 0.1 * k + 0.05, 0.2 * k + 0.08)
	_patches(img, 6, 20, 45, base.lightened(0.15), 0.08, 0.16)
	for i in 500:
		_rect(img, int(_rnd() * N), int(_rnd() * N), 1, 1, base.lightened(0.2 + _rnd() * 0.3), 0.6)
	for j in 2:
		for t in N:
			_blend(img, j * 128, t, Color.html("#17171a"), 0.8)
			_blend(img, j * 128 + 1, t, base.lightened(0.1), 0.4)
			_blend(img, t, j * 128, Color.html("#17171a"), 0.8)
			_blend(img, t, j * 128 + 1, base.lightened(0.1), 0.4)
	_patches(img, int(4 * k), 6, 16, Color.html("#1a1916"), 0.25, 0.45)  # oil stains
	_patches(img, int(2 * k), 4, 9, Color.html("#4a2e1e"), 0.2, 0.35)  # rust drips
	for i in int(5 * k):
		_crack(img, _rnd() * N, _rnd() * N, 25 + int(_rnd() * 60), Color.html("#121210"), 0.75)
	for i in int(10 * k):
		_streak(img, int(_rnd() * N), int(_rnd() * N), 20 + _rnd() * 60, 1 + int(_rnd() * 2), 0.12 + _rnd() * 0.15, Color.html("#14120e"))

func _blend(img: Image, x: int, y: int, c: Color, a: float) -> void:
	x = posmod(x, N)
	y = posmod(y, N)
	img.set_pixel(x, y, img.get_pixel(x, y).lerp(c, minf(a, 1.0)))

func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color, a: float) -> void:
	for yy in h:
		for xx in w:
			_blend(img, x + xx, y + yy, c, a)

func _blob(img: Image, cx: float, cy: float, r: float, c: Color, a: float) -> void:
	var sq := 0.5 + _rnd() * 0.5
	var ang := _rnd() * 3.0
	var cs := cos(ang)
	var sn := sin(ang)
	var ext := int(r) + 1
	for dy in range(-ext, ext + 1):
		for dx in range(-ext, ext + 1):
			var u := (dx * cs + dy * sn) / r
			var v := (-dx * sn + dy * cs) / (r * sq)
			if u * u + v * v <= 1.0:
				_blend(img, int(cx) + dx, int(cy) + dy, c, a)

# Crack: a random walk that mostly goes one way.
func _crack(img: Image, x: float, y: float, steps: int, c: Color, a: float) -> void:
	var ang := _rnd() * TAU
	for i in steps:
		ang += (_rnd() - 0.5) * 0.9
		x += cos(ang)
		y += sin(ang)
		_blend(img, int(x), int(y), c, a)
		if _rnd() < 0.08:
			_crack(img, x, y, steps / 3, c, a)
			break

func _streak(img: Image, x: int, y: int, length: float, width: int, alpha: float, c: Color) -> void:
	for dy in int(length):
		for dx in width:
			_blend(img, x + dx, y + dy, c, alpha * (1.0 - dy / length))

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
	t += "; JS-depot style ground (#483 stage 3), painted in code. One tile = %.1f m, world triplanar. Baked by tools/bake_js_ground.gd.\n" % (N / PX_PER_M)
	t += "[resource]\nalbedo_color = Color(1, 1, 1, 1)\nalbedo_texture = ExtResource(\"1_tex\")\n"
	t += "roughness = 0.9\nmetallic_specular = 0.2\n"
	t += "uv1_scale = Vector3(%.6f, %.6f, %.6f)\nuv1_triplanar = true\nuv1_triplanar_sharpness = 4.0\nuv1_world_triplanar = true\n" % [k, k, k]
	t += "texture_filter = 2\n"
	var f := FileAccess.open(DIR + "%s.tres" % name, FileAccess.WRITE)
	f.store_string(t)
	f.close()
