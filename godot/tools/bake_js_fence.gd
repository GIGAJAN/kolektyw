# Bakes the depot-6 Soviet concrete fence panel: albedo (js_fence.png), normal map (js_fence_n.png) and js_fence.tres.
# One tile = 4.8 m (256 px, 53.3 px/m): the 16 px diamond cell = 0.3 m divides the period, so the lattice tiles both ways.
# A height map (4-facet pyramids, flat grooves, flat frame) gives the normal map; the albedo is shaded per facet
# (light from the upper left) and weathered: pores, chipped tips, hairline cracks, grime in grooves, rain streaks, damp+moss, rust.
#   godot --headless --path godot -s res://tools/bake_js_fence.gd      then --import
extends SceneTree

const DIR := "res://materials/js/"
const N := 256
const TILE := 4.8
const CELL := 16
const R := 7.0  # pyramid half-width in px (groove = 2 px wide where neighbours meet)
const BAND_H := 107  # panel y 0.1-2.1 m = 2.0 m * 53.3 px/m
const BORDER := 6  # plain frame, 0.11 m
const NORMAL_SCALE := 0.7  # slope per px height; the material's normal_scale tunes the rest
const FLIP := true  # triplanar maps world y to rows downwards: texture row = -y * px/m (panel bottom y=0.1 m -> row 250)
var _s := 5150
var _h := PackedFloat32Array()  # height map, px units
var _img: Image

func _rnd() -> float:
	_s = (_s ^ (_s << 13)) & 0xFFFFFFFF
	_s = _s ^ (_s >> 17)
	_s = (_s ^ (_s << 5)) & 0xFFFFFFFF
	return float(_s) / 4294967296.0

func _row(t: int) -> int:  # texture row for t px above the panel bottom
	return posmod(250 - t if FLIP else 5 + t, N)

func _blend(x: int, y: int, c: Color, a: float) -> void:
	x = posmod(x, N)
	y = posmod(y, N)
	_img.set_pixel(x, y, _img.get_pixel(x, y).lerp(c, clampf(a, 0.0, 1.0)))

func _hadd(x: int, y: int, d: float) -> void:
	_h[posmod(y, N) * N + posmod(x, N)] += d

func _noise_img(freq: float, seed_: int) -> Image:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.seed = seed_
	return n.get_seamless_image(N, N)

