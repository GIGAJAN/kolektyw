# Eastern-bloc wall looks for the wear textures (#470): Soviet red brick, grey silicate brick, flaking whitewash plaster,
# and the rust streaks / spalls on concrete. Called by WearTiles.bake (scripts/wear_tiles.gd); same rules as there:
# seamless (posmod everywhere), deterministic per seed, a DETAIL map around white (palette colour x texture).
#
# Besides the darkness map d (0..1) these kinds carry a per-pixel TINT: a colour the pixel leans toward (grey mortar on a red wall,
# white salt, rust). A texture can only multiply the palette colour, so a tint is "the target palette colour divided by the wall's
# own colour" (see _toward), normalised to max 1. Only palette colours are used.
class_name WearWalls
extends RefCounted

static func _toward(base: Color, target: Color) -> Color:
	var b := WearTiles._hue(base)
	var t := WearTiles._hue(target)
	var r := Color(t.r / b.r, t.g / b.g, t.b / b.b)
	var m := maxf(r.r, maxf(r.g, r.b))
	return Color(r.r / m, r.g / m, r.b / m)

static func _lean(tint: PackedColorArray, i: int, col: Color, amt: float) -> void:
	tint[i] = tint[i].lerp(col, clampf(amt, 0.0, 1.0))

# Set darkness (and optionally a lean) of one pixel, wrapping round the edges.
static func _put(d: PackedFloat32Array, tint: PackedColorArray, n: int, x: int, y: int, dv: float, col: Color, amt: float) -> void:
	var i := posmod(y, n) * n + posmod(x, n)
	d[i] = dv
	if amt > 0.0:
		_lean(tint, i, col, amt)

# A soft ellipse that pulls darkness toward `dv` and leans toward `col`; `wob` (0..1 noise buffer, optional) roughens the edge.
static func _soft(d: PackedFloat32Array, tint: PackedColorArray, n: int, cx: float, cy: float, rx: float, ry: float, dv: float, strength: float, col: Color, amt: float, wob := PackedFloat32Array()) -> void:
	for y in range(int(floorf(cy - ry)), int(ceilf(cy + ry)) + 1):
		for x in range(int(floorf(cx - rx)), int(ceilf(cx + rx)) + 1):
			var k := 1.0 - sqrt(pow((x + 0.5 - cx) / rx, 2.0) + pow((y + 0.5 - cy) / ry, 2.0))
			if k <= 0.0:
				continue
			var i := posmod(y, n) * n + posmod(x, n)
			if wob.size() == n * n:
				k *= 0.4 + 1.2 * wob[i]
			k = smoothstep(0.0, 1.0, clampf(k, 0.0, 1.0)) * strength
			d[i] = lerpf(d[i], dv, k)
			if amt > 0.0:
				_lean(tint, i, col, amt * k)

# A vertical streak: starts crisp at (x, y), fades out over `len` px; `w` px wide with soft sides.
static func _streak(d: PackedFloat32Array, tint: PackedColorArray, n: int, x: float, y: float, len: int, w: float, a: float, col: Color, amt: float) -> void:
	for j in len:
		var fade := 1.0 - float(j) / len
		for dx in range(-int(ceilf(w)), int(ceilf(w)) + 1):
			var side := 1.0 - absf(dx) / maxf(w, 0.5)
			if side <= 0.0:
				continue
			var i := posmod(int(y) + j, n) * n + posmod(int(x) + dx, n)
			var v := a * fade * side
			d[i] = maxf(d[i], v)
			if amt > 0.0:
				_lean(tint, i, col, amt * fade * side)

# d + tint -> RGBA8, same squeeze rule as WearTiles._finish (the texture never gets darker than `mean` on average).
static func finish(d: PackedFloat32Array, tint: PackedColorArray, n: int, contrast: float, mean: float) -> Image:
	var total := 0.0
	for i in n * n:
		total += 1.0 - clampf(d[i], 0.0, 1.0) * contrast
	var avg := total / (n * n)
	var squeeze := 1.0
	if avg < mean:
		squeeze = (1.0 - mean) / maxf(1.0 - avg, 0.0001)
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var i := y * n + x
			var v := 1.0 - clampf(d[i], 0.0, 1.0) * contrast * squeeze
			var t := tint[i]
			img.set_pixel(x, y, Color(v * t.r, v * t.g, v * t.b, 1.0))
	return img

