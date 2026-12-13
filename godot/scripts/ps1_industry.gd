# Recipes of PS1 pack stage 3, industrial: railway (#475, docs/PS1_TEXTURES.md): sleepers, ballast, rail, wagon and loco sheet,
# walkway grating, platform edge. Same rules as the other recipes: a base pattern, damage as a threshold on its own noise so
# `wear` scales only the damage; countable things are gated by a per-item hash against a limit that grows with wear, so
# light / base / heavy share their spots.
class_name Ps1Industry
extends RefCounted

const WEAR_KINDS := ["sleeper_creosote", "sleeper_concrete", "ballast_oily", "rail_side", "wagon_wall_brown", "wagon_deck_boards",
	"loco_skin", "grating_deck", "platform_edge"]

static func make(kind: String, n: int, seed: int, wear: float) -> PackedFloat32Array:
	match kind:
		"sleeper_creosote": return sleeper_creosote(n, seed, wear)
		"sleeper_concrete": return sleeper_concrete(n, seed, wear)
		"ballast_oily": return ballast_oily(n, seed, wear)
		"rail_side": return rail_side(n, seed, wear)
		"wagon_wall_brown": return wagon_wall_brown(n, seed, wear)
		"wagon_deck_boards": return wagon_deck_boards(n, seed, wear)
		"loco_skin": return loco_skin(n, seed, wear)
		"grating_deck": return grating_deck(n, seed, wear)
		"platform_edge": return platform_edge(n, seed, wear)
	push_error("Ps1Industry: unknown kind %s" % kind)
	return Ps1Draw.field(n)

# Damage share of an item: 0..1 limit that grows with wear (item k is damaged when its own hash is below it).
static func _lim(base: float, wear: float) -> float:
	return clampf(base * wear, 0.0, 1.0)

static func _put(f: PackedFloat32Array, n: int, x: int, y: int, v: float) -> void:
	f[Ps1Draw.at(n, x, y)] = v

