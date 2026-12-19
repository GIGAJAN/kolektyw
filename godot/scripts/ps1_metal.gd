# Recipes of the PS1 pack, metal and windows (#472, docs/PS1_TEXTURES.md). Same idea as ps1_walls.gd: each returns a field of
# palette indexes (see the palette comment above each recipe). The base pattern is drawn first; every kind of damage (chips,
# rust, pits, grime, broken panes) is a threshold on its own noise field and goes through hit() / soft(), so one `wear` float
# (1.0 = as baked) scales only the damage and never the pattern.
class_name Ps1Metal
extends RefCounted

const WEAR_KINDS := ["steel_door_green", "sheet_rust", "sheet_checker", "sheet_galvanized", "window_steel_grid", "glass_block"]

static func make(kind: String, n: int, seed: int, wear: float) -> PackedFloat32Array:
	match kind:
		"steel_door_green": return steel_door_green(n, seed, wear)
		"sheet_rust": return sheet_rust(n, seed, wear)
		"sheet_checker": return sheet_checker(n, seed, wear)
		"sheet_galvanized": return sheet_galvanized(n, seed, wear)
		"window_steel_grid": return window_steel_grid(n, seed, wear)
		"glass_block": return glass_block(n, seed, wear)
	push_error("Ps1Metal: unknown kind %s" % kind)
	return Ps1Draw.field(n)

# True where a damage noise value `v` (0..1) is above `thr`; a bigger `wear` lowers the threshold, so there is more damage.
static func hit(v: float, thr: float, wear: float) -> bool:
	return v > 1.0 - (1.0 - thr) * wear

# A soft 0..1 damage strength between `lo` and `hi`, scaled by wear.
static func soft(v: float, lo: float, hi: float, wear: float) -> float:
	return clampf(smoothstep(lo, hi, v) * wear, 0.0, 1.0)

