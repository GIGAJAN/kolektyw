# Recipes of the two depot 6 metal tiles (#472, docs/PS1_TEXTURES.md): galvanised sheet and walkway grating. Each returns a field
# of palette indexes (see the palette comment above each recipe). Damage is a threshold on its own noise and goes through hit() /
# soft(), so `wear` scales only the damage and never the pattern (0 = the calm tile the game uses, see "shaderWear").
class_name Ps1Metal
extends RefCounted

# True where a damage noise value `v` (0..1) is above `thr`; a bigger `wear` lowers the threshold, so there is more damage.
static func hit(v: float, thr: float, wear: float) -> bool:
	return v > 1.0 - (1.0 - thr) * wear

# A soft 0..1 damage strength between `lo` and `hi`, scaled by wear.
static func soft(v: float, lo: float, hi: float, wear: float) -> float:
	return clampf(smoothstep(lo, hi, v) * wear, 0.0, 1.0)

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
				if hit(rn[i], 0.62, wear):
					s = 4.0 + (1.0 if rn[i] > 0.85 else 0.0)
			else:
				s = 0.0
				if v > 12 or u > 12:
					s = 0.6 + (0.4 if (u > 12 and v > 12) else 0.0)
				if u == 3 or v == 3:
					s = 0.0
			f[i] = s
	# rust blooms at the crossings, sized by wear
	for cy in (range(0, n, 16) if wear > 0.0 else []):  # wear 0 = calm tile (#588): no blooms, rust is laid out by world position
		for cx in range(0, n, 16):
			var r := 2.0 + wear * 2.2
			for dy in range(-6, 7):
				for dx in range(-6, 7):
					var xx := Ps1Draw.at(n, cx + dx, cy + dy)
					var d := Vector2(dx - 1, dy - 1).length()
					if d < r and f[xx] >= 2.0 and f[xx] <= 3.2:
						f[xx] = 4.0 + (1.0 if d < r * 0.5 else 0.0)
	return f
