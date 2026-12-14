# Shared "wear" toolkit: dirt, chips, rust, grain, scratches and stencil text, all drawn into an Image so the
# same helpers serve 2D screens and 3D textures. Every function is seeded and deterministic (same seed, same pixels).
# Look rules: docs/PROP_STYLE_LESSONS.md "The tricks" (wear sits where wear happens: edges, bottoms, under things).
# Colours come only from Palette. Also holds the low-level helpers menu_art.gd used to keep privately.
class_name WearKit
extends RefCounted

# ---- low-level helpers (moved from menu_art.gd, unchanged) ----

static func shade(c: Color, k: float) -> Color:
	return Color(clampf(c.r * k, 0.0, 1.0), clampf(c.g * k, 0.0, 1.0), clampf(c.b * k, 0.0, 1.0), c.a)

# How far each row/column is bitten in from its edge: a wobbling walk with now and then a torn-off bite.
static func profile(n: int, rng: RandomNumberGenerator, amp: float, jump: float, smooth: float) -> PackedFloat32Array:
	var p := PackedFloat32Array()
	p.resize(n)
	var v := rng.randf() * amp * 0.5
	for i in n:
		v += rng.randf_range(-smooth, smooth)
		if rng.randf() < jump:
			v += rng.randf_range(-amp, amp) * 0.8
		v = clampf(v, 0.0, amp)
		p[i] = v
	return p

# Upscale with nearest so pixels stay chunky, then wrap as a texture.
static func to_texture(img: Image, scale := 1) -> ImageTexture:
	if scale > 1:
		img.resize(img.get_width() * scale, img.get_height() * scale, Image.INTERPOLATE_NEAREST)
	img.generate_mipmaps() # no shimmer at distance (#497)
	return ImageTexture.create_from_image(img)

static func stamp(img: Image, p: Vector2, r: float, col: Color) -> void:
	for y in range(int(p.y - r - 1.0), int(p.y + r + 2.0)):
		for x in range(int(p.x - r - 1.0), int(p.x + r + 2.0)):
			if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
				if Vector2(x + 0.5, y + 0.5).distance_to(p) <= r:
					img.set_pixel(x, y, col)

# A hand-drawn line: a row of slightly shaky dabs.
static func line(img: Image, a: Vector2, b: Vector2, col: Color, thick: float, rng: RandomNumberGenerator) -> void:
	var n := int(a.distance_to(b) * 2.0) + 1
	for i in n + 1:
		var q := a.lerp(b, float(i) / n) + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))
		stamp(img, q, thick * 0.5, col)

# ---- wear ----

