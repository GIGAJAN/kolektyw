# Seamless TILING dirt textures for the shared place materials (godot/materials/*.tres, #445).
# Baked by tools/bake_wear_materials.gd from data/wear_materials.json; same seed gives the same pixels.
#
# A material's colour comes from its albedo_color (the palette). These textures are only a DETAIL MAP around white:
# final colour = palette colour x texture, so the texture is near 1.0 with darker stains, pits, cracks and grain.
# `mean` caps how dark the whole texture may get (so a wall keeps the colour you know), `contrast` is how deep a stain goes.
#
# Seamless on purpose: noise comes from FastNoiseLite.get_seamless_image, everything drawn by hand wraps round the edges
# with posmod. Shapes are isotropic (no one-way streaks) because the materials are mapped triplanar in world space,
# where the texture's "up" is vertical on some walls and horizontal on others. The exceptions are courses (brick, planks),
# which are directional by nature.
class_name WearTiles
extends RefCounted

# One pixel row/column buffer is a PackedFloat32Array of n*n values, index y * n + x.

# Seamless fractal noise scaled to 0..1 (`feature_px` is the size of the biggest blotch).
static func _fbm(w: int, h: int, seed: int, feature_px: float, octaves := 3) -> PackedFloat32Array:
	var nz := FastNoiseLite.new()
	nz.seed = seed
	nz.frequency = 1.0 / maxf(2.0, feature_px)
	nz.fractal_type = FastNoiseLite.FRACTAL_FBM
	nz.fractal_octaves = octaves
	var data := nz.get_seamless_image(w, h, false, false, 0.15, true).get_data()
	var out := PackedFloat32Array()
	out.resize(w * h)
	for i in w * h:
		out[i] = data[i] / 255.0
	return out

# Bilinear read with wrap-around (used to stretch a narrow noise into grain).
static func _sample(buf: PackedFloat32Array, bw: int, bh: int, u: float, v: float) -> float:
	var x0 := floori(u)
	var y0 := floori(v)
	var fx := u - x0
	var fy := v - y0
	var xa := posmod(x0, bw)
	var xb := posmod(x0 + 1, bw)
	var ya := posmod(y0, bh)
	var yb := posmod(y0 + 1, bh)
	return lerpf(lerpf(buf[ya * bw + xa], buf[ya * bw + xb], fx), lerpf(buf[yb * bw + xa], buf[yb * bw + xb], fx), fy)

# Raise a pixel to at least `a` (wrapping round the edges).
static func _max_at(d: PackedFloat32Array, n: int, x: int, y: int, a: float) -> void:
	var i := posmod(y, n) * n + posmod(x, n)
	d[i] = maxf(d[i], a)

# A soft round dab.
static func _dab(d: PackedFloat32Array, n: int, cx: float, cy: float, r: float, a: float) -> void:
	var ri := int(ceilf(r))
	for y in range(int(floorf(cy)) - ri, int(floorf(cy)) + ri + 1):
		for x in range(int(floorf(cx)) - ri, int(floorf(cx)) + ri + 1):
			var k := 1.0 - Vector2(x + 0.5 - cx, y + 0.5 - cy).length() / maxf(r, 0.5)
			if k > 0.0:
				_max_at(d, n, x, y, a * minf(1.0, k * 1.6))

# A wobbly line (cracks, scratches, threads).
static func _line(d: PackedFloat32Array, n: int, from: Vector2, to: Vector2, a: float, rng: RandomNumberGenerator, wobble := 0.0) -> void:
	var steps := int(from.distance_to(to)) + 1
	var perp := (to - from).orthogonal().normalized()
	var off := 0.0
	for i in steps + 1:
		off = clampf(off + rng.randf_range(-wobble, wobble), -3.0, 3.0)
		var p := from.lerp(to, float(i) / steps) + perp * off
		_max_at(d, n, int(floorf(p.x)), int(floorf(p.y)), a)

