# Recipes of the PS1 pack, walls and roofs (#472). Each returns a field of "palette indexes" (floats) for its texture:
# 3.0 = exactly the 4th colour of the texture's palette list in data/ps1_pack.json, 3.5 = a Bayer mix of the 4th and 5th.
# Integers draw crisp shapes, fractions give the soft shading (see Ps1Tiles). The index meaning is in each comment.
class_name Ps1Walls
extends RefCounted

# Brick layout in running bond. Returns [tone, kind]: tone = brick body shade 0..1 (per-brick colour, lit top, shaded
# bottom, fine grain), kind = 0 brick / 1 mortar / 2 chipped corner. bw x bh is brick plus joint, jh / jb = joint widths.
static func _bricks(n: int, seed: int, bw: int, bh: int, jh: int, jb: int, chip_chance: float) -> Array:
	var tone := Ps1Draw.field(n)
	var kind := Ps1Draw.field(n)
	var fine := Ps1Draw.noise(n, seed + 7, 3.0, 2)
	for y in n:
		var c := y / bh
		var v := y % bh
		var off := (c % 2) * (bw / 2)
		for x in n:
			var xs := (x + off) % n
			var u := xs % bw
			var i := y * n + x
			if u < jh or v < jb:
				kind[i] = 1.0
				continue
			var s := 0.25 + Ps1Draw.hash01(xs / bw, c, seed) * 0.5 + (fine[i] - 0.5) * 0.35
			if v == jb:
				s += 0.2
			elif v == bh - 1:
				s -= 0.15
			tone[i] = s
	for c in n / bh:
		for b in n / bw:
			if Ps1Draw.hash01(b, c, seed + 99) >= chip_chance:
				continue
			var right := Ps1Draw.hash01(b, c, seed + 98) > 0.5
			var low := Ps1Draw.hash01(b, c, seed + 97) > 0.5
			var off := (c % 2) * (bw / 2)
			var cw := maxi(2, bw / 5)
			var ch := maxi(2, (bh - jb) / 2)
			for r in ch:
				for q in cw - r:
					var u := (bw - 1 - q) if right else (jh + q)
					var v := (bh - 1 - r) if low else (jb + r)
					kind[Ps1Draw.at(n, b * bw + u - off, c * bh + v)] = 2.0
	return [tone, kind]

static func _streaks(n: int, rng: RandomNumberGenerator, count: int, len0: int, len1: int, w: int, a: float) -> PackedFloat32Array:
	var d := Ps1Draw.field(n)
	for i in count:
		Ps1Draw.vstreak(d, n, rng.randi_range(0, n - 1), rng.randi_range(0, n - 1), rng.randi_range(len0, len1), w, a, rng)
	return d

# Palette: 0 SOOT, 1 BRICK_SOOT, 2 BRICK_DARK, 3 BRICK_RED, 4 BRICK_LIGHT, 5 CONCRETE_DARK, 6 CONCRETE (mortar).
static func brick_red_sooty(n: int, seed: int) -> PackedFloat32Array:
	var L := _bricks(n, seed, 32, 8, 2, 2, 0.12)
	var tone: PackedFloat32Array = L[0]
	var kind: PackedFloat32Array = L[1]
	var soot := Ps1Draw.noise(n, seed + 1, 46.0, 3)
	var drip := _streaks(n, Ps1Draw.rng_for(seed + 2), 7, 14, 36, 2, 1.0)
	var f := Ps1Draw.field(n)
	for i in n * n:
		var s := clampf(smoothstep(0.52, 0.82, soot[i]) + drip[i] * 0.8, 0.0, 1.0)
		if kind[i] == 0.0:
			f[i] = maxf(2.0 + tone[i] * 2.0 - s * 2.6, 0.0)
		elif kind[i] == 1.0:
			f[i] = 1.0 if s > 0.7 else 6.0 - s * 1.4
		else:
			f[i] = 5.0
	return f

