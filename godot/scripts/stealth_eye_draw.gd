# Draws the drunk's eye of the HUD (#322, Godot port #526) into a 128 x 64 Image, pixel by pixel, in the late-PS1 style:
# an eyeball lit like a sphere, a pale iris with fibres, veins, wet highlights, lids with a fold and a bag, grain,
# 4 x 4 Bayer dither and 5 bits per colour. No image files. Port of src/raid/eyeDraw.js (the sketch: tools/eye-preview.html).
# It only draws; stealth_eye.gd decides what the eye shows. Colours: palette.gd (EYE_* rows of the moodboard).
# Cheap on purpose: everything that never changes (sphere shading, iris fibres, grain, skin pores, veins' paths) is worked out once
# in _init; a redraw only does the lid curves per column and a few lerps per pixel.
extends RefCounted

const PaletteScript := preload("res://scripts/palette.gd")
const GameData := preload("res://scripts/game_data.gd")

const W := 128
const H := 64
const CX := 64
const CY := 32
const A := 54.0         # half width of the eye opening
const IRIS_R := 14.0
const BAYER := [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]

var image: Image
var texture: ImageTexture

var _buf := PackedByteArray()
var _veins: Array = []                    # per vein: PackedInt32Array of pixel indexes, PackedFloat32Array of widths
var _vein_mask := PackedFloat32Array()    # reused every redraw
var _col_u := PackedFloat32Array()        # per column
var _col_s07 := PackedFloat32Array()
var _col_s08 := PackedFloat32Array()
var _col_s06 := PackedFloat32Array()
var _col_shade_skin := PackedFloat32Array()
var _col_open := PackedByteArray()        # 1 where the column is inside the almond
var _px_vis := PackedFloat32Array()       # per pixel: 1 - fade to black around (0 = always black, skipped)
var _px_grain := PackedFloat32Array()
var _px_shade := PackedFloat32Array()     # sphere shading
var _px_r := PackedFloat32Array()         # distance to the iris centre
var _px_iris := PackedColorArray()        # iris colour without pupil
var _px_t0 := PackedFloat32Array()        # sclera reddening: t0 + k * redness
var _px_k := PackedFloat32Array()
var _px_skin := PackedColorArray()        # lid skin with pores
var _px_spark := PackedByteArray()        # 1 = big highlight, 2 = small
var _veins_min := 6
var _veins_max := 40
var _drawn_rim := false

var _c_scl: Color
var _c_scl_red: Color
var _c_vein: Color
var _c_vein_dark: Color
var _c_crease: Color
var _c_rim: Color
var _c_wet: Color
var _c_bag: Color
var _c_warm: Color
var _c_black: Color
var _c_fire: Color
var _c_spark_big: Color
var _c_spark_small: Color

static func _hash(x: int, y: int) -> float:
	var n: int = (x * 374761393 + y * 668265263) & 0xFFFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
	return float((n ^ (n >> 16)) & 0xFFFFFFFF) / 4294967295.0

static func _noise(x: float, y: float) -> float:
	var ix := floori(x)
	var iy := floori(y)
	var fx := x - ix
	var fy := y - iy
	var sx := fx * fx * (3.0 - 2.0 * fx)
	var sy := fy * fy * (3.0 - 2.0 * fy)
	var a := _hash(ix, iy)
	var b := _hash(ix + 1, iy)
	var c := _hash(ix, iy + 1)
	var d := _hash(ix + 1, iy + 1)
	return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy

