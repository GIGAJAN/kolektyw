# Painter of the scrapyard's weighing spot (#685): the scale, the counter, the cart, the metals, the buyer's notebook.
# Same rules and the same brush as the title stairwell (title_stairwell_art.gd, class Sheet): one whole picture per thing,
# colours only from Palette, lettering as strokes. Baked once by tools/bake_scrapyard_scale.gd to materials/scrapyard/.
# Only the handwriting (today's prices, the elevator slip) is written at open time: page() and slip() draw it on the baked paper.
extends RefCounted

const Title := preload("res://scripts/title_stairwell_art.gd")

const DIR := "res://materials/scrapyard/"
const METALS := ["steel", "aluminium", "lead", "brass", "copper_burnt", "copper_bright", "copper_ingot", "silver", "gold", "palladium", "platinum"]
const NAMES := ["scale_base", "scale_side", "scale_column", "platform", "dial", "bezel", "needle", "counter", "counter_edge", "wall", "cart", "cart_rail",
	"handle", "paper", "paper_left", "slip", "slant", "weight", "mug", "banknote", "coin", "tin", "beam_row",
	"steel", "aluminium", "lead", "brass", "copper_burnt", "copper_bright", "copper_ingot", "silver", "gold", "palladium", "platinum"]

# The page: 24 x 32 squares of 10 pixels, one letter to a square, one line to two rows of squares.
const SQ := 10
const COLS := 24
const ROWS := 32
const NAME_COL := 2
const OLD_END := 16   # the crossed-out price ends before this column
const PRICE_END := 21
const TOP := 2        # rows of squares above the first line

# Letters the stairwell did not need, on the same 4 x 6 grid.
const MORE := {
	"B": [[0, 0, 0, 6, 3, 6, 4, 5, 4, 3.8, 3, 3, 3.6, 2.2, 3.6, 0.8, 2.8, 0, 0, 0], [0, 3, 3, 3]], "F": [[4, 0, 0, 0, 0, 6], [0, 3, 3, 3]],
	"G": [[4, 1, 3, 0, 1, 0, 0, 1.2, 0, 4.8, 1, 6, 3, 6, 4, 5, 4, 3.4, 2.4, 3.4]], "H": [[0, 0, 0, 6], [4, 0, 4, 6], [0, 3, 4, 3]],
	"J": [[4, 0, 4, 5, 3, 6, 1, 6, 0, 5]], "L": [[0, 0, 0, 6, 4, 6]], "P": [[0, 6, 0, 0, 3, 0, 4, 1, 4, 2.4, 3, 3.4, 0, 3.4]],
	"Q": [[1, 0, 3, 0, 4, 1.2, 4, 4.8, 3, 6, 1, 6, 0, 4.8, 0, 1.2, 1, 0], [2.6, 4.4, 4.3, 6.6]], "T": [[0, 0, 4, 0], [2, 0, 2, 6]],
	"V": [[0, 0, 2, 6, 4, 0]], "X": [[0, 0, 4, 6], [4, 0, 0, 6]], "Y": [[0, 0, 2, 3, 4, 0], [2, 3, 2, 6]],
	"Ą": [[0, 6, 2, 0, 4, 6], [0.8, 4, 3.2, 4], [4, 6, 3.4, 7, 4.3, 7.4]], "Ę": [[4, 0, 0, 0, 0, 6, 4, 6], [0, 3, 3, 3], [3.6, 6, 3, 7, 4, 7.4]],
	"Ć": [[4, 1.4, 3, 0.4, 1, 0.4, 0, 1.4, 0, 4.8, 1, 6, 3, 6, 4, 5], [1.8, -0.6, 3, -1.9]], "Ń": [[0, 6, 0, 0, 4, 6, 4, 0], [1.6, -0.6, 2.8, -1.9]],
	"Ó": [[1, 0, 3, 0, 4, 1.2, 4, 4.8, 3, 6, 1, 6, 0, 4.8, 0, 1.2, 1, 0], [1.8, -0.8, 3, -2.1]],
	"Ś": [[4, 0.8, 3, 0, 1, 0, 0, 1, 0, 2.2, 4, 3.8, 4, 5, 3, 6, 1, 6, 0, 5.2], [1.8, -0.8, 3, -2.1]],
	"Ź": [[0, 0, 4, 0, 0, 6, 4, 6], [1.6, -0.8, 2.8, -2.1]], "Ż": [[0, 0, 4, 0, 0, 6, 4, 6], [1.8, -1.4, 2.4, -1.4]],
	"Г": [[0, 6, 0, 0, 4, 0]], "Р": [[0, 6, 0, 0, 3, 0, 4, 1, 4, 2.4, 3, 3.4, 0, 3.4]],
	"Ё": [[4, 0, 0, 0, 0, 6, 4, 6], [0, 3, 3, 3], [0.8, -1.4, 1.2, -1.4], [2.8, -1.4, 3.2, -1.4]],
	",": [[1.4, 5.4, 0.8, 7.2]], ".": [[1, 5.7, 1.4, 6]], ":": [[1.4, 1.8, 1.7, 2.1], [1.4, 5, 1.7, 5.3]], "-": [[0.6, 3.2, 3.4, 3]],
	"?": [[0, 1.2, 1, 0, 3, 0, 4, 1.2, 3.4, 2.6, 2, 3.4, 2, 4.4], [2, 5.7, 2.3, 6]], "!": [[2.2, 0, 1.9, 4.2], [1.8, 5.7, 2.1, 6]],
	"/": [[3.6, -0.4, 0.4, 6.6]], "(": [[3, -0.4, 1.8, 1.6, 1.8, 4.4, 3, 6.4]], ")": [[1, -0.4, 2.2, 1.6, 2.2, 4.4, 1, 6.4]],
}

static func glyph(ch: String) -> Array:
	return MORE.get(ch, Title.GLYPHS.get(Title.SAME.get(ch, ch), []))

