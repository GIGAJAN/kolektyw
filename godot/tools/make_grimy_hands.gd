# Makes a dirtier skin for the LESED survivor hands (licensed, NOT in the repo: godot/licensed/ is git-excluded).
#   godot --headless --path godot -s res://tools/make_grimy_hands.gd
# In : res://licensed/hands/textures/hands_survivor.png (256 px)     Out: res://licensed/hands/textures/hands_grimy.png
# Skin: darker, sun-tanned, grime in the creases, soot smears. Sleeve: a worn work jacket (guard coat green-brown #4a4f3f
# with a twill weave, mottling, oil stains and a frayed cuff) instead of a flat dark tube. Few colours (posterised).
# Rules: docs/PROP_STYLE_LESSONS.md (wear where wear happens, detail painted in, small palette). Seeded: same result every run.
extends SceneTree

const SRC := "res://licensed/hands/textures/hands_survivor.png"
const DST := "res://licensed/hands/textures/hands_grimy.png"

var _rng := RandomNumberGenerator.new()
# Tan skin gone dirty (dark grime .. sun-tanned) and the work jacket (guard-coat green, faded brown patches, frayed threads).
const SKIN_RAMP := [Color8(34, 25, 20), Color8(52, 38, 30), Color8(72, 53, 41), Color8(94, 69, 53), Color8(116, 86, 66),
	Color8(138, 103, 80), Color8(160, 121, 94), Color8(182, 140, 110)]
const SLEEVE_RAMP := [Color8(28, 26, 20), Color8(44, 42, 31), Color8(60, 58, 42), Color8(76, 74, 54), Color8(92, 90, 66),
	Color8(108, 102, 76), Color8(52, 40, 30), Color8(76, 58, 42), Color8(96, 76, 54), Color8(116, 104, 80), Color8(140, 124, 94)]

func _initialize() -> void:
	if not FileAccess.file_exists(SRC):
		push_error("licensed hands texture not found: " + SRC)
		quit(1)
		return
	_rng.seed = 385
	var src := Image.load_from_file(ProjectSettings.globalize_path(SRC))
	src.convert(Image.FORMAT_RGB8)
	var w := src.get_width()
	var h := src.get_height()
	# Local average brightness: pixels darker than their surroundings are creases (between fingers, knuckles, nails).
	var blur := src.duplicate() as Image
	blur.resize(32, 32, Image.INTERPOLATE_BILINEAR)
	blur.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var noise := _noise_layer(w, h, 12) # big mottles
	var fine := _noise_layer(w, h, 40)  # grain
	var kind := PackedByteArray()      # 0 unused/black, 1 skin, 2 sleeve
	kind.resize(w * h)
	for y in h:
		for x in w:
			var c := src.get_pixel(x, y)
			var v := maxf(c.r, maxf(c.g, c.b))
			if v < 0.05:
				kind[y * w + x] = 0
			elif (c.r - c.b) < 0.11 and v < 0.44:
				kind[y * w + x] = 2
			else:
				kind[y * w + x] = 1
	var out := Image.create(w, h, false, Image.FORMAT_RGB8)
	var smear := _smears(w, h, 16)
	for y in h:
		for x in w:
			var i := y * w + x
			var c := src.get_pixel(x, y)
			var lum := (c.r + c.g + c.b) / 3.0
			var mean := blur.get_pixel(x, y)
			var mlum := (mean.r + mean.g + mean.b) / 3.0
			var o := c
			if kind[i] == 1:
				# Sun-tanned and darker: pull the pink toward brown.
				o = Color(c.r * 0.62, c.g * 0.55, c.b * 0.48)
				var gray := (o.r + o.g + o.b) / 3.0
				o = o.lerp(Color(gray, gray, gray), 0.15)
				var crease := clampf((mlum - lum) / 0.10, 0.0, 1.0)
				var grime := clampf(0.18 + noise[i] * 0.5 + crease * 0.55 + smear[i] * 0.6, 0.0, 0.85)
				o = o.lerp(Color8(38, 28, 22), grime)
			elif kind[i] == 2:
				# Work jacket: twill weave (diagonal 2-px stripes), mottling, folds kept from the original shading.
				var twill := 1.0 if ((x + y) % 4) < 2 else 0.84
				var fold := clampf(0.55 + lum * 2.2, 0.5, 1.15)
				var base := Color8(76, 76, 56)
				if noise[i] > 0.62:
					base = Color8(90, 70, 50) # patches faded toward brown
				o = base * (twill * fold * (0.88 + fine[i] * 0.2))
				if smear[i] > 0.35:
					o = o.lerp(Color8(30, 28, 22), 0.6) # oil and soot
				# Frayed cuff: sleeve pixels close to skin get pale, ragged threads.
				if _near(kind, w, h, x, y, 1, 3):
					var r := _hash(x, y)
					o = Color8(104, 94, 72) if r < 0.3 else (Color8(52, 48, 38) if r < 0.55 else Color8(82, 76, 58))
			o.a = 1.0
			out.set_pixel(x, y, _snap(o, SKIN_RAMP if kind[i] == 1 else SLEEVE_RAMP))
	out.save_png(ProjectSettings.globalize_path(DST))
	print("GRIMY OK: ", DST)
	quit(0)

