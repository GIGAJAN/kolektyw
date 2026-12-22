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