func _init() -> void:
	var e: Dictionary = GameData.load_data("stealth")["EYE_HUD"]
	_veins_min = int(e["veinsMin"])
	_veins_max = int(e["veinsMax"])
	var P := PaletteScript
	_c_scl = P.EYE_SCLERA
	_c_scl_red = P.EYE_SCLERA_RED
	_c_vein = P.EYE_VEIN
	_c_vein_dark = P.EYE_VEIN_DARK
	_c_crease = P.EYE_CREASE
	_c_rim = P.EYE_LID_RIM
	_c_wet = P.EYE_WET
	_c_bag = P.EYE_BAG
	_c_warm = P.EYE_IRIS_WARM
	_c_black = P.NEAR_BLACK
	_c_fire = P.FIRE
	_c_spark_big = P.TEXT_PAPER      # the wet highlight: paper-warm, not pure white
	_c_spark_small = P.ALUMINIUM_LIGHT
	image = Image.create(W, H, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	texture = ImageTexture.create_from_image(image)
	_buf.resize(W * H * 4)
	# (alpha is 0 outside the oval: the dark edge of the eye fades into the scene instead of being a black box)
	_make_columns()
	_make_pixels()
	_make_veins(11)
	_vein_mask.resize(W * H)

func _make_columns() -> void:
	_col_u.resize(W)
	_col_s07.resize(W)
	_col_s08.resize(W)
	_col_s06.resize(W)
	_col_shade_skin.resize(W)
	_col_open.resize(W)
	for x in W:
		var u := float(x - CX) / A
		var s := maxf(0.0, 1.0 - u * u)
		_col_u[x] = u
		_col_s07[x] = pow(s, 0.7)
		_col_s08[x] = pow(s, 0.8)
		_col_s06[x] = pow(s, 0.6)
		_col_shade_skin[x] = 0.92 - 0.25 * absf(u)
		_col_open[x] = 1 if s > 0.0 else 0

func _make_pixels() -> void:
	var n := W * H
	_px_vis.resize(n)
	_px_grain.resize(n)
	_px_shade.resize(n)
	_px_r.resize(n)
	_px_iris.resize(n)
	_px_t0.resize(n)
	_px_k.resize(n)
	_px_skin.resize(n)
	_px_spark.resize(n)
	var icy := CY - 1
	var skin_col: Color = PaletteScript.EYE_SKIN
	var iris_dark: Color = PaletteScript.EYE_IRIS_DARK
	var iris_light: Color = PaletteScript.EYE_IRIS_LIGHT
	for y in H:
		for x in W:
			var i := y * W + x
			var dx := x - CX
			var u := float(dx) / A
			var ring := pow(float(dx) / 62.0, 2.0) + pow(float(y - CY) / 31.0, 2.0)
			_px_vis[i] = 1.0 - clampf((ring - 0.55) / 0.45, 0.0, 1.0)
			_px_grain[i] = (_hash(x + 7, y * 3) - 0.5) * 14.0 + (float(BAYER[y & 3][x & 3]) - 7.5) * 1.3
			# the eyeball is a sphere lit from above
			var nx := float(dx) / 34.0
			var ny := float(y - CY - 2) / 34.0
			var nz := sqrt(maxf(0.0, 1.0 - nx * nx - ny * ny))
			_px_shade[i] = 0.42 + 0.62 * maxf(0.0, -0.3 * nx - 0.5 * ny + 0.8 * nz)
			var r := Vector2(dx, y - icy).length()
			_px_r[i] = r
			var ang := atan2(float(y - icy), float(dx))
			var c := iris_dark.lerp(iris_light, (0.5 + 0.5 * sin(ang * 34.0 + _noise(ang * 9.0 + 20.0, r * 0.5) * 7.0)) * 0.8)
			if r > IRIS_R - 2.5:
				c = c * 0.6
			_px_iris[i] = Color(c.r, c.g, c.b)
			var edge := pow(absf(u), 1.4)
			_px_t0[i] = edge * 0.45 + _noise(x * 0.15, y * 0.3) * 0.2
			_px_k[i] = edge * 0.55
			var pore := 0.85 if _hash(x, y) > 0.93 else 1.0
			var sk := skin_col * ((0.75 + 0.35 * _noise(x * 0.6, y * 0.6)) * pore)
			_px_skin[i] = Color(sk.r, sk.g, sk.b)
			var sp := 0
			if Vector2(x - (CX - 5), y - (icy - 5)).length() < 2.3:
				sp = 1
			elif Vector2(x - (CX + 6), y - (icy + 4)).length() < 1.1:
				sp = 2
			_px_spark[i] = sp

# A tiny repeatable random number generator, so the veins are the same every game (the JS used the same one).
var _seed := 11
func _rnd() -> float:
	_seed = (_seed * 16807) % 2147483647
	return float(_seed) / 2147483647.0

# Veins grow from the corners towards the iris; made once, more of them are shown as the eye reddens.
func _make_veins(seed_value: int) -> void:
	_seed = seed_value
	for k in _veins_max:
		var cells: Array = []  # [x, y, w]
		var side := 1.0 if k % 2 == 1 else -1.0
		var x: float = CX + side * A * (0.55 + _rnd() * 0.4)
		var y: float = CY + (_rnd() - 0.5) * 12.0
		var a: float = PI + (_rnd() - 0.5) * 0.9 if side > 0.0 else (_rnd() - 0.5) * 0.9
		var w := 1.0
		var steps: float = 8.0 + _rnd() * 26.0
		var i := 0
		while i < steps:
			a += (_rnd() - 0.5) * 0.7
			x += cos(a)
			y += sin(a) * 0.8
			w *= 0.96
			cells.append([int(x), int(y), w])
			if _rnd() < 0.08:
				var bx := x
				var by := y
				var ba: float = a + (0.9 if _rnd() < 0.5 else -0.9)
				var bw := w * 0.7
				var bsteps: float = 6.0 + _rnd() * 8.0
				var t := 0
				while t < bsteps:
					ba += (_rnd() - 0.5) * 0.6
					bx += cos(ba)
					by += sin(ba) * 0.8
					bw *= 0.93
					cells.append([int(bx), int(by), bw])
					t += 1
			i += 1
		var idx := PackedInt32Array()
		var ws := PackedFloat32Array()
		for c in cells:
			var cx: int = c[0]
			var cy: int = c[1]
			if cx >= 0 and cx < W and cy >= 0 and cy < H:
				idx.append(cy * W + cx)
				ws.append(c[2])
		_veins.append([idx, ws])

## st: open 0..1 (lid: 0 shut, 1 wide), redness 0..1, pulse 0..1 (veins throb), pupil px, rim_flash 0..1,
## seen (above the guard's threshold: the fire-orange rim), blink 0..1.
func draw(st: Dictionary) -> void:
	var open := maxf(0.04, float(st["open"]) * (1.0 - float(st["blink"])))
	var redness := float(st["redness"])
	var pulse := float(st["pulse"])
	var pupil_r := float(st["pupil"])
	var rim_flash := float(st["rim_flash"])
	var seen := bool(st["seen"])
	_vein_mask.fill(0.0)
	var shown := roundi(_veins_min + (_veins_max - _veins_min) * redness)
	for k in shown:
		var v: Array = _veins[k]
		var idx: PackedInt32Array = v[0]
		var ws: PackedFloat32Array = v[1]
		for j in idx.size():
			_vein_mask[idx[j]] = maxf(_vein_mask[idx[j]], ws[j] * (0.7 + 0.5 * pulse))
	var top_rim := 0.75 + 0.25 * rim_flash
	var bottom_rim := 0.7 + 0.3 * rim_flash
	for x in W:
		var u := _col_u[x]
		var inside := _col_open[x] == 1
		var top := CY + 1.0 - open * 22.0 * _col_s07[x] + 2.0 * u
		var bottom := CY + (5.0 + 8.0 * open) * _col_s08[x] + 1.0 + 1.5 * u
		var crease := top - (7.0 + 4.0 * open) * _col_s06[x]
		var skin_k := _col_shade_skin[x]
		for y in H:
			var i := y * W + x
			var vis := _px_vis[i]
			if vis <= 0.0:
				continue  # always black: set once, never touched
			var c: Color
			var yf := float(y)
			if inside and yf > top and yf < bottom:
				var shade := _px_shade[i]
				if yf - top < 6.0:
					shade *= 0.45 + 0.09 * (yf - top)
				var r := _px_r[i]
				if r < IRIS_R:
					if r < pupil_r:
						c = _c_black
					else:
						c = _px_iris[i]
						if r < pupil_r + 3.0:
							c = c.lerp(_c_warm, 0.45)
					c = c * (0.7 + 0.4 * shade)
					var sp := _px_spark[i]
					if sp == 1:
						c = _c_spark_big
					elif sp == 2:
						c = _c_spark_small
				else:
					c = _c_scl.lerp(_c_scl_red, minf(1.0, _px_t0[i] + _px_k[i] * redness)) * shade
					var vm := _vein_mask[i]
					if vm > 0.05:
						c = c.lerp(_c_vein_dark if vm > 0.6 else _c_vein, minf(1.0, vm * 1.2))
				if bottom - yf < 1.2:
					c = c.lerp(_c_wet, 0.6)
			else:
				c = _px_skin[i]
				if yf <= top:
					if absf(yf - crease) < 1.1:
						c = c.lerp(_c_crease, 0.7)
					if yf > crease:
						c = c * 0.82
					if top - yf < 1.8:
						c = c.lerp(_c_rim, top_rim)
				else:
					if yf - bottom < 1.8:
						c = c.lerp(_c_rim, bottom_rim)
					var bag := (yf - bottom - 6.0) / 6.0
					if absf(bag) < 1.0:
						c = c.lerp(_c_bag, 0.55 * (1.0 - bag * bag))
				c = c * skin_k
			var g := _px_grain[i]
			var j := i * 4
			_buf[j] = int(clampf(c.r * 255.0 * vis + g, 0.0, 255.0)) & 0xF8       # 5 bits per colour, PS1 style
			_buf[j + 1] = int(clampf(c.g * 255.0 * vis + g, 0.0, 255.0)) & 0xF8
			_buf[j + 2] = int(clampf(c.b * 255.0 * vis + g, 0.0, 255.0)) & 0xF8
			_buf[j + 3] = int(clampf(vis * 2.0, 0.0, 1.0) * 255.0)
	_frame(seen)
	image.set_data(W, H, false, Image.FORMAT_RGBA8, _buf)
	texture.update(image)

# One pixel frame in fire orange: "they would notice you now". Only the border is touched.
func _frame(on: bool) -> void:
	if not on and not _drawn_rim:
		return
	_drawn_rim = on
	var col := _c_fire if on else _c_black
	var alpha := 255 if on else 0
	for x in W:
		_set_px(x, 0, col, alpha)
		_set_px(x, H - 1, col, alpha)
	for y in H:
		_set_px(0, y, col, alpha)
		_set_px(W - 1, y, col, alpha)

func _set_px(x: int, y: int, col: Color, alpha := 255) -> void:
	var j := (y * W + x) * 4
	_buf[j + 3] = alpha
	_buf[j] = int(col.r * 255.0) & 0xF8
	_buf[j + 1] = int(col.g * 255.0) & 0xF8
	_buf[j + 2] = int(col.b * 255.0) & 0xF8
