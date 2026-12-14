# More calm base textures for the wear-layer shader (#481 stage 2): plaster, concrete, sheet metal, planks, tiles, tar paper, earth.
# Same rule as layer_bases.gd: ONLY the material, seamless (every pattern is periodic), hundreds of tones, low contrast,
# no dirt painted in. Colours come from Palette via LayerBases._col; json fields are read by name (see data/wear_layers.json).
class_name LayerBasesMore
extends RefCounted

# Periodic value noise with different lattice counts in x and y (stretched grain, trowel sweeps).
static func _vn2(u: float, v: float, cx: int, cy: int, seed: int) -> float:
	var fx := u * cx
	var fy := v * cy
	var ix := floori(fx)
	var iy := floori(fy)
	var tx := fx - ix
	var ty := fy - iy
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var x0 := posmod(ix, cx)
	var x1 := posmod(ix + 1, cx)
	var y0 := posmod(iy, cy)
	var y1 := posmod(iy + 1, cy)
	return lerpf(lerpf(LayerBases._h(x0, y0, seed), LayerBases._h(x1, y0, seed), tx), lerpf(LayerBases._h(x0, y1, seed), LayerBases._h(x1, y1, seed), tx), ty)

# Three-octave periodic noise, ~0..1 around 0.5.
static func _fb(u: float, v: float, c: int, seed: int) -> float:
	return 0.6 * LayerBases._vn(u, v, c, seed) + 0.3 * LayerBases._vn(u, v, c * 2, seed + 1) + 0.1 * LayerBases._vn(u, v, c * 4, seed + 2)

# Writes one pixel: base * k, plus a +-2/255 noise per channel (dark calm textures would otherwise land on few distinct 8-bit colours).
static func _px(img: Image, x: int, y: int, base: Color, k: float, drift: float = 0.0) -> void:
	var j := 2.0 / 255.0
	var r := base.r * k * (1.0 + drift) + (LayerBases._h(x, y, 901) - 0.5) * 2.0 * j
	var g := base.g * k + (LayerBases._h(x, y, 903) - 0.5) * 2.0 * j
	var b := base.b * k * (1.0 - drift) + (LayerBases._h(x, y, 905) - 0.5) * 2.0 * j
	img.set_pixel(x, y, Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0)))

# Soft trowel waves, rare short jagged cracks (thin ridges of a noise field, shown only where a second noise is high).
static func plaster(e: Dictionary) -> Image:
	var n := int(e["size"])
	var s := int(e["seed"])
	var base := LayerBases._col(String(e["base"]))
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var u := float(x) / n
			var v := float(y) / n
			var k := 1.0 + (_fb(u, v, 3, s) - 0.5) * 0.12 + (_vn2(u, v, 6, 3, s + 3) - 0.5) * 0.05 + (LayerBases._h(x, y, s + 5) - 0.5) * 0.03
			# Rare short cracks: a ridge of a low-frequency noise, jagged by a coarse offset, only where a second noise is high.
			var jag := (LayerBases._vn(u, v, 24, s + 15) - 0.5) * 0.012
			var r := absf(LayerBases._vn(u + jag, v, 4, s + 9) - 0.5)
			if r < 0.0022 and LayerBases._vn(u, v, 2, s + 11) > 0.72:
				k -= 0.035
			_px(img, x, y, base, k, (_fb(u, v, 2, s + 13) - 0.5) * 0.03)
	return img