static func new_tint(n: int) -> PackedColorArray:
	var t := PackedColorArray()
	t.resize(n * n)
	t.fill(Color.WHITE)
	return t

# ---- brick: Soviet multi-row bond (3 stretcher courses, 1 header course; period 4 courses = 64 px) ----

# Draws red brick (silicate = false) or grey silicate brick. Course = 16 px, stretcher = 64 px, header = 32 px (a quarter-brick offset).
static func brick(d: PackedFloat32Array, tint: PackedColorArray, n: int, seed: int, rng: RandomNumberGenerator, silicate: bool) -> void:
	var rh := 16
	var rows := n / rh
	var cmax := n / 32  # most bricks a course can hold (headers)
	var base := Palette.SILICATE if silicate else Palette.BRICK_RED
	var grey := _toward(base, Palette.CONCRETE_DARK)
	var salt := _toward(base, Palette.PLASTER)
	var greybrick := _toward(Palette.BRICK_RED, Palette.SILICATE)
	var soot := _toward(base, Palette.FLOOR_DARK)  # dark, grey-green: coal soot
	var grime := _toward(base, Palette.DIRT)  # grey-brown road dust and soot (silicate)
	var fine := WearTiles._fbm(n, n, seed + 1, 12.0, 2)
	var stain := WearTiles._fbm(n, n, seed + 2, 40.0, 2)
	var wob := WearTiles._fbm(n, n, seed + 3, 10.0, 2)
	var tone: Array[float] = []
	var jh: Array[int] = []
	var jv: Array[int] = []
	var mdepth: Array[float] = []
	var kind: Array[int] = []  # 0 normal, 1 grey plug, 2 repair patch
	var smear: Array[bool] = []
	for i in rows * cmax:
		if silicate:
			var ts := rng.randf_range(0.06, 0.2)
			if rng.randf() < 0.15:
				ts += rng.randf_range(0.15, 0.3)  # a grimy brick
			tone.append(ts)
			jh.append(1 if rng.randf() < 0.65 else 2)
			jv.append(1 if rng.randf() < 0.65 else 2)
			mdepth.append(rng.randf_range(0.4, 0.6))  # dirt and soot in the joints
			smear.append(false)
		else:
			var t := rng.randf_range(0.1, 0.45)
			if rng.randf() < 0.25:
				t += rng.randf_range(0.3, 0.5)  # a sooty brick (boiler-house smoke, steam locos)
			tone.append(t)
			jh.append(2 if rng.randf() < 0.55 else 3)
			jv.append(2 if rng.randf() < 0.55 else 3)
			mdepth.append(rng.randf_range(0.15, 0.45) if rng.randf() < 0.3 else rng.randf_range(0.1, 0.25))  # soot settles in the joints
			smear.append(rng.randf() < 0.14)
		kind.append(0)
	if not silicate:
		for i in rows * cmax:
			if rng.randf() < 0.015:
				kind[i] = 1
		# 1-2 repair patches: a block of about 3 x 3 bricks of clearly different (fresher, lighter) tone.
		for p in rng.randi_range(1, 2):
			var pw := (n / 512.0) * 3.0 * 64.0
			var ph := maxf(16.0, 3.0 * rh * minf(1.0, n / 128.0))
			var px := rng.randf() * n
			var py := float(rng.randi_range(0, rows - 1) * rh)
			for r in rows:
				for c in cmax:
					var org := _origin(r, c, n, rh)
					if org.z == 64.0 and c % 2 == 1:
						continue  # no brick starts here in a stretcher course
					var cx := posmod(org.x + org.z * 0.5 - px, n)
					var cy := posmod(float(r * rh) + rh * 0.5 - py, n)
					if cx < pw and cy < ph and rng.randf() > 0.12:
						kind[r * cmax + c] = 2
	for y in n:
		var r := y / rh
		var ly := y % rh
		for x in n:
			var o := _layout(r, x, n)
			var id := r * cmax + o.x
			var i := y * n + x
			if ly < jh[id] or o.y < jv[id]:
				d[i] = mdepth[id] + 0.1 * fine[i]
				if not silicate:
					_lean(tint, i, grey, 0.55)
			else:
				var edge := 0.08 if ly > rh - 4 else 0.0
				var grain := 0.22 * fine[i] * fine[i] if not silicate else 0.12 * fine[i] * fine[i]
				var dirt := (0.2 if not silicate else 0.1) * _s(0.5, 0.85, stain[i])
				var tv := tone[id]
				if kind[id] == 1:
					tv = 0.0  # a grey brick plugged in, not a dark hole
					_lean(tint, i, greybrick, 0.5)
				elif kind[id] == 2:
					tv = 0.0  # fresher, paler bricks
					_lean(tint, i, salt, 0.3)
				d[i] = tv + edge + grain + dirt + 0.05 * rng.randf()
	# Chipped corners (silicate: more and sharper), mortar smears over brick edges (red only).
	for r in rows:
		for c in cmax:
			var org := _origin(r, c, n, rh)
			var id := r * cmax + c
			var L := int(org.z)
			if rng.randf() < (0.3 if silicate else 0.18):
				var cx := int(org.x) + (L if rng.randf() < 0.5 else 0) + rng.randi_range(1, 3)
				var cy := int(org.y) + (rh if rng.randf() < 0.5 else 0) + rng.randi_range(-2, 2)
				WearTiles._dab(d, n, cx, cy, rng.randf_range(1.5, 2.5) if silicate else rng.randf_range(2.0, 3.5), rng.randf_range(0.6, 0.9))
			if smear[id]:
				var sx := int(org.x) + rng.randi_range(0, L - 14)
				var sl := rng.randi_range(8, 22)
				for k in sl:
					var depth := rng.randi_range(2, 4) if k % 3 != 0 else rng.randi_range(3, 6)  # ragged lower edge
					for j in depth:
						var px := posmod(sx + k, n)
						var py := posmod(int(org.y) + jh[id] + j, n)
						var ii := py * n + px
						d[ii] = lerpf(d[ii], 0.12, 0.75)
						_lean(tint, ii, grey, 0.6)
	if not silicate:
		# White salt: a few small soft patches (no grid), plus drips running down from some joints.
		for k in rng.randi_range(3, 5) * maxi(1, n / 512 * 2):
			_soft(d, tint, n, rng.randf() * n, rng.randf() * n, rng.randf_range(14.0, 34.0), rng.randf_range(10.0, 22.0), 0.0, 1.0, salt, 0.3, wob)
		for k in 30 * maxi(1, n / 512):  # sooty drips: rain washing soot down the wall
			var sy := rng.randi_range(0, rows - 1) * rh
			_streak(d, tint, n, rng.randf() * n, sy + rh, rng.randi_range(20, 90), rng.randf_range(1.0, 3.0), rng.randf_range(0.6, 0.8), soot, 0.5)
		_smears(d, tint, n, seed + 5, 0.28, soot, 0.3)
	else:
		# Rain streaks (soft, grey) and a little dirt along the bottom of courses.
		for k in 30 * maxi(1, n / 512):
			_streak(d, tint, n, rng.randf() * n, rng.randf() * n, rng.randi_range(40, 140), rng.randf_range(2.0, 4.0), rng.randf_range(0.3, 0.5), grime, 0.3)
		# Grime: soot and road dust washed down into tall smears, leaning a little brown (dirty silicate goes grey-brown).
		_smears(d, tint, n, seed + 6, 0.3, grime, 0.35)
	WearTiles._speckle(d, n, rng, n / 3, 0.6, 1.4, 0.5, 0.9)  # pits