# Palette: 0 SILICATE_DARK, 1 SILICATE, 2 SILICATE_LIGHT, 3 CONCRETE_DARK (mortar), 4 ASPHALT (wet streaks).
static func brick_silicate(n: int, seed: int) -> PackedFloat32Array:
	var L := _bricks(n, seed, 32, 8, 2, 2, 0.1)
	var tone: PackedFloat32Array = L[0]
	var kind: PackedFloat32Array = L[1]
	var wet := Ps1Draw.noise(n, seed + 1, 40.0, 3)
	var drip := _streaks(n, Ps1Draw.rng_for(seed + 2), 12, 20, 60, 2, 1.0)
	var f := Ps1Draw.field(n)
	for i in n * n:
		var s := clampf(smoothstep(0.62, 0.85, wet[i]) * 0.6 + drip[i] * 0.9, 0.0, 1.0)
		if kind[i] == 0.0:
			f[i] = maxf(0.9 + tone[i] * 1.5 - s * 1.8, 0.0)
		elif kind[i] == 1.0:
			f[i] = 3.0 + s * 1.2
		else:
			f[i] = 3.0
	return f

# Palette: 0 BRICK_DARK, 1 BRICK_RED, 2 BRICK_LIGHT, 3 CONCRETE_DARK (bare mortar), 4 FENCE_GREY (damp),
# 5 WHITEWASH_DARK, 6 PLASTER, 7 WHITEWASH_LIGHT. Bricks here are the same real size as in brick_red_sooty.
static func plaster_white_peeling(n: int, seed: int) -> PackedFloat32Array:
	var L := _bricks(n, seed, 16, 4, 1, 1, 0.1)
	var tone: PackedFloat32Array = L[0]
	var kind: PackedFloat32Array = L[1]
	var peel := Ps1Draw.noise(n, seed + 1, 34.0, 3)
	var grain := Ps1Draw.noise(n, seed + 2, 6.0, 2)
	var damp := Ps1Draw.noise(n, seed + 3, 40.0, 3)
	var thr := 0.6
	var f := Ps1Draw.field(n)
	for i in n * n:
		if peel[i] > thr:
			if grain[i] > 0.82:
				f[i] = 6.0  # crumbs of whitewash still sticking to the brick
			elif kind[i] == 0.0:
				f[i] = tone[i] * 2.4
			else:
				f[i] = 3.0
		elif peel[i] > thr - 0.035:
			f[i] = 5.0  # dark crumbling edge of the plaster
		else:
			f[i] = 6.0 + (grain[i] - 0.5) * 1.5 - smoothstep(0.62, 0.8, damp[i]) * 2.2
	return f

# Palette: 0 ASPHALT, 1 CONCRETE_DARK, 2 FENCE_GREY, 3 CONCRETE, 4 CONCRETE_LIGHT.
static func plaster_grey_cracked(n: int, seed: int) -> PackedFloat32Array:
	var rng := Ps1Draw.rng_for(seed)
	var fine := Ps1Draw.noise(n, seed + 1, 7.0, 2)
	var big := Ps1Draw.noise(n, seed + 2, 50.0, 3)
	var f := Ps1Draw.field(n)
	for i in n * n:
		f[i] = 2.4 + (fine[i] - 0.5) * 1.8 + (big[i] - 0.5) * 1.4
	for k in 3:  # patches of newer render with a dark top/left and a light bottom/right edge
		var px := rng.randi_range(0, n - 1)
		var py := rng.randi_range(0, n - 1)
		var pw := rng.randi_range(28, 44)
		var ph := rng.randi_range(18, 30)
		for y in ph:
			for x in pw:
				var i := Ps1Draw.at(n, px + x, py + y)
				if y == 0 or x == 0:
					f[i] = 1.0
				elif y == ph - 1 or x == pw - 1:
					f[i] = 4.0
				else:
					f[i] = 3.3 + (fine[i] - 0.5) * 1.0
	var rain := _streaks(n, rng, 12, 18, 52, 1, 1.0)
	var cr := Ps1Draw.field(n)
	for k in 3:
		Ps1Draw.crack(cr, n, Vector2(rng.randf() * n, rng.randf() * n), rng.randi_range(44, 80), 1.0, rng)
	var pits := Ps1Draw.field(n)
	Ps1Draw.speckle(pits, n, rng, 70, 1.0, 1.0)
	for i in n * n:
		f[i] -= rain[i] * 1.2
		if pits[i] > 0.0:
			f[i] = 1.0
		if cr[i] > 0.0:
			f[i] = 0.4
	return f

