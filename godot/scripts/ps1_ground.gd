# Recipes of the PS1 pack, ground (#472, docs/PS1_TEXTURES.md). Base pattern first, damage (cracks, chips, missing stones, rust
# stains, puddles, bare earth) is a threshold on its own noise via Ps1Metal.hit() / soft(), so `wear` scales only that.
class_name Ps1Ground
extends RefCounted

const WEAR_KINDS := ["asphalt_cracked", "road_slab", "depot_slab_road", "road_slab_openwork", "cobbles", "ballast", "mud", "grass_dead"]

static func make(kind: String, n: int, seed: int, wear: float) -> PackedFloat32Array:
	match kind:
		"asphalt_cracked": return asphalt_cracked(n, seed, wear)
		"road_slab": return road_slab(n, seed, wear)
		"depot_slab_road": return depot_slab_road(n, seed, wear)
		"road_slab_openwork": return road_slab_openwork(n, seed, wear)
		"cobbles": return cobbles(n, seed, wear)
		"ballast": return ballast(n, seed, wear)
		"mud": return mud(n, seed, wear)
		"grass_dead": return grass_dead(n, seed, wear)
	push_error("Ps1Ground: unknown kind %s" % kind)
	return Ps1Draw.field(n)

# Jittered-grid cells on a torus (g x g cells). Per pixel: "id" = 0..1 hash of the nearest cell, "f1" / "f2" = distance to the
# nearest / second nearest cell centre, "dx" / "dy" = offset from the nearest centre. Shared by cobbles, ballast and tiles.
static func cells(n: int, g: int, seed: int) -> Dictionary:
	var cs := float(n) / g
	var id := Ps1Draw.field(n)
	var f1 := Ps1Draw.field(n)
	var f2 := Ps1Draw.field(n)
	var dx := Ps1Draw.field(n)
	var dy := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var b1 := 1.0e9
			var b2 := 1.0e9
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var cx := int(x / cs) + ox
					var cy := int(y / cs) + oy
					var px := (cx + 0.2 + Ps1Draw.hash01(posmod(cx, g), posmod(cy, g), seed) * 0.6) * cs
					var py := (cy + 0.2 + Ps1Draw.hash01(posmod(cx, g), posmod(cy, g), seed + 5) * 0.6) * cs
					var d := Vector2(x + 0.5 - px, y + 0.5 - py).length()
					if d < b1:
						b2 = b1
						b1 = d
						var i := y * n + x
						id[i] = Ps1Draw.hash01(posmod(cx, g), posmod(cy, g), seed + 9)
						dx[i] = x + 0.5 - px
						dy[i] = y + 0.5 - py
					elif d < b2:
						b2 = d
			f1[y * n + x] = b1
			f2[y * n + x] = b2
	return {"id": id, "f1": f1, "f2": f2, "dx": dx, "dy": dy}

static func _cracks(n: int, seed: int, count: int, len0: int, len1: int, fork: float) -> PackedFloat32Array:
	var d := Ps1Draw.field(n)
	var rng := Ps1Draw.rng_for(seed)
	for k in count:
		Ps1Draw.crack(d, n, Vector2(rng.randf() * n, rng.randf() * n), rng.randi_range(len0, len1), 1.0, rng, fork)
	return d

# Palette: 0 TAR, 1 ASPHALT, 2 BALLAST, 3 CONCRETE_DARK, 4 CONCRETE (gravel).
# Grey asphalt with grain, a network of cracks, dark tar-sealed patches, gravel showing where the top is gone.
static func asphalt_cracked(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 26.0, 3)
	var fine := Ps1Draw.noise(n, seed + 2, 2.0, 1)
	var patch := Ps1Draw.noise(n, seed + 3, 30.0, 2)
	var grav := Ps1Draw.noise(n, seed + 4, 12.0, 3)
	var crk := _cracks(n, seed + 5, int(round(6.0 * wear)), 30, 70, 0.05)
	var f := Ps1Draw.field(n)
	for i in n * n:
		var v := 1.45 + (nz[i] - 0.5) * 0.7 + (fine[i] - 0.5) * 0.9
		if Ps1Metal.hit(patch[i], 0.7, wear):
			v = 0.3 + fine[i] * 0.8
		elif Ps1Metal.hit(grav[i], 0.74, wear):
			v = 2.0 + fine[i] * 2.4
		if crk[i] > 0.0:
			v = 0.0
		f[i] = v
	return f