# Painted lettering on a baked sheet (metres), one brush stroke after another.
static func letters(s: Title.Sheet, text: String, xm: float, ym: float, cw: float, ch: float, gap: float, rm: float, c: Color, al := 1.0, wob := 0.0, rag := 0.2, skip := 0.0) -> void:
	for i in text.length():
		var o := Vector2(xm + i * (cw + gap), ym + s.rng.randf_range(-1.0, 1.0) * wob)
		for p: Array in glyph(text[i]):
			for k in range(0, p.size() - 2, 2):
				s.line(o + Vector2(p[k] / 4.0 * cw, p[k + 1] / 6.0 * ch), o + Vector2(p[k + 2] / 4.0 * cw, p[k + 3] / 6.0 * ch), rm, c, al, wob * 0.5, rag, skip)

static func paint(n: String) -> Image:
	var me: RefCounted = (load("res://scripts/scrapyard_scale_art.gd") as GDScript).new()
	var s: Title.Sheet = me.call("_metal", n) if n in METALS else me.call("_" + n)
	return s.image()

static func _s(wm: float, hm: float, ppm: float, rnd_seed: int) -> Title.Sheet:
	return Title.Sheet.new(wm, hm, ppm, rnd_seed)

# ---- handwriting at open time ----

# One ballpoint: strokes 2 pixels wide that thin out, letters that lean and sit off the line. All in pixels of the picture.
static func _pen(img: Image, a: Vector2, b: Vector2, c: Color, al: float, rng: RandomNumberGenerator, wide := true) -> void:
	var n := maxi(1, int(a.distance_to(b) * 1.4))
	for i in n + 1:
		var q := a.lerp(b, float(i) / n)
		for o: Vector2i in ([Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1)] if wide else [Vector2i.ZERO]):
			var p := Vector2i(q) + o
			if p.x < 0 or p.y < 0 or p.x >= img.get_width() or p.y >= img.get_height():
				continue
			var k := al * (1.0 if o == Vector2i.ZERO else 0.45) * rng.randf_range(0.82, 1.0)
			img.set_pixelv(p, img.get_pixelv(p).lerp(c, k))

static func hand(img: Image, text: String, at: Vector2, pitch: float, size: Vector2, c: Color, al: float, rng: RandomNumberGenerator, wide := true) -> void:
	for i in text.length():
		var lean := rng.randf_range(0.02, 0.14)
		var o := at + Vector2(i * pitch, rng.randf_range(-0.8, 0.8))
		for p: Array in glyph(text[i]):
			for k in range(0, p.size() - 2, 2):
				var a := Vector2(p[k] / 4.0 * size.x + (6.0 - p[k + 1]) * lean, p[k + 1] / 6.0 * size.y)
				var b := Vector2(p[k + 2] / 4.0 * size.x + (6.0 - p[k + 3]) * lean, p[k + 3] / 6.0 * size.y)
				_pen(img, o + a, o + b, c, al, rng, wide)

static func line_y(line: int) -> float:
	return (TOP + line * 2) * SQ + 4.0

# Today's page. `lines` = [{text, price, old, change, have, tick}] ("price" empty = a heading over the next prices).
static func page(paper: Image, lines: Array, day: int) -> Image:
	var img := paper.duplicate() as Image
	var rng := RandomNumberGenerator.new()
	rng.seed = 685 + day
	var pen := Palette.GUARD_ARMBAND.lerp(Palette.NEAR_BLACK, 0.35)
	var red := Palette.EYE_VEIN
	var letter := Vector2(6.6, 12.0)
	for i in lines.size():
		var l: Dictionary = lines[i]
		var y := line_y(i)
		if String(l.get("price", "")) == "":
			hand(img, l["text"], Vector2(NAME_COL * SQ + 2, y), SQ, letter, pen, 0.95, rng)
			var end := (NAME_COL + String(l["text"]).length()) * SQ
			_pen(img, Vector2(NAME_COL * SQ, y + 15), Vector2(end, y + 14 + rng.randf_range(-1, 1)), pen, 0.8, rng, false)
			continue
		var al := 0.95 if l["have"] else 0.6
		hand(img, l["text"], Vector2(NAME_COL * SQ + 2, y), SQ, letter, pen, al, rng, l["have"])
		var price := String(l["price"])
		hand(img, price, Vector2((PRICE_END - price.length()) * SQ + 2, y), SQ, letter, pen, al, rng, l["have"])
		var old := String(l.get("old", ""))
		if old != "":  # a big move: yesterday's price struck out in red
			var x := (OLD_END - old.length()) * SQ + 2.0
			hand(img, old, Vector2(x, y + 1), SQ, letter, pen, al * 0.6, rng, false)
			_pen(img, Vector2(x - 3, y + 9), Vector2(x + old.length() * SQ, y + 4), red, 0.9, rng, false)
		var ch := int(l.get("change", 0))
		if ch != 0:  # a small arrow at the end of the line
			var m := Vector2((PRICE_END + 1) * SQ + 3, y + 6)
			var up := Vector2(0, -6 if ch > 0 else 6)
			var c := Palette.LAMPERIA_LINE if ch > 0 else red
			_pen(img, m - up, m + up, c, 0.9, rng, false)
			for side: float in [-3.5, 3.5]:
				_pen(img, m + up, m + up * 0.35 + Vector2(side, 0), c, 0.9, rng, false)
		if l.get("tick", false):  # weighed and paid
			_pen(img, Vector2(5, y + 5), Vector2(10, y + 11), red, 0.95, rng)
			_pen(img, Vector2(10, y + 11), Vector2(19, y - 4), red, 0.95, rng)
	img.generate_mipmaps()
	return img

# The slip nailed to the wall: what the elevator still needs.
static func slip(paper: Image, lines: Array) -> Image:
	var img := paper.duplicate() as Image
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	for i in mini(lines.size(), 6):
		var text := String(lines[i]).left(10)
		var big := i == 0
		hand(img, text, Vector2(9, 12 if big else 21 + i * 13), 13.0 if big else 6.8, Vector2(8, 12) if big else Vector2(4.4, 8.0), Palette.EYE_VEIN if big else Palette.PANEL_DARK, 0.95, rng, big)
	img.generate_mipmaps()
	return img