# Concrete wall: formwork board lines (boardsPerTile bands, a 1 px seam each, short vertical butt joints), fine pores.
static func concrete(e: Dictionary) -> Image:
	var n := int(e["size"])
	var s := int(e["seed"])
	var base := LayerBases._col(String(e["base"]))
	var boards := int(e["boards"])
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		var band := y * boards / n
		var edge := y * boards % n < boards  # first pixel row of each board band
		for x in n:
			var u := float(x) / n
			var v := float(y) / n
			var tone := (LayerBases._h(band, 1, s) - 0.5) * 0.05
			var k := 1.0 + tone + (_fb(u, v, 4, s + 3) - 0.5) * 0.08 + (_vn2(u, v, 24, 3, s + 5) - 0.5) * 0.03 + (LayerBases._h(x, y, s + 7) - 0.5) * 0.04
			if edge:
				k -= 0.06
			var butt := int(LayerBases._h(band, 2, s + 9) * n)
			if x == butt and not edge:
				k -= 0.04
			if LayerBases._h(x, y, s + 11) > 0.992:
				k -= 0.12  # pore
			_px(img, x, y, base, k)
	return img

# Smooth slab with one expansion joint per tile (2 px, at the tile edge so the repeat shows a joint every `metres`).
static func concrete_floor(e: Dictionary) -> Image:
	var n := int(e["size"])
	var s := int(e["seed"])
	var base := LayerBases._col(String(e["base"]))
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var u := float(x) / n
			var v := float(y) / n
			var k := 1.0 + (_fb(u, v, 3, s) - 0.5) * 0.07 + (_fb(u, v, 12, s + 3) - 0.5) * 0.03 + (LayerBases._h(x, y, s + 7) - 0.5) * 0.03
			if x < 2 or y < 2:
				k -= 0.07
			if LayerBases._h(x, y, s + 11) > 0.996:
				k -= 0.08
			_px(img, x, y, base, k)
	return img

# Corrugated sheet: vertical ribs as soft light/dark bands (ribs per tile in json), faint rivet rows on the crests.
static func sheet_metal(e: Dictionary) -> Image:
	var n := int(e["size"])
	var s := int(e["seed"])
	var base := LayerBases._col(String(e["base"]))
	var ribs := int(e["ribs"])
	var rows := e["rivetRows"] as Array
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var u := float(x) / n
			var v := float(y) / n
			var rib := sin(u * ribs * TAU)
			var k := 1.0 + rib * 0.07 + (_fb(u, v, 3, s) - 0.5) * 0.05 + (_vn2(u, v, 2, 24, s + 3) - 0.5) * 0.03 + (LayerBases._h(x, y, s + 7) - 0.5) * 0.03
			for r in rows:
				var ry := int(float(r) * n)
				var cx := int((floorf(u * ribs + 0.25) + 0.25) / ribs * n)  # rib crest
				var d := Vector2(x - cx, y - ry).length()
				if d < 2.2:
					k += 0.05 if (x - cx) + (y - ry) < 0 else -0.05
			_px(img, x, y, base, k, (_fb(u, v, 2, s + 13) - 0.5) * 0.04)
	return img

# Vertical boards with thin dark gaps, grain along the board, one butt joint per board, small per-board tone.
static func planks(e: Dictionary) -> Image:
	var n := int(e["size"])
	var s := int(e["seed"])
	var base := LayerBases._col(String(e["base"]))
	var boards := int(e["boards"])
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var u := float(x) / n
			var v := float(y) / n
			var b := x * boards / n
			var gap := x * boards % n < boards
			var tone := (LayerBases._h(b, 1, s) - 0.5) * 0.14
			var grain := (_vn2(u, v, boards * 14, 3, s + 3) - 0.5) * 0.11 + (_vn2(u, v, boards * 5, 2, s + 5) - 0.5) * 0.06
			var k := 1.0 + tone + grain + (LayerBases._h(x, y, s + 7) - 0.5) * 0.03
			if gap:
				k *= 0.62
			elif y == int(LayerBases._h(b, 2, s + 9) * n):
				k *= 0.7  # butt joint
			_px(img, x, y, base, k, tone * 0.15)
	return img