static func _s(lo: float, hi: float, x: float) -> float:
	return smoothstep(lo, hi, x)

# Which brick of course r covers pixel column x: Vector2i(brick column, distance from the brick's left edge).
# Courses 0..2 of every 4 are stretchers (64 px, each shifted half a brick); course 3 is a header course (32 px, shifted a quarter brick).
static func _layout(r: int, x: int, n: int) -> Vector2i:
	var k := r % 4
	var L := 32 if k == 3 else 64
	var off := 16 if k == 3 else (32 if k == 1 else 0)
	var bx := (x + off) % n
	var col := bx / L
	return Vector2i(col * L / 32, bx % L)  # column index in half-brick units so ids are unique per brick

# (left edge x, top y, length) of brick `c` (index in half-brick units) of course r, in pixels (z = length).
static func _origin(r: int, c: int, n: int, rh: int) -> Vector3:
	var k := r % 4
	var L := 32 if k == 3 else 64
	var off := 16 if k == 3 else (32 if k == 1 else 0)
	return Vector3(posmod(c * 32 - off, n), r * rh, L)

# Soot / grime: decades of coal smoke and dust, washed down by rain into tall soft vertical smears (noise stretched 4x
# downwards), plus a thin layer over everything, so no brick is clean. Lean kept low: a strong lean would make the bake
# lift push the clean bricks to a loud colour (red brick uses uniformLift for the same reason).
static func _smears(d: PackedFloat32Array, tint: PackedColorArray, n: int, seed: int, dark: float, col: Color, amt: float) -> void:
	var q := n / 4
	var smoke := WearTiles._fbm(n, q, seed, n / 10.0, 3)
	for y in n:
		for x in n:
			var i := y * n + x
			var a := 0.25 + 0.75 * _s(0.4, 0.8, WearTiles._sample(smoke, n, q, x, y / 4.0))
			d[i] = minf(1.0, d[i] + dark * a)
			_lean(tint, i, col, amt * a)