# ---- the scale ----

static func _enamel(s: Title.Sheet, chips: float, weight: Callable) -> void:
	var g := Palette.LOCO_GREEN.lerp(Palette.PAINT_GREEN_FADED, 0.55)
	s.base([g.lerp(Palette.OIL_GREEN_DARK, 0.25), g, g.lerp(Palette.TILE_GREEN_GREY, 0.3)], 0.09)
	s.peel([Palette.STEEL_DARK, Palette.RUST], chips, 0.035, 12, 0.0, 9.0, weight)

func _scale_base() -> Title.Sheet:  # front of the low casing, 0.38 x 0.09
	var s := _s(0.38, 0.09, 560.0, 6851)
	_enamel(s, 0.86, func(x: float, y: float) -> float: return maxf(0.0, y - 0.6) * 0.7 + maxf(0.0, 0.12 - minf(x, 1.0 - x)) * 2.4 + maxf(0.0, 0.2 - y) * 1.2)
	s.lip(0.01, 0.012, 0.36, 0.066, Palette.LICHEN, Palette.FOG_CELLAR, 0.5)
	# The plate with what it can carry
	s.rect(0.14, 0.022, 0.1, 0.04, Palette.FOG_CELLAR)
	s.rect(0.138, 0.02, 0.1, 0.04, Palette.GUARD_BRASS)
	letters(s, "500 КГ", 0.147, 0.03, 0.009, 0.019, 0.0055, 0.0016, Palette.FOG_CELLAR, 0.95, 0.0004, 0.1)
	for x: float in [0.024, 0.356]:
		s.bolt(x, 0.026, 0.004, 0.045)
	s.run(0.09, 0.0, 0.08, 0.009, Palette.RUST, 0.75)
	s.run(0.29, 0.0, 0.06, 0.007, Palette.RUST_BRIGHT, 0.6)
	s.dirt(Palette.FOG_CELLAR, 0.7, 0.05, 41, 0.45, func(_x: float, y: float) -> float: return clampf(y * 1.1 - 0.05, 0.0, 0.95))
	s.grain(0.06)
	return s

func _scale_side() -> Title.Sheet:
	var s := _s(0.3, 0.09, 420.0, 6852)
	_enamel(s, 0.8, func(x: float, y: float) -> float: return maxf(0.0, y - 0.5) * 0.7 + maxf(0.0, 0.15 - x) * 2.0)
	s.run(0.1, 0.0, 0.08, 0.01, Palette.RUST, 0.8)
	s.dirt(Palette.FOG_CELLAR, 0.7, 0.05, 41, 0.45, func(_x: float, y: float) -> float: return clampf(y * 1.1, 0.0, 0.95))
	s.grain(0.06)
	return s

func _scale_column() -> Title.Sheet:  # the neck that carries the dial, 0.12 x 0.2
	var s := _s(0.12, 0.2, 480.0, 6853)
	_enamel(s, 0.84, func(x: float, y: float) -> float: return maxf(0.0, 0.2 - minf(x, 1.0 - x)) * 1.3 + maxf(0.0, y - 0.7) * 0.8)
	s.bolt(0.02, 0.03, 0.004, 0.07)
	s.bolt(0.1, 0.03, 0.004, 0.05)
	s.dirt(Palette.FOG_CELLAR, 0.75, 0.05, 41, 0.42, func(_x: float, y: float) -> float: return y * 0.9)
	s.grain(0.06)
	return s

func _platform() -> Title.Sheet:  # 0.34 x 0.28 seen from above: tread plate, polished bare where everything is dragged on from the front right
	var s := _s(0.34, 0.28, 520.0, 6854)
	s.base([Palette.STEEL_DARK, Palette.GUARD_ZIP, Palette.LEAD_GREY], 0.07)
	# The tread pattern: short bars, alternately leaning
	for j in 14:
		for i in 17:
			var o := Vector2(0.01 + i * 0.02, 0.01 + j * 0.02)
			var d := Vector2(0.0045, 0.0045 if (i + j) % 2 else -0.0045)
			s.line(o - d + Vector2(0, 0.002), o + d + Vector2(0, 0.002), 0.0012, Palette.NEAR_BLACK, 0.7)
			s.line(o - d, o + d, 0.0012, Palette.FENCE_GREY, 0.85)
	s.dirt(Palette.RUST, 0.8, 0.07, 31, 0.44, func(x: float, y: float) -> float: return clampf(0.3 + Vector2(x - 0.6, y - 0.65).length() * 0.95, 0.0, 0.95))
	s.dirt(Palette.RUST_BRIGHT, 0.55, 0.04, 32, 0.55, func(x: float, y: float) -> float: return clampf(0.35 + Vector2(x - 0.6, y - 0.65).length() * 0.8, 0.0, 0.9))
	# The bare path: long bright scrapes from the front edge inwards
	for i in 170:
		var o := Vector2(0.21 + s.rng.randfn(0.0, 0.05), 0.28 - absf(s.rng.randfn(0.0, 0.09)))
		s.line(o, o + Vector2(s.rng.randf_range(-0.02, 0.01), -s.rng.randf_range(0.02, 0.08)), 0.0, Palette.ALUMINIUM_LIGHT if i % 3 == 0 else Palette.GUARD_CUFF_STEEL, 0.6, 0.0, 0.0, 0.15)
	s.dirt(Palette.FOG_CELLAR, 0.7, 0.05, 41, 0.5, func(x: float, y: float) -> float: return clampf(1.25 - minf(minf(x, 1.0 - x), minf(y, 1.0 - y) * 0.9) * 9.0, 0.0, 1.0))
	s.edge_wear(Palette.GUARD_CUFF_STEEL, 0.8, 0.005, 51)
	s.grain(0.07)
	return s