# Snap to the nearest colour of a small ramp: a clean, few-colour painted look (the original has 64).
func _snap(c: Color, ramp: Array) -> Color:
	var best: Color = ramp[0]
	var bd := 9.0
	for r in ramp:
		var rc := r as Color
		var d := (rc.r - c.r) * (rc.r - c.r) + (rc.g - c.g) * (rc.g - c.g) + (rc.b - c.b) * (rc.b - c.b)
		if d < bd:
			bd = d
			best = rc
	return best

func _hash(x: int, y: int) -> float:
	var n := (x * 374761393 + y * 668265263) & 0x7fffffff
	n = (n ^ (n >> 13)) * 1274126177 & 0x7fffffff
	return float(n % 1000) / 1000.0

# Is there a pixel of this kind within r pixels (the cuff edge: sleeve next to skin)?
func _near(kind: PackedByteArray, w: int, h: int, x: int, y: int, want: int, r: int) -> bool:
	for dy in range(-r, r + 1, 2):
		for dx in range(-r, r + 1, 2):
			var xx := x + dx
			var yy := y + dy
			if xx >= 0 and yy >= 0 and xx < w and yy < h and kind[yy * w + xx] == want:
				return true
	return false

# Value noise 0..1 with `cells` cells across the image (bilinear between random grid values).
func _noise_layer(w: int, h: int, cells: int) -> PackedFloat32Array:
	var grid := PackedFloat32Array()
	grid.resize((cells + 1) * (cells + 1))
	for i in grid.size():
		grid[i] = _rng.randf()
	var out := PackedFloat32Array()
	out.resize(w * h)
	for y in h:
		for x in w:
			var fx := float(x) / w * cells
			var fy := float(y) / h * cells
			var x0 := int(fx)
			var y0 := int(fy)
			var tx := fx - x0
			var ty := fy - y0
			var a := lerpf(grid[y0 * (cells + 1) + x0], grid[y0 * (cells + 1) + x0 + 1], tx)
			var b := lerpf(grid[(y0 + 1) * (cells + 1) + x0], grid[(y0 + 1) * (cells + 1) + x0 + 1], tx)
			out[y * w + x] = lerpf(a, b, ty)
	return out

# A few soft streaks (soot smears) as a 0..1 mask.
func _smears(w: int, h: int, count: int) -> PackedFloat32Array:
	var m := PackedFloat32Array()
	m.resize(w * h)
	for s in count:
		var p := Vector2(_rng.randf() * w, _rng.randf() * h)
		var d := Vector2.from_angle(_rng.randf() * TAU)
		var len := _rng.randf_range(18.0, 50.0)
		var wid := _rng.randf_range(2.0, 5.0)
		for t in int(len):
			var q := p + d * t
			for oy in range(-int(wid), int(wid) + 1):
				for ox in range(-int(wid), int(wid) + 1):
					var xx := int(q.x) + ox
					var yy := int(q.y) + oy
					if xx >= 0 and yy >= 0 and xx < w and yy < h:
						var f := 1.0 - Vector2(ox, oy).length() / (wid + 1.0)
						m[yy * w + xx] = maxf(m[yy * w + xx], clampf(f, 0.0, 1.0) * 0.8)
	return m
