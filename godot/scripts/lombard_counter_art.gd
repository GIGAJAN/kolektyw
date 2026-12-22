# Painter of the pawnshop counter (#686): the partition with its barred window, the counter, the hatch, what stands on the shelves.
# Same brush and rules as the scrapyard (scrapyard_scale_art.gd): one whole picture per thing, colours only from Palette,
# lettering as strokes. Baked once by tools/bake_lombard_counter.gd to materials/lombard/. Only the prices are written at open time.
extends RefCounted

const Title := preload("res://scripts/title_stairwell_art.gd")
const Pen := preload("res://scripts/scrapyard_scale_art.gd")

const DIR := "res://materials/lombard/"
const NAMES := ["counter", "wall", "frame", "grille", "glass", "shutter", "tray", "rules", "net", "scrap", "back", "shelf", "samovar", "clock_face",
	"clock_body", "deck", "deck_side", "boot", "lamp", "bulb", "coat", "beads", "ticket", "rag"]

static func paint(n: String) -> Image:
	var me: RefCounted = (load("res://scripts/lombard_counter_art.gd") as GDScript).new()
	return (me.call("_" + n) as Title.Sheet).image()

static func _s(wm: float, hm: float, ppm: float, rnd_seed: int) -> Title.Sheet:
	return Title.Sheet.new(wm, hm, ppm, rnd_seed)

# ---- the price, written at open time ----

# What he offers now, big; after a haggle the old price stays above it, struck out in red. `mood`: 1 he gave in, -1 offended, 0 not asked.
static func price(paper: Image, now: int, old: int, mood: int, rnd_seed: int) -> Image:
	var img := paper.duplicate() as Image
	var rng := RandomNumberGenerator.new()
	rng.seed = rnd_seed
	var pen := Palette.GUARD_ARMBAND.lerp(Palette.NEAR_BLACK, 0.45)
	var red := Palette.EYE_VEIN
	if mood == 0:
		_fat(img, str(now), Vector2(13, 17), 25.0, Vector2(18, 36), pen, rng)
		return _mips(img)
	_fat(img, str(old), Vector2(8, 8), 15.0, Vector2(10, 17), pen.lerp(Palette.PAPER, 0.25), rng)
	for k in 2:
		Pen._pen(img, Vector2(3, 20 + k * 3), Vector2(10 + 15 * str(old).length(), 11 + k * 3), red, 0.95, rng)
	var c := pen if mood > 0 else red
	_fat(img, str(now), Vector2(22, 32), 23.0, Vector2(16, 27), c, rng)
	# A stroke under the last word: rising when he added, falling when he took off
	Pen._pen(img, Vector2(64, 25 if mood < 0 else 10), Vector2(84, 10 if mood > 0 else 25), c, 0.0, rng)
	var tip := Vector2(80, 8 if mood > 0 else 25)
	var tail := Vector2(80, 25 if mood > 0 else 8)
	for o in 2:
		var d := Vector2(o, 0)
		Pen._pen(img, tail + d, tip + d, c, 0.95, rng)
		for side: float in [-6.0, 6.0]:
			Pen._pen(img, tip + d, tip + d + Vector2(side, 7.0 if mood > 0 else -7.0), c, 0.95, rng)
	return _mips(img)

static func _fat(img: Image, text: String, at: Vector2, pitch: float, size: Vector2, c: Color, rng: RandomNumberGenerator) -> void:
	var keep := rng.seed
	for o: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(1, 1)]:
		rng.seed = keep  # the same hand three times, so the stroke gets thick and not blurred
		Pen.hand(img, text, at + o, pitch, size, c, 0.95, rng)

static func _mips(img: Image) -> Image:
	img.generate_mipmaps()
	return img

# ---- the counter and the partition ----

func _wood(s: Title.Sheet, light: Color, mid: Color, dark: Color, along := Vector2(2.2, 0.06)) -> void:
	s.base([mid.lerp(dark, 0.4), mid, light], 0.2)
	var gr := s.noise(0.25, 4, along)
	for i in s.p.size():
		if gr[i] > 0.57:
			s.mix(i % s.w, i / s.w, dark, 0.55)