# The face: one turn of the long hand is 50 kg (a line for every kilo), the small dial counts to 500.
func _dial() -> Title.Sheet:
	var s := _s(0.26, 0.26, 680.0, 6855)
	var c := Vector2(0.13, 0.13)
	s.base([Palette.WHITEWASH_LIGHT, Palette.TEXT_PAPER.lerp(Palette.WHITEWASH_LIGHT, 0.5), Palette.WHITEWASH_LIGHT.lerp(Palette.PAPER, 0.3)], 0.08)
	s.dirt(Palette.WALLPAPER, 0.45, 0.07, 21, 0.47, func(x: float, y: float) -> float: return clampf(0.2 + Vector2(x - 0.5, y - 0.45).length() * 1.5, 0.0, 0.95))
	var ink := Palette.PANEL_DARK
	for k in 50:
		var d := Vector2.UP.rotated(k / 50.0 * TAU)
		var big := k % 10 == 0
		var mid := k % 5 == 0
		s.line(c + d * 0.115, c + d * (0.096 if big else (0.101 if mid else 0.107)), 0.0021 if big else (0.0013 if mid else 0.0), ink, 0.95, 0.0, 0.0)
	for i in 720:
		s.line(c + Vector2.UP.rotated(i / 720.0 * TAU) * 0.1155, c + Vector2.UP.rotated((i + 1) / 720.0 * TAU) * 0.1155, 0.0, ink, 0.9)
	for k in 5:
		var t := str(k * 10)
		var o := c + Vector2.UP.rotated(k / 5.0 * TAU) * 0.079
		var w := 0.0135
		letters(s, t, o.x - (t.length() * w + (t.length() - 1) * 0.006) * 0.5, o.y - 0.0115, w, 0.023, 0.006, 0.0021, ink, 0.97, 0.0003, 0.05)
	letters(s, "КГ", c.x - 0.013, c.y - 0.043, 0.0095, 0.015, 0.006, 0.0014, Palette.EYE_VEIN, 0.95, 0.0002, 0.05)
	# Small dial, hundreds
	var q := c + Vector2(0.0, 0.043)
	s.disc(q.x, q.y, 0.0265, Palette.PAPER, 0.35)
	for i in 180:
		s.disc(q.x + cos(i / 180.0 * TAU) * 0.0265, q.y + sin(i / 180.0 * TAU) * 0.0265, 0.0008, ink, 0.8)
	for k in 10:
		var d := Vector2.UP.rotated(k / 10.0 * TAU)
		s.line(q + d * 0.0255, q + d * (0.0185 if k % 2 == 0 else 0.022), 0.0011 if k % 2 == 0 else 0.0, ink, 0.95, 0.0, 0.0)
	# Rust creeping in under the rim, worst at the bottom where water stood; a crack in the enamel
	s.dirt(Palette.RUST, 0.8, 0.035, 31, 0.5, func(x: float, y: float) -> float: return clampf((Vector2(x - 0.5, y - 0.5).length() - 0.36) * 4.0 + maxf(0.0, y - 0.55) * 0.7, 0.0, 1.0))
	for i in 5:
		var a := s.rng.randf_range(-0.7, 0.7)
		s.run(c.x + sin(a) * 0.11, c.y - cos(a) * 0.112, s.rng.randf_range(0.015, 0.05), 0.004, Palette.RUST_BRIGHT, 0.55)
	s.crack(0.2, 0.05, 0.07, 1.9, Palette.SOOT, 0.7)
	for i in 14:  # flies were here
		s.disc(c.x + s.rng.randfn(0.0, 0.05), c.y + s.rng.randfn(0.0, 0.05), 0.0011, Palette.SOOT, 0.8)
	s.disc(c.x, c.y, 0.006, Palette.STEEL_DARK)
	s.grain(0.04)
	return s

func _bezel() -> Title.Sheet:  # the ring and the drum behind the dial, unrolled: 0.85 round, 0.07 deep
	var s := _s(0.85, 0.07, 400.0, 6856)
	_enamel(s, 0.8, func(x: float, y: float) -> float: return maxf(0.0, 0.3 - y) * 0.7 + 0.16 * absf(sin(x * PI * 3.0)))
	for i in 9:
		s.run(s.rng.randf() * 0.85, 0.0, s.rng.randf_range(0.02, 0.06), 0.008, Palette.RUST, 0.7)
	s.edge_wear(Palette.GUARD_CUFF_STEEL, 0.6, 0.006, 51)
	s.grain(0.07)
	return s

func _needle() -> Title.Sheet:  # black paint over steel, rubbed at the tip
	var s := _s(0.02, 0.13, 500.0, 6857)
	s.base([Palette.NEAR_BLACK, Palette.EYE_VEIN_DARK, Palette.NEAR_BLACK], 0.02)
	s.rect(0.0, 0.0, 0.02, 0.03, Palette.EYE_VEIN)
	s.scratches(0.0, 0.0, 0.02, 0.13, 12, Palette.FENCE_GREY, 0.6, 0.012)
	s.grain(0.08)
	return s

# ---- the room ----

