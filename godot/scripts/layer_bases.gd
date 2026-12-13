# Calm base textures for the wear-layer shader (#481, data/wear_layers.json). Deterministic: same seed, same pixels.
# Rule: a base shows ONLY the material (brick tones, recessed mortar, grain, a few chipped corners). Soot, rust, moss and
# stains are added by shaders/wear_layers.gdshader by position, never painted here. Hundreds of tones, low contrast,
# hues built around palette colours (pixels vary freely around them, no snapping to a 16-colour list).
class_name LayerBases
extends RefCounted

static var _pal := {}

static func _col(name: String) -> Color:
	if _pal.is_empty():
		_pal = (Palette.new().get_script() as GDScript).get_script_constant_map()
	return _pal[name]

# Integer hash -> 0..1.
static func _h(a: int, b: int, seed: int) -> float:
	var x: int = (a * 73856093) ^ (b * 19349663) ^ (seed * 83492791)
	x = ((x >> 13) ^ x) & 0x7fffffff
	x = (x * (x * x * 15731 + 789221) + 1376312589) & 0x7fffffff
	return float(x % 100000) / 100000.0

# Periodic value noise: `cells` lattice cells across the tile, wraps, so the result tiles.
static func _vn(x: float, y: float, cells: int, seed: int) -> float:
	var fx := x * cells
	var fy := y * cells
	var ix := floori(fx)
	var iy := floori(fy)
	var tx := fx - ix
	var ty := fy - iy
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var x0 := posmod(ix, cells)
	var x1 := posmod(ix + 1, cells)
	var y0 := posmod(iy, cells)
	var y1 := posmod(iy + 1, cells)
	return lerpf(lerpf(_h(x0, y0, seed), _h(x1, y0, seed), tx), lerpf(_h(x0, y1, seed), _h(x1, y1, seed), tx), ty)

# Seamless noise texture shared by all layer materials: R = slow (macro), G = medium (grime edge), B = fine (streaks).
static func noise_image(cfg: Dictionary) -> Image:
	var n := int(cfg["size"])
	var seed := int(cfg["seed"])
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var cells := [[2, 4, 8], [4, 8, 16], [16, 32, 64]]
	for y in n:
		for x in n:
			var c: Array[float] = []
			for ch in 3:
				var v := 0.0
				var w := 0.5
				var tot := 0.0
				for o in 3:
					v += w * _vn(float(x) / n, float(y) / n, cells[ch][o], seed + ch * 101 + o * 7)
					tot += w
					w *= 0.5
				c.append(clampf((v / tot - 0.5) * 1.7 + 0.5, 0.0, 1.0))
			img.set_pixel(x, y, Color(c[0], c[1], c[2]))
	return img

# Red brick, running bond. One tile = tile metres; brickPx is the brick incl. its mortar joint.
static func brick_red(e: Dictionary) -> Image:
	var n := int(e["size"])
	var seed := int(e["seed"])
	var bw := int((e["brickPx"] as Array)[0])
	var bh := int((e["brickPx"] as Array)[1])
	var mortar_px := int(e["mortarPx"])
	var base := _col(String(e["base"]))
	var mortar := _col(String(e["mortar"])) * float(e["mortarLift"])
	var tone_var := float(e["toneVar"])
	var hue := float(e["hueShift"])
	var grain := float(e["grain"])
	var rows := n / bh
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		var row := y / bh
		var ry := y % bh
		var off := (bw / 2) if row % 2 == 1 else 0
		for x in n:
			var xs := (x + n - off) % n
			var col := xs / bw
			var rx := xs % bw
			# per-brick tone: independent of its neighbours, built from two hashes (lightness + warm/cool)
			var bid_a := col + 7 * posmod(row, rows)
			var tone := (_h(bid_a, row, seed) - 0.5) * 2.0 * tone_var
			var drift := (_h(bid_a, row, seed + 5) - 0.5) * 2.0 * hue
			var c: Color
			# Joint: the bed joint sits at the bottom of the brick cell, the head joint at its left end.
			var in_joint := ry >= bh - mortar_px or rx < mortar_px
			if in_joint:
				var depth := 1.0 - float(minf(float(bh - 1 - ry) if ry >= bh - mortar_px else 99.0, float(rx) if rx < mortar_px else 99.0)) / float(mortar_px)
				var g := (_h(x, y, seed + 9) - 0.5) * 2.0 * float(e["mortarGrain"]) + (_vn(float(x) / n, float(y) / n, 32, seed + 11) - 0.5) * 0.12
				c = mortar * (float(e["mortarShade"]) + g)
				c = c.darkened(clampf(0.06 * depth, 0.0, 0.1))
			else:
				var fine := (_vn(float(x) / n, float(y) / n, 64, seed + 21) - 0.5) * 0.10
				var g2 := (_h(x, y, seed + 31) - 0.5) * 2.0 * grain
				var k := 1.0 + tone + fine + g2
				c = Color(base.r * k * (1.0 + drift), base.g * k, base.b * k * (1.0 - drift))
				# lit top edge / shaded bottom edge of the brick face: gives the 2 px relief, very soft
				if ry == 0:
					c = c.lightened(0.05)
				elif ry == bh - mortar_px - 1:
					c = c.darkened(0.06)
				# chipped corner: a few pixels show the mortar-grey core
				if _h(bid_a, row, seed + 41) < float(e["chipChance"]):
					var cp := int(e["chipPx"])
					var cx := 0 if _h(bid_a, row, seed + 43) < 0.5 else bw - 1
					var dx := (rx - cx) if cx == 0 else (cx - rx)
					if dx + ry < cp and ry < cp:
						c = c.lerp(mortar * 0.9, 0.7)
			img.set_pixel(x, y, Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0)))
	return img

static func bake(name: String, e: Dictionary) -> Image:
	match name:
		"brick_red":
			return brick_red(e)
	push_error("LayerBases: unknown base '%s'" % name)
	return null

static func distinct_colours(img: Image) -> int:
	var seen := {}
	for y in img.get_height():
		for x in img.get_width():
			seen[img.get_pixel(x, y).to_html(false)] = true
	return seen.size()

# Standard deviation of luminance (0..1): the "low contrast" number the test caps.
static func luminance_std(img: Image) -> float:
	var s := 0.0
	var s2 := 0.0
	var n := img.get_width() * img.get_height()
	for y in img.get_height():
		for x in img.get_width():
			var l := img.get_pixel(x, y).get_luminance()
			s += l
			s2 += l * l
	var mean := s / n
	return sqrt(maxf(s2 / n - mean * mean, 0.0))