func _counter() -> Title.Sheet:  # from above, x -0.8 .. 0.8, z -0.8 .. 0.4 (top of the picture = far inside); the window is at z -0.22
	var s := _s(1.6, 1.2, 340.0, 6860)
	_wood(s, Palette.VARNISH_LIGHT, Palette.VARNISH, Palette.WOOD_DARK)
	for y: float in [0.38, 0.87]:  # three boards
		s.line(Vector2(0.0, y), Vector2(1.6, y + 0.004), 0.002, Palette.NEAR_BLACK, 0.9, 0.0005)
	# Varnish gone where elbows lean, down to grey wood
	s.dirt(Palette.WALLPAPER_DARK, 0.75, 0.13, 21, 0.45, func(x: float, y: float) -> float: return clampf(1.05 - absf(y - 0.66) * 3.4 - absf(absf(x - 0.5) - 0.2) * 0.9, 0.0, 0.95))
	s.dirt(Palette.FOG_CELLAR, 0.7, 0.12, 31, 0.45, func(_x: float, y: float) -> float: return clampf(1.1 - absf(y - 0.485) * 9.0, 0.25 if y < 0.4 else 0.1, 1.0))
	# The tray has run here for thirty years: two bright ruts and a scraped bed between them
	for i in 300:
		var x := 0.8 + s.rng.randf_range(-0.1, 0.1)
		var y := s.rng.randf_range(0.4, 0.74)
		s.line(Vector2(x, y), Vector2(x + s.rng.randf_range(-0.004, 0.004), y + s.rng.randf_range(0.03, 0.12)), 0.0, [Palette.STRAW, Palette.WALLPAPER, Palette.WOOD_DARK][i % 3], 0.55, 0.0, 0.0, 0.15)
	for x: float in [0.692, 0.908]:
		s.line(Vector2(x, 0.36), Vector2(x, 0.775), 0.0045, Palette.NEAR_BLACK, 0.9, 0.0008)
		s.line(Vector2(x + 0.005, 0.36), Vector2(x + 0.005, 0.772), 0.0018, Palette.WALLPAPER_LIGHT, 0.75, 0.0008)
	# Coins and rings dragged about
	for i in 130:
		var o := Vector2(0.8 + s.rng.randfn(0.0, 0.33), 0.72 + s.rng.randfn(0.0, 0.07))
		s.line(o, o + Vector2(s.rng.randf_range(-0.05, 0.05), s.rng.randf_range(-0.03, 0.03)), 0.0, Palette.STRAW if i % 3 else Palette.NEAR_BLACK, 0.55, 0.0, 0.0, 0.2)
	# Cigarettes laid down and forgotten: short black burns with a brown halo
	for q: Array in [[0.505, 0.852, 1.4], [0.53, 0.845, 1.75], [1.128, 0.86, 1.2], [1.335, 0.80, 2.0], [0.245, 0.80, 1.0], [1.045, 0.71, 0.3]]:
		var a := Vector2(q[0], q[1])
		var d := Vector2.from_angle(q[2]) * 0.03
		s.line(a, a + d, 0.007, Palette.RUST, 0.45, 0.001, 0.6)
		s.line(a, a + d * 0.9, 0.0038, Palette.NEAR_BLACK, 0.95, 0.0006, 0.2)
	# A glass of tea stood by the window
	for i in 200:
		if s.rng.randf() < 0.8:
			s.disc(1.09 + cos(i / 200.0 * TAU) * 0.036, 0.66 + sin(i / 200.0 * TAU) * 0.036, 0.0025, Palette.WOOD_DARK, 0.65)
	s.grain(0.07)
	return s

func _wall() -> Title.Sheet:  # the partition, x -1 .. 1, y 0.75 .. 0; the window x -0.44 .. 0.56 below y 0.4 is cut out
	var s := _s(2.0, 0.75, 340.0, 6861)
	s.base([Palette.LAMPERIA_GREEN.lerp(Palette.OIL_GREEN_DARK, 0.45), Palette.LAMPERIA_GREEN, Palette.LAMPERIA_GREEN.lerp(Palette.PAINT_GREEN_FADED, 0.45)], 0.24)
	# Boards show through the oil paint
	for x: float in [0.17, 0.335, 0.5, 1.61, 1.79]:
		s.line(Vector2(x, 0.0), Vector2(x + 0.003, 0.75), 0.0014, Palette.NEAR_BLACK, 0.7, 0.0006)
	s.worn([[0.5, 0.6, 0.12, 0.3, 0.9], [1.6, 0.55, 0.13, 0.32, 0.95], [0.9, 0.36, 0.3, 0.05, 0.6], [1.35, 0.34, 0.2, 0.06, 0.6], [0.28, 0.72, 0.35, 0.12, 0.8]], [Palette.OIL_GREEN_LIGHT, Palette.WALLPAPER_LIGHT, Palette.WOOD], 0.0, 0.75, 51, 3)
	Pen.letters(s, "ЛОМБАРД", 0.80, 0.272, 0.048, 0.056, 0.03, 0.0058, Palette.TEXT_PAPER, 0.93, 0.0014, 0.3, 0.05)
	for x: float in [0.72, 1.44]:
		s.line(Vector2(x, 0.3), Vector2(x + 0.045, 0.299), 0.003, Palette.TEXT_PAPER, 0.8, 0.001, 0.3, 0.1)
	# Shoulders and foreheads that leaned beside the window, soot from the stove pipe above
	s.dirt(Palette.FOG_CELLAR, 0.7, 0.12, 41, 0.45, func(x: float, y: float) -> float: return clampf(maxf(y * 1.25 - 0.45, 1.0 - absf(x - 0.28) * 14.0 - absf(y - 0.8)), 0.0, 0.95))
	for x: float in [0.12, 0.47, 1.6, 1.68]:
		s.run(x, 0.28, s.rng.randf_range(0.1, 0.3), 0.007, Palette.RUST, 0.5)
	s.grain(0.06)
	return s