func _counter() -> Title.Sheet:  # the tin top as seen from above, x -0.9 .. 0.9, z -0.76 .. 0.44 (top of the picture = the wall)
	var s := _s(1.8, 1.2, 330.0, 6858)
	s.base([Palette.LEAD_GREY, Palette.GUARD_ZIP, Palette.LEAD_GREY.lerp(Palette.FENCE_GREY, 0.45)], 0.22)
	# Three sheets, folded together and nailed along the folds
	for x: float in [0.52, 1.27]:
		s.rect(x, 0.0, 0.005, 1.2, Palette.NEAR_BLACK, 0.8)
		s.rect(x + 0.005, 0.0, 0.004, 1.2, Palette.GUARD_CUFF_STEEL, 0.6)
		for k in 9:
			s.disc(x + 0.018 + s.rng.randf_range(-0.004, 0.004), 0.05 + k * 0.13, 0.005, Palette.RUST, 0.9, 0.3)
	# Grease worked in for years, black at the wall and round the scale's feet
	s.dirt(Palette.FOG_CELLAR, 0.75, 0.2, 31, 0.43, func(x: float, y: float) -> float: return clampf(1.1 - y * 2.0 + absf(x - 0.55) * 0.35, 0.1, 1.0))
	s.dirt(Palette.RUST, 0.55, 0.14, 32, 0.56, func(_x: float, _y: float) -> float: return 0.72)
	# Dragged to and from the scale (its front edge is at z -0.2, x -0.03 .. 0.31): bare tin
	for i in 420:
		var o := Vector2(1.04 + s.rng.randfn(0.0, 0.22), 0.52 + s.rng.randfn(0.0, 0.08))
		s.line(o, o + Vector2(s.rng.randf_range(-0.12, 0.12), s.rng.randf_range(-0.05, 0.05)), 0.0, Palette.ALUMINIUM if i % 3 else Palette.NEAR_BLACK, 0.45, 0.0, 0.0, 0.2)
	# Rings of a mug
	for q: Vector2 in [Vector2(0.86, 0.5), Vector2(0.83, 0.42)]:
		for i in 160:
			if s.rng.randf() < 0.75:
				s.disc(q.x + cos(i / 160.0 * TAU) * 0.032, q.y + sin(i / 160.0 * TAU) * 0.032, 0.003, Palette.WOOD_DARK, 0.6)
	# Oil that ran from an engine once
	s.dirt(Palette.NEAR_BLACK, 0.85, 0.09, 33, 0.5, func(x: float, y: float) -> float: return clampf(1.2 - Vector2((x - 0.84) * 5.0, (y - 0.28) * 4.0).length(), 0.0, 1.0))
	s.grain(0.06)
	return s

func _counter_edge() -> Title.Sheet:  # the folded front edge, black with grease, bare where bellies and crates rub
	var s := _s(1.8, 0.07, 330.0, 6859)
	s.base([Palette.NEAR_BLACK, Palette.SOOT, Palette.FOG_CELLAR], 0.1)
	s.dirt(Palette.GUARD_ZIP, 0.8, 0.09, 31, 0.5, func(_x: float, y: float) -> float: return 0.75 - y * 0.6)
	s.scratches(0.0, 0.0, 1.8, 0.04, 60, Palette.ALUMINIUM, 0.5, 0.03)
	s.grain(0.08)
	return s

func _wall() -> Title.Sheet:  # board wall behind, x -1.0 .. 1.0, y 1.0 .. -0.1
	var s := _s(2.0, 1.1, 250.0, 6860)
	s.base([Palette.WOOD_DARK, Palette.WOOD, Palette.WOOD_DARK.lerp(Palette.VARNISH, 0.25)], 0.3)
	var gr := s.noise(0.4, 4, Vector2(2.4, 0.05))
	for y in s.h:
		for x in s.w:
			if gr[y * s.w + x] > 0.57:
				s.mix(x, y, Palette.FOG_CELLAR, 0.4)
	for k in 9:  # the gaps between boards, never quite level
		var y := 0.06 + k * 0.125 + s.rng.randf_range(-0.008, 0.008)
		s.line(Vector2(0.0, y), Vector2(2.0, y + s.rng.randf_range(-0.012, 0.012)), 0.004, Palette.NEAR_BLACK, 0.95, 0.001)
		for x: float in [0.2, 0.93, 1.72]:
			s.bolt(x + s.rng.randf_range(-0.01, 0.01), y + 0.05, 0.004, 0.05)
	# Whitewash once, now only patches of it
	s.dirt(Palette.WHITEWASH_DARK, 0.6, 0.16, 11, 0.5, func(x: float, y: float) -> float: return clampf(0.95 - absf(y - 0.66) * 1.4 - absf(x - 0.68) * 0.6, 0.0, 0.9))
	letters(s, "ПРИЁМ", 1.405, 0.665, 0.052, 0.082, 0.026, 0.0095, Palette.OXIDE_RED.lerp(Palette.BRICK_RED, 0.5), 0.95, 0.002, 0.35, 0.05)
	letters(s, "МЕТАЛЛА", 1.41, 0.785, 0.036, 0.055, 0.019, 0.0068, Palette.OXIDE_RED.lerp(Palette.BRICK_RED, 0.5), 0.9, 0.002, 0.35, 0.05)
	s.wash(Palette.FOG_CELLAR, 0.75, func(x: float, y: float) -> float: return maxf((y - 0.72) * 3.0, absf(x - 0.56) * 2.4 - 0.55))
	s.grain(0.07)
	return s

func _cart() -> Title.Sheet:  # the bed of the player's hand cart from above, 0.74 x 0.32
	var s := _s(0.74, 0.32, 420.0, 6861)
	s.base([Palette.STEEL_DARK, Palette.GUARD_ZIP.lerp(Palette.STEEL_DARK, 0.5), Palette.RUST.lerp(Palette.STEEL_DARK, 0.6)], 0.12)
	# An old road sign became the bed: what is left of its blue paint
	s.dirt(Palette.GUARD_OLD_CAP_TOP, 0.75, 0.11, 21, 0.45, func(x: float, y: float) -> float: return clampf(1.0 - absf(x - 0.35) * 0.9 - absf(y - 0.4) * 0.7, 0.0, 0.9))
	s.scratches(0.0, 0.0, 0.74, 0.32, 130, Palette.GUARD_CUFF_STEEL, 0.5, 0.09)
	s.scratches(0.0, 0.0, 0.74, 0.32, 60, Palette.NEAR_BLACK, 0.6, 0.06)
	s.dirt(Palette.FOG_CELLAR, 0.75, 0.08, 41, 0.45, func(x: float, y: float) -> float: return clampf(1.15 - minf(minf(x, 1.0 - x) * 2.0, minf(y, 1.0 - y)) * 5.0, 0.0, 1.0))
	s.grain(0.07)
	return s

func _cart_rail() -> Title.Sheet:
	var s := _s(0.74, 0.05, 420.0, 6862)
	s.base([Palette.RUST, Palette.STEEL_DARK, Palette.RUST.lerp(Palette.RUST_BRIGHT, 0.4)], 0.05)
	s.scratches(0.0, 0.0, 0.74, 0.02, 60, Palette.GUARD_CUFF_STEEL, 0.6, 0.03)
	for i in 6:
		s.bolt(0.05 + i * 0.128, 0.02, 0.004, 0.02)
	s.dirt(Palette.FOG_CELLAR, 0.7, 0.05, 41, 0.45, func(_x: float, y: float) -> float: return y * 0.9)
	s.grain(0.08)
	return s