# A crack: a random walk that keeps its heading roughly, sometimes forking.
static func _crack(d: PackedFloat32Array, n: int, start: Vector2, length: int, a: float, rng: RandomNumberGenerator, fork := 0.04) -> void:
	var p := start
	var ang := rng.randf() * TAU
	for i in length:
		ang += rng.randf_range(-0.45, 0.45)
		p += Vector2.from_angle(ang)
		_max_at(d, n, int(floorf(p.x)), int(floorf(p.y)), a * (1.0 - float(i) / length * 0.5))
		if rng.randf() < fork and length - i > 8:
			_crack(d, n, p, (length - i) / 2, a * 0.8, rng, 0.0)

# Lots of tiny dark dabs (aggregate, pits, dust).
static func _speckle(d: PackedFloat32Array, n: int, rng: RandomNumberGenerator, count: int, r0: float, r1: float, a0: float, a1: float) -> void:
	for i in count:
		_dab(d, n, rng.randf() * n, rng.randf() * n, rng.randf_range(r0, r1), rng.randf_range(a0, a1))

static func _smooth(lo: float, hi: float, x: float) -> float:
	return smoothstep(lo, hi, x)

# A palette colour pulled to full brightness: a hue to tint the texture with (white x tint = the hue at 100% luminance).
static func _hue(c: Color) -> Color:
	var m := maxf(c.r, maxf(c.g, c.b))
	return Color(c.r / m, c.g / m, c.b / m)

# ---- bake ----

# kind: concrete, moss, brick, silicate, plaster, tile, wood, rust, metal, dirt, grass, straw, circuit, paper, paint, canvas.
static func bake(kind: String, n: int, seed: int, contrast: float, mean: float) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var d := PackedFloat32Array()  # how dark each pixel is, 0..1 (before contrast)
	d.resize(n * n)
	var hue_amt := PackedFloat32Array()  # how much each pixel leans toward `hue_col`, 0..1 (optional)
	var hue_col := Color.WHITE
	match kind:
		"brick", "silicate":  # Eastern-bloc bond with its own per-pixel tints (scripts/wear_walls.gd)
			var tint := WearWalls.new_tint(n)
			WearWalls.brick(d, tint, n, seed, rng, kind == "silicate")
			return WearWalls.finish(d, tint, n, contrast, mean)
		"plaster":
			var tint := WearWalls.new_tint(n)
			WearWalls.plaster(d, tint, n, seed, rng)
			return WearWalls.finish(d, tint, n, contrast, mean)
		"tile":
			_tile(d, n, seed, rng)
		"wood":
			_wood(d, n, seed, rng)
		"rust":
			_rust(d, n, seed, rng)
			hue_col = _hue(Palette.RUST)
			hue_amt = _fbm(n, n, seed + 31, n / 4.0, 3)
			for i in n * n:
				hue_amt[i] = _smooth(0.5, 0.85, hue_amt[i]) * 0.3
		"metal":
			_metal(d, n, seed, rng)
		"dirt":
			_dirt(d, n, seed, rng)
		"grass":
			_grass(d, n, seed, rng)
		"straw":
			_straw(d, n, seed, rng)
		"circuit":
			_circuit(d, n, seed, rng)
		"paper":
			_paper(d, n, seed, rng)
			hue_col = _hue(Palette.WOOD_DARK)
			hue_amt = _fbm(n, n, seed + 31, n / 3.0, 2)
			for i in n * n:
				hue_amt[i] = _smooth(0.4, 0.85, hue_amt[i]) * 0.3
		"paint":
			_paint_chips(d, n, seed, rng)
		"canvas":
			_canvas(d, n, seed, rng)
		_:  # "concrete" and "moss"
			_concrete(d, n, seed, rng)
			if kind == "moss":
				hue_col = _hue(Palette.GRASS_DULL)
				hue_amt = _fbm(n, n, seed + 41, n / 5.0, 3)
				var b := _fbm(n, n, seed + 42, n / 2.5, 2)
				for i in n * n:
					hue_amt[i] = _smooth(0.52, 0.72, hue_amt[i]) * 0.8 * b[i]
			else:
				hue_col = _hue(Palette.WOOD_DARK)  # damp stains lean a little brown
				hue_amt = _fbm(n, n, seed + 41, n / 3.0, 2)
				for i in n * n:
					hue_amt[i] = _smooth(0.55, 0.85, hue_amt[i]) * 0.25
				var tint := WearWalls.new_tint(n)  # plus rust streaks, spalls and salt
				for i in n * n:
					tint[i] = Color.WHITE.lerp(hue_col, hue_amt[i])
				WearWalls.concrete_extras(d, tint, n, rng, seed)
				return WearWalls.finish(d, tint, n, contrast, mean)
	return _finish(d, hue_amt, hue_col, n, contrast, mean)