# Palette: 0 SOOT, 1 CONCRETE_DARK, 2 FENCE_GREY, 3 CONCRETE, 4 CONCRETE_LIGHT, 5 RUST.
# Road slab 3 x 1.5 m (tile = 3 x 3 m): two rows of slabs, joints every 64 px, slabs staggered by half; chipped corners, stains.
static func road_slab(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 30.0, 3)
	var fine := Ps1Draw.noise(n, seed + 2, 2.5, 1)
	var chip := Ps1Draw.noise(n, seed + 3, 3.0, 2)
	var stain := Ps1Draw.noise(n, seed + 4, 14.0, 3)
	var crk := _cracks(n, seed + 5, int(round(2.0 * wear)), 25, 50, 0.03)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var jy := (y + 32) % 64 # horizontal joints away from the tile edge
			var row := (y + 32) / 64
			var jx := (x + 44 + row * 64) % 128 # vertical joints, shifted in every other row
			var v := 3.2 + (nz[i] - 0.5) * 1.2 + (fine[i] - 0.5) * 0.6
			var near := jy < 4 or jx < 4 or jy > 60 or jx > 124
			if jy < 2 or jx < 2:
				v = 0.0
			elif jy == 2 or jx == 2:
				v = 4.3
			elif (jy < 7 or jx < 7) and Ps1Metal.hit(chip[i], 0.68, wear):
				v = 1.0 + chip[i]
			elif near and Ps1Metal.hit(chip[i], 0.62, wear):
				v = 1.6
			elif Ps1Metal.hit(stain[i], 0.7, wear):
				v = 5.0 if stain[i] > 0.82 else 2.0
			if crk[i] > 0.0:
				v = 1.0
			f[i] = v
	return f