# Palette: 0 STEEL_DARK (border stripe), 1 OIL_GREEN_DARK, 2 LOCO_GREEN, 3 OIL_GREEN_LIGHT, 4 WHITEWASH_LIGHT,
# 5 PLASTER, 6 WHITEWASH_DARK, 7 FENCE_GREY. Row 127 is the floor (world y = 0), row 64 is y = 1.5 m, row 0 is y = 3 m
# (the world triplanar mapping turns the picture upside down), so the green is the lower half and the stripe sits at 1.5 m.
static func lamperia(n: int, seed: int) -> PackedFloat32Array:
	var rng := Ps1Draw.rng_for(seed)
	var fine := Ps1Draw.noise(n, seed + 1, 8.0, 2)
	var damp := Ps1Draw.noise(n, seed + 2, 38.0, 3)
	var half := n / 2
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			if y < half - 1:
				f[i] = 5.0 + (fine[i] - 0.5) * 1.4 + smoothstep(0.62, 0.82, damp[i]) * 1.6
			elif y < half + 1:
				f[i] = 0.0
			else:
				f[i] = 2.0 + (fine[i] - 0.5) * 1.0
				if y < half + 4:
					f[i] -= 0.8  # shade under the stripe
				if y > n - 7:
					f[i] -= 0.9  # floor dirt
	for k in 12:  # scuffs: light gloss rubs and dark scrapes, lower half only
		var sy := rng.randi_range(half + 8, n - 3)
		var sx := rng.randi_range(0, n - 1)
		var v := 3.0 if rng.randf() < 0.6 else 1.0
		for j in rng.randi_range(6, 18):
			f[Ps1Draw.at(n, sx + j, sy)] = v
	for k in 9:  # chipped paint down to the plaster
		var cy := n - 1 - int(pow(rng.randf(), 2.0) * (half - 3))
		var chip := Ps1Draw.field(n)
		Ps1Draw.dab(chip, n, rng.randf() * n, cy, rng.randf_range(0.8, 2.0), 1.0)
		for i in n * n:
			if chip[i] > 0.0:
				f[i] = 4.0
	return f

# Palette: 0 ASPHALT (seams), 1 CONCRETE_DARK, 2 FENCE_GREY, 3 CONCRETE, 4 CONCRETE_LIGHT, 5 RUST, 6 RUST_BRIGHT.
# The sealed joints sit on the tile edges (both axes), so a wall of tiles is a wall of big panels.
static func panel_wall(n: int, seed: int) -> PackedFloat32Array:
	var rng := Ps1Draw.rng_for(seed)
	var big := Ps1Draw.noise(n, seed + 1, 40.0, 3)
	var fine := Ps1Draw.noise(n, seed + 2, 2.5, 1)
	var damp := Ps1Draw.noise(n, seed + 3, 36.0, 3)
	var f := Ps1Draw.field(n)
	for i in n * n:
		f[i] = 3.0 + (big[i] - 0.5) * 1.6 + (fine[i] - 0.5) * 1.2 - smoothstep(0.62, 0.82, damp[i]) * 1.4
	for k in 150:  # pebbles of the aggregate
		f[Ps1Draw.at(n, rng.randi_range(0, n - 1), rng.randi_range(0, n - 1))] = 1.8 if rng.randf() < 0.5 else 4.1
	var rust := Ps1Draw.field(n)
	for k in 3:
		Ps1Draw.vstreak(rust, n, rng.randi_range(4, n - 6), 2, rng.randi_range(22, 44), 2, 1.0, rng, 0.35)
	Ps1Draw.dab(rust, n, 0.0, 0.0, 3.0, 1.0)  # rusty bolt where the seams cross
	for i in n * n:
		if rust[i] > 0.4:
			f[i] = 5.0 + (rust[i] - 0.4) / 0.6
	for k in n:
		for j in [n - 1, 0]:
			f[Ps1Draw.at(n, j, k)] = 0.0
			f[Ps1Draw.at(n, k, j)] = 0.0
		for j in [n - 2, 1]:
			f[Ps1Draw.at(n, j, k)] = minf(f[Ps1Draw.at(n, j, k)], 1.2)
			f[Ps1Draw.at(n, k, j)] = minf(f[Ps1Draw.at(n, k, j)], 1.2)
	return f