static func _rng(seed: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r

static func _noise(seed: int, feature_px: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 1.0 / maxf(2.0, feature_px)
	return n

# Paint a pixel over what is there; on a transparent pixel it only sets the colour with that alpha.
static func _paint(img: Image, x: int, y: int, col: Color, a: float) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height() or a <= 0.0:
		return
	var d := img.get_pixel(x, y)
	if d.a > 0.99:
		img.set_pixel(x, y, d.lerp(Color(col.r, col.g, col.b, 1.0), a))
	else:
		img.set_pixel(x, y, Color(col.r, col.g, col.b, maxf(d.a, a)))

# Fills the whole image: one large blotch scale (~1/4 image), one small (~1/32), plus fine grain. Never one flat colour.
static func blotches(img: Image, base: Color, seed: int, amount := 0.10) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var rng := _rng(seed)
	var big := _noise(seed, maxf(w, h) * 0.25)
	var small := _noise(seed + 7, maxf(w, h) / 32.0)
	for y in h:
		for x in w:
			var v := big.get_noise_2d(x, y) * 0.6 + small.get_noise_2d(x, y) * 0.4
			var k := 1.0 + v * amount * 2.5 + rng.randf_range(-1.0, 1.0) * amount * 0.3
			img.set_pixel(x, y, shade(base, k))

# Chipped paint near the image edges: distance to the edge decides, noise makes it ragged.
static func edge_chips(img: Image, chip_col: Color, seed: int, width_px: float, density: float) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var rng := _rng(seed)
	var n := _noise(seed, 3.0)
	for y in h:
		for x in w:
			var d := float(mini(mini(x, w - 1 - x), mini(y, h - 1 - y)))
			if d >= width_px:
				continue
			var nv := n.get_noise_2d(x, y) * 0.5 + 0.5 + rng.randf_range(-0.15, 0.15)
			if nv * density > d / width_px:
				_paint(img, x, y, chip_col, 1.0)

# Thin rust runs starting at each point and fading downwards.
static func rust_streaks(img: Image, from_points: Array[Vector2], seed: int, col := Palette.RUST) -> void:
	var rng := _rng(seed)
	for p in from_points:
		var len := rng.randi_range(maxi(4, img.get_height() / 12), maxi(6, img.get_height() / 4))
		var x := p.x
		for j in len:
			x += rng.randf_range(-0.2, 0.2)
			_paint(img, int(x), int(p.y) + j, col, 0.65 * (1.0 - float(j) / len))

# Darker dirt gradient over the bottom `frac` of the image.
static func grime(img: Image, seed: int, frac := 0.2) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var rng := _rng(seed)
	var y0 := int(h * (1.0 - frac))
	for y in range(y0, h):
		var t := float(y - y0) / maxf(1.0, h - y0)
		for x in w:
			var k := 1.0 - 0.38 * t * t * rng.randf_range(0.7, 1.0)  # starts at 0: no visible seam line
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, shade(c, k))

# A few thin light scratches inside `around`.
static func scratches(img: Image, around: Rect2i, seed: int, n: int) -> void:
	var rng := _rng(seed)
	for i in n:
		var a := Vector2(rng.randf_range(around.position.x, around.end.x), rng.randf_range(around.position.y, around.end.y))
		var b := a + Vector2.from_angle(rng.randf_range(-0.5, 0.5)) * rng.randf_range(6.0, 18.0)
		var steps := int(a.distance_to(b)) + 1
		for j in steps + 1:
			var q := a.lerp(b, float(j) / steps)
			_paint(img, int(q.x), int(q.y), Palette.TEXT_PAPER, 0.35)

# ---- stencil text ----

# 5 wide, 7 tall; '#' is paint. Extras are loose cells (x, y) for Polish marks (y -2..-1 above, 7 below).
const FONT := {
	"A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
	"C": [".####", "#....", "#....", "#....", "#....", "#....", ".####"],
	"D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
	"E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
	"F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
	"G": [".####", "#....", "#....", "#.###", "#...#", "#...#", ".###."],
	"H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"I": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "#####"],
	"J": ["....#", "....#", "....#", "....#", "....#", "#...#", ".###."],
	"K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
	"L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
	"M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
	"N": ["#...#", "##..#", "##..#", "#.#.#", "#..##", "#..##", "#...#"],
	"O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
	"Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
	"R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
	"S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
	"T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
	"U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
	"W": ["#...#", "#...#", "#...#", "#...#", "#.#.#", "##.##", "#...#"],
	"X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
	"Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
	"Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
	"0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
	"1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
	"2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
	"3": ["####.", "....#", "....#", ".###.", "....#", "....#", "####."],
	"4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
	"5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
	"6": [".###.", "#....", "#....", "####.", "#...#", "#...#", ".###."],
	"7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
	"8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
	"9": [".###.", "#...#", "#...#", ".####", "....#", "....#", ".###."],
	"-": [".....", ".....", ".....", "#####", ".....", ".....", "....."],
	".": [".....", ".....", ".....", ".....", ".....", ".##..", ".##.."],
	":": [".....", ".##..", ".##..", ".....", ".##..", ".##..", "....."],
	"!": ["..#..", "..#..", "..#..", "..#..", "..#..", ".....", "..#.."],
	"/": ["....#", "....#", "...#.", "..#..", ".#...", "#....", "#...."],
}
# Polish letters: [plain letter, extra cells].
const PL := {
	"Ą": ["A", [Vector2i(4, 7)]], "Ć": ["C", [Vector2i(3, -2), Vector2i(2, -1)]],
	"Ę": ["E", [Vector2i(4, 7)]], "Ł": ["L", [Vector2i(1, 3), Vector2i(2, 2)]],
	"Ń": ["N", [Vector2i(3, -2), Vector2i(2, -1)]], "Ó": ["O", [Vector2i(3, -2), Vector2i(2, -1)]],
	"Ś": ["S", [Vector2i(3, -2), Vector2i(2, -1)]], "Ź": ["Z", [Vector2i(3, -2), Vector2i(2, -1)]],
	"Ż": ["Z", [Vector2i(2, -1)]],
}

static func _glyph_rows(ch: String) -> Array:  # [rows, extras]
	if PL.has(ch):
		return [FONT[PL[ch][0]], PL[ch][1]]
	if FONT.has(ch):
		return [FONT[ch], []]
	return [[], []]  # space and anything unknown: a gap

static func _glyph_on(g: Array, cx: int, cy: int) -> bool:
	var rows: Array = g[0]
	if rows.size() > 0 and cx >= 0 and cx < 5 and cy >= 0 and cy < 7:
		return String(rows[cy])[cx] == "#"
	return (g[1] as Array).has(Vector2i(cx, cy))

# Blocky stencil letters (px_size = height of a capital in pixels): bridges in the stems, a 1-2 degree tilt,
# paint eroded by noise, each letter nudged 1-2 px like a badly aligned stencil. Text is upper-cased.
static func stencil_text(img: Image, text: String, pos: Vector2, px_size: float, seed: int, col := Palette.TEXT_PAPER) -> void:
	var rng := _rng(seed)
	var chars: Array = []
	for ch in text.to_upper():
		chars.append(_glyph_rows(ch))
	if chars.is_empty():
		return
	var c := maxf(1.0, px_size / 7.0)  # one font cell in pixels
	var adv := 6.0 * c
	var tilt := deg_to_rad(rng.randf_range(1.0, 2.0)) * (1.0 if rng.randf() < 0.5 else -1.0)
	var jit: Array = []
	for i in chars.size():
		jit.append(Vector2(rng.randi_range(-1, 1), rng.randi_range(-1, 1)))
	var eros := _noise(seed + 3, 3.0)
	var total := adv * chars.size()
	var reach := int(total + 4.0 * c + 4.0)
	for y in range(int(pos.y - 3.0 * c) - 3, int(pos.y + 9.0 * c) + 3 + int(absf(tilt) * total)):
		for x in range(int(pos.x) - 3, int(pos.x) + reach):
			var q := (Vector2(x + 0.5, y + 0.5) - pos).rotated(-tilt)
			var i := int(floorf(q.x / adv))
			if i < 0 or i >= chars.size():
				continue
			var l: Vector2 = q - Vector2(i * adv, 0.0) - jit[i]
			var u := l.x / c
			var v := l.y / c
			var cx := int(floorf(u))
			var cy := int(floorf(v))
			if cx < 0 or cx > 4 or not _glyph_on(chars[i], cx, cy):
				continue
			# Stencil bridge: a thin gap across the side stems halfway down.
			if (cx == 0 or cx == 4) and absf(v - 3.0) < 0.14 and _glyph_on(chars[i], cx, 2) and _glyph_on(chars[i], cx, 3):
				continue
			var n := eros.get_noise_2d(x, y)
			if rng.randf() < 0.04 or n > 0.4:
				continue
			_paint(img, x, y, shade(col, rng.randf_range(0.9, 1.04)), 1.0 if n < 0.15 else 0.7)

# ---- ready-made base textures ----

# kind: "concrete", "rust", "wood", "paint_green", "paper". Square, opaque, never flat.
# These are TILING bases: no grime band or edge chips here (they would repeat on every tile). Those go on a prop's
# own decal (PROP_STYLE_LESSONS "Base + decal"). These bases are NOT seamless; the seamless tiling textures of the shared place materials are in wear_tiles.gd (#445).
static func base_texture(kind: String, size: int, seed: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := _rng(seed + 11)
	match kind:
		"rust":
			blotches(img, Palette.RUST, seed, 0.16)
			var pts: Array[Vector2] = []
			for i in maxi(2, size / 12):
				pts.append(Vector2(rng.randf_range(0, size), rng.randf_range(0, size * 0.5)))
			rust_streaks(img, pts, seed + 1, Palette.WOOD_DARK)
		"wood":
			blotches(img, Palette.WOOD, seed, 0.08)
			var gr := FastNoiseLite.new()
			gr.seed = seed + 2
			gr.frequency = 0.04
			for y in size:  # grain runs along x: noise stretched in that direction
				for x in size:
					img.set_pixel(x, y, shade(img.get_pixel(x, y), 1.0 + gr.get_noise_2d(x * 0.15, y * 2.0) * 0.18))
		"paint_green":
			blotches(img, Palette.GAS_BOTTLE_GREEN, seed, 0.09)
		"paper":
			blotches(img, Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.12), seed, 0.07)
		_:  # concrete
			blotches(img, Palette.CONCRETE, seed, 0.10)
			scratches(img, Rect2i(0, 0, size, size), seed + 1, maxi(1, size / 24))
	return to_texture(img, 1)
