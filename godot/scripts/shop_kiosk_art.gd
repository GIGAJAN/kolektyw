# Painter of the kiosk (#760), PROVISIONAL until the art pass: one whole picture per thing, colours only from Palette,
# lettering as strokes. Baked once by tools/bake_shop_kiosk.gd to materials/shop/. Only the price is written at open time.
extends RefCounted

const Title := preload("res://scripts/title_stairwell_art.gd")
const Pen := preload("res://scripts/scrapyard_scale_art.gd")

const DIR := "res://materials/shop/"
const NAMES := ["wall", "back", "shelf", "bars", "glass", "sill", "tray", "sign", "card", "card_back"]

static func paint(n: String) -> Image:
	var me: RefCounted = (load("res://scripts/shop_kiosk_art.gd") as GDScript).new()
	return (me.call("_" + n) as Title.Sheet).image()

static func _s(wm: float, hm: float, ppm: float, rnd_seed: int) -> Title.Sheet:
	return Title.Sheet.new(wm, hm, ppm, rnd_seed)

# The card of one thing: the price in thick ballpoint, or the back of it turned over with "НЕТ".
static func card(paper: Image, price: int, turned: bool, rnd_seed: int) -> Image:
	var img := paper.duplicate() as Image
	var rng := RandomNumberGenerator.new()
	rng.seed = rnd_seed
	var ink := Palette.GUARD_ARMBAND.lerp(Palette.NEAR_BLACK, 0.45)
	var text := "НЕТ" if turned else str(price)
	var pitch := 17.0
	var size := Vector2(12, 24) if not turned else Vector2(11, 18)
	if text.length() > 3:  # four figures (the grinder, #864): a tighter hand, or the card cuts them off
		pitch = 11.0
		size = Vector2(8, 22)
	var x := (img.get_width() - text.length() * pitch - (0.0 if turned else 17.0)) * 0.5
	var y := (img.get_height() - size.y) * 0.5
	var keep := rng.seed
	for o: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(1, 1)]:
		rng.seed = keep  # the same hand three times: a thick stroke, not a blur
		Pen.hand(img, text, Vector2(x, y) + o, pitch, size, ink, 0.95, rng)
		if not turned:
			Pen.hand(img, "Р", Vector2(x + text.length() * pitch + 3.0, y + 10.0) + o, pitch, Vector2(8, 13), ink, 0.95, rng)
	img.generate_mipmaps()
	return img

func _wall() -> Title.Sheet:  # the whole front, x -0.9 .. 0.9, y 0.8 .. -0.5: blue-green kiosk paint over sheet steel
	var s := _s(1.8, 1.3, 260.0, 7600)
	s.base([Palette.OIL_GREEN_DARK, Palette.LOCO_GREEN, Palette.LOCO_GREEN.lerp(Palette.PAINT_GREEN_FADED, 0.4)], 0.3)
	for x: float in [0.33, 1.47]:  # where the sheets are joined
		s.line(Vector2(x, 0.0), Vector2(x + 0.004, 1.3), 0.002, Palette.NEAR_BLACK, 0.8, 0.0006)
		for i in 9:
			s.bolt(x + 0.022, 0.06 + i * 0.148, 0.006, 0.07 if i % 3 == 1 else 0.02)
	s.dirt(Palette.RUST, 0.85, 0.11, 21, 0.56, func(_x: float, y: float) -> float: return clampf((y - 0.82) * 2.6, 0.0, 1.0))
	s.dirt(Palette.MUD, 0.8, 0.07, 31, 0.5, func(_x: float, y: float) -> float: return clampf((y - 1.0) * 3.5, 0.0, 1.0))
	s.dirt(Palette.FOG_CELLAR, 0.6, 0.16, 41, 0.5, func(x: float, y: float) -> float: return clampf(0.7 - y * 1.6 + absf(x - 0.9) * 0.2, 0.0, 0.9))
	for x: float in [0.21, 0.52, 1.31, 1.62, 1.66]:
		s.run(x, s.rng.randf_range(0.02, 0.3), s.rng.randf_range(0.12, 0.4), 0.008, Palette.RUST, 0.5)
	s.scratches(0.3, 0.75, 1.2, 0.2, 70, Palette.PAINT_GREEN_FADED, 0.7, 0.05)
	s.grain(0.07)
	return s