func _handle() -> Title.Sheet:  # a water pipe; cloth tape where the hands go (top of the picture)
	var s := _s(0.06, 0.36, 420.0, 6863)
	s.base([Palette.RUST, Palette.STEEL_DARK, Palette.RUST_BRIGHT.lerp(Palette.RUST, 0.6)], 0.04)
	s.rect(0.0, 0.0, 0.06, 0.13, Palette.GUARD_OLD_COAT)
	for i in 9:
		s.line(Vector2(0.0, 0.004 + i * 0.015), Vector2(0.06, 0.011 + i * 0.015), 0.0015, Palette.NEAR_BLACK, 0.8)
	s.dirt(Palette.WALLPAPER_DARK, 0.6, 0.03, 31, 0.5, func(_x: float, y: float) -> float: return 0.7 if y < 0.36 else 0.0)
	s.grain(0.08)
	return s

# ---- paper ----

func _squared(s: Title.Sheet, margin_x: int) -> void:
	s.base([Palette.TEXT_PAPER.lerp(Palette.PAPER, 0.45), Palette.TEXT_PAPER.lerp(Palette.PAPER, 0.62), Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.25)], 0.12)
	for y in s.h:
		for x in s.w:
			if x % SQ == 0 or y % SQ == 0:
				s.mix(x, y, Palette.GUARD_OLD_CAP_TOP, 0.3)
	for y in s.h:
		s.mix(margin_x, y, Palette.GUARD_RIBBON, 0.55)

func _paper() -> Title.Sheet:  # the right page, 24 x 32 squares; the spine is at its left edge
	var s := _s(0.3, 0.4, 800.0, 6864)
	_squared(s, 17)
	# Thumbs: every day the same corner is turned with black hands
	for q: Array in [[0.284, 0.375, 0.017], [0.272, 0.352, 0.013], [0.29, 0.34, 0.012]]:
		for k in 5:
			for i in 26:
				var a := i / 26.0 * TAU
				var r: float = q[2] * (1.0 - k * 0.19)
				if s.rng.randf() < 0.7:
					s.disc(q[0] + cos(a) * r * 0.75, q[1] + sin(a) * r, 0.0011, Palette.SOOT, 0.3)
	s.dirt(Palette.SOOT, 0.4, 0.04, 31, 0.5, func(x: float, y: float) -> float: return clampf(x * 0.75 + y * 0.75 - 0.72, 0.0, 0.9))
	# The mug stood here
	for i in 420:
		var a := i / 420.0 * TAU
		if sin(a * 1.0 + 0.6) > -0.75:
			s.disc(0.222 + cos(a) * 0.036, 0.047 + sin(a) * 0.036 * 0.98, 0.0018 + 0.0012 * maxf(0.0, sin(a * 2.0)), Palette.WOOD, 0.32, 0.5)
	s.disc(0.17, 0.082, 0.003, Palette.WOOD, 0.45, 0.3)
	s.disc(0.162, 0.087, 0.0015, Palette.WOOD, 0.45, 0.3)
	# Machine oil soaked through, see-through and yellow
	s.dirt(Palette.WALLPAPER, 0.35, 0.05, 33, 0.5, func(x: float, y: float) -> float: return clampf(1.15 - Vector2((x - 0.15) * 2.6, (y - 0.93) * 4.0).length(), 0.0, 1.0))
	s.wash(Palette.FOG_CELLAR, 0.65, func(x: float, _y: float) -> float: return 1.0 - x * 16.0)  # falls away into the spine
	s.line(Vector2(0.0, 0.203), Vector2(0.3, 0.2), 0.0008, Palette.WALLPAPER_DARK, 0.4)
	s.edge_wear(Palette.WALLPAPER_DARK, 0.6, 0.004, 51)
	s.grain(0.035)
	return s

func _paper_left() -> Title.Sheet:  # yesterday's page, full of sums
	var s := _s(0.3, 0.4, 500.0, 6865)
	_squared(s, 14)
	for r in 11:
		var y := 0.03 + r * 0.031
		letters(s, ["12+7=19", "46×2", "92+375", "ВИТЯ 50", "8 4 0", "31+12", "ТОЛЯ 20", "467", "19 0 5", "2×55", "110"][r], 0.13 + s.rng.randf_range(-0.03, 0.02), y, 0.011, 0.017, 0.006, 0.0012, Palette.GUARD_ARMBAND, 0.7, 0.0008, 0.2)
	s.line(Vector2(0.06, 0.05), Vector2(0.27, 0.34), 0.0014, Palette.GUARD_ARMBAND, 0.6, 0.002)
	s.dirt(Palette.WALLPAPER, 0.5, 0.06, 33, 0.5, func(x: float, y: float) -> float: return 0.35 + y * 0.4 + x * 0.1)
	s.wash(Palette.FOG_CELLAR, 0.6, func(x: float, _y: float) -> float: return (x - 0.94) * 16.0)
	s.grain(0.05)
	return s

func _slip() -> Title.Sheet:  # back of a calendar page, one nail; 0.2 x 0.21, few pixels: it is seen from afar
	var s := _s(0.2, 0.21, 400.0, 6866)
	s.base([Palette.PAPER, Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.4), Palette.WALLPAPER_LIGHT], 0.08)
	s.dirt(Palette.WALLPAPER_DARK, 0.4, 0.05, 31, 0.5, func(x: float, y: float) -> float: return 0.3 + y * 0.45 + absf(x - 0.5) * 0.4)
	s.line(Vector2(0.0, 0.158), Vector2(0.2, 0.154), 0.001, Palette.WOOD, 0.5)
	s.disc(0.1, 0.012, 0.005, Palette.RUST)
	s.run(0.1, 0.016, 0.03, 0.005, Palette.RUST_BRIGHT, 0.6)
	s.edge_wear(Palette.WALLPAPER_DARK, 0.8, 0.005, 51)
	s.grain(0.05)
	return s