# ---- plaster: whitewash that flakes off ----

static func plaster(d: PackedFloat32Array, tint: PackedColorArray, n: int, seed: int, rng: RandomNumberGenerator) -> void:
	var s := n / 256.0
	var big := WearTiles._fbm(n, n, seed + 1, n / 3.0, 3)
	var fine := WearTiles._fbm(n, n, seed + 2, n / 24.0, 2)
	var edge := WearTiles._fbm(n, n, seed + 3, 9.0 * s, 3)
	var grey := _toward(Palette.PLASTER, Palette.CONCRETE)
	var red := _toward(Palette.PLASTER, Palette.BRICK_RED)
	var dirty := _toward(Palette.PLASTER, Palette.CONCRETE_DARK)
	var brown := _toward(Palette.PLASTER, Palette.DIRT)  # grey-brown grime and damp
	for i in n * n:  # chalky: soft blotches, very little grain
		d[i] = 0.2 * big[i] * big[i] + 0.12 * fine[i] + 0.04 * rng.randf()
	# Flakes: crisp irregular holes where the grey plaster under the wash shows; the two big ones show a few bricks.
	var flakes := int(round(7.0 * s * s * 0.5))  # same density per square metre on a bigger tile (fewer visible repeats)
	for f in flakes:
		var big_one := f < 3
		var cx := rng.randf() * n
		var cy := rng.randf() * n
		var rad := (rng.randf_range(32.0, 40.0) if big_one else rng.randf_range(10.0, 24.0)) * s
		var ext := int(rad * 1.5)
		for y in range(int(cy) - ext, int(cy) + ext + 1):
			for x in range(int(cx) - ext, int(cx) + ext + 1):
				var i := posmod(y, n) * n + posmod(x, n)
				var m := rad - Vector2(x - cx, y - cy).length() + (edge[i] - 0.5) * rad * 1.1  # >0 inside the flake
				if m <= 0.0:
					continue
				if m < 1.6 * s:
					d[i] = maxf(d[i], 0.5)  # dark rim where the paint lifts
					continue
				var bricks := big_one and m > 5.0 * s and _brick_hash(x, y, f) < 0.6
				if bricks:
					var bx := x - int(cx)
					var by := y - int(cy)
					var bh := int(9 * s)
					var lx := posmod(bx + (posmod(by / bh, 2)) * int(12 * s), int(24 * s))
					var ly := posmod(by, bh)
					if lx < int(2 * s) or ly < int(s):
						d[i] = 0.55
						_lean(tint, i, grey, 0.7)
					else:
						d[i] = 0.42 + 0.1 * fine[i]
						_lean(tint, i, red, 0.9)
				else:
					d[i] = 0.32 + 0.15 * fine[i]
					_lean(tint, i, grey, 0.55)
	# Grime: soot and dust washed down into tall smears (as on the brick), leaning grey-brown.
	_smears(d, tint, n, seed + 7, 0.3, brown, 0.45)
	# Damp stains: a few big soft grey-brown blotches (leaking roof, wet wall).
	for k in int(round(3.0 * s * s * 0.5)):
		_soft(d, tint, n, rng.randf() * n, rng.randf() * n, rng.randf_range(30.0, 55.0) * s, rng.randf_range(20.0, 40.0) * s, 0.35, 0.8, brown, 0.5, big)
	# Dirty smudges at hand height: wide, low, soft.
	for k in int(round(6.0 * s * s * 0.5)):
		_soft(d, tint, n, rng.randf() * n, rng.randf() * n, rng.randf_range(10.0, 20.0) * s, rng.randf_range(4.0, 8.0) * s, 0.5, 0.7, dirty, 0.3, big)
	for k in 3:  # hairline crack network
		WearTiles._crack(d, n, Vector2(rng.randf() * n, rng.randf() * n), int(rng.randf_range(n / 6.0, n / 3.5)), 0.55, rng, 0.08)