func _initialize() -> void:
	var pal := (Palette.new().get_script() as GDScript).get_script_constant_map()
	var base := Color.html("#7e7c73")
	_img = Image.create(N, N, false, Image.FORMAT_RGBA8)
	_h.resize(N * N)
	var big := _noise_img(0.012, 11)   # panel-scale blotches
	var mid := _noise_img(0.05, 23)    # stains
	var pore := _noise_img(0.35, 37)   # pits and grit
	# 1. height + facet-shaded albedo
	var chip := {}  # cell -> chipped tip
	for cy in range(-1, N / CELL + 1):
		for cx in N / CELL:
			if _rnd() < 0.18:
				chip[Vector2i(cx, cy)] = true
	for t in range(-(N - BAND_H) / 2, BAND_H + (N - BAND_H) / 2 + 1):
		var row := _row(t)
		var in_band := t >= 0 and t < BAND_H
		var frame := in_band and (t < BORDER or t >= BAND_H - BORDER)
		var tt := posmod(t - BORDER, CELL)
		var cell_y := int(floor(float(t - BORDER) / CELL))
		for x in N:
			var fx := posmod(x, CELL) + 0.5 - CELL * 0.5
			var ft := tt + 0.5 - CELL * 0.5  # > 0 is up
			var d := absf(fx) + absf(ft)
			var h := 0.0
			var tone := 1.0
			if frame:
				h = R * 0.55
				tone = 1.04
			elif d < R:
				h = R - d
				var s := (-signf(fx) + signf(ft)) * 0.5  # upper-left +1, lower-right -1, the other two 0
				tone = 1.0 + 0.26 * s + 0.06 * (h / R)
				var key := Vector2i(x / CELL, posmod(cell_y, N / CELL))
				if chip.has(key) and d < 2.6:
					h = R - 2.6 - _rnd() * 0.6  # tip knocked off: flat, rough
					tone = 0.72 - _rnd() * 0.2  # dark exposed aggregate
			else:
				tone = 0.74  # grime collects in the grooves
			var pv := pore.get_pixel(x, row).r  # 0..1
			var c := base * (tone * (0.94 + 0.12 * pv))
			c.a = 1.0
			if pv < 0.16 and not frame:
				c = c * 0.78  # pores
				h -= 0.8
			elif pv > 0.9:
				c = c * 1.1
			_img.set_pixel(x, row, c)
			_h[row * N + x] = h
	# panel-scale blotches: neighbouring panels differ
	for y in N:
		for x in N:
			var b := big.get_pixel(x, y).r - 0.5
			var m := mid.get_pixel(x, y).r - 0.5
			var c := _img.get_pixel(x, y)
			c = c * (1.0 + b * 0.5 + m * 0.3)
			if m > 0.2:
				c = c.lerp(Color.html("#7a7a68"), 0.15)  # pale efflorescence
			if m < -0.22:
				c = c.lerp(Color.html("#2c2a24"), 0.2)
			_img.set_pixel(x, y, c)
	# 2. hairline cracks (also cut into the height)
	for i in 5:
		_crack(_rnd() * N, float(_row(12 + int(_rnd() * 80))), 14 + int(_rnd() * 30))
	# 3. rain streaks from the top frame
	for i in 34:
		var x := int(_rnd() * N)
		var len := 25 + _rnd() * 70
		var w := 1 + int(_rnd() * 2)
		var a := 0.12 + _rnd() * 0.18
		for j in int(len):
			for k in w:
				_blend(x + k, _row(BAND_H - 1 - j), Color.html("#2c2a24"), a * (1.0 - j / len))
	# 4. rust stains from rebar ends
	for i in 7:
		var x := int(_rnd() * N)
		var y0 := 15 + int(_rnd() * 85)
		var len := 12 + _rnd() * 28
		for j in int(len):
			var wd := 1 + int(_rnd() * 2)
			for k in wd:
				_blend(x + k, _row(y0 - j), Color.html("#5a3a26"), 0.5 * (1.0 - j / len))
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				_blend(x + dx, _row(y0 + dy), Color.html("#5a3a26"), 0.55)
	# 5. damp band + moss in the lower grooves
	for x in N:
		var hd := 14.0 + 12.0 * mid.get_pixel(x, 0).r + _rnd() * 6.0  # 0.3-0.7 m
		for t in int(hd):
			_blend(x, _row(t), Color.html("#4a4f3f"), 0.4 * (1.0 - t / hd))
		var hm := 6.0 + 14.0 * big.get_pixel(x, 40).r
		for t in int(hm):
			var r := _row(t)
			var groove := _h[r * N + x] <= 0.01
			if groove or _rnd() < 0.12:
				_blend(x, r, Color.html("#8a9174") if _rnd() < 0.55 else Color.html("#4a4f3f"), 0.55 * (1.0 - t / hm))
	# 6. normalise to the palette grey, save albedo
	var f := (pal["FENCE_GREY"] as Color).get_luminance() * 1.05 / maxf(_avg().get_luminance(), 0.001)
	for y in N:
		for x in N:
			var c := _img.get_pixel(x, y)
			_img.set_pixel(x, y, Color(minf(c.r * f, 1.0), minf(c.g * f, 1.0), minf(c.b * f, 1.0)))
	_img.save_png(ProjectSettings.globalize_path(DIR + "tex/js_fence.png"))
	# 7. normal map (OpenGL: green up; image up = world up as the rows run downwards)
	var nm := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var dhx := (_hv(x + 1, y) - _hv(x - 1, y)) * 0.5
			var dhy := (_hv(x, y + 1) - _hv(x, y - 1)) * 0.5  # per row (down)
			var n := Vector3(-dhx * NORMAL_SCALE, dhy * NORMAL_SCALE, 1.0).normalized()
			nm.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	nm.save_png(ProjectSettings.globalize_path(DIR + "tex/js_fence_n.png"))
	_write_material()
	print("BAKE_JS_FENCE OK avg ", _avg().to_html(false))
	quit()

func _hv(x: int, y: int) -> float:
	return _h[posmod(y, N) * N + posmod(x, N)]

func _crack(x: float, y: float, steps: int) -> void:
	var ang := _rnd() * TAU
	for i in steps:
		ang += (_rnd() - 0.5) * 0.9
		x += cos(ang)
		y += sin(ang)
		_blend(int(x), int(y), Color.html("#201f1c"), 0.6)
		_hadd(int(x), int(y), -1.5)
		if _rnd() < 0.08:
			_crack(x, y, steps / 3)
			break

func _avg() -> Color:
	var t := Color(0, 0, 0)
	for y in N:
		for x in N:
			t += _img.get_pixel(x, y)
	return t / float(N * N)

func _write_material() -> void:
	var k := 1.0 / TILE
	var t := "[gd_resource type=\"StandardMaterial3D\" format=3]\n\n"
	t += "[ext_resource type=\"Texture2D\" path=\"%stex/js_fence.png\" id=\"1_tex\"]\n"
	t += "[ext_resource type=\"Texture2D\" path=\"%stex/js_fence_n.png\" id=\"2_nrm\"]\n\n"
	t = t % [DIR, DIR]
	t += "; Depot-6 concrete fence: normal-mapped diamond relief. One tile = 4.8 m, world triplanar. Baked by tools/bake_js_fence.gd.\n"
	t += "[resource]\nalbedo_color = Color(1, 1, 1, 1)\nalbedo_texture = ExtResource(\"1_tex\")\n"
	t += "roughness = 0.9\nmetallic_specular = 0.2\nnormal_enabled = true\nnormal_scale = 1.0\nnormal_texture = ExtResource(\"2_nrm\")\n"
	t += "uv1_scale = Vector3(%.6f, %.6f, %.6f)\nuv1_triplanar = true\nuv1_triplanar_sharpness = 4.0\nuv1_world_triplanar = true\n" % [k, k, k]
	t += "texture_filter = 2\n"
	var f := FileAccess.open(DIR + "js_fence.tres", FileAccess.WRITE)
	f.store_string(t)
	f.close()