func _slant() -> Title.Sheet:  # the sloping board under the notebook
	var s := _s(0.5, 0.45, 300.0, 6867)
	s.base([Palette.VARNISH, Palette.WOOD, Palette.VARNISH.lerp(Palette.WOOD_DARK, 0.5)], 0.12)
	var gr := s.noise(0.2, 4, Vector2(1.8, 0.05))
	for i in s.p.size():
		if gr[i] > 0.56:
			s.mix(i % s.w, i / s.w, Palette.WOOD_DARK, 0.6)
	s.dirt(Palette.FOG_CELLAR, 0.7, 0.08, 41, 0.46, func(x: float, y: float) -> float: return 0.35 + y * 0.35 + absf(x - 0.5) * 0.5)
	s.edge_wear(Palette.VARNISH_LIGHT, 0.7, 0.01, 51)
	s.grain(0.07)
	return s

# ---- small things ----

func _weight() -> Title.Sheet:  # cast-iron weight
	var s := _s(0.2, 0.1, 420.0, 6868)
	s.base([Palette.STEEL_DARK, Palette.GUARD_CUFF, Palette.GUARD_ZIP], 0.03)
	letters(s, "5 КГ", 0.03, 0.035, 0.012, 0.024, 0.007, 0.0022, Palette.FENCE_GREY, 0.9)
	s.dirt(Palette.RUST, 0.7, 0.04, 31, 0.5, func(_x: float, y: float) -> float: return 0.35 + y * 0.5)
	s.edge_wear(Palette.GUARD_CUFF_STEEL, 0.6, 0.004, 51)
	s.grain(0.08)
	return s

func _mug() -> Title.Sheet:  # enamel mug, chipped at the rim, unrolled 0.22 x 0.09
	var s := _s(0.22, 0.09, 420.0, 6869)
	s.base([Palette.WHITEWASH_LIGHT, Palette.WHITEWASH_LIGHT.lerp(Palette.WHITEWASH_DARK, 0.5)], 0.05)
	s.rect(0.0, 0.0, 0.22, 0.006, Palette.GUARD_ARMBAND)
	s.peel([Palette.NEAR_BLACK, Palette.RUST], 0.84, 0.02, 12, 0.0, 9.0, func(_x: float, y: float) -> float: return maxf(0.0, 0.25 - y) * 0.9 + maxf(0.0, y - 0.8))
	for i in 4:
		s.run(s.rng.randf() * 0.22, 0.004, s.rng.randf_range(0.02, 0.06), 0.004, Palette.WOOD, 0.5)
	s.dirt(Palette.FOG_CELLAR, 0.6, 0.03, 41, 0.5, func(_x: float, y: float) -> float: return 0.2 + y * 0.6)
	s.grain(0.05)
	return s

func _banknote() -> Title.Sheet:  # an invented note: a rosette and a number, no portraits, no emblem
	var s := _s(0.12, 0.055, 640.0, 6870)
	var g := Palette.GLASS_BLOCK.lerp(Palette.PAPER, 0.5)
	s.base([g, g.lerp(Palette.PAPER, 0.4), g.lerp(Palette.LOCO_GREEN, 0.2)], 0.03)
	s.lip(0.004, 0.004, 0.112, 0.047, Palette.LOCO_GREEN, Palette.LOCO_GREEN, 0.8)
	for i in 300:
		var a := i / 300.0 * TAU
		s.disc(0.085 + cos(a) * (0.013 + 0.005 * sin(a * 8.0)), 0.0275 + sin(a) * (0.013 + 0.005 * sin(a * 8.0)), 0.0008, Palette.OIL_GREEN_DARK, 0.8)
	letters(s, "50", 0.012, 0.014, 0.017, 0.027, 0.007, 0.0026, Palette.OIL_GREEN_DARK, 0.95, 0.0, 0.05)
	s.rect(0.058, 0.0, 0.002, 0.055, Palette.WOOD, 0.45)
	s.dirt(Palette.WALLPAPER_DARK, 0.5, 0.03, 31, 0.5, func(x: float, y: float) -> float: return 0.35 + absf(x - 0.5) * 0.6 + absf(y - 0.5) * 0.4)
	s.edge_wear(Palette.WOOD, 0.6, 0.002, 51)
	s.grain(0.06)
	return s

func _coin() -> Title.Sheet:
	var s := _s(0.03, 0.03, 700.0, 6871)
	s.base([Palette.BRASS_DARK, Palette.GUARD_BRASS], 0.01)
	letters(s, "5", 0.011, 0.008, 0.008, 0.014, 0.0, 0.0013, Palette.RUST, 0.9)
	s.edge_wear(Palette.RUST, 0.7, 0.004, 51)
	s.grain(0.1)
	return s

func _tin() -> Title.Sheet:  # the small tins, matchbox and jar lids that precious bits are carried in
	var s := _s(0.16, 0.05, 520.0, 6872)
	s.base([Palette.GUARD_CUFF_STEEL, Palette.FENCE_GREY, Palette.LEAD_GREY], 0.02)
	s.rect(0.0, 0.012, 0.16, 0.024, Palette.OXIDE_RED, 0.85)
	s.scratches(0.0, 0.0, 0.16, 0.05, 40, Palette.ALUMINIUM_LIGHT, 0.5, 0.015)
	s.dirt(Palette.RUST, 0.7, 0.02, 31, 0.5, func(_x: float, y: float) -> float: return 0.35 + absf(y - 0.5) * 0.8)
	s.grain(0.08)
	return s

func _beam_row() -> Title.Sheet:  # the light that falls on one line of the page: a flat band with ragged ends
	var s := _s(1.0, 1.0, 128.0, 6873)
	s.p.fill(Color.BLACK)
	var n := s.noise(0.1, 3)
	for y in s.h:
		for x in s.w:
			var d := Vector2((x / 128.0 - 0.5) / 0.47, (y / 128.0 - 0.5) / 0.075)
			var v := 1.0 - maxf(absf(d.x), absf(d.y)) + (n[y * s.w + x] - 0.5) * 0.25
			s.p[y * s.w + x] = Color.WHITE * (1.0 if v > 0.2 else (0.45 if v > 0.0 else 0.0))
			s.p[y * s.w + x].a = 1.0
	return s

