# Recipes of PS1 pack stage 2d (#472, docs/PS1_TEXTURES.md): surfaces taken from our own maps (old depot, new depot, cellar).
# Same rules as the other recipes: a base pattern, then damage as a threshold on its own noise so `wear` scales only the damage;
# counted items (cracks, streaks, pebbles) draw the first n from one random stream, so light / base / heavy share their spots.
class_name Ps1Places
extends RefCounted

const WEAR_KINDS := ["depot_yard_plaza", "earth_trodden", "grass_autumn_dark", "gravel_track", "ditch_water", "wagon_boards_rust",
	"planks_door", "asphalt_worn_grey", "platform_slab", "tiles_greygreen", "cellar_painted_wall", "ceiling_slab"]

static func make(kind: String, n: int, seed: int, wear: float) -> PackedFloat32Array:
	match kind:
		"depot_yard_plaza": return depot_yard_plaza(n, seed, wear)
		"earth_trodden": return earth_trodden(n, seed, wear)
		"grass_autumn_dark": return grass_autumn_dark(n, seed, wear)
		"gravel_track": return gravel_track(n, seed, wear)
		"ditch_water": return ditch_water(n, seed, wear)
		"wagon_boards_rust": return wagon_boards_rust(n, seed, wear)
		"planks_door": return planks_door(n, seed, wear)
		"asphalt_worn_grey": return asphalt_worn_grey(n, seed, wear)
		"platform_slab": return platform_slab(n, seed, wear)
		"tiles_greygreen": return tiles_greygreen(n, seed, wear)
		"cellar_painted_wall": return cellar_painted_wall(n, seed, wear)
		"ceiling_slab": return ceiling_slab(n, seed, wear)
	push_error("Ps1Places: unknown kind %s" % kind)
	return Ps1Draw.field(n)

# `count` wobbly 1 px vertical streaks (rust, rot splits, leaks), the first ones the same whatever the count.
static func _streaks(n: int, seed: int, count: int, len0: int, len1: int) -> PackedFloat32Array:
	var d := Ps1Draw.field(n)
	var rng := Ps1Draw.rng_for(seed)
	for k in count:
		Ps1Draw.vstreak(d, n, rng.randi_range(0, n - 1), rng.randi_range(0, n - 1), rng.randi_range(len0, len1), 1, 1.0, rng)
	return d

# Round pebbles / stones: `count` discs of radius r0..r1.
static func _discs(n: int, seed: int, count: int, r0: float, r1: float) -> PackedFloat32Array:
	var d := Ps1Draw.field(n)
	var rng := Ps1Draw.rng_for(seed)
	for k in count:
		Ps1Draw.dab(d, n, rng.randf() * n, rng.randf() * n, rng.randf_range(r0, r1), 1.0)
	return d