func _frame() -> Title.Sheet:  # planks round the window and the abacus: the same green paint worn to the wood
	var s := _s(1.0, 0.12, 380.0, 6862)
	_wood(s, Palette.WOOD, Palette.WOOD_DARK, Palette.NEAR_BLACK)
	s.peel([Palette.PAINT_GREEN_FADED, Palette.LAMPERIA_GREEN], 0.62, 0.06, 12, 0.0, 9.0, func(x: float, _y: float) -> float: return 0.1 + 0.12 * absf(x - 0.5))
	s.scratches(0.0, 0.0, 1.0, 0.12, 30, Palette.STRAW, 0.5, 0.04)
	s.edge_wear(Palette.VARNISH_LIGHT, 0.7, 0.008, 51)
	s.grain(0.08)
	return s

func _grille() -> Title.Sheet:  # all the bars as one picture, x -0.44 .. 0.56, y 0.4 .. 0: grey-blue paint, held bare round the hatch
	var s := _s(1.0, 0.4, 420.0, 6863)
	s.base([Palette.GUARD_OLD_CAP_TOP, Palette.GUARD_OLD_CAP_TOP.lerp(Palette.PHONE_GREY, 0.45), Palette.GUARD_OLD_CAP_CROWN], 0.05)
	# Hands: a cloud on both sides of the hatch (its middle is x 0.44 here)
	var hands := func(x: float, y: float) -> float:
		return clampf(1.12 - minf(Vector2((x - 0.24) * 5.0, (y - 0.6) * 2.4).length(), Vector2((x - 0.66) * 5.0, (y - 0.56) * 2.4).length()), 0.0, 1.0)
	s.dirt(Palette.STEEL_DARK, 0.95, 0.03, 21, 0.42, hands)
	s.dirt(Palette.GUARD_CUFF_STEEL, 0.9, 0.025, 22, 0.58, hands)
	s.dirt(Palette.RUST, 0.85, 0.035, 31, 0.47, func(_x: float, y: float) -> float: return 0.42 + absf(y - 0.45) * 0.9)
	s.dirt(Palette.RUST_BRIGHT, 0.6, 0.02, 32, 0.55, func(_x: float, y: float) -> float: return 0.4 + absf(y - 0.4) * 0.9)
	s.grain(0.08)
	return s