func _back() -> Title.Sheet:  # the whole inside in one picture: dim boards with old newsprint, and the two nail boards (#1050)
	var s := _s(1.488, 0.615, 320.0, 7601)
	s.base([Palette.WOOD_DARK.lerp(Palette.FOG_CELLAR, 0.4), Palette.WOOD_DARK, Palette.WALLPAPER_DARK.lerp(Palette.WOOD_DARK, 0.6)], 0.14)
	for x: float in [0.394, 0.564, 0.744, 0.934, 1.104]:
		s.line(Vector2(x, 0.0), Vector2(x + 0.004, 0.615), 0.0015, Palette.NEAR_BLACK, 0.8, 0.0005)
	for q: Array in [[0.344, 0.09, 0.2, 0.15], [0.874, 0.31, 0.23, 0.17]]:
		s.rect(q[0], q[1], q[2], q[3], Palette.WALLPAPER, 0.6)
		for i in 11:
			s.line(Vector2(q[0] + 0.015, q[1] + 0.02 + i * 0.012), Vector2(q[0] + q[2] - 0.02, q[1] + 0.02 + i * 0.012), 0.001, Palette.SOOT, 0.55, 0.0005, 0.3, 0.3)
	s.dirt(Palette.FOG_CELLAR, 0.8, 0.12, 21, 0.45, func(x: float, y: float) -> float: return clampf(absf(x - 0.744) * 1.6 + absf(y - 0.3), 0.0, 0.9) if absf(x - 0.744) < 0.44 else 0.15)
	for x0: float in [0.0, 1.17]:  # hardboard, painted pale once, handled brown; pencil lines round tools that are long sold
		var ink := Palette.WOOD_DARK
		s.rect(x0, 0.0, 0.318, 0.615, Palette.PAPER, 0.8)
		s.dirt(Palette.WOOD_DARK, 0.7, 0.09, 31, 0.6, func(x: float, y: float) -> float: return clampf(0.3 + y * 0.7, 0.0, 0.95) if absf(x - x0 - 0.159) < 0.159 else 0.0)
		s.dirt(Palette.WALLPAPER, 0.6, 0.05, 41, 0.55, func(x: float, _y: float) -> float: return 0.8 if absf(x - x0 - 0.159) < 0.159 else 0.0)
		for y: float in [0.06, 0.14, 0.22, 0.31, 0.39, 0.47, 0.55]:
			for k in 6:
				s.rect(x0 + 0.045 + k * 0.045 + s.rng.randf_range(-0.002, 0.002), y + s.rng.randf_range(-0.002, 0.002), 0.005, 0.005, Palette.NEAR_BLACK, 0.8)
		s.line(Vector2(x0 + 0.06, 0.12), Vector2(x0 + 0.21, 0.09), 0.001, ink, 0.6, 0.001)
		s.line(Vector2(x0 + 0.21, 0.09), Vector2(x0 + 0.24, 0.2), 0.001, ink, 0.6, 0.001)
		s.run(x0 + 0.11, 0.09, 0.2, 0.006, Palette.RUST, 0.55)
		s.run(x0 + 0.215, 0.33, 0.16, 0.006, Palette.RUST, 0.55)
	s.grain(0.07)
	return s

func _shelf() -> Title.Sheet:
	var s := _s(0.84, 0.84, 300.0, 7602)  # square: a box face takes a piece of it at its own scale
	s.base([Palette.WOOD_DARK, Palette.WOOD, Palette.VARNISH], 0.1)
	s.dirt(Palette.SOOT, 0.7, 0.05, 11, 0.52, func(_x: float, _y: float) -> float: return 0.8)
	s.scratches(0.0, 0.0, 0.84, 0.84, 300, Palette.STRAW, 0.5, 0.04)
	s.edge_wear(Palette.WALLPAPER_LIGHT, 0.6, 0.008, 21)
	s.grain(0.08)
	return s

func _bars() -> Title.Sheet:  # painted steel, rubbed bare and rusting
	var s := _s(0.52, 0.52, 380.0, 7603)
	s.base([Palette.GUARD_OLD_CAP_TOP, Palette.PHONE_GREY, Palette.GUARD_OLD_CAP_CROWN], 0.06)
	s.dirt(Palette.RUST, 0.8, 0.04, 11, 0.52, func(_x: float, _y: float) -> float: return 0.85)
	s.scratches(0.0, 0.0, 0.52, 0.52, 110, Palette.ALUMINIUM, 0.5, 0.03)
	s.grain(0.08)
	return s