# Palette: 0 FELT_BLACK, 1 SOOT, 2 WOOD_DARK, 3 WOOD, 4 CONCRETE_DARK (weathered grey wood).
# A creosoted sleeper 1.3 m (grain along X): near-black brown, a few long splits with pale dried wood at the lips, a dark oily sheen
# patch. Damage: more splits, grey weathered wood at the ends.
static func sleeper_creosote(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 30.0, 2)
	var sheen := Ps1Draw.noise(n, seed + 2, 20.0, 2)
	var grey := Ps1Draw.noise(n, seed + 3, 12.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		var row := Ps1Draw.hash01(y / 2, 5, seed) - 0.5
		for x in n:
			var i := y * n + x
			var s := 1.7 + row * 0.9 + (nz[i] - 0.5) * 0.7
			if Ps1Metal.soft(sheen[i], 0.6, 0.8, 1.0) > 0.5:
				s = 1.1 + row * 0.4
			# weathered grey grows from the two ends (x near 0 / n)
			var e := absf(x - n * 0.5) / (n * 0.5)
			if e > 0.75 and Ps1Metal.hit(grey[i], 0.6, wear):
				s = 2.9 + row * 0.5
			f[i] = s
	var rng := Ps1Draw.rng_for(seed + 4)
	var keep := maxi(2, Ps1Walls._n(3, wear, 1.6))
	for k in 8:
		var sx := rng.randi_range(0, n - 1)
		var sy := rng.randi_range(4, n - 5)
		var ln := rng.randi_range(14, 34)
		if k >= keep:
			continue
		var yy := sy
		for j in ln:
			if rng.randf() < 0.12:
				yy += rng.randi_range(-1, 1)
			_put(f, n, sx + j, yy, 0.0)
			_put(f, n, sx + j, yy - 1, 3.2)
			_put(f, n, sx + j, yy + 1, 2.6)
	return f

# Palette: 0 CONCRETE_DARK, 1 FENCE_GREY, 2 CONCRETE, 3 CONCRETE_LIGHT, 4 RUST, 5 RUST_BRIGHT, 6 SOOT.
# A prestressed concrete sleeper 1.3 m: pale grey, two fastening plates with bolts and rust stains round them, chipped long edges.
# Damage: bigger stains, more chips.
static func sleeper_concrete(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 24.0, 2)
	var fine := Ps1Draw.noise(n, seed + 2, 3.0, 1)
	var chip := Ps1Draw.noise(n, seed + 3, 5.0, 2)
	var rn := Ps1Draw.noise(n, seed + 4, 7.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var s := 2.2 + (nz[i] - 0.5) * 0.9 + (fine[i] - 0.5) * 0.5
			if y < 2 or y >= n - 2:
				s = 1.0
			if (y < 7 or y >= n - 7) and Ps1Metal.hit(chip[i], 0.72, wear):
				s = 0.0 if (y < 3 or y >= n - 3) else 3.0
			for cx in [16, 48]:
				var d := Vector2(x - cx, y - 32).length()
				var lim := 9.0 + (wear - 1.0) * 4.0 + (rn[i] - 0.5) * 8.0
				if d < lim and s > 1.2:
					s = 4.0 if d > lim * 0.55 else 5.0 - (rn[i] * 0.8)
				var dx := absi(x - cx)
				var dy := absi(y - 32)
				if dx <= 4 and dy <= 3:
					s = 0.0 if (dx == 4 or dy == 3) else 1.0
				if dx <= 1 and dy <= 1:
					s = 6.0 if (dx == 1 and dy == 1) else 3.0
			f[i] = s
	return f

# Palette: 0 TAR, 1 ASPHALT, 2 BALLAST, 3 CONCRETE_DARK, 4 FENCE_GREY.
# Dark track ballast: big angular stones (each its own tone and a flat tilt), dark gaps; oil and tar soak as soft dark patches
# (stones go dark grey, never black). Damage: bigger oil patches.
static func ballast_oily(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var c := Ps1Ground.cells(n, 7, seed + 1)
	var id: PackedFloat32Array = c["id"]
	var f1: PackedFloat32Array = c["f1"]
	var f2: PackedFloat32Array = c["f2"]
	var dx: PackedFloat32Array = c["dx"]
	var dy: PackedFloat32Array = c["dy"]
	var oil := Ps1Draw.noise(n, seed + 2, 26.0, 2)
	var f := Ps1Draw.field(n)
	for i in n * n:
		var tilt := (dx[i] * (id[i] - 0.5) + dy[i] * (0.5 - id[i] * 0.7)) * 0.4
		var v := 1.3 + id[i] * 2.5 + tilt
		var o := Ps1Metal.soft(oil[i], 0.58, 0.78, wear)
		if o > 0.3:
			v = 1.0 + (v - 1.0) * 0.3
		if f2[i] - f1[i] < 0.8:
			v = 0.0 if o < 0.3 else 0.3
		f[i] = v
	return f

# Palette: 0 STEEL_DARK, 1 RUST, 2 RUST_BRIGHT, 3 FENCE_GREY, 4 CONCRETE_LIGHT, 5 CONCRETE_DARK.
# The side of a rail, one tile = one rail 16 cm high (anchored, seamlessY false: row 0 = top of the head; put the rail's bottom on a
# multiple of 0.16 m). Bright worn head band in the top quarter, rusty web, dark foot, horizontal streaks.
# Damage: rust creeps up into the head, the bright band goes dull.
static func rail_side(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 20.0, 2)
	var rs := Ps1Draw.noise(n, seed + 2, 10.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		var row := Ps1Draw.hash01(y, 7, seed) - 0.5
		for x in n:
			var i := y * n + x
			var s := 0.0
			if y < 16:
				s = 3.0 + row * 0.5 + (nz[i] - 0.5) * 0.4
				if y >= 1 and y <= 4 and not Ps1Metal.hit(rs[i], 0.6, wear):
					s = 4.0 - row * 0.4  # the bright worn running band
				if y == 0:
					s = 5.0
				if y >= 14:
					s = 5.0
				if y > 5 and Ps1Metal.hit(rs[i], 0.74, wear):
					s = 1.5
			elif y < 48:
				s = 1.0 + row * 0.7 + (nz[i] - 0.5) * 0.9
				if rs[i] > 0.72:
					s += 0.8
			else:
				s = 0.4 + row * 0.5 + (nz[i] - 0.5) * 0.4
				if y == 48 or y == 49:
					s = 5.0
				if Ps1Metal.hit(rs[i], 0.8, wear) and y > 52:
					s = 1.0
			f[i] = s
	return f

# Palette: 0 STEEL_DARK, 1 RUST, 2 OXIDE_RED, 3 RUST_BRIGHT, 4 FENCE_GREY (primer), 5 SOOT.
# A steel freight-wagon side 3 m: faded brown-red sheet, stiffener ribs every metre (tile edges seamless), rivet rows, rust streaks
# running down from rivets, three rectangles of slightly different paint where markings were painted over (no marks drawn).
# Damage: more and longer rust streaks, flaked paint to primer.
static func wagon_wall_brown(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 40.0, 2)
	var fine := Ps1Draw.noise(n, seed + 2, 4.0, 1)
	var chip := Ps1Draw.noise(n, seed + 3, 14.0, 2)
	var ribs := [0, 43, 85]
	var f := Ps1Draw.field(n)
	var patches := [Rect2i(12, 22, 26, 16), Rect2i(58, 70, 34, 18), Rect2i(100, 40, 22, 12)]
	var shift := [-0.7, 0.7, -0.5]
	for y in n:
		for x in n:
			var i := y * n + x
			var s := 2.0 + (nz[i] - 0.5) * 0.7 + (fine[i] - 0.5) * 0.35
			for p in patches.size():
				if (patches[p] as Rect2i).has_point(Vector2i(x, y)):
					s += shift[p]
			if y == 63 or y == 64:
				s = 0.0 if y == 64 else 1.0
			for r in ribs:
				var d := posmod(x - r + 2, n)
				if d < 5:
					s = [3.0, 2.0, 1.5, 1.0, 0.0][d]
			if Ps1Metal.hit(chip[i], 0.9, wear) and s > 1.2:
				s = 4.0
			f[i] = s
	# rivets every 12 px beside each rib and along the seam; streak runs down from a rivet when its hash is under the limit
	var lim := _lim(0.3, wear)
	var rivets: Array[Vector2i] = []
	for r in ribs:
		for y in range(6, n, 12):
			rivets.append(Vector2i(posmod(r + 9, n), y))
	for x in range(6, n, 12):
		rivets.append(Vector2i(x, 59))
	for k in rivets.size():
		var p := rivets[k]
		if Ps1Draw.hash01(p.x, p.y, seed + 8) < lim:
			var ln := 8 + int(Ps1Draw.hash01(p.x, p.y, seed + 9) * 22.0 * minf(wear, 1.6))
			for j in ln:
				var idx := Ps1Draw.at(n, p.x, p.y + 2 + j)
				if f[idx] > 1.2:
					f[idx] = 1.0 + float(j) / ln * 0.7
	for p in rivets:
		_put(f, n, p.x, p.y, 3.4)
		_put(f, n, p.x + 1, p.y + 1, 0.0)
	return f

# Palette: 0 SOOT, 1 WOOD_DARK, 2 WOOD, 3 CONCRETE_DARK (weathered grey), 4 STEEL_DARK, 5 RUST, 6 FENCE_GREY.
# Wagon floor boards, 25 cm, running along X, unpainted grey-brown, a steel edge strap with bolt heads, oil drips.
# Damage: more splits and oil, rust on the strap, grey bleached wood.
static func wagon_deck_boards(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 20.0, 2)
	var grain := Ps1Draw.noise(n, seed + 2, 8.0, 1)
	var rs := Ps1Draw.noise(n, seed + 3, 8.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		var b := y / 16
		var v := y % 16
		var tone := Ps1Draw.hash01(b, 3, seed)
		for x in n:
			var i := y * n + x
			var s := 1.7 + tone * 0.9 + (nz[i] - 0.5) * 0.5 + (grain[i] - 0.5) * 0.35 + (0.12 if (v % 4 == 1) else 0.0)
			if v == 0:
				s = 0.0
			elif v == 1:
				s = 0.8
			if Ps1Metal.hit(rs[i], 0.8, wear) and v > 1:
				s = 3.0
			f[i] = s
	var rng := Ps1Draw.rng_for(seed + 4)
	var keep := maxi(2, Ps1Walls._n(4, wear, 1.2))
	for k in 10:
		var dxp := rng.randf() * n
		var dyp := rng.randf() * n
		var r := rng.randf_range(1.5, 3.2)
		if k < keep:
			var sub := Ps1Draw.field(n)
			Ps1Draw.dab(sub, n, dxp, dyp, r, 1.0)
			for i in n * n:
				if sub[i] > 0.0:
					f[i] = 0.5
	for y in n:  # steel strap down the middle with bolt heads at each board
		for x in range(28, 35):
			var i := y * n + x
			var edge := x == 28 or x == 34
			var s := 4.0 if edge else 4.4 + (nz[i] - 0.5) * 0.5
			if x == 29:
				s = 6.0 - 0.5
			if Ps1Metal.hit(rs[i], 0.7, wear):
				s = 5.0
			f[i] = s
	for b in 4:
		_put(f, n, 30, b * 16 + 8, 6.0)
		_put(f, n, 31, b * 16 + 8, 6.0)
		_put(f, n, 30, b * 16 + 9, 0.0)
		_put(f, n, 31, b * 16 + 9, 0.0)
	return f

# Palette: 0 SOOT, 1 OIL_GREEN_DARK, 2 LOCO_GREEN, 3 OIL_GREEN_LIGHT, 4 RUST, 5 RUST_BRIGHT, 6 FENCE_GREY (primer).
# A locomotive body sheet 2 m (anchored: row 0 is the top, seamlessY false): green with panel seams and rivets, oil run-downs from
# the seams, soot darkening toward the top. Damage: paint chipped to primer and rust along the seams, more run-downs.
static func loco_skin(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 36.0, 2)
	var fine := Ps1Draw.noise(n, seed + 2, 3.0, 1)
	var chip := Ps1Draw.noise(n, seed + 3, 5.0, 2)
	var seams_x := [0, 64]
	var seams_y := [40, 100]
	var f := Ps1Draw.field(n)
	for y in n:
		var top := 1.0 - float(y) / n
		for x in n:
			var i := y * n + x
			var s := 2.15 + (nz[i] - 0.5) * 0.6 + (fine[i] - 0.5) * 0.3 - top * top * 1.5
			var near := 99
			for sx in seams_x:
				near = mini(near, absi(posmod(x - sx + 32, n) - 32))
			for sy in seams_y:
				near = mini(near, absi(y - sy))
			if near == 0:
				s = 1.0
			elif near == 1 and s > 1.0:
				s = minf(s, 1.6)
			if near <= 5 and Ps1Metal.hit(chip[i], 0.78, wear):
				s = 6.0 if chip[i] > 0.86 else 4.0
			f[i] = s
	var lim := _lim(0.35, wear)
	for sx in seams_x:
		for y in range(5, n, 10):
			var rx := posmod(sx + 4, n)
			var h := Ps1Draw.hash01(rx, y, seed + 6)
			if h < lim:
				var ln := 10 + int(Ps1Draw.hash01(rx, y, seed + 7) * 26.0)
				for j in ln:
					var idx := Ps1Draw.at(n, rx, y + 1 + j)
					if y + 1 + j < n and f[idx] > 1.1:
						f[idx] = 0.9 + float(j) / ln * 0.8
	for sx in seams_x:
		for y in range(5, n, 10):
			for dx in [-4, 4]:
				_put(f, n, sx + dx, y, 3.0)
				_put(f, n, sx + dx + 1, y + 1, 0.4)
	for sy in seams_y:
		for x in range(5, n, 10):
			_put(f, n, x, sy - 3, 3.0)
			_put(f, n, x + 1, sy - 2, 0.4)
	return f

# Palette: 0 TAR (hole shadow), 1 ASPHALT (lit lower edge of the hole), 2 CONCRETE_DARK (bar), 3 FENCE_GREY (bar light edge), 4 RUST, 5 RUST_BRIGHT.
# Opaque steel walkway grating 50 cm: square mesh, 16 px cells with 3 px bars, holes drawn as dark grey shadow, rust at the crossings.
# Damage: rust spreads from the crossings along the bars.
static func grating_deck(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 10.0, 2)
	var rn := Ps1Draw.noise(n, seed + 2, 6.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var u := x % 16
			var v := y % 16
			var bx := u < 3
			var by := v < 3
			var s := 0.0
			if bx or by:
				s = 2.3 + (nz[i] - 0.5) * 0.7
				if (bx and u == 0) or (by and v == 0):
					s = 3.0
				if bx and by:
					s = 2.0
				if Ps1Metal.hit(rn[i], 0.62, wear):
					s = 4.0 + (1.0 if rn[i] > 0.85 else 0.0)
			else:
				s = 0.0
				if v > 12 or u > 12:
					s = 0.6 + (0.4 if (u > 12 and v > 12) else 0.0)
				if u == 3 or v == 3:
					s = 0.0
			f[i] = s
	# rust blooms at the crossings, sized by wear
	for cy in range(0, n, 16):
		for cx in range(0, n, 16):
			var r := 2.0 + wear * 2.2
			for dy in range(-6, 7):
				for dx in range(-6, 7):
					var xx := Ps1Draw.at(n, cx + dx, cy + dy)
					var d := Vector2(dx - 1, dy - 1).length()
					if d < r and f[xx] >= 2.0 and f[xx] <= 3.2:
						f[xx] = 4.0 + (1.0 if d < r * 0.5 else 0.0)
	return f

# Palette: 0 SOOT, 1 CONCRETE_DARK, 2 FENCE_GREY, 3 CONCRETE, 4 CONCRETE_LIGHT, 5 SAFETY_YELLOW_FADED, 6 RUST.
# Concrete platform edge 2 m (anchored, seamlessY false: row 0 is the building side, the bottom rows are the edge): a darker slab than
# platform_slab, edge-stone joints every metre, a ~30 cm faded yellow stripe right at the edge, then a pale nosing and a dark drop.
# Damage: yellow paint worn off in patches, chipped nosing, rust stains at the joints.
static func platform_edge(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var nz := Ps1Draw.noise(n, seed + 1, 30.0, 3)
	var fine := Ps1Draw.noise(n, seed + 2, 3.0, 1)
	var worn := Ps1Draw.noise(n, seed + 3, 7.0, 2)
	var chip := Ps1Draw.noise(n, seed + 4, 4.0, 2)
	var rs := Ps1Draw.noise(n, seed + 5, 6.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var u := (x + 32) % 64
			var stone := ((x + 32) / 64) % 2
			var s := 2.2 + (Ps1Draw.hash01(stone, 5, seed) - 0.5) * 0.5 + (nz[i] - 0.5) * 0.8 + (fine[i] - 0.5) * 0.4
			if y >= 100 and y < 119:
				s = 5.0 + (fine[i] - 0.5) * 0.4
				if Ps1Metal.hit(worn[i], 0.8, wear):
					s = 3.0 if fine[i] > 0.5 else 2.0
			elif y >= 119 and y < 121:
				s = 1.0
			elif y >= 121 and y < 126:
				s = 3.6 + (fine[i] - 0.5) * 0.5
				if Ps1Metal.hit(chip[i], 0.72, wear):
					s = 1.0
			elif y >= 126:
				s = 0.0
			if u < 2 and y < 126:
				s = 0.0 if u == 0 else 1.0
				if Ps1Metal.hit(rs[i], 0.7, wear):
					s = 6.0
			f[i] = s
	return f