# Palette: 0 ASPHALT (groove), 1 CONCRETE_DARK (recess), 2 FENCE_GREY, 3 CONCRETE (raised), 4 CONCRETE_LIGHT,
# 5 MOSS, 6 MOSS_LIGHT. Four panels (0.5 m each) stacked; each has a raised frame and a lattice of rhombi.
static func fence_concrete_rhombus(n: int, seed: int) -> PackedFloat32Array:
	var rng := Ps1Draw.rng_for(seed)
	var ph := n / 4
	var raised := PackedByteArray()
	raised.resize(n * n)
	for y in n:
		var v := y % ph
		for x in n:
			var frame := (v >= 2 and v <= 4) or (v >= ph - 5 and v <= ph - 3)
			var lattice := v > 4 and v < ph - 5 and (posmod(x + v, ph) < 4 or posmod(x - v, ph) < 4)
			raised[y * n + x] = 1 if (frame or lattice) else 0
	var fine := Ps1Draw.noise(n, seed + 1, 4.0, 2)
	var mo := Ps1Draw.noise(n, seed + 2, 20.0, 3)
	var f := Ps1Draw.field(n)
	for y in n:
		var v := y % ph
		for x in n:
			var i := y * n + x
			if v == 0:
				f[i] = 0.0
			elif v == ph - 1:
				f[i] = 1.0
			elif raised[i] == 1:
				f[i] = 3.0 + (fine[i] - 0.5) * 0.8
				if raised[Ps1Draw.at(n, x, y - 1)] == 0 or raised[Ps1Draw.at(n, x - 1, y)] == 0:
					f[i] = 4.0  # lit edge
				elif raised[Ps1Draw.at(n, x, y + 1)] == 0 or raised[Ps1Draw.at(n, x + 1, y)] == 0:
					f[i] = 2.0  # shaded edge
			else:
				f[i] = 1.4 + (fine[i] - 0.5) * 1.0
				if raised[Ps1Draw.at(n, x, y - 1)] == 1 or raised[Ps1Draw.at(n, x - 1, y)] == 1:
					f[i] = 0.8
				if mo[i] > 0.58 and v > 4:
					f[i] = 6.0 if mo[i] > 0.74 else 5.0
	for k in 22:  # chipped edges
		var cx := rng.randi_range(0, n - 1)
		var cy := rng.randi_range(0, n - 1)
		if raised[Ps1Draw.at(n, cx, cy)] == 1 and cy % ph > 1 and cy % ph < ph - 1:
			for q in 3:
				f[Ps1Draw.at(n, cx + q % 2, cy + q / 2)] = 1.2
	return f

# Palette: 0 CONCRETE_DARK (dirty grout, cracks), 1 FENCE_GREY (glue), 2 WHITEWASH_DARK (shaded edge), 3 PLASTER,
# 4 WHITEWASH_LIGHT (lit edge). 4 x 4 tiles of 16 px = 15 cm + 1 px grout.
static func tiles_15(n: int, seed: int) -> PackedFloat32Array:
	var rng := Ps1Draw.rng_for(seed)
	var grime := Ps1Draw.noise(n, seed + 1, 24.0, 3)
	var fine := Ps1Draw.noise(n, seed + 2, 3.0, 2)
	var cells: Array[Vector2i] = []
	while cells.size() < 3:  # first = missing tile, the other two are cracked
		var c := Vector2i(rng.randi_range(0, 3), rng.randi_range(0, 3))
		if not cells.has(c):
			cells.append(c)
	var cr := Ps1Draw.field(n)
	for k in [1, 2]:
		var c: Vector2i = cells[k]
		Ps1Draw.crack(cr, n, Vector2(c.x * 16 + 5 + rng.randi_range(0, 6), c.y * 16 + 5 + rng.randi_range(0, 6)), 14, 1.0, rng, 0.08)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var u := x % 16
			var v := y % 16
			var t := Vector2i(x / 16, y / 16)
			if u == 0 or v == 0:
				f[i] = grime[i] * 0.9
			elif t == cells[0]:
				f[i] = 1.0 + fine[i] * 0.6 - (0.8 if u <= 2 or v <= 2 else 0.0)
			else:
				f[i] = 3.0 + (Ps1Draw.hash01(t.x, t.y, seed) - 0.5) * 0.8
				if u == 1 or v == 1:
					f[i] += 1.0
				elif u == 15 or v == 15:
					f[i] -= 1.0
				f[i] -= smoothstep(0.55, 0.8, grime[i]) * 1.6
			if cr[i] > 0.0 and u != 0 and v != 0:
				f[i] = 0.3
	return f