func _glass() -> Title.Sheet:  # nearly clear: grime in the corners and two slanting wipes
	var s := _s(0.84, 0.52, 320.0, 7604)
	s.p.fill(Color(Palette.GLASS_DIRTY, 0.085))  # never under 0.08: the import repaints nearly clear pixels
	var n := s.noise(0.14, 11)
	for y in s.h:
		for x in s.w:
			var edge := maxf(absf(x / float(s.w) - 0.5), absf(y / float(s.h) - 0.5)) * 2.0
			var dirty := clampf((edge - 0.72) * 2.0 + (n[y * s.w + x] - 0.62) * 0.8, 0.0, 0.5)
			var slant := fposmod(x / float(s.w) * 1.3 + y / float(s.h) * 0.5, 1.0)
			if dirty > 0.02:
				s.p[y * s.w + x] = Color(Palette.GLASS_DIRTY.lerp(Palette.DIRT, 0.5), 0.085 + dirty)
			elif (slant > 0.21 and slant < 0.25) or (slant > 0.29 and slant < 0.3):
				s.p[y * s.w + x] = Color(Palette.GLASS_BLOCK, 0.14)
	return s

func _sill() -> Title.Sheet:
	var s := _s(0.96, 0.15, 340.0, 7605)
	s.base([Palette.STEEL_DARK, Palette.GUARD_OLD_CAP_CROWN, Palette.FENCE_GREY], 0.09)
	s.dirt(Palette.RUST, 0.75, 0.06, 11, 0.55, func(x: float, _y: float) -> float: return clampf(absf(x - 0.48) * 2.2, 0.2, 1.0))
	s.scratches(0.3, 0.0, 0.36, 0.15, 90, Palette.ALUMINIUM, 0.55, 0.05)
	s.grain(0.08)
	return s

func _tray() -> Title.Sheet:  # cream enamel chipped to the black iron
	var s := _s(0.18, 0.1, 500.0, 7606)
	s.base([Palette.WHITEWASH_DARK, Palette.WHITEWASH_LIGHT, Palette.PLASTER], 0.05)
	s.dirt(Palette.STEEL_DARK, 1.0, 0.012, 11, 0.66, func(x: float, y: float) -> float: return clampf(0.3 + maxf(absf(x - 0.09) * 10.0, absf(y - 0.05) * 18.0), 0.0, 1.0))
	s.dirt(Palette.RUST_BRIGHT, 0.6, 0.02, 21, 0.6, func(_x: float, _y: float) -> float: return 0.7)
	s.scratches(0.0, 0.0, 0.18, 0.1, 30, Palette.MORTAR_GREY, 0.6, 0.03)
	s.grain(0.05)
	return s

func _sign() -> Title.Sheet:
	var s := _s(0.4, 0.1, 500.0, 7607)
	s.base([Palette.WALLPAPER_LIGHT, Palette.PAPER, Palette.TEXT_PAPER], 0.09)
	Pen.letters(s, "КИОСК", 0.062, 0.02, 0.043, 0.06, 0.016, 0.0055, Palette.OXIDE_RED, 0.95, 0.0016, 0.25, 0.04)
	s.dirt(Palette.RUST, 0.6, 0.03, 11, 0.56, func(x: float, y: float) -> float: return clampf(y * 8.0 + absf(x - 0.2) * 3.0 - 0.5, 0.0, 1.0))
	s.edge_wear(Palette.WOOD_DARK, 0.8, 0.008, 21)
	s.grain(0.07)
	return s

func _card() -> Title.Sheet:  # a torn piece of squared paper
	var s := _s(0.13, 0.072, 500.0, 7608)
	s.base([Palette.PAPER, Palette.TEXT_PAPER, Palette.TEXT_PAPER], 0.04)
	for i in 8:
		s.line(Vector2(0.008 + i * 0.016, 0.0), Vector2(0.008 + i * 0.016, 0.072), 0.0, Palette.GLASS_BLOCK, 0.4)
	for i in 5:
		s.line(Vector2(0.0, 0.006 + i * 0.016), Vector2(0.13, 0.006 + i * 0.016), 0.0, Palette.GLASS_BLOCK, 0.4)
	s.edge_wear(Palette.WALLPAPER, 0.8, 0.006, 11)
	s.grain(0.04)
	return s

func _card_back() -> Title.Sheet:  # brown cardboard
	var s := _s(0.13, 0.072, 500.0, 7609)
	s.base([Palette.WALLPAPER_DARK, Palette.WALLPAPER, Palette.WOOL_DARK], 0.03)
	s.scratches(0.0, 0.0, 0.13, 0.072, 25, Palette.WALLPAPER_LIGHT, 0.5, 0.012)
	s.edge_wear(Palette.WOOD_DARK, 0.8, 0.006, 11)
	s.grain(0.09)
	return s
