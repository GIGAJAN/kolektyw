# Recipes of PS1 pack stage 3, soot and chimney (#475 stage B, docs/PS1_TEXTURES.md): sooty chimney brick, plaster under a smoke
# outlet, a campfire-blackened ceiling, a steel stack, boiler-house slag. Same rules as the other recipes: a base pattern, damage as
# a threshold on its own noise so `wear` scales only the damage; countable things come from one fixed random stream and only the
# first n are drawn, so light / base / heavy share their spots.
class_name Ps1Smoke
extends RefCounted

const WEAR_KINDS := ["chimney_brick_sooty", "plaster_soot_streaks", "ceiling_soot", "chimney_steel", "slag_ash"]

static func make(kind: String, n: int, seed: int, wear: float) -> PackedFloat32Array:
	match kind:
		"chimney_brick_sooty": return chimney_brick_sooty(n, seed, wear)
		"plaster_soot_streaks": return plaster_soot_streaks(n, seed, wear)
		"ceiling_soot": return ceiling_soot(n, seed, wear)
		"chimney_steel": return chimney_steel(n, seed, wear)
		"slag_ash": return slag_ash(n, seed, wear)
	push_error("Ps1Smoke: unknown kind %s" % kind)
	return Ps1Draw.field(n)

# Palette: 0 FELT_BLACK, 1 SOOT, 2 BRICK_SOOT, 3 BRICK_DARK, 4 CONCRETE_DARK (mortar), 5 ASPHALT (glossy edge of a creosote run).
# Chimney brick 1.04 m, much darker than brick_red_sooty: bricks run from soot-black through burnt brown to dark brick, mortar
# stays a dim grey where the soot hasn't covered it, creosote runs (dark brown-black, glossy edge) come down from the top.
# Damage: heavier soot, more runs, more chipped bricks.
static func chimney_brick_sooty(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var L := Ps1Walls._bricks(n, seed, 32, 8, 2, 2, 0.1 * wear)
	var tone: PackedFloat32Array = L[0]
	var kind: PackedFloat32Array = L[1]
	var soot := Ps1Draw.noise(n, seed + 1, 40.0, 3)
	var rng := Ps1Draw.rng_for(seed + 2)
	var want := Ps1Walls._n(6, wear, 1.2)
	var runs := Ps1Draw.field(n)
	for k in 14:
		Ps1Draw.vstreak(runs, n, rng.randi_range(0, n - 1), rng.randi_range(0, n - 1), rng.randi_range(20, 56), 3, 1.0, rng, 0.35, k < want)
	var sh := (wear - 1.0) * 0.2
	var f := Ps1Draw.field(n)
	for i in n * n:
		var s := smoothstep(0.38 - sh, 0.72 - sh, soot[i])
		if kind[i] == 0.0:
			f[i] = maxf(1.45 + tone[i] * 1.8 - s * 1.5, 1.0)
		elif kind[i] == 1.0:
			f[i] = 1.0 if s > 0.55 else 4.0 - s * 2.0
		else:
			f[i] = 3.0
		if runs[i] > 0.0:
			f[i] = 0.0
	# glossy lit edge: the pixel left of each run
	for y in n:
		for x in n:
			if runs[Ps1Draw.at(n, x + 1, y)] > 0.0 and runs[y * n + x] == 0.0 and f[y * n + x] > 1.0:
				f[y * n + x] = 5.0 if kind[y * n + x] != 1.0 else 2.0
	return f

# Palette: 0 SOOT, 1 CONCRETE_DARK, 2 FENCE_GREY, 3 WHITEWASH_DARK, 4 PLASTER, 5 WHITEWASH_LIGHT.
# Plaster 2 m under a smoke outlet (anchored, seamlessY false: row 0 is the top, under the outlet): wide soot tongues hang from the
# top and thin out downwards, pale plaster between. Damage: tongues grow longer and wider, more of them.
static func plaster_soot_streaks(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 20.0, 2)
	var edge := Ps1Draw.noise(n, seed + 2, 6.0, 2)
	var f := Ps1Draw.field(n)
	for i in n * n:
		f[i] = 4.0 + (nz[i] - 0.5) * 1.4
	var rng := Ps1Draw.rng_for(seed + 3)
	var want := Ps1Walls._n(5, wear, 1.2)
	var grow := 0.85 + minf(wear, 1.9) * 0.15
	for k in 9:
		var cx := rng.randf_range(0.0, n)
		var w := rng.randf_range(11.0, 22.0)
		var ln := rng.randf_range(54.0, 108.0)
		var wob := rng.randf_range(0.0, TAU)
		if k >= want:
			continue
		ln *= grow
		for y in n:
			var t := float(y) / ln
			if t >= 1.0:
				break
			var half := w * 0.5 * grow * (1.0 - t * 0.8)
			var mid := cx + sin(float(y) * 0.07 + wob) * 3.0
			for x in range(int(mid - half) - 2, int(mid + half) + 3):
				var i := Ps1Draw.at(n, x, y)
				var d := absf(x + 0.5 - mid) / half + (edge[i] - 0.5) * 0.5
				if d < 1.0:
					var dark := (1.0 - t) * (1.0 - d * 0.5)
					f[i] = minf(f[i], 4.0 - dark * 4.0)
	for y in 10:  # the smoke outlet itself blackens the very top
		for x in n:
			var i := y * n + x
			f[i] = minf(f[i], 0.6 + float(y) * 0.5 + (edge[i] - 0.5) * 1.2)
	return f

# Palette: 0 SOOT, 1 CONCRETE_DARK, 2 FENCE_GREY, 3 CONCRETE.
# Concrete ceiling 2 m blackened by campfires: big soft soot clouds in stepped shades (CONCRETE_DARK mostly, SOOT only in the cores),
# a few cleaner patches of pale concrete between. Damage: the clouds spread and darken.
static func ceiling_soot(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var cloud := Ps1Draw.noise(n, seed + 1, 56.0, 3)
	var grain := Ps1Draw.noise(n, seed + 2, 3.0, 1)
	var clean := Ps1Draw.noise(n, seed + 3, 30.0, 2)
	var f := Ps1Draw.field(n)
	var sh := (wear - 1.0) * 0.18
	for i in n * n:
		var s := smoothstep(0.38 - sh, 0.78 - sh, cloud[i])
		if clean[i] > 0.7:
			s *= 0.2
		var v := 2.9 - s * 2.6 + (grain[i] - 0.5) * 0.3
		f[i] = maxf(v, 0.0) if s > 0.93 else maxf(v, 1.0)
	return f

# Palette: 0 SOOT, 1 STEEL_DARK, 2 RUST, 3 RUST_BRIGHT, 4 FENCE_GREY.
# Steel chimney sheet 1 m: two horizontal ring seams with rivet rows, soot darkening, rust runs down from the seams.
# Damage: more soot-free rust, more and longer runs.
static func chimney_steel(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 22.0, 2)
	var rn := Ps1Draw.noise(n, seed + 2, 10.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var s := 1.0 + (nz[i] - 0.5) * 0.9
			if Ps1Metal.hit(rn[i], 0.7, wear):
				s = 2.0 + (0.9 if rn[i] > 0.88 else 0.0)
			elif nz[i] < 0.38:
				s = 0.4
			f[i] = s
	var seams := [16, 48]
	for sy in seams:
		for x in n:
			f[Ps1Draw.at(n, x, sy - 1)] = 0.0
			f[Ps1Draw.at(n, x, sy)] = 4.0 if f[Ps1Draw.at(n, x, sy)] < 2.0 else 3.0
			f[Ps1Draw.at(n, x, sy + 1)] = 1.0
	var rng := Ps1Draw.rng_for(seed + 3)
	var want := Ps1Walls._n(5, wear, 1.4)
	var m := Ps1Draw.field(n)
	for k in 12:
		Ps1Draw.vstreak(m, n, rng.randi_range(0, n - 1), rng.randi_range(0, 1) * 32 + 18, rng.randi_range(10, 28), 2, 1.0, rng, 0.25, k < want)
	for i in n * n:
		if m[i] > 0.0 and f[i] > 0.9:
			f[i] = 3.0 if m[i] > 0.8 else 2.0
	for sy in seams:  # rivet heads every 8 px: a pale dot with a shadow
		for x in range(4, n, 8):
			f[Ps1Draw.at(n, x, sy + 3)] = 4.0
			f[Ps1Draw.at(n, x + 1, sy + 4)] = 0.0
	return f

# Palette: 0 SOOT, 1 FELT_GREY, 2 ASPHALT, 3 CONCRETE_DARK, 4 FENCE_GREY, 5 RUST, 6 RUST_BRIGHT.
# Boiler-house ground 1 m: grey ash with big dark porous slag lumps (soot, felt grey, asphalt shades), a few burnt rusty-orange
# pieces. Damage: more and bigger lumps.
static func slag_ash(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var c := Ps1Ground.cells(n, 5, seed + 1)
	var id: PackedFloat32Array = c["id"]
	var f1: PackedFloat32Array = c["f1"]
	var f2: PackedFloat32Array = c["f2"]
	var ash := Ps1Draw.noise(n, seed + 2, 18.0, 2)
	var por := Ps1Draw.noise(n, seed + 3, 3.0, 1)
	var f := Ps1Draw.field(n)
	var lump_lim := 0.4 + (wear - 1.0) * 0.12
	var burnt_lim := 1.0 - 0.1 * wear
	for i in n * n:
		var v := 3.5 + (ash[i] - 0.5) * 1.2
		if id[i] < lump_lim and f2[i] - f1[i] > 0.7:
			v = 0.3 + id[i] / lump_lim * 1.8
			if por[i] > 0.78:
				v = 0.0  # a pore
		elif id[i] > burnt_lim and f2[i] - f1[i] > 0.7:
			v = 5.0 + (1.0 if por[i] > 0.6 else 0.0)
		f[i] = v
	return f