# Palette: 0 WOOD (damp stain), 1 WALLPAPER_DARK (pattern), 2 WALLPAPER, 3 WALLPAPER_LIGHT (faded), 4 PLASTER (bare wall).
# A 32 px motif (diamond, centre dot, corner dots) twice across; a torn seam straddles the left/right tile edge.
static func wallpaper_faded(n: int, seed: int) -> PackedFloat32Array:
	var fine := Ps1Draw.noise(n, seed + 1, 6.0, 2)
	var fade := Ps1Draw.noise(n, seed + 2, 30.0, 2)
	var stain := Ps1Draw.noise(n, seed + 3, 26.0, 3)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var cx := x % 32 - 16
			var cy := y % 32 - 16
			var dd := absi(cx) + absi(cy)
			var ink := (dd >= 11 and dd <= 12) or dd <= 2 or ((16 - absi(cx)) + (16 - absi(cy)) <= 3)
			var s := smoothstep(0.6, 0.8, stain[i])
			var fd := smoothstep(0.55, 0.75, fade[i])
			if ink:
				f[i] = 1.2 + fd * 0.7 - s * 0.9
			else:
				f[i] = 2.6 + (fine[i] - 0.5) * 1.0 + fd * 0.6 - s * 2.0
	for y in n:  # the seam: a lifted light edge, a shadow beside it
		f[Ps1Draw.at(n, 0, y)] = maxf(f[Ps1Draw.at(n, 0, y)], 3.4)
		f[Ps1Draw.at(n, 1, y)] = minf(f[Ps1Draw.at(n, 1, y)], 1.0)
	for y in range(18, 35):  # torn open: bare plaster
		var w := 2 + int(Ps1Draw.hash01(y, 5, seed) * 3.0)
		for x in range(-w, w + 1):
			f[Ps1Draw.at(n, x, y)] = 3.0 if absi(x) == w else 4.0
	return f

# Palette: 0 SOOT (groove), 1 WOOD_DARK, 2 WOOD, 3 VARNISH, 4 VARNISH_LIGHT. Ten boards of 6 or 7 px (about 10 cm).
static func boazeria(n: int, seed: int) -> PackedFloat32Array:
	var rng := Ps1Draw.rng_for(seed)
	var widths := [6, 7, 6, 6, 7, 6, 7, 6, 6, 7]
	var shade := Ps1Draw.noise(n, seed + 1, 26.0, 3)
	var wear := Ps1Draw.noise(n, seed + 2, 14.0, 2)
	var grain := Ps1Draw.field(n)
	var knots := Ps1Draw.field(n)
	var f := Ps1Draw.field(n)
	var x0 := 0
	for b in widths.size():
		var w: int = widths[b]
		for k in 5:
			Ps1Draw.vstreak(grain, n, x0 + rng.randi_range(1, w - 1), rng.randi_range(0, n - 1), rng.randi_range(14, 44), 1, 0.9, rng, 0.15)
		if b % 3 == 1:
			Ps1Draw.dab(knots, n, x0 + w * 0.5, rng.randf() * n, 2.4, 0.6)
			Ps1Draw.dab(knots, n, x0 + w * 0.5, rng.randf() * n, 1.4, 1.0)
		for u in w:
			for y in n:
				var i := Ps1Draw.at(n, x0 + u, y)
				if u == 0:
					f[i] = 0.0
					continue
				var s := 2.7 + (Ps1Draw.hash01(b, 3, seed) - 0.5) * 1.0 - smoothstep(0.55, 0.8, shade[i]) * 1.3 + smoothstep(0.65, 0.85, wear[i]) * 0.9
				s -= grain[i] * 0.9 + knots[i] * 1.4
				if u == 1:
					s += 0.6
				elif u == w - 1:
					s -= 0.5
				f[i] = s
		x0 += w
	return f

