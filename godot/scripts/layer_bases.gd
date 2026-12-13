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

# Brick, running bond. One tile = tile metres; brickPx is the brick incl. its mortar joint.
# Optional params (all default to "off", so the plain variant is unchanged): bases (list of palette names, one picked per brick),
# satur / lift (washed-out colour), outlierChance / outlierTone / outlierHue (a few clearly different bricks), mortarDepth (darker
# recessed joint), brickJitterPx / rowJitterPx (brick lengths and heights vary), wobblePx (joint lines wander), cornerRound,
# edgeChip (chance a brick-edge pixel is chipped).
static func brick(e: Dictionary) -> Image:
	var n := int(e["size"])
	var seed := int(e["seed"])
	var bw := int((e["brickPx"] as Array)[0])
	var bh := int((e["brickPx"] as Array)[1])
	var mortar_px := int(e["mortarPx"])
	var mortar := _col(String(e["mortar"])) * float(e["mortarLift"])
	var bases: Array[Color] = []
	var names: Array = e["bases"] if e.has("bases") else [e["base"]]
	var satur := float(e.get("satur", 1.0))
	var lift := float(e.get("lift", 1.0))
	for nm in names:
		var bc := _col(String(nm))
		if satur != 1.0:
			var gl := bc.get_luminance()
			bc = Color(gl, gl, gl).lerp(bc, satur)
		bases.append(Color(bc.r * lift, bc.g * lift, bc.b * lift))
	var tone_var := float(e["toneVar"])
	var hue := float(e["hueShift"])
	var grain := float(e["grain"])
	var out_chance := float(e.get("outlierChance", 0.0))
	var out_tone := float(e.get("outlierTone", 0.0))
	var out_hue := float(e.get("outlierHue", 0.0))
	var m_depth := float(e.get("mortarDepth", 0.06))
	var wj := int(e.get("brickJitterPx", 0))
	var hj := int(e.get("rowJitterPx", 0))
	var wob := float(e.get("wobblePx", 0.0))
	var cround := int(e.get("cornerRound", 0))
	var edge_chip := float(e.get("edgeChip", 0.0))
	var rows := n / bh
	var cols := n / bw
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			# joint lines wander a little (periodic noise, so the tile still repeats)
			var gx := x
			var gy := y
			if wob > 0.0:
				gx = posmod(x + roundi((_vn(float(x) / n, float(y) / n, 8, seed + 51) - 0.5) * 2.0 * wob), n)
				gy = posmod(y + roundi((_vn(float(x) / n, float(y) / n, 8, seed + 53) - 0.5) * 2.0 * wob), n)
			# row: its top edge is shifted by rowJitter, so rows differ in height
			var row := gy / bh
			if hj > 0 and gy < row * bh + _jit(row, rows, hj, seed + 61):
				row -= 1
			var top := row * bh + (_jit(row, rows, hj, seed + 61) if hj > 0 else 0)
			var bh_row := bh + ((_jit(row + 1, rows, hj, seed + 61) - _jit(row, rows, hj, seed + 61)) if hj > 0 else 0)
			var ry := gy - top
			var prow := posmod(row, rows)
			var off := (bw / 2) if prow % 2 == 1 else 0
			var xs := (gx + n - off) % n
			var col := xs / bw
			if wj > 0:
				if xs < col * bw + _cj(col, prow, cols, wj, seed):
					col -= 1
				elif xs >= (col + 1) * bw + _cj(col + 1, prow, cols, wj, seed):
					col += 1
			var left := col * bw + (_cj(col, prow, cols, wj, seed) if wj > 0 else 0)
			var bw_c := bw + ((_cj(col + 1, prow, cols, wj, seed) - _cj(col, prow, cols, wj, seed)) if wj > 0 else 0)
			var rx := xs - left
			col = posmod(col, cols)
			# per-brick tone: independent of its neighbours, built from two hashes (lightness + warm/cool)
			var bid_a := col + 7 * prow
			var tone := (_h(bid_a, prow, seed) - 0.5) * 2.0 * tone_var
			var drift := (_h(bid_a, prow, seed + 5) - 0.5) * 2.0 * hue
			if out_chance > 0.0 and _h(bid_a, prow, seed + 71) < out_chance:
				tone += (_h(bid_a, prow, seed + 73) - 0.5) * 2.0 * out_tone
				drift += (_h(bid_a, prow, seed + 75) - 0.5) * 2.0 * out_hue
			var base := bases[mini(int(_h(bid_a, prow, seed + 81) * bases.size()), bases.size() - 1)]
			var c: Color
			# Joint: the bed joint sits at the bottom of the brick cell, the head joint at its left end.
			var in_joint := ry >= bh_row - mortar_px or rx < mortar_px
			if in_joint:
				var depth := 1.0 - float(minf(float(bh_row - 1 - ry) if ry >= bh_row - mortar_px else 99.0, float(rx) if rx < mortar_px else 99.0)) / float(mortar_px)
				var g := (_h(x, y, seed + 9) - 0.5) * 2.0 * float(e["mortarGrain"]) + (_vn(float(x) / n, float(y) / n, 32, seed + 11) - 0.5) * 0.12
				c = mortar * (float(e["mortarShade"]) + g)
				c = c.darkened(clampf(m_depth * depth, 0.0, 0.3))
			else:
				var fine := (_vn(float(x) / n, float(y) / n, 64, seed + 21) - 0.5) * 0.10
				var g2 := (_h(x, y, seed + 31) - 0.5) * 2.0 * grain
				var k := 1.0 + tone + fine + g2
				c = Color(base.r * k * (1.0 + drift), base.g * k, base.b * k * (1.0 - drift))
				# lit top edge / shaded bottom edge of the brick face: gives the 2 px relief, very soft
				if ry == 0:
					c = c.lightened(0.05)
				elif ry == bh_row - mortar_px - 1:
					c = c.darkened(0.06)
				# chipped corner: a recessed break (darker than the mortar) with a 1 px lighter fresh-brick rim, so it reads in the dark
				var chip_dark := float(e.get("chipDark", 0.0))
				var rim := c.lightened(float(e.get("chipRim", 0.0)))
				if _h(bid_a, prow, seed + 41) < float(e["chipChance"]):
					var cp := int(e["chipPx"])
					var cx := 0 if _h(bid_a, prow, seed + 43) < 0.5 else bw_c - 1
					var dx := (rx - cx) if cx == 0 else (cx - rx)
					if dx + ry < cp and ry < cp:
						c = c.lerp(mortar * (chip_dark if chip_dark > 0.0 else 0.9), 0.7 if chip_dark <= 0.0 else 0.9)
					elif chip_dark > 0.0 and dx + ry == cp and ry <= cp and dx >= 0:
						c = rim
				# chips along the long edges: a run of 4..10 px, 2 px deep, same break + rim look
				var ech := float(e.get("edgeRunChance", 0.0))
				if ech > 0.0:
					var run := 4 + int(_h(bid_a, prow, seed + 101) * 7.0)
					var start := 3 + int(_h(bid_a, prow, seed + 103) * maxf(bw_c - run - 6, 1.0))
					var bot := ry >= bh_row - mortar_px - 3
					if _h(bid_a, prow, seed + 105) < ech and rx >= start and rx < start + run:
						var depth_e := (bh_row - mortar_px - 1 - ry) if bot else ry
						if _h(bid_a, prow, seed + 107) < 0.5 and not bot and depth_e < 2:
							c = c.lerp(mortar * chip_dark, 0.9)
						elif _h(bid_a, prow, seed + 107) < 0.5 and not bot and depth_e == 2:
							c = rim
						elif _h(bid_a, prow, seed + 107) >= 0.5 and bot and depth_e < 2:
							c = c.lerp(mortar * chip_dark, 0.9)
						elif _h(bid_a, prow, seed + 107) >= 0.5 and bot and depth_e == 2:
							c = rim
				# rounded / eroded edges: face pixels near the brick outline fade into the mortar
				var ex := mini(rx - mortar_px, bw_c - 1 - rx)
				var ey := mini(ry, bh_row - mortar_px - 1 - ry)
				if cround > 0 and ex + ey < cround:
					c = c.lerp(mortar * 0.9, 0.6)
				elif edge_chip > 0.0 and (ex == 0 or ey == 0) and _h(x, y, seed + 91) < edge_chip:
					c = c.lerp(mortar * 0.85, 0.65)
			img.set_pixel(x, y, Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0)))
	return img