# ---- the metals: 0.12 x 0.12 of surface each, cut into pieces by the heaps ----

func _metal(id: String) -> Title.Sheet:
	var s := _s(0.12, 0.12, 640.0, 6880 + METALS.find(id))
	var all := func(_x: float, _y: float) -> float: return 0.72
	match id:
		"steel":  # rusted scrap with cut, bright edges
			s.base([Palette.RUST, Palette.RUST.lerp(Palette.STEEL_DARK, 0.5), Palette.GUARD_ZIP], 0.05)
			s.dirt(Palette.RUST_BRIGHT, 0.45, 0.03, 31, 0.6, all)
			s.scratches(0, 0, 0.12, 0.12, 40, Palette.GUARD_CUFF_STEEL, 0.7, 0.02)
		"aluminium":  # pale, dull, scratched
			s.base([Palette.ALUMINIUM, Palette.ALUMINIUM_LIGHT, Palette.ALUMINIUM.lerp(Palette.FENCE_GREY, 0.35)], 0.03)
			s.scratches(0, 0, 0.12, 0.12, 90, Palette.FENCE_GREY, 0.6, 0.025)
			s.dirt(Palette.SOOT, 0.5, 0.025, 31, 0.6, all)
		"lead":  # blue-grey, soft, knife cuts and white bloom
			s.base([Palette.LEAD_GREY, Palette.GUARD_OLD_CAP_CROWN, Palette.LEAD_GREY.lerp(Palette.STEEL_DARK, 0.4)], 0.04)
			s.dirt(Palette.WHITEWASH_DARK, 0.45, 0.025, 31, 0.6, all)
			s.scratches(0, 0, 0.12, 0.12, 16, Palette.ALUMINIUM_LIGHT, 0.7, 0.03)
		"brass":
			s.base([Palette.GUARD_BRASS, Palette.BRASS_DARK, Palette.GUARD_BRASS.lerp(Palette.WOOD, 0.4)], 0.025)
			s.dirt(Palette.WOOD_DARK, 0.6, 0.02, 31, 0.56, all)
			s.dirt(Palette.LOCO_GREEN, 0.6, 0.015, 32, 0.64, all)
			s.scratches(0, 0, 0.12, 0.12, 30, Palette.BRASS, 0.8, 0.015)
		"copper_burnt":  # wires along the picture: scorched, black remains of the sheath
			s.base([Palette.BRICK_DARK, Palette.BRICK_SOOT, Palette.SOOT], 0.02)
			_strands(s, Palette.NEAR_BLACK, Palette.BRICK)
			s.dirt(Palette.NEAR_BLACK, 0.8, 0.025, 31, 0.48, all)
		"copper_bright":
			s.base([Palette.COPPER, Palette.COPPER_DARK, Palette.COPPER.lerp(Palette.BRASS, 0.25)], 0.03)
			_strands(s, Palette.BRICK_DARK, Palette.SODIUM_LAMP)
		"copper_ingot":  # poured: a rough skin, darker pits
			s.base([Palette.COPPER_DARK, Palette.COPPER, Palette.BRICK_LIGHT], 0.03)
			s.dirt(Palette.BRICK_DARK, 0.7, 0.012, 31, 0.58, all)
			s.scratches(0, 0, 0.12, 0.12, 14, Palette.SODIUM_LAMP, 0.6, 0.02)
			s.edge_wear(Palette.BRICK_SOOT, 0.6, 0.008, 51)
		"silver":  # tarnished black in the hollows
			s.base([Palette.ALUMINIUM_LIGHT, Palette.GUARD_STRIPE, Palette.ALUMINIUM], 0.02)
			s.dirt(Palette.SOOT, 0.7, 0.015, 31, 0.58, all)
		"gold":  # gilded contacts
			s.base([Palette.GUARD_GOLD_TOOTH, Palette.BRASS, Palette.GUARD_PATCH_TEXT], 0.012)
			s.dirt(Palette.WOOD_DARK, 0.7, 0.01, 31, 0.6, all)
		"palladium":  # little ceramic capacitors, green and brown, in a heap
			s.base([Palette.SOOT, Palette.NEAR_BLACK], 0.02)
			for i in 330:
				var o := Vector2(s.rng.randf() * 0.12, s.rng.randf() * 0.12)
				var c: Color = [Palette.LOCO_GREEN, Palette.BRICK_LIGHT, Palette.OIL_GREEN_LIGHT, Palette.COPPER][s.rng.randi() % 4]
				s.rect(o.x - 0.004, o.y - 0.003, 0.0085, 0.0065, Palette.NEAR_BLACK)
				s.rect(o.x - 0.004, o.y - 0.003, 0.007, 0.005, c)
				s.rect(o.x - 0.004, o.y - 0.003, 0.007, 0.0016, Palette.TEXT_PAPER, 0.35)
		"platinum":  # cold white, clean
			s.base([Palette.GUARD_STRIPE, Palette.ALUMINIUM_LIGHT, Palette.DAYLIGHT_COLD], 0.02)
			s.scratches(0, 0, 0.12, 0.12, 40, Palette.GUARD_CUFF_STEEL, 0.7, 0.02)
	s.grain(0.09)
	return s

static func _strands(s: Title.Sheet, gap: Color, shine: Color) -> void:
	var wave := s.noise(0.05, 7, Vector2(1.0, 0.2))
	for y in s.h:
		for x in s.w:
			var k := posmod(y + int((wave[y / 6 * 6 * s.w + x] - 0.5) * 9.0), 6)
			if k == 0:
				s.mix(x, y, gap, 0.85)
			elif k == 2 and s.rng.randf() < 0.7:
				s.mix(x, y, shine, 0.5)