# Palette: 0 FELT_BLACK, 1 TAR, 2 FELT_GREY, 3 CONCRETE_DARK (gravel), 4 MOSS. Lap seams every 1 m (rows 0 and 32).
static func roofing_felt(n: int, seed: int) -> PackedFloat32Array:
	var rng := Ps1Draw.rng_for(seed)
	var big := Ps1Draw.noise(n, seed + 1, 14.0, 3)
	var fine := Ps1Draw.noise(n, seed + 2, 2.0, 1)
	var f := Ps1Draw.field(n)
	for i in n * n:
		f[i] = 1.2 + (big[i] - 0.5) * 1.3 + (fine[i] - 0.5) * 0.3
	for lap in [0, n / 2]:
		for x in n:
			f[Ps1Draw.at(n, x, lap)] = 2.7
			f[Ps1Draw.at(n, x, lap + 1)] = 2.3
			f[Ps1Draw.at(n, x, lap + 2)] = 0.0
			f[Ps1Draw.at(n, x, lap - 1)] = 1.0
	for k in 5:  # blisters: lit top-left, shaded bottom-right
		var cx := rng.randi_range(0, n - 1)
		var cy := rng.randi_range(4, n - 5)
		var r := rng.randf_range(2.5, 3.5)
		for dy in range(-4, 5):
			for dx in range(-4, 5):
				var d := Vector2(dx, dy)
				if d.length() <= r and absi(cy + dy) % (n / 2) > 3:
					f[Ps1Draw.at(n, cx + dx, cy + dy)] = clampf(1.4 - (dx + dy) / r * 1.0, 0.0, 2.6)
	for k in 40:
		f[Ps1Draw.at(n, rng.randi_range(0, n - 1), rng.randi_range(0, n - 1))] = 3.0
	for k in 14:  # moss specks in small clusters
		var mx := rng.randi_range(0, n - 1)
		var my := rng.randi_range(0, n - 1)
		for q in rng.randi_range(2, 4):
			f[Ps1Draw.at(n, mx + rng.randi_range(-1, 1), my + rng.randi_range(-1, 1))] = 4.0
	return f

# Palette: 0 ASPHALT (streaks), 1 ETERNIT_DARK, 2 ETERNIT, 3 ETERNIT_LIGHT, 4 MOSS, 5 MOSS_LIGHT, 6 LICHEN.
# Six waves across the tile; troughs dark, crests light, in three bands.
static func eternit_corrugated(n: int, seed: int) -> PackedFloat32Array:
	var rng := Ps1Draw.rng_for(seed)
	var jit := Ps1Draw.noise(n, seed + 1, 5.0, 2)
	var mossn := Ps1Draw.noise(n, seed + 2, 26.0, 3)
	var drip := _streaks(n, rng, 10, 24, 70, 1, 1.0)
	var f := Ps1Draw.field(n)
	var crest := PackedByteArray()
	crest.resize(n * n)
	for y in n:
		for x in n:
			var i := y * n + x
			var c := 0.5 + 0.5 * cos(TAU * 6.0 * (x + 0.5) / n)
			var q := clampf(floorf(c * 3.0 + (jit[i] - 0.5) * 0.7), 0.0, 2.0)
			f[i] = 1.0 + q - drip[i]
			crest[i] = 1 if c > 0.5 else 0
			var m := mossn[i] + (1.0 - c) * 0.18
			if m > 0.71:
				f[i] = 5.0 if m > 0.82 else 4.0
	for k in 12:  # pale lichen rosettes on the crests
		var lx := rng.randi_range(0, n - 1)
		var ly := rng.randi_range(0, n - 1)
		if crest[Ps1Draw.at(n, lx, ly)] == 1:
			var d := Ps1Draw.field(n)
			Ps1Draw.dab(d, n, lx, ly, rng.randf_range(1.5, 3.2), 1.0)
			for i in n * n:
				if d[i] > 0.0:
					f[i] = 6.0
	return f

# Palette: 0 STEEL_DARK (holes), 1 RUST, 2 OXIDE_RED, 3 RUST_BRIGHT, 4 GAS_BOTTLE_GREEN, 5 PAINT_GREEN_FADED.
# Ten waves across the tile (every 6.4 px), faded green paint with rust blotches that run down the waves.
static func tin_corrugated_rust(n: int, seed: int) -> PackedFloat32Array:
	var rng := Ps1Draw.rng_for(seed)
	var blot := Ps1Draw.noise(n, seed + 1, 18.0, 3)
	var drip := _streaks(n, rng, 9, 10, 30, 1, 1.0)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var c := 0.5 + 0.5 * cos(TAU * 10.0 * (x + 0.5) / n)
			var rm := blot[i] + drip[i] * 0.35
			if rm > 0.58:
				f[i] = clampf(1.0 + (rm - 0.58) * 7.0, 1.0, 3.0) - (1.0 - c) * 0.5
			elif drip[i] > 0.5:
				f[i] = 4.0
			else:
				f[i] = 4.0 + c * 1.1
	for k in 6:
		f[Ps1Draw.at(n, rng.randi_range(0, n - 1), rng.randi_range(0, n - 1))] = 0.0
	return f