# Where a brick's left end sits (px shift), per row, wrapping across the tile.
static func _cj(col: int, prow: int, cols: int, wj: int, seed: int) -> int:
	return _jit(posmod(col, cols) + prow * cols, 1 << 20, wj, seed + 67)

# Periodic integer jitter in [-j, j] for lattice index i (period `period`, so the tile repeats).
static func _jit(i: int, period: int, j: int, seed: int) -> int:
	return int(floorf(_h(posmod(i, period), 3, seed) * float(2 * j + 1))) - j

static func bake(name: String, e: Dictionary) -> Image:
	var kind := String(e.get("kind", "brick"))
	if kind == "brick":
		return brick(e)
	match kind:
		"plaster": return LayerBasesMore.plaster(e)
		"concrete": return LayerBasesMore.concrete(e)
		"concrete_floor": return LayerBasesMore.concrete_floor(e)
		"sheet_metal": return LayerBasesMore.sheet_metal(e)
		"planks": return LayerBasesMore.planks(e)
		"tiles": return LayerBasesMore.tiles(e)
		"tar_paper": return LayerBasesMore.tar_paper(e)
		"earth": return LayerBasesMore.earth(e)
	push_error("LayerBases: unknown base '%s'" % name)
	return null

# Shared shader numbers with the variant's own overrides on top.
static func shader_for(cfg: Dictionary, name: String) -> Dictionary:
	var s := (cfg["shader"] as Dictionary).duplicate()
	s.merge((cfg["textures"][name] as Dictionary).get("shader", {}), true)
	return s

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