# Palette: 0 STEEL_DARK, 1 OIL_GREEN_DARK, 2 OIL_GREEN_LIGHT, 3 PAINT_GREEN_FADED, 4 RUST, 5 RUST_BRIGHT, 6 FENCE_GREY (primer).
# A 1.5 m door sheet: brush-streaked green paint, stiffener seams every 64 px with rivets, chipped to primer and rust.
static func steel_door_green(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var base := Ps1Draw.noise(n, seed + 1, 24.0, 2)
	var chip := Ps1Draw.noise(n, seed + 2, 9.0, 3)
	var rustn := Ps1Draw.noise(n, seed + 3, 16.0, 2)
	var drip := _drips(n, seed + 4, int(round(6.0 * wear)))
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var v := 1.3 + base[i] * 1.2 + (Ps1Draw.hash01(x, 0, seed) - 0.5) * 0.5
			var sx := (x + 32) % 64 # seams away from the tile edge, so it tiles without a visible seam
			var sy := (y + 32) % 64
			if sx == 0 or sy == 0:
				v = 1.0
			elif sx == 1 or sy == 1:
				v = 3.0
			if (sx % 16 == 8 and sy >= 5 and sy <= 6) or (sy % 16 == 8 and sx >= 5 and sx <= 6):
				v = 3.0 if (sx % 2 == 1 or sy % 2 == 1) else 1.0
			if hit(chip[i], 0.75, wear):
				v = 4.0 + (rustn[i] - 0.4) * 2.0 if rustn[i] > 0.45 else 6.0
			elif hit(chip[i], 0.72, wear):
				v = 1.0
			elif drip[i] > 0.5 and rustn[i] > 0.4:
				v = 4.0 + (rustn[i] - 0.4)
			f[i] = v
	return f

static func _drips(n: int, seed: int, count: int) -> PackedFloat32Array:
	var d := Ps1Draw.field(n)
	var rng := Ps1Draw.rng_for(seed)
	for k in count:
		Ps1Draw.vstreak(d, n, rng.randi_range(0, n - 1), rng.randi_range(0, n - 1), rng.randi_range(10, 30), 1, 1.0, rng)
	return d

# Palette: 0 STEEL_DARK, 1 RUST, 2 OXIDE_RED, 3 RUST_BRIGHT, 4 FENCE_GREY (bare steel).
# Flat rusty sheet: blotchy rust, run-down streaks, pits, a few bare-steel scrapes.
static func sheet_rust(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 20.0, 3)
	var pit := Ps1Draw.noise(n, seed + 2, 2.5, 1)
	var bare := Ps1Draw.noise(n, seed + 3, 7.0, 2)
	var drip := _drips(n, seed + 4, int(round(8.0 * wear)))
	var f := Ps1Draw.field(n)
	for i in n * n:
		var v := 1.0 + nz[i] * 2.2 - drip[i] * 0.7
		if hit(pit[i], 0.88, wear):
			v = 0.0
		elif hit(bare[i], 0.9, wear):
			v = 4.0
		f[i] = v
	return f

# Palette: 0 STEEL_DARK, 1 ETERNIT_DARK, 2 ETERNIT, 3 ALUMINIUM, 4 ALUMINIUM_LIGHT.
# Tread plate: 16 px cells with a lug that turns 90 degrees from cell to cell; ridges worn shiny, grooves full of dirt.
static func sheet_checker(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var worn := Ps1Draw.noise(n, seed + 1, 12.0, 2)
	var dirt := Ps1Draw.noise(n, seed + 2, 5.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var du := float(x % 16) - 7.5
			var dv := float(y % 16) - 7.5
			if ((x / 16) + (y / 16)) % 2 == 1:
				var t := du
				du = dv
				dv = t
			var d := (du / 6.2) * (du / 6.2) + (dv / 2.3) * (dv / 2.3)
			var v := 1.5
			if d < 1.0:
				v = 2.0 + (1.0 - d) * 1.2 - (0.3 if du + dv > 1.0 else 0.0)
				v += soft(worn[i], 0.5, 0.7, wear) * 1.2
			elif hit(dirt[i], 0.55, wear):
				v = 0.5 if dirt[i] > 0.7 else 1.0
			f[i] = v
	return f

# Palette: 0 ETERNIT_DARK, 1 ETERNIT, 2 ETERNIT_LIGHT, 3 CONCRETE_LIGHT, 4 WHITEWASH_LIGHT (white zinc oxide), 5 RUST_BRIGHT.
# Galvanised sheet: crystal "spangles" (a jittered 8 px grid, each cell its own shade), white oxide blooms, a few rust spots.
static func sheet_galvanized(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var cs := 8 if wear > 0.0 else 4  # calm tile (#601): a finer grain, so no 0.4 m blotch of it repeats
	var g := n / cs
	var oxide := Ps1Draw.noise(n, seed + 1, 14.0, 2)
	var rustn := Ps1Draw.noise(n, seed + 2, 4.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var best := 1.0e9
			var cell := Vector2i.ZERO
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var cx := x / cs + ox
					var cy := y / cs + oy
					var px := cx * float(cs) + Ps1Draw.hash01(posmod(cx, g), posmod(cy, g), seed) * float(cs)
					var py := cy * float(cs) + Ps1Draw.hash01(posmod(cx, g), posmod(cy, g), seed + 5) * float(cs)
					var dd := (x + 0.5 - px) * (x + 0.5 - px) + (y + 0.5 - py) * (y + 0.5 - py)
					if dd < best:
						best = dd
						cell = Vector2i(posmod(cx, g), posmod(cy, g))
			var i := y * n + x
			if wear <= 0.0:  # calm tile (#588, #601): only the fine crystal grain, two close shades; blooms and big dark spangles are laid out by the wear shader (a baked blotch repeats every 0.8 m)
				f[i] = 1.2 + Ps1Draw.hash01(cell.x, cell.y, seed + 9) * 0.8
				continue
			var v := 0.8 + Ps1Draw.hash01(cell.x, cell.y, seed + 9) * 2.0
			v += oxide[i] * 0.4
			v += soft(oxide[i], 0.58, 0.75, wear) * 1.6
			if hit(rustn[i], 0.8, wear):
				v = 5.0 if rustn[i] > 0.86 else 1.0
			f[i] = v
	return f

# Palette: 0 COAL, 1 STEEL_DARK, 2 GLASS_DIRTY, 3 LOCO_GREEN, 4 TILE_GREEN_GREY, 5 RUST, 6 WOOD, 7 FENCE_GREY, 8 WOOD_DARK.
# Industrial window, 4x4 panes of 32 px in a steel grid. Opaque dirty grey-green glass, some panes broken (a black hole with
# jagged edges), some patched with boards. Which pane is damaged is a hash, thresholds scale with wear.
static func window_steel_grid(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var dirt := Ps1Draw.noise(n, seed + 1, 12.0, 3)
	var rustn := Ps1Draw.noise(n, seed + 2, 10.0, 2)
	var jag := Ps1Draw.noise(n, seed + 3, 4.0, 2)
	var f := Ps1Draw.field(n)
	var broke_t := 0.07 * wear
	var patch_t := broke_t + 0.09 * wear
	for y in n:
		for x in n:
			var i := y * n + x
			var sx := x % 32
			var sy := y % 32
			if sx < 3 or sy < 3:
				var v := 1.0
				if sx == 0 or sy == 0:
					v = 7.0 if (sx < 2 and sy < 2) or sx == 0 and sy % 2 == 0 else 1.0
				if hit(rustn[i], 0.6, wear):
					v = 5.0
				f[i] = v
				continue
			var pi := x / 32
			var pj := y / 32
			var h := Ps1Draw.hash01(pi, pj, seed)
			var lx := sx - 3
			var ly := sy - 3
			var glass := 2.0 + dirt[i] * 1.5
			if (lx + ly) % 14 < 2 and lx > 3:
				glass += 0.7
			if h < broke_t:
				# Irregular hole: the radius changes with the angle (10 sectors, blended), so glass shards stay in the corners.
				var off := Vector2(lx - 14.5 + (Ps1Draw.hash01(pi, pj, seed + 8) - 0.5) * 6.0, ly - 14.5 + (Ps1Draw.hash01(pi, pj, seed + 9) - 0.5) * 6.0)
				var a := (atan2(off.y, off.x) + PI) / TAU * 10.0
				var s0 := int(a) % 10
				var r0 := 4.0 + Ps1Draw.hash01(pi * 10 + s0, pj, seed + 6) * 13.0
				var r1 := 4.0 + Ps1Draw.hash01(pi * 10 + (s0 + 1) % 10, pj, seed + 6) * 13.0
				var d := off.length() - lerpf(r0, r1, a - floorf(a)) - (jag[i] - 0.5) * 3.0
				if d < 0.0:
					glass = 0.0
				elif d < 1.5:
					glass = 4.0
			elif h < patch_t:
				glass = 8.0 if ly % 7 == 0 else 6.0
				if (lx == 2 or lx == 26) and (ly == 3 or ly == 17):
					glass = 1.0
			f[i] = glass
	return f

# Palette: 0 CONCRETE_DARK, 1 CONCRETE (mortar), 2 GLASS_DIRTY, 3 LOCO_GREEN, 4 TILE_GREEN_GREY, 5 ETERNIT_LIGHT.
# Glass blocks (luksfery): 4x4 blocks of 16 px (20 cm each at 0.8 m a tile), 2 px mortar, wavy greenish glass, grime, cracks.
static func glass_block(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var grime := Ps1Draw.noise(n, seed + 1, 10.0, 3)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var sx := x % 16
			var sy := y % 16
			var bx := x / 16
			var by := y / 16
			var v := 0.0
			if sx < 2 or sy < 2:
				v = 1.0 - (0.6 if sx == 0 or sy == 0 else 0.0)
				v = maxf(v - soft(grime[i], 0.55, 0.75, wear), 0.0)
			else:
				var lx := sx - 2
				var ly := sy - 2
				var b := Ps1Draw.hash01(bx, by, seed)
				var w := sin(lx * 0.55 + sin(ly * 0.45 + b * 6.0) * 1.7 + b * 5.0) * 0.5 + 0.5
				v = 2.2 + w * 1.8
				if lx == 0 or ly == 0 or lx == 13 or ly == 13:
					v = 2.0
				elif lx >= 2 and lx <= 3 and ly >= 2 and ly <= 3:
					v = 5.0
				v = maxf(v - soft(grime[i], 0.55, 0.8, wear) * 1.2, 2.0)
				if Ps1Draw.hash01(bx, by, seed + 3) < 0.1 * wear and absi(lx - ly + int(b * 6.0) - 3) < 1:
					v = 5.0
			f[i] = v
	return f
