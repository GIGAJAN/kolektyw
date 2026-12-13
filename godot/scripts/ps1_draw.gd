# Drawing helpers of the PS1 texture pack (#472, docs/PS1_TEXTURES.md). Everything wraps round the edges (torus),
# so every texture tiles without a seam. A "field" is a PackedFloat32Array of n*n values, index y * n + x.
class_name Ps1Draw
extends RefCounted

static func field(n: int, v := 0.0) -> PackedFloat32Array:
	var f := PackedFloat32Array()
	f.resize(n * n)
	f.fill(v)
	return f

static func rng_for(seed: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r

# Seamless fractal noise stretched to 0..1 (`feature_px` = size of the biggest blotch).
static func noise(n: int, seed: int, feature_px: float, octaves := 3) -> PackedFloat32Array:
	var nz := FastNoiseLite.new()
	nz.seed = seed
	nz.frequency = 1.0 / maxf(2.0, feature_px)
	nz.fractal_type = FastNoiseLite.FRACTAL_FBM
	nz.fractal_octaves = octaves
	var data := nz.get_seamless_image(n, n, false, false, 0.15, true).get_data()
	var out := field(n)
	for i in n * n:
		out[i] = data[i] / 255.0
	return out

# A repeatable pseudo-random 0..1 from two integers (a brick's colour, whether it is chipped, ...), no state.
static func hash01(a: int, b: int, seed: int) -> float:
	var h := (a * 374761393 + b * 668265263 + seed * 1274126177) & 0xffffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 65535.0

static func at(n: int, x: int, y: int) -> int:
	return posmod(y, n) * n + posmod(x, n)

# Raise `d` to at least `a` in a hard-edged disc (stains, chips, pebbles).
static func dab(d: PackedFloat32Array, n: int, cx: float, cy: float, r: float, a: float) -> void:
	var ri := int(ceilf(r))
	for y in range(int(floorf(cy)) - ri, int(floorf(cy)) + ri + 1):
		for x in range(int(floorf(cx)) - ri, int(floorf(cx)) + ri + 1):
			if Vector2(x + 0.5 - cx, y + 0.5 - cy).length() <= r:
				var i := at(n, x, y)
				d[i] = maxf(d[i], a)

static func rect(d: PackedFloat32Array, n: int, x0: int, y0: int, w: int, h: int, a: float) -> void:
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			var i := at(n, x, y)
			d[i] = maxf(d[i], a)

# A wobbly vertical streak (rain, rust, soot drips); `a` fades to about half at the far end.
# `write` false = walk it (use up the same random numbers) but draw nothing: how the wear variants keep every other shape in place.
static func vstreak(d: PackedFloat32Array, n: int, x: int, y: int, length: int, w: int, a: float, rng: RandomNumberGenerator, wobble := 0.3, write := true) -> void:
	var off := 0.0
	for j in length:
		off = clampf(off + rng.randf_range(-wobble, wobble), -2.0, 2.0)
		if not write:
			continue
		for k in w:
			var i := at(n, x + int(roundf(off)) + k, y + j)
			d[i] = maxf(d[i], a * (1.0 - 0.5 * float(j) / length))

# A crack: a random walk that keeps its heading roughly and sometimes forks. `write` false: see vstreak.
static func crack(d: PackedFloat32Array, n: int, start: Vector2, length: int, a: float, rng: RandomNumberGenerator, fork := 0.04, write := true) -> void:
	var p := start
	var ang := rng.randf() * TAU
	for i in length:
		ang += rng.randf_range(-0.5, 0.5)
		p += Vector2.from_angle(ang)
		if write:
			var k := at(n, int(floorf(p.x)), int(floorf(p.y)))
			d[k] = maxf(d[k], a)
		if rng.randf() < fork and length - i > 8:
			crack(d, n, p, (length - i) / 2, a, rng, 0.0, write)

# Single hard pixels (pebbles, grit, specks).
static func speckle(d: PackedFloat32Array, n: int, rng: RandomNumberGenerator, count: int, a0: float, a1: float) -> void:
	for i in count:
		var k := at(n, rng.randi_range(0, n - 1), rng.randi_range(0, n - 1))
		d[k] = maxf(d[k], rng.randf_range(a0, a1))
