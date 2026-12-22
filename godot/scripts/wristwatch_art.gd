# Painter of the raised left forearm (#675): dial, scratched glass, case, strap, the padded sleeve and the page tucked under it.
# Each picture is one whole surface with its wear where it happened. Same hand as title_stairwell_art.gd (Sheet: metres in,
# hard pixels out). Baked by tools/bake_wristwatch.gd into materials/watch/.
extends RefCounted

const Title := preload("res://scripts/title_stairwell_art.gd")
const Sheet := Title.Sheet
const DIR := "res://materials/watch/"
const NAMES := ["dial", "glass", "case", "strap", "hands", "sleeve", "page"]

static func paint(n: String) -> Image:
	return (load("res://scripts/wristwatch_art.gd").new().call("_" + n) as Sheet).image()

func _dial() -> Sheet:  # 0.036 x 0.036: cream gone brown at the rim, four numerals, a make nobody ever made
	var s := Title._s(0.036, 0.036, 2700.0, 6750)
	s.base([Palette.PAPER, Palette.WALLPAPER_LIGHT, Palette.PAPER, Palette.TEXT_PAPER], 0.012)
	var o := Vector2(0.018, 0.018)
	s.wash(Palette.VARNISH, 0.75, func(x: float, y: float) -> float: return (Vector2(x - 0.5, y - 0.5).length() - 0.3) * 4.0)
	for i in 60:
		var d := Vector2.from_angle(TAU * i / 60.0)
		s.line(o + d * (0.0143 if i % 5 == 0 else 0.0155), o + d * 0.0164, 0.0005 if i % 5 == 0 else 0.0, Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
	for i: int in [1, 2, 4, 5, 7, 8, 10, 11]:   # green dots that stopped glowing years ago, two fell off
		var d := Vector2(sin(TAU * i / 12.0), -cos(TAU * i / 12.0))
		if i in [4, 11]:
			s.disc(o.x + d.x * 0.0126, o.y + d.y * 0.0126, 0.0009, Palette.VARNISH, 0.7, 0.4)
		else:
			s.disc(o.x + d.x * 0.0126, o.y + d.y * 0.0126, 0.0011, Palette.WOOD_DARK)
			s.disc(o.x + d.x * 0.0126, o.y + d.y * 0.0126, 0.0007, Palette.LICHEN)
	var num := {"12": Vector2(0.0144, 0.0044), "3": Vector2(0.0284, 0.0153), "6": Vector2(0.0167, 0.0262), "9": Vector2(0.0050, 0.0153)}
	for t: String in num:
		s.write(t, num[t].x, num[t].y, 0.0027, 0.0052, 0.0014, 0.0006, Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
	s.write("ТИНА", 0.0135, 0.0113, 0.0015, 0.0026, 0.0009, 0.0, Palette.WOOD_DARK, 1.0, 0.0, 0.0)
	# Water got in once, by the crown, and dried in rings
	s.dirt(Palette.VARNISH, 0.55, 0.007, 31, 0.5, func(x: float, y: float) -> float: return maxf(0.0, 0.95 - Vector2(x - 0.95, y - 0.6).length() * 1.5))
	s.dirt(Palette.RUST, 0.7, 0.003, 32, 0.6, func(x: float, y: float) -> float: return maxf(0.0, 0.95 - Vector2(x - 1.0, y - 0.55).length() * 2.6))
	s.grain(0.05)
	return s

func _glass() -> Sheet:  # plexiglass: a web of scratches, one crack, one hard glare; the rest is not there
	var s := Title._s(0.036, 0.036, 2700.0, 6751)
	s.clear_alpha()
	var put := func(a: Vector2, b: Vector2, c: Color, skip: float) -> void:
		var n := int(a.distance_to(b) * s.ppm * 1.5)
		for i in n:
			var q := a.lerp(b, float(i) / n) * s.ppm
			if q.distance_to(Vector2(s.w, s.h) * 0.5) < s.w * 0.45 and s.rng.randf() >= skip:
				s.p[int(q.y) * s.w + int(q.x)] = c
	for i in 26:
		var a := Vector2(s.rng.randf(), s.rng.randf()) * 0.036
		put.call(a, a + Vector2.from_angle(s.rng.randf_range(-0.9, 0.5)) * s.rng.randf_range(0.002, 0.009), Palette.WHITEWASH_DARK if i % 3 else Palette.EYE_SCLERA, 0.35)
	var from := Vector2(0.0315, 0.008)
	for to: Vector2 in [Vector2(0.0268, 0.0105), Vector2(0.0252, 0.0148), Vector2(0.0212, 0.0163), Vector2(0.0206, 0.0205)]:
		put.call(from, to, Palette.TEXT_PAPER, 0.0)
		put.call(from + Vector2(0.0004, 0.0004), to + Vector2(0.0004, 0.0004), Palette.NEAR_BLACK, 0.2)
		from = to
	for i in 9:   # the torch in the glass
		var a := Vector2(0.0068 + i * 0.0004, 0.0122 - i * 0.0008)
		put.call(a, a + Vector2(0.0016, 0.0012), Palette.TEXT_PAPER, 0.12)
	return s

func _case() -> Sheet:  # 0.12 x 0.024 unrolled: chrome worn to brass where the sleeve rubs, black in the grooves
	var s := Title._s(0.12, 0.024, 2000.0, 6752)
	s.base([Palette.CONCRETE, Palette.WHITEWASH_DARK, Palette.CONCRETE_LIGHT, Palette.CONCRETE], 0.01)
	s.dirt(Palette.GUARD_BRASS, 0.9, 0.012, 41, 0.42, func(_x: float, y: float) -> float: return 0.55 + 0.35 * (1.0 - absf(y - 0.5) * 2.0))
	s.dirt(Palette.WOOL_DARK, 0.8, 0.006, 42, 0.56, func(_x: float, y: float) -> float: return 0.6 + 0.3 * y)
	s.scratches(0.0, 0.0, 0.12, 0.024, 60, Palette.TEXT_PAPER, 0.6, 0.006)
	s.scratches(0.0, 0.0, 0.12, 0.024, 40, Palette.SOOT, 0.7, 0.006)
	s.rect(0.0, 0.0, 0.12, 0.0025, Palette.SOOT, 0.75)
	s.grain(0.1)
	return s

func _strap() -> Sheet:  # 0.24 round the wrist x 0.018: brown leather, black with sweat, cracked where it bends, thread coming out
	var s := Title._s(0.24, 0.018, 1800.0, 6753)
	s.base([Palette.VARNISH, Palette.WOOD, Palette.RUST, Palette.WOOD_DARK], 0.02)
	s.dirt(Palette.VARNISH_LIGHT, 0.7, 0.016, 51, 0.5, func(_x: float, y: float) -> float: return 0.85 - absf(y - 0.5))
	s.rect(0.0, 0.0, 0.24, 0.0011, Palette.BIRCH_MARK, 0.85)
	s.rect(0.0, 0.0169, 0.24, 0.0011, Palette.BIRCH_MARK, 0.85)
	var x := 0.0
	while x < 0.24:   # the stitches, some gone
		for y: float in [0.0026, 0.0150]:
			if s.rng.randf() > 0.25:
				s.rect(x, y, 0.0022, 0.0007, Palette.PAPER, 0.8)
		x += 0.0040
	for i in 44:
		var at := s.rng.randf() * 0.24
		s.line(Vector2(at, 0.003 + s.rng.randf() * 0.005), Vector2(at + s.rng.randf_range(-0.001, 0.001), 0.009 + s.rng.randf() * 0.006), 0.0, Palette.FELT_BLACK, 0.8, 0.0004, 0.0, 0.2)
	for i in 34:
		s.disc(i * 0.0072 + 0.003, 0.009, 0.0011, Palette.NEAR_BLACK)
		s.rect(i * 0.0072 + 0.0022, 0.0103, 0.0018, 0.0006, Palette.VARNISH_LIGHT, 0.8)
	s.grain(0.09)
	return s

func _hands() -> Sheet:  # left third black, middle the dead green of the lume, right the red second hand
	var s := Title._s(0.012, 0.012, 2000.0, 6754)
	s.base([Palette.NEAR_BLACK, Palette.BIRCH_MARK, Palette.SOOT], 0.003)
	s.rect(0.004, 0.0, 0.004, 0.012, Palette.LICHEN)
	s.rect(0.008, 0.0, 0.004, 0.012, Palette.EYE_VEIN)
	s.grain(0.12)
	return s

# 0.40 round (x, 0 = the top edge seen by you) x 0.42 along (y, 0 = the cuff): the padded work jacket. Worst at the cuff,
# where the hand wipes itself on everything; quilting seams run along the arm, one torn open.
func _sleeve() -> Sheet:
	var s := Title._s(0.40, 0.42, 1000.0, 6755)
	s.base([Palette.GUARD_GREEN, Palette.GUARD_GREEN_DARK, Palette.GUARD_GREEN, Palette.GAS_BOTTLE_GREEN], 0.05)
	for y in s.h:   # weave
		for x in s.w:
			if (x + y) % 3 == 0:
				s.mix(x, y, Palette.FELT_BLACK, 0.16)
	for i in 10:   # quilting: a sunk seam, the padding lit above it and dark below
		var x := 0.02 + i * 0.04
		s.rect(x - 0.009, 0.034, 0.005, 0.386, Palette.PAINT_GREEN_FADED, 0.22)
		s.rect(x + 0.002, 0.034, 0.010, 0.386, Palette.FELT_BLACK, 0.32)
		var y := 0.034
		while y < 0.42:
			if s.rng.randf() > 0.08:
				s.rect(x, y, 0.0015, 0.005, Palette.NEAR_BLACK, 0.9)
			else:
				s.rect(x, y, 0.001, 0.007, Palette.PAPER, 0.8)
			y += 0.0075
	# Old wear: faded where it bends, oil from the stove works, lime from walls, a cigarette hole
	s.dirt(Palette.WALLPAPER_DARK, 0.35, 0.09, 61, 0.55, func(_x: float, y: float) -> float: return 0.95 - y * 0.3)
	s.dirt(Palette.BIRCH_MARK, 0.6, 0.06, 62, 0.6, func(x: float, y: float) -> float: return 1.12 - Vector2((x - 0.42) * 1.6, y - 0.42).length() * 1.3)
	s.dirt(Palette.SOOT, 0.85, 0.02, 63, 0.42, func(_x: float, y: float) -> float: return maxf(0.0, 1.05 - y * 3.4))
	s.dirt(Palette.WHITEWASH_DARK, 0.5, 0.009, 64, 0.62, func(x: float, y: float) -> float: return 1.0 - Vector2((x - 0.12) * 2.0, y - 0.75).length() * 1.6)
	# A square patch sewn on with whatever thread there was
	s.rect(0.085, 0.165, 0.055, 0.07, Palette.BUM_PATCH_A)
	s.rect(0.085, 0.165, 0.055, 0.004, Palette.STRAW, 0.6)
	s.rect(0.085, 0.231, 0.055, 0.004, Palette.FELT_BLACK, 0.7)
	for i in 9:
		s.line(Vector2(0.081, 0.17 + i * 0.0075), Vector2(0.090, 0.172 + i * 0.0075), 0.0007, Palette.PAPER, 0.9, 0.0004, 0.0)
		s.line(Vector2(0.135, 0.17 + i * 0.0075), Vector2(0.144, 0.168 + i * 0.0075), 0.0007, Palette.PAPER, 0.9, 0.0004, 0.0)
	# The tear near the cuff: grey wool pushes out
	for i in 60:
		var k := s.rng.randf()
		var at := Vector2(0.050 + k * 0.012 + s.rng.randf_range(-0.004, 0.004), 0.062 + k * 0.046)
		s.disc(at.x, at.y, s.rng.randf_range(0.0015, 0.0038), [Palette.WOOL, Palette.WOOL_DARK, Palette.WHITEWASH_DARK][i % 3], 1.0, 0.5)
	s.line(Vector2(0.044, 0.060), Vector2(0.058, 0.110), 0.0014, Palette.NEAR_BLACK, 0.95, 0.001, 0.4)
	s.line(Vector2(0.058, 0.060), Vector2(0.068, 0.108), 0.0008, Palette.PAINT_GREEN_FADED, 0.8, 0.001, 0.4)
	# The cuff: a doubled band, its edge rubbed through to threads, black grease in the fold
	s.rect(0.0, 0.0, 0.40, 0.032, Palette.GUARD_GREEN_DARK, 0.5)
	s.rect(0.0, 0.031, 0.40, 0.004, Palette.NEAR_BLACK, 0.8)
	s.rect(0.0, 0.026, 0.40, 0.0014, Palette.PAPER, 0.3)
	s.dirt(Palette.BIRCH_MARK, 0.85, 0.02, 65, 0.4, func(_x: float, y: float) -> float: return 0.95 if y < 0.075 else 0.0, Vector2(1.6, 1.0))
	for x in s.w:
		var deep := int(2.0 + absf(sin(x * 0.17)) * 2.0 + s.rng.randf() * 3.0)
		for y in deep:
			s.mix(x, y, Palette.WALLPAPER_LIGHT if s.rng.randf() > 0.35 else Palette.WOOL_DARK, 0.85)
	s.grain(0.12)
	return s

# 0.16 x 0.12: half a page of a squared exercise book, torn by hand, folded in four, carried in a pocket for weeks.
func _page() -> Sheet:
	var s := Title._s(0.16, 0.12, 1250.0, 6756)
	s.base([Palette.TEXT_PAPER.lerp(Palette.PAPER, 0.35)], 0.05)
	s.wash(Palette.PAPER, 0.8, func(x: float, y: float) -> float: return (maxf(absf(x - 0.5), absf(y - 0.5)) - 0.18) * 2.4)
	for i in 32:
		s.rect(i * 0.005 + 0.002, 0.0, 0.0008, 0.12, Palette.EYE_IRIS_DARK, 0.42)
		s.rect(0.0, i * 0.005 + 0.001, 0.16, 0.0008, Palette.EYE_IRIS_DARK, 0.42)
	s.rect(0.018, 0.0, 0.0009, 0.12, Palette.GUARD_RIBBON, 0.55)   # the teacher's margin
	s.rect(0.083, 0.0, 0.0008, 0.12, Palette.WALLPAPER_DARK, 0.7)   # folds
	s.rect(0.0838, 0.0, 0.0008, 0.12, Palette.COAX_CREAM, 0.6)
	s.rect(0.0, 0.066, 0.16, 0.0008, Palette.WALLPAPER_DARK, 0.7)
	s.rect(0.0, 0.0668, 0.16, 0.0008, Palette.COAX_CREAM, 0.6)
	s.dirt(Palette.WOOL, 0.45, 0.03, 71, 0.62, func(x: float, y: float) -> float: return 0.35 + 1.1 * maxf(absf(x - 0.5), absf(y - 0.5)))
	s.dirt(Palette.WOOD, 0.75, 0.018, 72, 0.5, func(x: float, y: float) -> float: return maxf(0.0, 1.05 - Vector2((x - 1.0) * 1.3, y - 0.85).length() * 1.9))   # a thumb, black from the cable
	s.dirt(Palette.SOOT, 0.7, 0.012, 73, 0.6, func(x: float, y: float) -> float: return maxf(0.0, 1.0 - Vector2(x - 0.02, (y - 1.0) * 1.2).length() * 2.4))
	for i in 46:   # where a mug stood, half the ring
		var a := TAU * (0.5 + i / 92.0)
		s.disc(0.128 + cos(a) * 0.026, 0.128 + sin(a) * 0.026, 0.0011, Palette.VARNISH_LIGHT, 0.5, 0.6)
	# Torn round the edge, a corner gone
	var n := s.noise(0.012, 74)
	for y in s.h:
		for x in s.w:
			var p := Vector2(x, y) / s.ppm
			var edge := minf(minf(p.x, 0.16 - p.x), 0.12 - p.y)
			edge = minf(edge, (p.x + (0.12 - p.y) - 0.020) * 0.7)
			var bite := 0.0015 + n[y * s.w + x] * 0.0050
			if edge < bite:
				s.p[y * s.w + x] = Color(Palette.WALLPAPER_DARK, 0.0)
			elif edge < bite + 0.0012:
				s.mix(x, y, Palette.COAX_CREAM, 0.8)
	s.grain(0.05)
	return s