# d (0..1 darkness) -> RGBA8: value = 1 - contrast * d, then squeezed so the mean stays >= `mean` (colour stays the same).
static func _finish(d: PackedFloat32Array, hue_amt: PackedFloat32Array, hue_col: Color, n: int, contrast: float, mean: float) -> Image:
	var total := 0.0
	for i in n * n:
		total += 1.0 - clampf(d[i], 0.0, 1.0) * contrast
	var avg := total / (n * n)
	var squeeze := 1.0
	if avg < mean:
		squeeze = (1.0 - mean) / maxf(1.0 - avg, 0.0001)
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var has_hue := hue_amt.size() == n * n
	for y in n:
		for x in n:
			var i := y * n + x
			var v := 1.0 - clampf(d[i], 0.0, 1.0) * contrast * squeeze
			var c := Color(v, v, v, 1.0)
			if has_hue:
				var t := Color.WHITE.lerp(hue_col, hue_amt[i])
				c = Color(v * t.r, v * t.g, v * t.b, 1.0)
			img.set_pixel(x, y, c)
	return img

# ---- kinds (each fills d) ----

# Soft mottling, mid blotches, fine pits, grain, hairline cracks and a few damp stains.
static func _concrete(d: PackedFloat32Array, n: int, seed: int, rng: RandomNumberGenerator) -> void:
	var big := _fbm(n, n, seed + 1, n / 3.0, 3)
	var mid := _fbm(n, n, seed + 2, n / 9.0, 3)
	var fine := _fbm(n, n, seed + 4, n / 26.0, 2)
	var tide := _fbm(n, n, seed + 3, n / 3.0, 2)
	for i in n * n:
		var stain := _smooth(0.55, 0.8, tide[i])
		d[i] = 0.25 * big[i] * big[i] + 0.3 * mid[i] * mid[i] + 0.3 * fine[i] * fine[i] + 0.12 * rng.randf() + 0.3 * stain * stain
	_speckle(d, n, rng, n, 0.6, 1.3, 0.4, 0.9)  # aggregate and pits
	for i in 2:  # hairline cracks (few: they repeat with every tile)
		_crack(d, n, Vector2(rng.randf() * n, rng.randf() * n), rng.randi_range(n / 6, n / 3), 0.7, rng)

# Courses of bricks (course = 16 px, brick = 4 courses long). The character comes from each BRICK, not from big blotches
# (those would repeat as an obvious grid): its own tone, a few sooty ones, chipped corners, mortar of varying depth,
# and only small soft stains.
static func _brick(d: PackedFloat32Array, n: int, seed: int, rng: RandomNumberGenerator) -> void:
	var rh := 16
	var rows := n / rh
	var bw := rh * 4
	var cols := n / bw
	var fine := _fbm(n, n, seed + 1, 12.0, 2)    # grain inside a brick
	var stain := _fbm(n, n, seed + 2, 40.0, 2)   # small soft stains, nothing bigger than about a brick
	var tone: Array[float] = []
	for i in rows * cols:
		var t := rng.randf_range(0.1, 0.45)
		if rng.randf() < 0.12:
			t += rng.randf_range(0.25, 0.4)  # a sooty brick
		tone.append(t)
	var mortar_depth: Array[float] = []
	for i in rows * cols:
		mortar_depth.append(rng.randf_range(0.0, 0.35) if rng.randf() < 0.25 else rng.randf_range(0.02, 0.12))  # some joints are deeper
	for y in n:
		var row := y / rh
		var off := (bw / 2) if row % 2 == 1 else 0
		for x in n:
			var bx := (x + off) % n
			var id := row * cols + bx / bw
			var i := y * n + x
			var gap_h := (y % rh) < 2
			var gap_v := (bx % bw) < 2
			if gap_h or gap_v:
				d[i] = mortar_depth[id] + 0.1 * fine[i]
			else:
				# A brick is slightly darker at its bottom edge (shadow in the joint below) and noisier than flat.
				var edge := 0.08 if (y % rh) > rh - 4 else 0.0
				d[i] = tone[id] + edge + 0.22 * fine[i] * fine[i] + 0.2 * _smooth(0.5, 0.85, stain[i]) + 0.05 * rng.randf()
	# Chipped corners: a small dark bite at a few brick corners.
	for r in rows:
		for c in cols:
			if rng.randf() < 0.18:
				var off := (bw / 2) if r % 2 == 1 else 0
				var cx := c * bw - off + (bw if rng.randf() < 0.5 else 0) + rng.randi_range(2, 4)
				var cy := r * rh + (rh if rng.randf() < 0.5 else 0) + rng.randi_range(-2, 2)
				_dab(d, n, cx, cy, rng.randf_range(2.0, 3.5), rng.randf_range(0.6, 0.9))
	_speckle(d, n, rng, n / 3, 0.6, 1.4, 0.5, 0.9)  # pits