func _glass() -> Title.Sheet:  # behind the bars, same place as the grille; alpha = how dirty
	var s := _s(1.0, 0.4, 420.0, 6864)
	s.p.fill(Palette.GLASS_BLOCK)
	var fog := s.noise(0.09, 1)
	var fine := s.noise(0.02, 2)
	var smear := s.noise(0.05, 3, Vector2(0.35, 1.8))
	for y in s.h:
		for x in s.w:
			var u := x / float(s.w)
			var v := y / float(s.h)
			var edge := minf(minf(u, 1.0 - u) * 2.5, minf(v, 1.0 - v))
			var by_hatch := clampf(1.0 - Vector2((u - 0.44) * 3.2, (v - 0.72) * 2.2).length(), 0.0, 1.0)
			var a := 0.05
			var c := Palette.GLASS_BLOCK
			if fog[y * s.w + x] + maxf(0.0, 0.16 - edge) * 3.0 > 0.62:  # dust in the corners
				a = 0.3
				c = Palette.WALLPAPER_DARK
			if smear[y * s.w + x] * 0.75 + by_hatch * 0.55 + fine[y * s.w + x] * 0.12 > 0.82:  # grease wiped about with a sleeve
				a = 0.2
				c = Palette.WALLPAPER_LIGHT
			if edge < 0.05 and fine[y * s.w + x] > 0.38:
				a = 0.75
				c = Palette.FOG_CELLAR
			c.a = a
			s.p[y * s.w + x] = c
	# Fingertips, in fours, where people pointed at things
	for q: Array in [[0.23, 0.25, 0.2], [0.27, 0.13, -0.3], [0.66, 0.24, 0.1], [0.71, 0.12, 0.5], [0.33, 0.3, 0.0], [0.6, 0.1, -0.2]]:
		for k in 4:
			var o := Vector2(q[0], q[1]) + Vector2((k - 1.5) * 0.017, absf(k - 1.4) * 0.006).rotated(q[2])
			for y in range(int((o.y - 0.011) * s.ppm), int((o.y + 0.011) * s.ppm)):
				for x in range(int((o.x - 0.007) * s.ppm), int((o.x + 0.007) * s.ppm)):
					var d := Vector2((x / s.ppm - o.x) / 0.0065, (y / s.ppm - o.y) / 0.0095).length()
					if d < 1.0 and int(d * 6.0 + 0.5) % 2 == 0:
						var c := Palette.WALLPAPER_LIGHT
						c.a = 0.42
						s.p[y * s.w + x] = c
	# A crack from the corner, held with brown tape
	var at := Vector2(0.99, 0.02)
	var ang := 2.4
	for i in 260:
		ang += s.rng.randf_range(-0.25, 0.25) + (2.45 - ang) * 0.1
		at += Vector2.from_angle(ang) / s.ppm
		var i0 := int(at.y * s.ppm) * s.w + int(at.x * s.ppm)
		var c := Palette.WHITEWASH_LIGHT
		c.a = 0.75
		if at.y < 0.4 and i0 >= 0 and i0 < s.p.size():
			s.p[i0] = c
	for y in range(int(0.085 * s.ppm), int(0.115 * s.ppm)):
		for x in range(int(0.82 * s.ppm), int(0.97 * s.ppm)):
			var c := Palette.VARNISH_LIGHT.lerp(Palette.WALLPAPER_DARK, fog[y * s.w + x])
			c.a = 0.85
			var skew := int((x / s.ppm - 0.82) * 0.25 * s.ppm)
			if s.rng.randf() < 0.96:
				s.p[mini(s.h - 1, y + skew) * s.w + x] = c
	return s

func _shutter() -> Title.Sheet:  # the plate that slides down over the hatch, 0.29 x 0.15
	var s := _s(0.29, 0.15, 520.0, 6865)
	s.base([Palette.GUARD_OLD_CAP_TOP, Palette.GUARD_OLD_CAP_TOP.lerp(Palette.PHONE_GREY, 0.5), Palette.GUARD_OLD_CAP_CROWN], 0.07)
	s.peel([Palette.STEEL_DARK, Palette.RUST], 0.78, 0.035, 12, 0.0, 9.0, func(x: float, y: float) -> float: return maxf(0.0, y - 0.72) * 1.3 + maxf(0.0, 0.1 - minf(x, 1.0 - x)) * 2.5 + 0.14 * clampf(1.0 - absf(x - 0.5) * 5.0, 0.0, 1.0))
	Pen.letters(s, "НЕ СТYЧАТЬ".replace("Ч", "4"), 0.052, 0.024, 0.0115, 0.02, 0.0065, 0.0017, Palette.TEXT_PAPER, 0.8, 0.0004, 0.3, 0.08)
	for q: Vector2 in [Vector2(0.018, 0.02), Vector2(0.272, 0.022), Vector2(0.018, 0.13), Vector2(0.272, 0.128)]:
		s.bolt(q.x, q.y, 0.0045, 0.03)
	s.scratches(0.0, 0.09, 0.29, 0.05, 45, Palette.GUARD_CUFF_STEEL, 0.7, 0.03)
	s.dirt(Palette.FOG_CELLAR, 0.65, 0.05, 41, 0.45, func(_x: float, y: float) -> float: return clampf(y * 0.9, 0.0, 0.9))
	s.edge_wear(Palette.ALUMINIUM, 0.8, 0.005, 51)
	s.grain(0.07)
	return s