# Palette: 0 MUD, 1 DIRT, 2 GRASS_DARK, 3 GRASS_LIGHT, 4 CONCRETE_DARK, 5 CONCRETE, 6 CONCRETE_LIGHT.
# Openwork slab (plyta azurowa), 1.2 m a tile: 4 x 4 square holes of 22 px (about 21 cm) with 10 px ribs; holes full of dirt, grass.
static func road_slab_openwork(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 20.0, 2)
	var fine := Ps1Draw.noise(n, seed + 2, 2.5, 1)
	var grass := Ps1Draw.noise(n, seed + 3, 6.0, 2)
	var chip := Ps1Draw.noise(n, seed + 4, 3.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var sx := x % 32
			var sy := y % 32
			var hole := sx >= 5 and sx < 27 and sy >= 5 and sy < 27
			var v := 0.0
			if hole:
				v = 0.4 + fine[i] * 1.4
				if sx == 5 or sy == 5:
					v = 0.0 # shadow under the rim
				if Ps1Metal.hit(grass[i], 0.5, wear):
					v = 2.0 + fine[i] * 1.8
			else:
				v = 4.6 + (nz[i] - 0.5) * 0.9 + (fine[i] - 0.5) * 0.5
				if sx == 4 or sy == 4 or sx == 27 or sy == 27:
					v = 4.0 # rim of the hole
				elif sx < 2 or sy < 2:
					v += 0.5
				if Ps1Metal.hit(chip[i], 0.78, wear):
					v = 4.0
			f[i] = v
	return f

# Palette: 0 MUD, 1 DIRT, 2 STRAW (sand), 3 ETERNIT_DARK, 4 ETERNIT, 5 SILICATE.
# Cobblestones (kocie lby): rounded stones about 11 cm in sand, domed shading; some stones are missing and leave a hole.
static func cobbles(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var c := cells(n, 6, seed + 1)
	var id: PackedFloat32Array = c["id"]
	var f1: PackedFloat32Array = c["f1"]
	var dx: PackedFloat32Array = c["dx"]
	var dy: PackedFloat32Array = c["dy"]
	var sand := Ps1Draw.noise(n, seed + 2, 4.0, 2)
	var f := Ps1Draw.field(n)
	for i in n * n:
		var r := 4.4 + id[i] * 1.1
		var missing := id[i] < 0.07 * wear
		if f1[i] < r and not missing:
			var dome := 1.0 - f1[i] / r
			f[i] = 3.0 + id[i] * 1.1 + dome * 0.9 - (dx[i] + dy[i]) / (2.0 * r) * 0.5
		elif missing and f1[i] < r - 0.5:
			f[i] = 0.2 + sand[i] * 0.8
		else:
			f[i] = 1.0 + sand[i] * 1.1
	return f

# Palette: 0 ASPHALT, 1 BALLAST, 2 CONCRETE_DARK, 3 ETERNIT, 4 CONCRETE, 5 SILICATE, 6 RUST, 7 RUST_BRIGHT.
# Ballast (tluczen): angular crushed stone, every stone its own tone and a flat tilt, dark gaps; rusty stains from the rails.
static func ballast(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var c := cells(n, 12, seed + 1)
	var id: PackedFloat32Array = c["id"]
	var f1: PackedFloat32Array = c["f1"]
	var f2: PackedFloat32Array = c["f2"]
	var dx: PackedFloat32Array = c["dx"]
	var dy: PackedFloat32Array = c["dy"]
	var rustn := Ps1Draw.noise(n, seed + 2, 16.0, 3)
	var f := Ps1Draw.field(n)
	for i in n * n:
		var tilt := (dx[i] * (id[i] - 0.5) + dy[i] * (0.5 - id[i] * 0.7)) * 0.35
		var v := 1.2 + id[i] * 3.3 + tilt
		if f2[i] - f1[i] < 0.9:
			v = 0.0
		if Ps1Metal.hit(rustn[i], 0.72, wear) and v > 0.5:
			v = 6.0 + clampf((id[i] - 0.3) * 2.0, 0.0, 1.0)
		f[i] = v
	return f

# Palette: 0 COAL, 1 MUD, 2 DIRT, 3 WALLPAPER_DARK, 4 GLASS_DIRTY (water), 5 ETERNIT_DARK (sky glint).
# Mud: lumpy brown, two wavy tyre ruts running down, a darker wet band across; puddles collect in the ruts.
static func mud(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 12.0, 3)
	var fine := Ps1Draw.noise(n, seed + 2, 2.5, 1)
	var pud := Ps1Draw.noise(n, seed + 3, 9.0, 3)
	var f := Ps1Draw.field(n)
	for y in n:
		var wob := sin(TAU * y / n * 2.0 + 1.0) * 2.5
		for x in n:
			var i := y * n + x
			var v := 1.3 + nz[i] * 1.5 + (fine[i] - 0.5) * 0.5
			var rut := 0.0
			for cx in [16.0, 44.0]:
				var d := absf(float(x) - cx - wob)
				d = minf(d, n - d)
				rut = maxf(rut, 1.0 - d / 5.0)
			if rut > 0.0:
				v = lerpf(v, 0.6 + fine[i] * 0.7, minf(1.0, rut * 1.5))
			var band := 1.0 - absf(float(y) - n * 0.5) / 9.0
			if band > 0.0:
				v -= band * 0.6
			if Ps1Metal.hit(pud[i] + maxf(rut, 0.0) * 0.25, 0.74, wear):
				v = 4.0
				if (x + y * 3) % 11 == 0 and pud[i] > 0.7:
					v = 5.0
			f[i] = maxf(v, 0.0)
	return f

# Palette: 0 MUD, 1 DIRT, 2 STRAW, 3 WALLPAPER, 4 WHITEWASH_DARK, 5 SILICATE_LIGHT, 6 GRASS_LIGHT, 7 MOSS_LIGHT.
# Last year's grass: short dry blades in yellow-grey, a few green shoots, patches of bare earth.
static func grass_dead(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 16.0, 3)
	var bare := Ps1Draw.noise(n, seed + 2, 14.0, 3)
	var green := Ps1Draw.noise(n, seed + 3, 10.0, 2)
	var rng := Ps1Draw.rng_for(seed + 4)
	var blade := Ps1Draw.field(n, -1.0)
	for k in n * n / 7:
		var x := rng.randi_range(0, n - 1)
		var y := rng.randi_range(0, n - 1)
		var len := rng.randi_range(3, 7)
		var t := rng.randf()
		for j in len:
			blade[Ps1Draw.at(n, x + (j / 4), y - j)] = 2.4 + t * 2.4
	var f := Ps1Draw.field(n)
	for i in n * n:
		var v := 2.0 + nz[i] * 1.2
		if blade[i] >= 0.0:
			v = blade[i]
			if Ps1Metal.hit(green[i], 0.76, wear) and v < 3.8:
				v = 6.0 + (green[i] - 0.76) * 6.0
		if Ps1Metal.hit(bare[i], 0.66, wear) and blade[i] < 3.6:
			v = 0.5 + nz[i] * 1.2
		f[i] = v
	return f

# Palette: 0 ASPHALT (oil core, pocket), 1 CONCRETE_DARK (seam, grime, oil), 2 FENCE_GREY (slab edge), 3 CONCRETE, 4 CONCRETE_LIGHT,
# 5 RUST, 6 RUST_BRIGHT, 7 MOSS, 8 MOSS_LIGHT.
# The slab road of the old depot (src/raid/depotRoad.js, as a look reference): a 3 x 3 m tile holding two 3 m x 1.5 m slabs laid
# crosswise, U (x) across the road and V (y) along it. Seams straddle the tile edges and the middle so the road repeats along its
# length. Two tyre-grime bands, two square lifting pockets per slab with a rusty rebar loop and rust bleeding out, chipped seams
# and corners, aggregate showing, cracks, soft oil stains, moss in the seams. All of that but the pockets and the grime is damage.
static func depot_slab_road(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var half := n / 2
	var nz := Ps1Draw.noise(n, seed + 1, 30.0, 3)
	var fine := Ps1Draw.noise(n, seed + 2, 2.0, 1)
	var agg := Ps1Draw.noise(n, seed + 3, 2.5, 1)
	var chip := Ps1Draw.noise(n, seed + 4, 3.0, 2)
	var oil := Ps1Draw.noise(n, seed + 5, 18.0, 3)
	var moss := Ps1Draw.noise(n, seed + 6, 5.0, 2)
	var crk := _cracks(n, seed + 7, int(round(3.0 * wear)), 20, 45, 0.03)
	var f := Ps1Draw.field(n)
	for y in n:
		var slab := ((y + 2) / half) % 2
		var v := (y + 2) % half
		for x in n:
			var i := y * n + x
			var u := (x + 2) % n
			var s := 3.0 + (nz[i] - 0.5) * 0.9 + (fine[i] - 0.5) * 0.6
			var gr := 0.0
			for c in [0.27, 0.73]:
				gr = maxf(gr, 1.0 - absf(x - c * n) / (0.1 * n))
			s -= maxf(gr, 0.0) * (0.5 + nz[i] * 0.8)
			if Ps1Metal.hit(agg[i], 0.8, wear):
				s = 1.8 if fine[i] > 0.5 else 4.0
			var near := u < 8 or v < 8
			if near and Ps1Metal.hit(chip[i], 0.66, wear):
				s = 1.0 + chip[i]
			elif u < 12 and v < 12 and Ps1Metal.hit(chip[i], 0.55, wear):
				s = 1.0
			var o := Ps1Metal.soft(oil[i], 0.6, 0.82, wear)
			if o > 0.0:
				s = lerpf(s, 1.0 if o > 0.4 else 2.0, minf(1.0, o * 2.0))
				if o > 0.8:
					s = lerpf(1.0, 0.0, (o - 0.8) * 3.0)
			if u < 4 or v < 4:
				s = 1.0 if (u == 1 or u == 2 or v == 1 or v == 2) else 2.0
				if Ps1Metal.hit(moss[i], 0.6, wear):
					s = 7.0 + (1.0 if fine[i] > 0.6 else 0.0)
			# Lifting pockets (two per slab) with a rebar loop; the rust runs further down on a worn road.
			for pc in [0.13, 0.87]:
				var dx := x - int(pc * n)
				var dy := y - (slab * half + 31)
				if absi(dx) <= 4 and absi(dy) <= 4:
					s = 1.0 if maxi(absi(dx), absi(dy)) == 4 else 0.0
					var r := Vector2(dx, dy).length()
					if r >= 2.0 and r <= 3.2:
						s = 5.0
				elif absi(dx) <= 3 and dy > 4 and dy <= 4 + int(3.0 + 7.0 * wear) and fine[i] > 0.3:
					s = 5.0 + fine[i]
			if crk[i] > 0.0 and u > 3 and v > 3:
				s = 1.0
			f[i] = s
	return f