# Palette: 0 ASPHALT, 1 CONCRETE_DARK, 2 FENCE_GREY, 3 CONCRETE, 4 CONCRETE_LIGHT, 5 DIRT, 6 MUD, 7 RUST, 8 RUST_BRIGHT.
# The goods-yard plaza: slabs 3 x 6 m laid like brickwork (rows 3 m, every other row shifted by half a slab), two tyre-grime bands,
# a lifting pocket near each slab end, and (damage) chips, cracks and the concrete worn away to trodden earth in patches.
static func depot_yard_plaza(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var half := n / 2
	var nz := Ps1Draw.noise(n, seed + 1, 30.0, 3)
	var fine := Ps1Draw.noise(n, seed + 2, 2.5, 1)
	var earth := Ps1Draw.noise(n, seed + 3, 28.0, 3)
	var chip := Ps1Draw.noise(n, seed + 4, 4.0, 2)
	var crk := Ps1Ground._cracks(n, seed + 5, int(round(3.0 * wear)), 20, 45, 0.03)
	var f := Ps1Draw.field(n)
	for y in n:
		var row := ((y + 2) / half) % 2
		var v := (y + 2) % half
		for x in n:
			var i := y * n + x
			var u := (x + 2 + row * half) % n
			var s := 2.2 + (Ps1Draw.hash01(row, 3, seed) - 0.5) * 0.5 + (nz[i] - 0.5) * 0.9 + (fine[i] - 0.5) * 0.5
			for c in [20.0, 42.0]:
				s -= maxf(0.0, 1.0 - absf(v - c) / 6.0) * (0.5 + nz[i] * 0.7)
			if (u < 9 or v < 9) and Ps1Metal.hit(chip[i], 0.62, wear):
				s = 1.0 + chip[i]
			if u < 4 or v < 4:
				s = 1.0 if (u == 1 or u == 2 or v == 1 or v == 2) else 2.0
			for pc in [16, 112]:
				var dx: int = u - pc
				var dy: int = v - 32
				if absi(dx) <= 4 and absi(dy) <= 4:
					s = 1.0 if maxi(absi(dx), absi(dy)) == 4 else 0.0
					var r := Vector2(dx, dy).length()
					if r >= 2.0 and r <= 3.2:
						s = 7.0
			if crk[i] > 0.0 and u > 3 and v > 3:
				s = 1.0
			var e := Ps1Metal.soft(earth[i], 0.62, 0.85, wear)
			if e > 0.35:
				s = 5.0
			f[i] = s
	return f

# Palette: 0 MUD, 1 WOOD_DARK, 2 DIRT, 3 STRAW, 4 CONCRETE_DARK, 5 GRASS_DULL.
# Bare trodden earth: big calm tone areas, a smoother darker compacted band down the middle (along V), small pebbles,
# (damage) wet patches and grass tufts at the edges only.
static func earth_trodden(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 40.0, 2)
	var fine := Ps1Draw.noise(n, seed + 2, 3.0, 1)
	var wet := Ps1Draw.noise(n, seed + 3, 16.0, 2)
	var tuft := Ps1Draw.noise(n, seed + 4, 6.0, 2)
	var peb := _discs(n, seed + 5, int(round(6.0 * wear)), 1.0, 1.7)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var dc := absf(x - n * 0.5)
			var band := clampf(1.0 - dc / (0.28 * n), 0.0, 1.0)
			# whole tones only (no fractions, so Bayer never fires): DIRT, with a noisy-edged darker band and a few darker drifts
			var s := 2.0
			if band * 0.75 + (fine[i] - 0.5) * 0.5 > 0.45 or nz[i] < 0.12:
				s = 1.0
			if Ps1Metal.soft(wet[i], 0.74, 0.92, wear) > 0.6:
				s = 1.0
			if dc > 0.34 * n and Ps1Metal.hit(tuft[i], 0.8, wear):
				s = 5.0
			if peb[i] > 0.0:
				s = 4.0
			f[i] = s
	return f

# Palette: 0 GRASS_DARK, 1 GRASS_DULL, 2 GRASS_LIGHT, 3 STRAW, 4 DIRT, 5 WOOD_DARK.
# Short vertical blade strokes (1 x 4 px) in three close dark greens over soft big tone drifts, a little dry straw;
# (damage) a few bald dirt patches whose edges break up into scattered dirt pixels.
static func grass_autumn_dark(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 24.0, 2)
	var straw := Ps1Draw.noise(n, seed + 3, 10.0, 2)
	var bald := Ps1Draw.noise(n, seed + 4, 18.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var off := int(Ps1Draw.hash01(x, 99, seed) * 4.0)
			var k := posmod((y + off) / 4, n / 4)
			var v := Ps1Draw.hash01(x, k, seed)
			var s := 0.3 + v * 1.4 + (nz[i] - 0.5) * 0.4
			if v > 0.97 and straw[i] > 0.6:
				s = 3.0
			var b := Ps1Metal.soft(bald[i], 0.62, 0.9, wear)
			if b > 0.7 or (b > 0.1 and Ps1Draw.hash01(x, y, seed + 7) < b):
				s = 4.0
			f[i] = s
	return f

# Palette: 0 ASPHALT, 1 BALLAST, 2 CONCRETE_DARK, 3 ETERNIT_DARK, 4 FENCE_GREY, 5 DIRT, 6 MOSS.
# Fine grey gravel (2 px grains) along the tracks and the road: calmer than ballast; (damage) dirt washed in, moss tufts.
static func gravel_track(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 20.0, 2)
	var dirt := Ps1Draw.noise(n, seed + 2, 16.0, 2)
	var moss := Ps1Draw.noise(n, seed + 3, 7.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var g := Ps1Draw.hash01(x / 2, y / 2, seed)
			var s := 1.2 + g * 1.8 * 0.6 + nz[i] * 1.2
			if g > 0.92:
				s = 4.0
			if Ps1Metal.soft(dirt[i], 0.62, 0.85, wear) > 0.3:
				s = 5.0
			if Ps1Metal.hit(moss[i], 0.82, wear):
				s = 6.0
			f[i] = s
	return f

# Palette: 0 DITCH_WATER, 1 MUD, 2 GRASS_DARK, 3 MOSS, 4 MOSS_LIGHT, 5 WOOD_DARK, 6 STRAW, 7 DIRT, 8 GLASS_DIRTY.
# Still dark murky water, a faint brown tint, two or three pale reflection streaks, small dull olive duckweed rafts gathered on
# one side (the bank), a few dry rush stems; (damage) more duckweed and silt.
static func ditch_water(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 22.0, 2)
	var weed := Ps1Draw.noise(n, seed + 2, 7.0, 3)
	var fine := Ps1Draw.noise(n, seed + 3, 2.5, 1)
	var silt := Ps1Draw.noise(n, seed + 4, 18.0, 2)
	var reed := _streaks(n, seed + 5, int(round(4.0 * wear)), 8, 13)
	var f := Ps1Draw.field(n)
	for y in n:
		var bank := 0.5 + 0.5 * cos(TAU * (float(y) / n - 0.2))
		for x in n:
			var i := y * n + x
			var s := nz[i] * 0.8
			if Ps1Metal.soft(silt[i], 0.65, 0.88, wear) > 0.3:
				s = 1.0
			if Ps1Metal.hit(weed[i] * 0.6 + bank * 0.4, 0.78, wear) and fine[i] < 0.8:
				s = 2.0 + fine[i] * 1.0
			f[i] = clampf(s, 0.0, 7.0)
	var rng := Ps1Draw.rng_for(seed + 6)
	for k in 3:
		var sx := rng.randi_range(0, n - 1)
		var sy := rng.randi_range(0, n - 1)
		for j in rng.randi_range(10, 18):
			var ii := Ps1Draw.at(n, sx + j, sy)
			if f[ii] < 1.5:
				f[ii] = 8.0
	for i in n * n:
		if reed[i] > 0.0:
			f[i] = 6.0 if reed[i] > 0.7 else 5.0
	return f

# Palette: 0 WOOD_DARK, 1 OXIDE_RED, 2 RUST, 3 RUST_BRIGHT, 4 WOOD, 5 CONCRETE_DARK, 6 STEEL_DARK.
# Side of a rusty boxcar: vertical planks 12 cm, two dark horizontal ribs with bolts, (damage) paint flaked to bare wood, rust streaks.
static func wagon_boards_rust(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 20.0, 3)
	var fine := Ps1Draw.noise(n, seed + 2, 2.5, 1)
	var chip := Ps1Draw.noise(n, seed + 3, 7.0, 3)
	var st := _streaks(n, seed + 4, int(round(6.0 * wear)), 18, 40)
	var f := Ps1Draw.field(n)
	for y in n:
		var rib := (y + 3) % 64
		for x in n:
			var i := y * n + x
			var px := (x + 1) % 16
			var pid := ((x + 1) / 16) % 8
			var s := 2.0 + (Ps1Draw.hash01(pid, 1, seed) - 0.5) * 0.8 + (nz[i] - 0.5) * 1.1 + (fine[i] - 0.5) * 0.3
			if Ps1Metal.hit(chip[i], 0.78, wear):
				s = 4.0 if fine[i] > 0.4 else 0.0
			if st[i] > 0.0:
				s = 3.0 if st[i] > 0.6 else 1.0
			if rib < 6:
				s = 0.0 if rib > 0 and rib < 5 else 1.0
				if x % 16 == 8 and rib == 2:
					s = 6.0
			if px < 2:
				s = 0.0 if px == 0 else 6.0
			f[i] = s
	return f

# Palette: 0 PANEL_DARK, 1 WOOD_DARK, 2 WOOD, 3 VARNISH, 4 FENCE_GREY, 5 RUST.
# Vertical plank door / kennel / boarded window: 8 planks of 12 cm with dark gaps, fixed knots, nail heads at two rows,
# (damage) rotten dark patches and long splits.
static func planks_door(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 18.0, 3)
	var rot := Ps1Draw.noise(n, seed + 2, 14.0, 3)
	var st := _streaks(n, seed + 3, int(round(5.0 * wear)), 20, 50)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var pid := ((x + 1) / 16) % 8
			var s := 1.7 + (Ps1Draw.hash01(pid, 1, seed) - 0.5) * 0.8 + (Ps1Draw.hash01(x, 0, seed) - 0.5) * 0.5 + (nz[i] - 0.5) * 0.7
			s -= Ps1Metal.soft(rot[i], 0.6, 0.85, wear) * 1.2
			f[i] = s
	for pid in 8:
		if Ps1Draw.hash01(pid, 7, seed) > 0.5:
			var cx := pid * 16 + 8 - 1 + (pid * 3) % 3 - 1
			var cy := int(Ps1Draw.hash01(pid, 8, seed) * n)
			for dy in range(-6, 7):
				for dx in range(-3, 4):
					var r := Vector2(dx / 3.0, dy / 6.0).length()
					if r <= 1.0:
						f[Ps1Draw.at(n, cx + dx, cy + dy)] = 1.0 if r < 0.55 else 3.0
		for ny in [20, 84]:
			for k in 4:
				f[Ps1Draw.at(n, pid * 16 + 7 + (k & 1), ny + (k >> 1))] = 4.0
			f[Ps1Draw.at(n, pid * 16 + 7, ny + 2)] = 5.0
	for y in n:
		for x in n:
			var i := y * n + x
			var px := (x + 1) % 16
			if px < 2:
				f[i] = 0.0
			elif st[i] > 0.0:
				f[i] = 0.0
	return f

# Palette: 0 TAR, 1 ASPHALT, 2 CONCRETE_DARK, 3 ETERNIT_DARK, 4 FENCE_GREY, 5 DIRT.
# Faded dusty grey asphalt of the new depot's roads: never black, dust drifts, a little loose grit, (damage) cracks and dirt.
static func asphalt_worn_grey(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 30.0, 3)
	var dust := Ps1Draw.noise(n, seed + 2, 20.0, 3)
	var agg := Ps1Draw.noise(n, seed + 3, 2.5, 1)
	var dirt := Ps1Draw.noise(n, seed + 4, 24.0, 2)
	var crk := Ps1Ground._cracks(n, seed + 5, int(round(4.0 * wear)), 25, 55, 0.03)
	var f := Ps1Draw.field(n)
	for i in n * n:
		var s := 1.6 + (nz[i] - 0.5) * 0.7 + smoothstep(0.55, 0.9, dust[i]) * 1.0
		if agg[i] > 0.85:
			s = 4.0 if s > 2.4 else 2.0
		if Ps1Metal.soft(dirt[i], 0.7, 0.9, wear) > 0.3:
			s = 5.0
		if crk[i] > 0.0:
			s = 0.0
		f[i] = s
	return f

# Palette: 0 SOOT, 1 CONCRETE_DARK, 2 FENCE_GREY, 3 CONCRETE, 4 CONCRETE_LIGHT, 5 SAFETY_YELLOW_FADED, 6 RUST, 7 MOSS.
# Station platform, 5 m tile (anchored, seamlessY false: row 0 is the building side, the bottom is the platform edge): slabs of
# 2.5 m, a faded yellow safety line 60 cm from the edge, a dark kerb strip along the edge. Damage: line worn off, chips, cracks, moss.
static func platform_slab(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 30.0, 3)
	var fine := Ps1Draw.noise(n, seed + 2, 2.5, 1)
	var line := Ps1Draw.noise(n, seed + 3, 6.0, 2)
	var chip := Ps1Draw.noise(n, seed + 4, 4.0, 2)
	var moss := Ps1Draw.noise(n, seed + 5, 5.0, 2)
	var crk := Ps1Ground._cracks(n, seed + 6, int(round(3.0 * wear)), 18, 40, 0.03)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var u := (x + 2) % 64
			var slab := ((x + 2) / 64) % 2
			var s := 3.0 + (Ps1Draw.hash01(slab, 4, seed) - 0.5) * 0.5 + (nz[i] - 0.5) * 0.9 + (fine[i] - 0.5) * 0.5
			if y >= 96 and y < 101:
				s = 5.0
				if Ps1Metal.hit(line[i], 0.62, wear):
					s = 3.0 if fine[i] > 0.5 else 2.0
			if y >= 116:
				s = 1.0 + (fine[i] - 0.5) * 0.6
				if y == 116:
					s = 2.0
				if y >= 126:
					s = 0.0
				if Ps1Metal.hit(chip[i], 0.7, wear):
					s = 2.0 if y < 124 else 0.0
			elif crk[i] > 0.0 and u > 3 and y > 2:
				s = 1.0
			if u < 3 or y < 2:
				s = 1.0 if (u == 1 or y == 0) else 2.0
				if Ps1Metal.hit(moss[i], 0.72, wear):
					s = 7.0
			f[i] = s
	return f

# Palette: 0 CONCRETE_DARK (grout), 1 PAINT_GREEN_FADED, 2 TILE_GREEN_GREY, 3 LICHEN, 4 CONCRETE_LIGHT, 5 WHITEWASH_DARK, 6 SOOT, 7 RUST.
# Grey-green tiles 30 cm (4 x 4 per tile), calm shades per tile, a light line under each top edge; (damage) chipped corners,
# cracks, a few missing tiles, rust running from the grout.
static func tiles_greygreen(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 24.0, 2)
	var fine := Ps1Draw.noise(n, seed + 2, 2.0, 1)
	var crk := Ps1Ground._cracks(n, seed + 3, int(round(3.0 * wear)), 8, 18, 0.0)
	var st := _streaks(n, seed + 4, int(round(3.0 * wear)), 10, 24)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var lx := (x + 1) % 16
			var ly := (y + 1) % 16
			var tx := ((x + 1) / 16) % 4
			var ty := ((y + 1) / 16) % 4
			var s := 2.0 + (Ps1Draw.hash01(tx, ty, seed) - 0.5) * 0.9 + (nz[i] - 0.5) * 0.4
			if ly == 2 or lx == 2:
				s += 0.7
			if lx > 2 and lx < 6 and ly > 2 and ly < 6 and Ps1Draw.hash01(tx, ty, seed + 5) > 0.8 and Ps1Metal.hit(Ps1Draw.hash01(tx, ty, seed + 6), 0.5, wear):
				s = 5.0
			if Ps1Metal.hit(Ps1Draw.hash01(tx, ty, seed + 9), 0.92, wear):
				s = 0.0
			if crk[i] > 0.0:
				s = 0.0
			if st[i] > 0.6 and lx > 1:
				s = 7.0
			if lx < 2 or ly < 2:
				s = 0.0
			f[i] = s
	return f

# Palette: 0 PANEL_DARK, 1 OIL_GREEN_DARK, 2 LOCO_GREEN, 3 OIL_GREEN_LIGHT, 4 WHITEWASH_DARK, 5 PLASTER, 6 WHITEWASH_LIGHT.
# The cellar's wall, 2.4 m tile anchored to the floor (seamlessY false, floor at the bottom): glossy green oil paint up to 1.3 m,
# a dark line on top, old whitewash above. Damage: paint flaked to bare plaster, damp creeping up from the floor, stains.
static func cellar_painted_wall(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var dirt := Ps1Draw.noise(n, seed + 1, 20.0, 3)
	var grain := Ps1Draw.noise(n, seed + 2, 2.5, 1)
	var peel := Ps1Draw.noise(n, seed + 3, 22.0, 3)
	var top := int(0.46 * n)
	var f := Ps1Draw.field(n)
	for y in n:
		var damp := clampf(float(y - int(0.65 * n)) / (0.35 * n), 0.0, 1.0) * minf(wear, 1.5)
		for x in n:
			var i := y * n + x
			var d := damp * (0.4 + dirt[i])
			var s := 0.0
			if y < top - 1:
				s = 5.3 + (grain[i] - 0.5) * 0.5 - Ps1Metal.soft(dirt[i], 0.55, 0.85, wear) * 1.6
				s = clampf(s, 4.0, 6.0)
			elif y < top + 1:
				s = 0.0
			elif Ps1Metal.hit(peel[i], 0.78, wear):
				s = clampf(5.0 - d * 1.5 + (grain[i] - 0.5) * 0.5, 4.0, 5.5)
			else:
				s = clampf(2.0 + (grain[i] - 0.5) * 0.6 + (dirt[i] - 0.5) * 0.8 - d * 1.3, 1.0, 3.0)
			f[i] = s
	return f

# Palette: 0 FLOOR_DARK, 1 CONCRETE_DARK, 2 FENCE_GREY, 3 CONCRETE, 4 RUST.
# The cellar's concrete ceiling slab, 2.4 m: formwork-board ridges every 30 cm, soft grain; (damage) damp stains, cracks, rust leaks.
static func ceiling_slab(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var grain := Ps1Draw.noise(n, seed + 1, 6.0, 3)
	var stain := Ps1Draw.noise(n, seed + 2, 14.0, 3)
	var crk := Ps1Ground._cracks(n, seed + 3, int(round(2.0 * wear)), 12, 28, 0.03)
	var st := _streaks(n, seed + 4, int(round(4.0 * wear)), 8, 20)
	var f := Ps1Draw.field(n)
	for y in n:
		var board := (y + 1) % 8 < 2
		for x in n:
			var i := y * n + x
			var s := 1.6 + (grain[i] - 0.5) * 0.8 - (0.7 if board else 0.0)
			s -= Ps1Metal.soft(stain[i], 0.6, 0.85, wear) * 0.9
			if crk[i] > 0.0:
				s = 0.0
			if st[i] > 0.0:
				s = 4.0
			f[i] = s
	return f