# A grid of tiles with dark grout, cracked tiles, soap-scum blotches.
static func _tile(d: PackedFloat32Array, n: int, seed: int, rng: RandomNumberGenerator) -> void:
	var cell := n / 4
	var blot := _fbm(n, n, seed + 1, n / 3.0, 3)
	var fine := _fbm(n, n, seed + 2, n / 10.0, 2)
	var tone: Array[float] = []
	for i in 16:
		tone.append(rng.randf_range(0.0, 0.35))
	for y in n:
		for x in n:
			var i := y * n + x
			var grout := (x % cell) < 2 or (y % cell) < 2
			if grout:
				d[i] = 0.85 + 0.15 * blot[i]
			else:
				d[i] = tone[(y / cell) * 4 + x / cell] + 0.5 * blot[i] * blot[i] + 0.35 * fine[i] * fine[i] + 0.1 * rng.randf()
	for i in 3:  # cracked tiles: a crack that stays inside its tile feels more real than one across the grid
		var cx := rng.randi_range(0, 3) * cell + 2
		var cy := rng.randi_range(0, 3) * cell + 2
		_line(d, n, Vector2(cx + rng.randf() * cell, cy), Vector2(cx + rng.randf() * cell, cy + cell - 3), 0.85, rng, 0.6)
	_speckle(d, n, rng, n / 3, 0.7, 1.6, 0.5, 0.9)

# Planks running along x: seams, a tint per plank, grain stretched along x, knots, dirt.
static func _wood(d: PackedFloat32Array, n: int, seed: int, rng: RandomNumberGenerator) -> void:
	var planks := 4
	var ph := n / planks
	var gw := 16  # grain is noise 16 px wide stretched to the whole width: long thin streaks
	var grain := _fbm(gw, n, seed + 1, 3.0, 3)
	var fine := _fbm(gw, n, seed + 2, 1.6, 2)
	var blot := _fbm(n, n, seed + 3, n / 3.0, 3)
	var tone: Array[float] = []
	for i in planks:
		tone.append(rng.randf_range(0.0, 0.3))
	var sh: Array[float] = []
	for i in planks:
		sh.append(float(rng.randi_range(0, n - 1)))  # each plank's grain slides along x on its own
	for y in n:
		var p := y / ph
		for x in n:
			var i := y * n + x
			var u := (x + sh[p]) * float(gw) / n
			var g := _sample(grain, gw, n, u, y)
			var f := _sample(fine, gw, n, u, y)
			d[i] = tone[p] * 0.7 + 0.6 * g * g + 0.3 * f + 0.3 * blot[i] * blot[i]
			if (y % ph) < 1:
				d[i] = 0.9  # dark seam between planks
	for i in 3:  # knots: a dark core with a ring
		var cx := rng.randf() * n
		var cy := (rng.randi_range(0, planks - 1) + rng.randf_range(0.3, 0.7)) * ph
		_dab(d, n, cx, cy, 3.0, 0.5)
		_dab(d, n, cx, cy, 1.6, 0.9)
	for i in 4:  # a split along the grain
		var a := Vector2(rng.randf() * n, rng.randi_range(0, planks - 1) * ph + rng.randf_range(4.0, ph - 4.0))
		_line(d, n, a, a + Vector2(rng.randf_range(14.0, 40.0), 0.0), 0.8, rng, 0.35)