func _tray() -> Title.Sheet:  # the inside from above, 0.22 x 0.17: tin, polished in the middle by coins
	var s := _s(0.22, 0.17, 560.0, 6866)
	s.base([Palette.LEAD_GREY, Palette.GUARD_ZIP, Palette.PHONE_GREY.lerp(Palette.LEAD_GREY, 0.5)], 0.05)
	s.dirt(Palette.FOG_CELLAR, 0.8, 0.04, 31, 0.45, func(x: float, y: float) -> float: return clampf(1.2 - minf(minf(x, 1.0 - x), minf(y, 1.0 - y)) * 6.0, 0.0, 1.0))
	for i in 150:
		var o := Vector2(0.11 + s.rng.randfn(0.0, 0.035), 0.09 + s.rng.randfn(0.0, 0.03))
		s.line(o, o + Vector2.from_angle(s.rng.randf_range(0.8, 2.3)) * s.rng.randf_range(0.01, 0.04), 0.0, Palette.ALUMINIUM_LIGHT if i % 3 else Palette.NEAR_BLACK, 0.6, 0.0, 0.0, 0.2)
	s.dirt(Palette.RUST, 0.7, 0.025, 32, 0.5, func(x: float, y: float) -> float: return clampf(0.95 - minf(minf(x, 1.0 - x), minf(y, 1.0 - y)) * 4.0, 0.0, 1.0))
	s.edge_wear(Palette.ALUMINIUM_LIGHT, 0.8, 0.004, 51)
	s.grain(0.07)
	return s

# ---- paper and card ----

func _paper_base(s: Title.Sheet) -> void:
	s.base([Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.55), Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.3), Palette.PAPER], 0.09)

func _rules() -> Title.Sheet:  # his rules, by hand on the back of some form, 0.22 x 0.29
	var s := _s(0.22, 0.29, 640.0, 6867)
	_paper_base(s)
	s.dirt(Palette.WALLPAPER, 0.5, 0.07, 31, 0.5, func(x: float, y: float) -> float: return 0.3 + y * 0.35 + absf(x - 0.5) * 0.5)
	s.line(Vector2(0.0, 0.147), Vector2(0.22, 0.143), 0.001, Palette.WALLPAPER_DARK, 0.7)
	var pen := Palette.GUARD_ARMBAND.lerp(Palette.NEAR_BLACK, 0.4)
	Pen.letters(s, "ZASADY", 0.034, 0.022, 0.0175, 0.03, 0.009, 0.0024, Palette.EYE_VEIN, 0.95, 0.0009, 0.15)
	s.line(Vector2(0.03, 0.061), Vector2(0.186, 0.058), 0.0016, Palette.EYE_VEIN, 0.9, 0.0008)
	var y := 0.077
	for t: String in ["1.TARG RAZ", "  NA RZECZ", "2.OBRAŻONY", "  DA MNIEJ", "3.ZWROTÓW", "  NIE MA"]:
		Pen.letters(s, t, 0.012 + s.rng.randf_range(0.0, 0.004), y, 0.0125, 0.0215, 0.0075, 0.00165, pen, 0.95, 0.0007, 0.15)
		y += 0.0335
	for x: float in [0.02, 0.196]:  # two nails, not level
		s.disc(x, 0.012 + x * 0.02, 0.005, Palette.RUST)
		s.run(x, 0.016, 0.035, 0.005, Palette.RUST_BRIGHT, 0.55)
	s.dirt(Palette.SOOT, 0.45, 0.04, 33, 0.52, func(x: float, y: float) -> float: return clampf(y * 0.8 + x * 0.5 - 0.35, 0.0, 0.9))
	s.edge_wear(Palette.WALLPAPER_DARK, 0.8, 0.005, 51)
	s.grain(0.05)
	return s

func _net() -> Title.Sheet:  # the card on a string: no. 0.19 x 0.105
	var s := _s(0.19, 0.105, 520.0, 6868)
	s.base([Palette.WALLPAPER_LIGHT, Palette.PAPER, Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.35)], 0.06)
	Pen.letters(s, "НЕТ", 0.026, 0.025, 0.037, 0.06, 0.015, 0.0056, Palette.EYE_VEIN, 0.97, 0.0015, 0.25)
	s.dirt(Palette.WOOD, 0.45, 0.04, 31, 0.5, func(x: float, y: float) -> float: return 0.3 + absf(x - 0.5) * 0.6 + absf(y - 0.5) * 0.4)
	for x: float in [0.03, 0.16]:
		s.disc(x, 0.01, 0.004, Palette.NEAR_BLACK)
	s.edge_wear(Palette.WALLPAPER_DARK, 0.9, 0.006, 51)
	s.grain(0.06)
	return s

func _scrap() -> Title.Sheet:  # what he writes prices on: 96 x 66 pixels, torn at one side
	var s := _s(0.96, 0.66, 100.0, 6869)
	_paper_base(s)
	for y in range(9, s.h, 11):
		for x in s.w:
			s.mix(x, y, Palette.GUARD_OLD_CAP_TOP, 0.22)
	s.dirt(Palette.WALLPAPER, 0.35, 0.3, 31, 0.52, func(x: float, y: float) -> float: return 0.35 + absf(x - 0.5) * 0.5 + y * 0.2)
	s.line(Vector2(0.62, 0.0), Vector2(0.6, 0.66), 0.0, Palette.WALLPAPER_DARK, 0.4)
	s.edge_wear(Palette.WALLPAPER_DARK, 0.75, 0.03, 51)
	s.grain(0.04)
	return s