static func _brick_hash(x: int, y: int, f: int) -> float:
	# Which 48x18 cell of a flake shows a brick: stable per cell, not per pixel.
	var h := (x / 24) * 73856093 ^ (y / 18) * 19349663 ^ f * 83492791
	return float(absi(h) % 1000) / 1000.0

# ---- concrete extras: rust streaks, spalled patches, faint salt (kept subtle: floors use it too) ----

static func concrete_extras(d: PackedFloat32Array, tint: PackedColorArray, n: int, rng: RandomNumberGenerator, seed: int) -> void:
	var s := n / 256.0
	var rust := _toward(Palette.CONCRETE, Palette.RUST)
	var salt := _toward(Palette.CONCRETE, Palette.PLASTER)
	var wob := WearTiles._fbm(n, n, seed + 9, 10.0 * s, 2)
	for k in 3:  # rust dab with a soft streak below it
		var x := rng.randf() * n
		var y := rng.randf() * n
		_soft(d, tint, n, x, y, 4.0 * s, 3.0 * s, 0.6, 1.0, rust, 0.9)
		_streak(d, tint, n, x, y + 2.0 * s, int(rng.randf_range(20.0, 60.0) * s), maxf(2.0, 5.0 * s), 0.3, rust, 0.6)
	for k in 2:  # spalled patch: the skin is gone, coarse aggregate shows as dense speckle
		var cx := rng.randf() * n
		var cy := rng.randf() * n
		var rx := rng.randf_range(9.0, 16.0) * s
		var ry := rx * rng.randf_range(0.6, 1.0)
		_soft(d, tint, n, cx, cy, rx, ry, 0.45, 0.9, Color.WHITE, 0.0, wob)
		for j in int(rx * ry / 5.0) + 4:
			var a := rng.randf() * TAU
			var rr := sqrt(rng.randf())
			WearTiles._dab(d, n, cx + cos(a) * rx * rr * 0.9, cy + sin(a) * ry * rr * 0.9, rng.randf_range(0.8, 1.6), rng.randf_range(0.6, 0.9))
	for k in 3:  # faint white salt bloom
		_soft(d, tint, n, rng.randf() * n, rng.randf() * n, rng.randf_range(14.0, 30.0) * s, rng.randf_range(10.0, 20.0) * s, 0.0, 0.5, salt, 0.35, wob)