# Mottled patina, pitting and flaking, a few deep rust blooms.
static func _rust(d: PackedFloat32Array, n: int, seed: int, rng: RandomNumberGenerator) -> void:
	var big := _fbm(n, n, seed + 1, n / 3.0, 3)
	var mid := _fbm(n, n, seed + 2, n / 8.0, 4)
	var fine := _fbm(n, n, seed + 3, n / 22.0, 2)
	for i in n * n:
		d[i] = 0.25 * big[i] + 0.35 * mid[i] * mid[i] + 0.35 * fine[i] * fine[i] + 0.12 * rng.randf()
	_speckle(d, n, rng, n, 0.7, 2.0, 0.5, 1.0)  # flaking pits

# Scuffed bare metal: soft tarnish, tiny dents, scratches in every direction.
static func _metal(d: PackedFloat32Array, n: int, seed: int, rng: RandomNumberGenerator) -> void:
	var big := _fbm(n, n, seed + 1, n / 3.0, 3)
	var mid := _fbm(n, n, seed + 2, n / 10.0, 3)
	for i in n * n:
		d[i] = 0.5 * big[i] * big[i] + 0.25 * mid[i] + 0.06 * rng.randf()
	for i in n / 2:
		var a := Vector2(rng.randf() * n, rng.randf() * n)
		_line(d, n, a, a + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(5.0, 22.0), rng.randf_range(0.35, 0.7), rng, 0.1)
	for i in n / 6:
		_dab(d, n, rng.randf() * n, rng.randf() * n, rng.randf_range(0.8, 1.6), 0.8)

# Packed earth: clumps, pebbles, a few lighter stones.
static func _dirt(d: PackedFloat32Array, n: int, seed: int, rng: RandomNumberGenerator) -> void:
	var big := _fbm(n, n, seed + 1, n / 3.0, 3)
	var mid := _fbm(n, n, seed + 2, n / 8.0, 3)
	var fine := _fbm(n, n, seed + 3, n / 28.0, 2)
	for i in n * n:
		d[i] = 0.4 * big[i] * big[i] + 0.35 * mid[i] + 0.3 * fine[i] * fine[i] + 0.12 * rng.randf()
	_speckle(d, n, rng, n / 2, 0.9, 2.4, 0.55, 0.95)  # pebbles: a light cap would not show on a multiply map, so just shadow

# Lawn: patches of bare/dead grass and short blades in all directions.
static func _grass(d: PackedFloat32Array, n: int, seed: int, rng: RandomNumberGenerator) -> void:
	var big := _fbm(n, n, seed + 1, n / 3.0, 3)
	var mid := _fbm(n, n, seed + 2, n / 9.0, 3)
	for i in n * n:
		d[i] = 0.4 * big[i] * big[i] + 0.3 * mid[i] + 0.1 * rng.randf()
	for i in n * 2:
		var a := Vector2(rng.randf() * n, rng.randf() * n)
		_line(d, n, a, a + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.0, 5.0), rng.randf_range(0.5, 0.9), rng, 0.2)

# Dry stalks: dense short strokes with a dark gap between.
static func _straw(d: PackedFloat32Array, n: int, seed: int, rng: RandomNumberGenerator) -> void:
	var big := _fbm(n, n, seed + 1, n / 3.0, 3)
	for i in n * n:
		d[i] = 0.35 * big[i] * big[i] + 0.12 * rng.randf()
	for i in n * 4:
		var a := Vector2(rng.randf() * n, rng.randf() * n)
		_line(d, n, a, a + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(6.0, 16.0), rng.randf_range(0.5, 1.0), rng, 0.25)