func _rag() -> Title.Sheet:  # a man's checked handkerchief, washed thin, with oil on it; 0.18 x 0.18
	var s := _s(0.18, 0.18, 480.0, 6883)
	s.base([Palette.GUARD_OLD_CAP_TOP, Palette.GUARD_OLD_CAP_CROWN, Palette.GUARD_OLD_CAP_TOP.lerp(Palette.PHONE_GREY, 0.5)], 0.05)
	for y in s.h:
		for x in s.w:
			var k := (1 if (x + 3) % 22 < 5 else 0) + (1 if (y + 6) % 22 < 5 else 0)
			if k > 0 and (x + y) % 2 == 0 or k == 2:
				s.mix(x, y, Palette.WHITEWASH_LIGHT, 0.6)
			elif x % 22 == 14 or y % 22 == 12:
				s.mix(x, y, Palette.GUARD_ARMBAND, 0.6)
	s.dirt(Palette.WOOD_DARK, 0.6, 0.05, 31, 0.5, func(x: float, y: float) -> float: return 0.45 + absf(x - 0.4) * 0.6 + y * 0.12)
	s.dirt(Palette.FOG_CELLAR, 0.55, 0.03, 32, 0.6, func(_x: float, _y: float) -> float: return 0.75)
	s.edge_wear(Palette.WHITEWASH_DARK, 0.7, 0.005, 51)
	s.grain(0.1)
	return s

func _ticket() -> Title.Sheet:  # the tag tied to a pawned thing
	var s := _s(0.045, 0.07, 520.0, 6870)
	s.base([Palette.PAPER, Palette.WALLPAPER_LIGHT], 0.02)
	Pen.letters(s, "17", 0.009, 0.028, 0.011, 0.024, 0.005, 0.0018, Palette.EYE_VEIN, 0.9)
	s.disc(0.022, 0.009, 0.004, Palette.NEAR_BLACK)
	s.edge_wear(Palette.WALLPAPER_DARK, 0.8, 0.004, 51)
	s.grain(0.07)
	return s

# ---- the room behind ----

func _back() -> Title.Sheet:  # the wall behind the shelves, 2.2 x 0.9: old striped wallpaper, soot, a damp corner
	var s := _s(2.2, 0.9, 170.0, 6871)
	s.base([Palette.WALLPAPER_DARK, Palette.WALLPAPER, Palette.WALLPAPER_DARK.lerp(Palette.WOOD, 0.4)], 0.25)
	for y in s.h:
		for x in s.w:
			if x % 17 < 2 or x % 17 == 5:
				s.mix(x, y, Palette.RUST, 0.35)
	s.dirt(Palette.FOG_CELLAR, 0.75, 0.3, 31, 0.42, func(x: float, y: float) -> float: return 0.45 + absf(x - 0.55) * 0.7 + y * 0.15)
	s.dirt(Palette.WALLPAPER_LIGHT, 0.45, 0.12, 32, 0.62, func(_x: float, _y: float) -> float: return 0.75)
	s.grain(0.08)
	return s

func _shelf() -> Title.Sheet:  # one board, 2.0 x 0.18
	var s := _s(2.0, 0.18, 260.0, 6872)
	_wood(s, Palette.WOOD, Palette.WOOD_DARK, Palette.FOG_CELLAR)
	s.dirt(Palette.WALLPAPER_DARK, 0.6, 0.08, 31, 0.5, func(_x: float, y: float) -> float: return 0.75 - y * 0.5)  # dust, thickest at the back
	s.edge_wear(Palette.VARNISH_LIGHT, 0.6, 0.008, 51)
	s.grain(0.08)
	return s

func _samovar() -> Title.Sheet:  # unrolled brass belly: tarnish, a dent, soot at the bottom
	var s := _s(0.4, 0.3, 320.0, 6873)
	s.base([Palette.GUARD_BRASS, Palette.BRASS_DARK.lerp(Palette.GUARD_BRASS, 0.5), Palette.GUARD_BRASS.lerp(Palette.WOOD, 0.45)], 0.07)
	for y: float in [0.05, 0.062, 0.2, 0.215]:
		s.line(Vector2(0.0, y), Vector2(0.4, y), 0.0012, Palette.WOOD_DARK, 0.8)
	s.dirt(Palette.LOCO_GREEN, 0.6, 0.03, 31, 0.6, func(_x: float, y: float) -> float: return 0.6 + y * 0.2)
	s.dirt(Palette.FOG_CELLAR, 0.8, 0.06, 32, 0.45, func(_x: float, y: float) -> float: return clampf(y * 1.2 - 0.3, 0.0, 0.9))
	s.scratches(0.0, 0.0, 0.4, 0.3, 30, Palette.BRASS, 0.7, 0.03)
	s.grain(0.07)
	return s

