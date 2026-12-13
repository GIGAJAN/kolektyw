# Recipes of the PS1 pack, floors (#472, docs/PS1_TEXTURES.md). Base pattern first; damage (oil, cracks, missing staves,
# worn paths, chips) is always a threshold on its own noise field via Ps1Metal.hit() / Ps1Metal.soft(), so `wear` scales only that.
class_name Ps1Floors
extends RefCounted

const WEAR_KINDS := ["concrete_oil", "concrete_floor_dirty", "terrazzo", "linoleum_worn", "parquet_herringbone", "boards_painted", "terracotta"]

static func make(kind: String, n: int, seed: int, wear: float) -> PackedFloat32Array:
	match kind:
		"concrete_oil": return concrete_oil(n, seed, wear)
		"concrete_floor_dirty": return concrete_floor_dirty(n, seed, wear)
		"terrazzo": return terrazzo(n, seed, wear)
		"linoleum_worn": return linoleum_worn(n, seed, wear)
		"parquet_herringbone": return parquet_herringbone(n, seed, wear)
		"boards_painted": return boards_painted(n, seed, wear)
		"terracotta": return terracotta(n, seed, wear)
	push_error("Ps1Floors: unknown kind %s" % kind)
	return Ps1Draw.field(n)

# Palette: 0 ASPHALT (oil core), 1 CONCRETE_DARK (stain), 2 SILICATE_DARK, 3 SILICATE, 4 CONCRETE, 5 CONCRETE_LIGHT.
# 2 m of concrete floor in four 1 m slabs: expansion joints, aggregate grit, cracks, black oil stains with a dark rim.
static func concrete_oil(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var rng := Ps1Draw.rng_for(seed)
	var nz := Ps1Draw.noise(n, seed + 1, 30.0, 3)
	var fine := Ps1Draw.noise(n, seed + 2, 2.5, 1)
	var oil := Ps1Draw.noise(n, seed + 3, 22.0, 3)
	var crk := Ps1Draw.field(n)
	for k in int(round(3.0 * wear)):
		Ps1Draw.crack(crk, n, Vector2(rng.randf() * n, rng.randf() * n), rng.randi_range(25, 55), 1.0, rng)
	var f := Ps1Draw.field(n)
	var half := n / 2
	for y in n:
		for x in n:
			var i := y * n + x
			var v := 3.4 + (nz[i] - 0.5) * 1.8 + (fine[i] - 0.5) * 0.7
			var jx := (x + half / 2) % half # joints away from the tile edge (no visible seam)
			var jy := (y + half / 2) % half
			if jx < 2 or jy < 2:
				v = 2.0 if (jx == 0 or jy == 0) else 3.0
			var o := Ps1Metal.soft(oil[i], 0.6, 0.82, wear)
			if o > 0.0 and crk[i] == 0.0:
				v = lerpf(v, 1.0 if o > 0.4 else 2.0, minf(1.0, o * 2.0))
				if o > 0.8:
					v = lerpf(1.0, 0.0, (o - 0.8) * 3.0)  # slightly darker core, never black
			if crk[i] > 0.0:
				v = 1.5
			f[i] = v
	return f

# Palette: 0 ASPHALT (oil core, cracks), 1 CONCRETE_DARK (the floor), 2 FENCE_GREY (dust), 3 CONCRETE (rare chips), 4 RUST.
# Poured industrial floor (#466): ONE continuous slab, no joints and no tiles. Dark concrete with soft oil stains and drips,
# big blotches of dust, faint wheel tracks, thin cracks, chips and rust spots. 128 px = 3 m, so the repeat is hard to spot.
static func concrete_floor_dirty(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var rng := Ps1Draw.rng_for(seed)
	var nz := Ps1Draw.noise(n, seed + 1, 34.0, 3)
	var fine := Ps1Draw.noise(n, seed + 2, 3.0, 1)
	var dust := Ps1Draw.noise(n, seed + 3, 46.0, 2)
	var oil := Ps1Draw.noise(n, seed + 4, 24.0, 3)
	var rst := Ps1Draw.noise(n, seed + 5, 9.0, 2)
	var trk := Ps1Draw.noise(n, seed + 6, 14.0, 2)
	var crk := Ps1Draw.field(n)
	for k in int(round(2.0 * wear)):
		Ps1Draw.crack(crk, n, Vector2(rng.randf() * n, rng.randf() * n), rng.randi_range(30, 60), 1.0, rng, 0.05)
	var drips := Ps1Draw.field(n)
	for k in int(round(5.0 * wear)):
		Ps1Draw.dab(drips, n, rng.randf() * n, rng.randf() * n, rng.randf_range(1.5, 3.0), 1.0)
	var chips := Ps1Draw.field(n)
	Ps1Draw.speckle(chips, n, rng, 14, 0.5, 1.0)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var v := 1.0 + (nz[i] - 0.5) * 0.55 + (fine[i] - 0.5) * 0.35
			v += Ps1Metal.soft(dust[i], 0.55, 0.85, 1.0) * 0.9 * (1.15 - 0.3 * wear)  # dust is lighter on a heavily soiled floor
			# two faint wheel tracks along x, broken up by noise
			var ty := float((y + 11) % n)
			var band := absf(ty - 0.30 * n) < 2.5 or absf(ty - 0.42 * n) < 2.5
			if band and trk[i] > 0.42:
				v -= 0.45 * minf(wear, 1.3)
			var o := Ps1Metal.soft(oil[i], 0.6, 0.82, wear)
			if o > 0.0:
				v = lerpf(v, 0.55 if o > 0.5 else 0.8, minf(1.0, o * 1.6))  # dark grey, never black
			if drips[i] > 0.0:
				v = minf(v, 0.4)
			if chips[i] > 0.0 and v > 1.0:
				v = 3.0
			if Ps1Metal.hit(rst[i], 0.93, wear):
				v = 4.0
			if crk[i] > 0.0:
				v = 0.2
			f[i] = v
	return f

# Palette: 0 CONCRETE_DARK, 1 ETERNIT, 2 CONCRETE_LIGHT, 3 WHITEWASH_LIGHT, 4 BRICK_LIGHT, 5 WALLPAPER_LIGHT, 6 OIL_GREEN_LIGHT, 7 ETERNIT_DARK.
# Terrazzo (lastryko): polished grey cement with many small coloured stone chips and a few hairline cracks.
static func terrazzo(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var rng := Ps1Draw.rng_for(seed)
	var sheen := Ps1Draw.noise(n, seed + 1, 20.0, 2)
	var f := Ps1Draw.field(n)
	for i in n * n:
		f[i] = 1.85 + sheen[i] * 0.5
	var tones := [3.0, 4.0, 5.0, 6.0, 7.0, 3.0, 7.0]
	for k in n * n / 40:
		var cx := rng.randf() * n
		var cy := rng.randf() * n
		var a := rng.randf_range(1.0, 2.4)
		var b := rng.randf_range(0.8, 1.8)
		var t: float = tones[rng.randi() % tones.size()]
		for yy in range(int(cy) - 3, int(cy) + 4):
			for xx in range(int(cx) - 3, int(cx) + 4):
				if (xx + 0.5 - cx) * (xx + 0.5 - cx) / (a * a) + (yy + 0.5 - cy) * (yy + 0.5 - cy) / (b * b) <= 1.0:
					f[Ps1Draw.at(n, xx, yy)] = t
	var crk := Ps1Draw.field(n)
	for k in int(round(2.0 * wear)):
		Ps1Draw.crack(crk, n, Vector2(rng.randf() * n, rng.randf() * n), rng.randi_range(14, 30), 1.0, rng, 0.03)
	for i in n * n:
		if crk[i] > 0.0:
			f[i] = 0.0
	return f

# Palette: 0 OIL_GREEN_DARK, 1 OIL_GREEN_LIGHT, 2 PAINT_GREEN_FADED, 3 CONCRETE_DARK, 4 CONCRETE, 5 CONCRETE_LIGHT, 6 SOOT.
# Green marbled linoleum, 1 m wide strips; worn through to concrete along a walking path, with dark torn edges.
static func linoleum_worn(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var marble := Ps1Draw.noise(n, seed + 1, 6.0, 2)
	var wearn := Ps1Draw.noise(n, seed + 2, 12.0, 3)
	var conc := Ps1Draw.noise(n, seed + 3, 8.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var v := 0.7 + marble[i] * 2.0
			# Distance from the path centre line (x = n/2), wobbled by noise so the edge is ragged.
			var path := 1.0 - absf(float(x) - n * 0.5) / (n * 0.34) + (wearn[i] - 0.5) * 0.9
			var worn_through := Ps1Metal.hit(path, 0.62, wear)
			if worn_through:
				v = 3.0 + conc[i] * 2.0
			elif Ps1Metal.hit(path, 0.56, wear):
				v = 6.0
			elif Ps1Metal.hit(path, 0.48, wear):
				v = minf(v, 1.0)
			f[i] = v
	return f

# Palette: 0 PANEL_DARK, 1 WOOD_DARK, 2 WOOD, 3 VARNISH, 4 VARNISH_LIGHT, 5 CONCRETE_DARK (subfloor where a stave is missing).
# Herringbone parquet: staves 16x4 px (20x5 cm at 0.8 m a tile) on an 8x8 cell pattern (H staves where x+y = 0 mod 8,
# V staves where x+y = 4 mod 8). Varnished oak, each stave its own tone, some staves gone.
static func parquet_herringbone(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var w := 4
	var cells := n / w
	var grain := Ps1Draw.noise(n, seed + 1, 3.0, 2)
	var scuff := Ps1Draw.noise(n, seed + 2, 14.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var ci := x / w
			var cj := y / w
			var ox := 0
			var oy := 0
			var along := 0
			var horiz := false
			for k in 4:
				if posmod(ci - k + cj, 8) == 0:
					ox = ci - k
					oy = cj
					along = k * w + x % w
					horiz = true
					break
			if not horiz:
				for k in 4:
					if posmod(ci + cj - k, 8) == 4:
						ox = ci
						oy = cj - k
						along = k * w + y % w
						break
			var across := (y % w) if horiz else (x % w)
			var sid_x := posmod(ox, cells)
			var sid_y := posmod(oy, cells)
			var t := Ps1Draw.hash01(sid_x, sid_y, seed)
			var v := 2.0 + t * 1.8 + (grain[i] - 0.5) * 0.7
			if across == 0 or along == 0 or along == 15:
				v = 0.0
			elif across == 1:
				v += 0.4
			if Ps1Draw.hash01(sid_x, sid_y, seed + 7) < 0.07 * wear and across != 0:
				v = 5.0 if along != 0 and along != 15 else 0.0
			elif Ps1Metal.hit(scuff[i], 0.7, wear):
				v = minf(v, 2.0)
			f[i] = v
	return f

# Palette: 0 PANEL_DARK, 1 WOOD_DARK, 2 WOOD, 3 OXIDE_RED, 4 BRICK_DARK, 5 BRICK_RED, 6 STRAW (ochre).
# Floor boards painted brown-red (a few repainted ochre), 8 px boards running down the tile, staggered end joints, paint worn
# to bare wood along the middle (the walkway).
static func boards_painted(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var grain := Ps1Draw.noise(n, seed + 1, 2.5, 1)
	var blot := Ps1Draw.noise(n, seed + 2, 14.0, 3)
	var wearn := Ps1Draw.noise(n, seed + 3, 9.0, 3)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var b := x / 8
			var ys := (y + int(Ps1Draw.hash01(b, 0, seed) * 32.0)) % 32
			var seg := (y + int(Ps1Draw.hash01(b, 0, seed) * 32.0)) / 32
			var t := Ps1Draw.hash01(b, seg, seed + 1)
			var paint := 3.0 + t * 1.4 + (blot[i] - 0.5) * 0.8 + (grain[i] - 0.5) * 0.3
			if Ps1Draw.hash01(b, seg, seed + 2) < 0.12:
				paint = 6.0 - (blot[i] - 0.5) * 0.6 if blot[i] > 0.5 else 5.0 + (blot[i]) * 0.9
			var v := paint
			if x % 8 == 0 or ys == 0:
				v = 0.0
			elif x % 8 == 1:
				v = minf(v + 0.4, 6.0)
			var path := 1.0 - absf(float(x) - n * 0.5) / (n * 0.3) + (wearn[i] - 0.5) * 0.8
			if v > 0.5 and Ps1Metal.hit(path, 0.55, wear):
				v = 1.6 + grain[i] * 1.2
			f[i] = v
	return f

# Palette: 0 CONCRETE_DARK (grout), 1 OXIDE_RED, 2 BRICK_DARK, 3 BRICK_RED, 4 BRICK_LIGHT, 5 CONCRETE_LIGHT (chipped biscuit).
# Terracotta (terakota): 15 cm square tiles, 4x4 per tile (16 px), each its own shade, lit top-left edge, dirty grout, chips.
static func terracotta(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var dirt := Ps1Draw.noise(n, seed + 1, 9.0, 3)
	var fine := Ps1Draw.noise(n, seed + 2, 2.5, 1)
	var chip := Ps1Draw.noise(n, seed + 3, 3.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var sx := x % 16
			var sy := y % 16
			var t := Ps1Draw.hash01(x / 16, y / 16, seed)
			var v := 2.0 + t * 1.3 + (fine[i] - 0.5) * 0.9 - Ps1Metal.soft(dirt[i], 0.55, 0.8, wear) * 1.2
			if sx < 2 or sy < 2:
				v = 0.0
			elif sx == 2 or sy == 2:
				v = minf(v + 0.8, 4.0)
			elif sx == 15 or sy == 15:
				v = maxf(v - 0.7, 1.0)
			if (sx < 6 or sx > 11) and (sy < 6 or sy > 11) and sx >= 2 and sy >= 2 and Ps1Metal.hit(chip[i], 0.72, wear):
				v = 5.0
			f[i] = v
	return f