# A green board: soft shading, pale-less traces drawn as the board colour (no darkening), dark pads and holes.
static func _circuit(d: PackedFloat32Array, n: int, seed: int, rng: RandomNumberGenerator) -> void:
	var big := _fbm(n, n, seed + 1, n / 3.0, 3)
	for i in n * n:
		d[i] = 0.55 + 0.35 * big[i] + 0.06 * rng.randf()  # the board is a bit darker than its traces
	for i in n / 3:  # traces: right-angle runs that lift the board back to full brightness
		var p := Vector2(rng.randi_range(0, n - 1), rng.randi_range(0, n - 1))
		var horizontal := rng.randf() < 0.5
		for s in rng.randi_range(2, 4):
			var l := rng.randi_range(8, 40) * (1 if rng.randf() < 0.5 else -1)
			var q := p + (Vector2(l, 0) if horizontal else Vector2(0, l))
			var steps := int(p.distance_to(q))
			for k in steps:
				var pp := p.lerp(q, float(k) / maxf(1.0, steps))
				d[posmod(int(pp.y), n) * n + posmod(int(pp.x), n)] = 0.05
			p = q
			horizontal = not horizontal
	for i in n / 3:  # solder pads with a dark hole
		var c := Vector2(rng.randf() * n, rng.randf() * n)
		_dab(d, n, c.x, c.y, 1.8, 0.05)
		_max_at(d, n, int(c.x), int(c.y), 1.0)
	for i in n / 40:  # a scorched spot
		_dab(d, n, rng.randf() * n, rng.randf() * n, rng.randf_range(4.0, 8.0), 0.9)

# Paper: soft yellowing, fibres in every direction, creases (straight, light), a few spots.
static func _paper(d: PackedFloat32Array, n: int, seed: int, rng: RandomNumberGenerator) -> void:
	var big := _fbm(n, n, seed + 1, n / 2.5, 3)
	var fine := _fbm(n, n, seed + 2, n / 14.0, 2)
	for i in n * n:
		d[i] = 0.5 * big[i] * big[i] + 0.2 * fine[i] + 0.05 * rng.randf()
	for i in n / 2:
		var a := Vector2(rng.randf() * n, rng.randf() * n)
		_line(d, n, a, a + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.0, 9.0), 0.3, rng, 0.2)
	for i in 3:  # creases
		var a := Vector2(rng.randf() * n, rng.randf() * n)
		_line(d, n, a, a + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(n * 0.3, n * 0.6), 0.6, rng, 0.15)
	for i in n / 10:  # foxing spots
		_dab(d, n, rng.randf() * n, rng.randf() * n, rng.randf_range(0.8, 2.2), rng.randf_range(0.4, 0.8))

# Flaking paint: blotchy fade, bare-metal chips (dark), drips of grime.
static func _paint_chips(d: PackedFloat32Array, n: int, seed: int, rng: RandomNumberGenerator) -> void:
	var big := _fbm(n, n, seed + 1, n / 3.0, 3)
	var chip := _fbm(n, n, seed + 2, n / 6.0, 3)
	var fine := _fbm(n, n, seed + 3, n / 20.0, 2)
	for i in n * n:
		var c := _smooth(0.66, 0.72, chip[i]) * fine[i]  # chips where the noise peaks, ragged by the fine noise
		d[i] = 0.4 * big[i] * big[i] + 0.1 * rng.randf() + 0.85 * c
	for i in n / 8:
		_dab(d, n, rng.randf() * n, rng.randf() * n, rng.randf_range(0.8, 1.6), 0.9)

# Woven canvas: a fine thread grid (both ways, so it works on any wall) under blotchy dirt.
static func _canvas(d: PackedFloat32Array, n: int, seed: int, rng: RandomNumberGenerator) -> void:
	var big := _fbm(n, n, seed + 1, n / 3.0, 3)
	var mid := _fbm(n, n, seed + 2, n / 10.0, 3)
	for y in n:
		for x in n:
			var i := y * n + x
			var weave := 0.3 if ((x / 2) + (y / 2)) % 2 == 0 else 0.0
			d[i] = 0.4 * big[i] * big[i] + 0.25 * mid[i] * mid[i] + weave + 0.08 * rng.randf()
	for i in n / 6:
		_dab(d, n, rng.randf() * n, rng.randf() * n, rng.randf_range(1.0, 2.4), rng.randf_range(0.4, 0.8))