func _clock_face() -> Title.Sheet:  # 0.12 across, stopped
	var s := _s(0.12, 0.12, 620.0, 6874)
	s.base([Palette.TEXT_PAPER, Palette.TEXT_PAPER.lerp(Palette.PAPER, 0.5)], 0.03)
	var c := Vector2(0.06, 0.06)
	for k in 12:
		var d := Vector2.UP.rotated(k / 12.0 * TAU)
		s.line(c + d * 0.053, c + d * (0.04 if k % 3 == 0 else 0.046), 0.002 if k % 3 == 0 else 0.0012, Palette.PANEL_DARK, 0.95, 0.0, 0.0)
	s.line(c, c + Vector2.UP.rotated(3.9) * 0.026, 0.0028, Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
	s.line(c, c + Vector2.UP.rotated(0.7) * 0.043, 0.0019, Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
	s.line(c, c + Vector2.UP.rotated(5.3) * 0.03, 0.0009, Palette.EYE_VEIN, 1.0, 0.0, 0.0)
	s.disc(c.x, c.y, 0.004, Palette.RUST)
	s.dirt(Palette.WALLPAPER_DARK, 0.6, 0.03, 31, 0.5, func(x: float, y: float) -> float: return clampf(Vector2(x - 0.5, y - 0.5).length() * 1.8, 0.0, 0.95))
	s.crack(0.03, 0.09, 0.07, -0.7, Palette.SOOT, 0.8)
	s.grain(0.05)
	return s

func _clock_body() -> Title.Sheet:  # enamelled tin, the clock's drum and its bells
	var s := _s(0.2, 0.08, 480.0, 6875)
	s.base([Palette.OXIDE_RED, Palette.GUARD_RIBBON, Palette.OXIDE_RED.lerp(Palette.RUST, 0.5)], 0.04)
	s.peel([Palette.STEEL_DARK, Palette.GUARD_CUFF_STEEL], 0.74, 0.02, 12, 0.0, 9.0, func(_x: float, y: float) -> float: return absf(y - 0.5) * 0.35)
	s.dirt(Palette.FOG_CELLAR, 0.6, 0.03, 41, 0.5, func(_x: float, y: float) -> float: return y * 0.8)
	s.grain(0.08)
	return s

func _deck() -> Title.Sheet:  # front of a tape recorder, 0.32 x 0.17, no maker's name
	var s := _s(0.32, 0.17, 480.0, 6876)
	s.base([Palette.SOOT, Palette.STEEL_DARK, Palette.PANEL_DARK], 0.06)
	for x: float in [0.055, 0.265]:  # two speakers behind punched tin
		s.disc(x, 0.095, 0.046, Palette.GUARD_ZIP)
		s.disc(x, 0.095, 0.041, Palette.NEAR_BLACK)
		for i in 13:
			for j in 13:
				var q := Vector2(i - 6, j - 6) * 0.0063
				if q.length() < 0.039:
					s.disc(x + q.x, 0.095 + q.y, 0.0014, Palette.PHONE_GREY, 0.8)
	s.rect(0.108, 0.062, 0.104, 0.064, Palette.PHONE_GREY)
	s.rect(0.114, 0.068, 0.092, 0.044, Palette.CAB_GLASS)
	for x: float in [0.138, 0.182]:
		s.disc(x, 0.089, 0.012, Palette.TEXT_PAPER)
		s.disc(x, 0.089, 0.006, Palette.NEAR_BLACK)
	s.rect(0.02, 0.014, 0.28, 0.022, Palette.TEXT_PAPER.lerp(Palette.WALLPAPER, 0.4))
	for i in 34:
		s.rect(0.028 + i * 0.008, 0.016, 0.001, 0.009 if i % 4 else 0.014, Palette.PANEL_DARK)
	s.rect(0.19, 0.013, 0.003, 0.024, Palette.WARNING_RED)
	for i in 6:  # keys, one gone
		if i != 3:
			s.rect(0.108 + i * 0.0178, 0.134, 0.015, 0.018, Palette.ALUMINIUM)
			s.lip(0.108 + i * 0.0178, 0.134, 0.015, 0.018, Palette.ALUMINIUM_LIGHT, Palette.NEAR_BLACK)
	s.dirt(Palette.WALLPAPER_DARK, 0.4, 0.05, 31, 0.56, func(_x: float, y: float) -> float: return 0.8 - y * 0.25)
	s.edge_wear(Palette.PHONE_GREY, 0.7, 0.005, 51)
	s.grain(0.07)
	return s

func _deck_side() -> Title.Sheet:
	var s := _s(0.32, 0.1, 320.0, 6877)
	s.base([Palette.SOOT, Palette.STEEL_DARK, Palette.PANEL_DARK], 0.06)
	s.dirt(Palette.WALLPAPER_DARK, 0.5, 0.05, 31, 0.5, func(_x: float, y: float) -> float: return 0.8 - y * 0.4)
	s.scratches(0.0, 0.0, 0.32, 0.1, 30, Palette.PHONE_GREY, 0.6, 0.03)
	s.edge_wear(Palette.PHONE_GREY, 0.7, 0.005, 51)
	s.grain(0.08)
	return s

func _boot() -> Title.Sheet:  # leather, cracked over the instep, grey with old mud at the sole (bottom)
	var s := _s(0.3, 0.3, 360.0, 6878)
	s.base([Palette.WOOD_DARK, Palette.GUARD_REVOLVER_GRIP, Palette.VARNISH.lerp(Palette.WOOD_DARK, 0.6)], 0.06)
	for i in 26:
		var o := Vector2(s.rng.randf() * 0.3, s.rng.randf_range(0.12, 0.24))
		s.line(o, o + Vector2(s.rng.randf_range(0.01, 0.04), s.rng.randf_range(-0.006, 0.006)), 0.0, Palette.NEAR_BLACK, 0.8, 0.001)
	s.dirt(Palette.DIRT, 0.75, 0.05, 31, 0.45, func(_x: float, y: float) -> float: return clampf(y * 1.7 - 0.9, 0.0, 0.95))
	s.scratches(0.0, 0.0, 0.3, 0.3, 40, Palette.STRAW, 0.5, 0.02)
	s.grain(0.08)
	return s

func _lamp() -> Title.Sheet:  # the desk lamp's shade and foot: green enamel, chipped
	var s := _s(0.3, 0.12, 420.0, 6879)
	s.base([Palette.LOCO_GREEN, Palette.OIL_GREEN_DARK, Palette.LOCO_GREEN.lerp(Palette.TILE_GREEN_GREY, 0.25)], 0.05)
	s.peel([Palette.STEEL_DARK, Palette.RUST], 0.76, 0.025, 12, 0.0, 9.0, func(_x: float, y: float) -> float: return maxf(0.0, y - 0.75) * 1.2 + maxf(0.0, 0.2 - y) * 0.8)
	s.dirt(Palette.WALLPAPER_DARK, 0.5, 0.04, 31, 0.54, func(_x: float, y: float) -> float: return 0.8 - y * 0.4)
	s.grain(0.07)
	return s

func _bulb() -> Title.Sheet:  # the hot inside of the shade
	var s := _s(0.1, 0.1, 320.0, 6880)
	s.p.fill(Palette.TORCH_BULB)
	for y in s.h:
		for x in s.w:
			var d := Vector2(x / float(s.w) - 0.5, y / float(s.h) - 0.5).length() * 2.0
			s.p[y * s.w + x] = Palette.GUARD_LENS if d < 0.42 else (Palette.FLASHLIGHT if d < 0.66 else Palette.TORCH_BULB.lerp(Palette.RUST_BRIGHT, 0.45))
	return s

func _coat() -> Title.Sheet:  # whoever sits back there, out of the light
	var s := _s(0.5, 0.5, 160.0, 6881)
	s.base([Palette.GUARD_COAT_DARK, Palette.NEAR_BLACK, Palette.GUARD_COAT], 0.12)
	s.dirt(Palette.GUARD_OLD_COAT_DARK, 0.6, 0.06, 31, 0.58, func(_x: float, y: float) -> float: return 0.85 - y * 0.4)
	s.grain(0.1)
	return s

func _beads() -> Title.Sheet:  # a wire of the abacus: ten beads, the middle two dark
	var s := _s(0.2, 0.03, 420.0, 6882)
	s.p.fill(Palette.STEEL_DARK)
	for i in 10:
		var x := 0.004 + i * 0.0145 + (0.045 if i > 6 else 0.0)
		s.rect(x, 0.0, 0.0125, 0.03, Palette.NEAR_BLACK if i in [4, 5] else Palette.VARNISH_LIGHT)
		s.rect(x + 0.003, 0.0, 0.003, 0.03, Palette.GUARD_ZIP if i in [4, 5] else Palette.STRAW)
		s.rect(x + 0.0105, 0.0, 0.002, 0.03, Palette.FOG_CELLAR)
	s.grain(0.1)
	return s