# Square tiles (tilesPerTile across), grout lines, tiny per-tile tone shift and a faint lit edge.
static func tiles(e: Dictionary) -> Image:
	var n := int(e["size"])
	var s := int(e["seed"])
	var base := LayerBases._col(String(e["base"]))
	var grout := LayerBases._col(String(e["grout"])) * float(e["groutLift"])
	var t := int(e["tilesPerTile"])
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		var ty := y * t / n
		var fy := y * t % n < t * 2  # grout rows (about 2 px)
		for x in n:
			var tx := x * t / n
			var u := float(x) / n
			var v := float(y) / n
			if fy or x * t % n < t * 2:
				var g := 1.0 + (LayerBases._h(x, y, s + 9) - 0.5) * 0.10 + (_fb(u, v, 24, s + 11) - 0.5) * 0.06
				_px(img, x, y, grout, g)
				continue
			var tone := (LayerBases._h(tx, ty, s) - 0.5) * 0.07
			var k := 1.0 + tone + (_fb(u, v, 5, s + 3) - 0.5) * 0.04 + (LayerBases._h(x, y, s + 7) - 0.5) * 0.03
			if y * t % n < t * 3 or x * t % n < t * 3:
				k += 0.03
			_px(img, x, y, base, k, tone * 0.2)
	return img

# Overlapping roofing-paper strips (strips per tile): a lit lap edge + shadow under it, granular surface.
static func tar_paper(e: Dictionary) -> Image:
	var n := int(e["size"])
	var s := int(e["seed"])
	var base := LayerBases._col(String(e["base"]))
	var strips := int(e["strips"])
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		var st := y * strips / n
		var ph := y * strips % n  # 0 at the lap edge, scaled by `strips`
		for x in n:
			var u := float(x) / n
			var v := float(y) / n
			var k := 1.0 + (LayerBases._h(st, 1, s) - 0.5) * 0.10 + (_fb(u, v, 4, s + 3) - 0.5) * 0.14 + (LayerBases._h(x, y, s + 7) - 0.5) * 0.24 + (_vn2(u, v, 3, 64, s + 5) - 0.5) * 0.06
			if ph < strips * 2:
				k += 0.22
			elif ph < strips * 6:
				k -= 0.18
			_px(img, x, y, base, k)
	return img

# Packed earth: soft clods and a scatter of small stones (periodic stamps, 1 px shadow side).
static func earth(e: Dictionary) -> Image:
	var n := int(e["size"])
	var s := int(e["seed"])
	var base := LayerBases._col(String(e["base"]))
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var u := float(x) / n
			var v := float(y) / n
			var k := 1.0 + (_fb(u, v, 4, s) - 0.5) * 0.14 + (_fb(u, v, 16, s + 3) - 0.5) * 0.12 + (LayerBases._h(x, y, s + 7) - 0.5) * 0.06
			_px(img, x, y, base, k, (_fb(u, v, 3, s + 13) - 0.5) * 0.04)
	var cell := 16
	var cnt := n / cell
	for cy in cnt:
		for cx in cnt:
			if LayerBases._h(cx, cy, s + 21) > float(e["stoneChance"]):
				continue
			var px := cx * cell + 3 + int(LayerBases._h(cx, cy, s + 23) * (cell - 6))
			var py := cy * cell + 3 + int(LayerBases._h(cx, cy, s + 25) * (cell - 6))
			var r := 1.5 + LayerBases._h(cx, cy, s + 27) * 2.0
			var tone := 1.0 + (LayerBases._h(cx, cy, s + 29) - 0.4) * 0.5
			for dy in range(-4, 5):
				for dx in range(-4, 5):
					var d := sqrt(float(dx * dx + dy * dy))
					if d > r:
						continue
					var xx := posmod(px + dx, n)
					var yy := posmod(py + dy, n)
					var k2 := tone * (1.0 - 0.12 * (float(dx + dy) / (r * 2.0)))
					_px(img, xx, yy, base, k2 * (1.0 + (LayerBases._h(xx, yy, s + 31) - 0.5) * 0.08))
	return img
