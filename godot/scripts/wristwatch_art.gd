# Painter of the wristwatch and the arm it is strapped to (#675): each picture is one whole surface (the dial, the strap laid
# flat, the jacket sleeve unrolled), with its wear where it happened. Same hand and helpers as title_stairwell_art.gd (Sheet:
# metres in, hard pixels out). Baked by tools/bake_wristwatch.gd into materials/watch/. The watch was made by nobody.
extends RefCounted

const Title := preload("res://scripts/title_stairwell_art.gd")
const Sheet := Title.Sheet
const DIR := "res://materials/watch/"
const NAMES := ["face", "glass", "case", "strap", "hands", "sleeve", "fray", "knit", "skin"]
const FACE := 0.0385        # width of the dial's picture
const STRAP := Vector2(0.019, 0.21)
const SLEEVE := Vector2(0.36, 0.27)   # round the arm, along it (the cuff is at the top)
const PACK_SKIN := "res://props/fp_arms/arms_01.png"

static func paint(n: String) -> Image:
	return (load("res://scripts/wristwatch_art.gd").new().call("_" + n) as Sheet).image()

func _face() -> Sheet:  # silvered once, now the colour of tea; the lume has gone brown and burnt its shadow into the paint
	var s := Title._s(FACE, FACE, 3200.0, 6750)
	var o := Vector2.ONE * FACE * 0.5
	s.base([Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.6), Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.35), Palette.PAPER], 0.012)
	for y in s.h:
		for x in s.w:
			var r := (Vector2(x + 0.5, y + 0.5) / s.ppm - o).length()
			if r > 0.0178:
				s.mix(x, y, Palette.WOOD_DARK, 0.85)
			elif r > 0.0158 and s.rng.randf() < (r - 0.0158) * 420.0:
				s.mix(x, y, Palette.WALLPAPER, 0.75)
	for i in 60:
		var d := Vector2.from_angle(TAU * i / 60.0)
		var five := i % 5 == 0
		s.line(o + d * (0.0152 if five else 0.0163), o + d * 0.0172, 0.0004 if five else 0.0, Palette.NEAR_BLACK, 1.0 if five else 0.8, 0.0, 0.0)
	for i in range(1, 13):
		var d := Vector2(sin(TAU * i / 12.0), -cos(TAU * i / 12.0))
		var word := str(i)
		if i % 3 == 0:   # four big numerals, readable in a coal cellar
			var wide := 0.0036 if i < 10 else 0.0066
			var at := o + d * (0.0118 if i % 6 == 0 else 0.0121) - Vector2(wide, 0.0052) * 0.5
			s.write(word, at.x, at.y, 0.0036 if i < 10 else 0.0029, 0.0052, 0.0011, 0.00055, Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
		else:            # the rest are lumps of lume in a black rim
			s.line(o + d * 0.0115, o + d * 0.0141, 0.0009, Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
			s.line(o + d * 0.0119, o + d * 0.0137, 0.0005, Palette.STRAW, 1.0, 0.0, 0.2)
	s.write("ПОЛЫНЬ", o.x - 0.0055, o.y - 0.0073, 0.0012, 0.0019, 0.0007, 0.0, Palette.EYE_VEIN_DARK, 1.0, 0.0, 0.0)
	s.write("3 КАМНЯ", o.x - 0.0052, o.y + 0.0052, 0.0011, 0.0016, 0.0006, 0.0, Palette.WOOD_DARK, 0.8, 0.0, 0.0)
	# Water got in at the crown (3 o'clock) and dried in a tide mark; the hand that lay still over it left its shadow
	for i in 420:
		var an := i / 420.0 * TAU
		var w := 0.0058 * (1.0 + 0.16 * sin(an * 3.0 + 1.0) + 0.08 * sin(an * 8.0))
		s.disc(o.x + 0.0166 + cos(an) * w, o.y + 0.0036 + sin(an) * w * 1.2, 0.0003, Palette.VARNISH, 0.3, 0.3)
	s.dirt(Palette.WALLPAPER, 0.6, 0.004, 31, 0.5, func(x: float, y: float) -> float: return maxf(0.0, 0.95 - Vector2(x - 0.93, y - 0.6).length() * 2.6))
	s.dirt(Palette.RUST, 0.5, 0.003, 33, 0.56, func(x: float, y: float) -> float: return maxf(0.0, 0.95 - Vector2(x - 0.95, y - 0.55).length() * 4.0))
	s.grain(0.035)
	return s

func _glass() -> Sheet:  # only what is on the glass: scratches of one bad fall and thirty years of door frames
	var s := Title._s(FACE, FACE, 3200.0, 6751)
	s.clear_alpha()
	var put := func(a: Vector2, b: Vector2, c: Color, skip: float) -> void:
		var steps := int(a.distance_to(b) * s.ppm * 1.4)
		for i in steps + 1:
			if s.rng.randf() >= skip:
				var q := a.lerp(b, float(i) / maxi(1, steps)) * s.ppm
				var at := int(q.y) * s.w + int(q.x)
				if at >= 0 and at < s.p.size() and (q / s.ppm - Vector2.ONE * FACE * 0.5).length() < 0.0176:
					s.p[at] = c
	# the crack: from the rim at 10 o'clock, it forks
	var from := Vector2(0.0042, 0.0102)
	for to: Vector2 in [Vector2(0.0078, 0.0118), Vector2(0.0098, 0.0152), Vector2(0.0092, 0.0188), Vector2(0.0118, 0.0228), Vector2(0.0112, 0.0262)]:
		put.call(from, to, Palette.WHITEWASH_LIGHT, 0.04)
		put.call(from + Vector2(0.0004, 0.0001), to + Vector2(0.0004, 0.0001), Palette.WOOD_DARK, 0.1)
		from = to
	put.call(Vector2(0.0098, 0.0152), Vector2(0.0132, 0.0166), Palette.WHITEWASH_LIGHT, 0.1)
	for i in 15:
		var a := Vector2(s.rng.randf_range(0.006, 0.032), s.rng.randf_range(0.006, 0.032))
		put.call(a, a + Vector2.from_angle(s.rng.randf_range(-1.1, -0.5)) * s.rng.randf_range(0.0015, 0.0062), Palette.ALUMINIUM_LIGHT, 0.45)
	for i in 34:  # the rim is chewed all round
		var d := Vector2.from_angle(s.rng.randf() * TAU)
		put.call(Vector2.ONE * FACE * 0.5 + d * 0.0166, Vector2.ONE * FACE * 0.5 + d * 0.0174, Palette.WHITEWASH_DARK, 0.3)
	return s

func _case() -> Sheet:  # chrome over brass: gone on every edge that meets a sleeve, black in the corners
	var s := Title._s(0.135, 0.03, 2200.0, 6752)
	s.base([Palette.CONCRETE, Palette.GUARD_CUFF_STEEL, Palette.ALUMINIUM, Palette.GUARD_CUFF_STEEL, Palette.CONCRETE_LIGHT], 0.006)
	s.dirt(Palette.GUARD_BRASS.lerp(Palette.CONCRETE, 0.35), 0.9, 0.007, 41, 0.5, func(_x: float, y: float) -> float: return 0.55 + 0.35 * (1.0 - absf(y - 0.55) * 4.0))
	s.dirt(Palette.GUARD_BRASS, 0.9, 0.004, 42, 0.62, func(_x: float, y: float) -> float: return 0.55 + 0.35 * (1.0 - absf(y - 0.55) * 4.0))
	s.dirt(Palette.SOOT, 0.85, 0.005, 43, 0.45, func(_x: float, y: float) -> float: return 0.35 + maxf(0.0, 0.3 - y) * 2.0 + maxf(0.0, y - 0.86) * 4.0)
	s.scratches(0.0, 0.0, 0.135, 0.03, 60, Palette.WHITEWASH_LIGHT, 0.75, 0.007)
	s.scratches(0.0, 0.0, 0.135, 0.03, 30, Palette.STEEL_DARK, 0.7, 0.006)
	s.grain(0.07)
	return s

func _strap() -> Sheet:  # leather laid flat, 12 o'clock end at the top: sweat-black, cracked across where it bends, sewn with waxed thread
	var s := Title._s(STRAP.x, STRAP.y, 2200.0, 6753)
	s.base([Palette.VARNISH, Palette.WOOD, Palette.VARNISH, Palette.RUST], 0.012)
	s.dirt(Palette.GUARD_HOLSTER, 0.85, 0.012, 41, 0.5, func(x: float, _y: float) -> float: return 0.5 + absf(x - 0.5) * 0.75)
	s.dirt(Palette.VARNISH_LIGHT, 0.7, 0.007, 42, 0.6, func(x: float, _y: float) -> float: return 0.72 - absf(x - 0.5) * 0.7)
	for i in 150:   # cracks run across it, closest together where the strap leaves the lugs
		var near := i < 105
		var y := (0.012 + absf(s.rng.randfn(0.0, 0.017))) if near else s.rng.randf() * STRAP.y
		if near and i % 2 == 0:
			y = STRAP.y - y
		var x := s.rng.randf_range(0.001, 0.014)
		var to := Vector2(x + s.rng.randf_range(0.002, 0.007), y + s.rng.randf_range(-0.0008, 0.0008))
		s.line(Vector2(x, y), to, 0.0, Palette.GUARD_BELT, 0.95, 0.0004, 0.0, 0.1)
		s.line(Vector2(x, y + 0.0005), to + Vector2(0, 0.0005), 0.0, Palette.WOOL_DARK, 0.5, 0.0004, 0.0, 0.35)
	for side: float in [0.0021, STRAP.x - 0.0021]:
		s.rect(side - 0.0005, 0.0, 0.001, STRAP.y, Palette.GUARD_BELT, 0.6)
		var y := 0.002
		while y < STRAP.y:
			if s.rng.randf() < 0.86:   # a stitch or two has let go
				s.line(Vector2(side, y), Vector2(side + 0.0002, y + 0.0021), 0.0, Palette.WOOL if s.rng.randf() < 0.7 else Palette.WOOL_DARK, 1.0, 0.0, 0.0)
			y += 0.0033
	s.edge_wear(Palette.GUARD_BELT, 0.9, 0.0011, 47)
	s.grain(0.07)
	return s

func _hands() -> Sheet:  # left: blued steel, the middle: dead lume, right: red
	var s := Title._s(0.03, 0.02, 3200.0, 6754)
	s.base([Palette.NEAR_BLACK, Palette.CABLE_BLACK, Palette.FELT_BLACK], 0.004)
	s.base([Palette.STRAW, Palette.WALLPAPER, Palette.STRAW], 0.002, s.w / 3)
	s.base([Palette.EYE_VEIN, Palette.GUARD_VEINS], 0.003, s.w * 2 / 3)
	return s

func _sleeve() -> Sheet:  # the same olive work jacket the right arm wears (props/fp_arms/arms_grimy.png), unrolled
	var s := Title._s(SLEEVE.x, SLEEVE.y, 1400.0, 6755)
	s.base([Palette.GUARD_GREEN.lerp(Palette.GUARD_GREEN_DARK, 0.6), Palette.GUARD_GREEN, Palette.GUARD_GREEN], 0.16)
	for y in s.h:   # twill
		for x in s.w:
			if (x + y) % 4 == 0:
				s.mix(x, y, Palette.BALLAST, 0.5)
			elif (x + y) % 4 == 2:
				s.mix(x, y, Palette.PAINT_GREEN_FADED, 0.13)
	# Sun and washing on the outside of the arm (the middle of the picture), pale on the ridges of the folds
	s.dirt(Palette.PAINT_GREEN_FADED, 0.42, 0.05, 41, 0.5, func(x: float, _y: float) -> float: return 0.85 - absf(x - 0.5) * 1.6, Vector2(2.2, 0.5))
	s.dirt(Palette.BALLAST, 0.7, 0.045, 42, 0.52, func(x: float, _y: float) -> float: return 0.42 + absf(x - 0.5) * 0.7, Vector2(2.4, 0.45))
	# The hem: turned under and sewn twice, black with grease where it wipes the bench
	s.rect(0.0, 0.0215, SLEEVE.x, 0.0014, Palette.FLOOR_DARK, 0.85)
	s.rect(0.0, 0.0229, SLEEVE.x, 0.0008, Palette.PAINT_GREEN_FADED, 0.5)
	for row: float in [0.0045, 0.0192]:
		var x := 0.0
		while x < SLEEVE.x:
			if s.rng.randf() < 0.9:
				s.line(Vector2(x, row + s.rng.randf_range(-0.0004, 0.0004)), Vector2(x + 0.0026, row), 0.0, Palette.WALLPAPER_DARK, 0.95, 0.0, 0.0)
			x += 0.0044
	s.dirt(Palette.SOOT, 0.75, 0.018, 43, 0.5, func(x: float, y: float) -> float: return maxf(0.0, 0.9 - y * 3.4) * (0.75 + absf(x - 0.55) * 0.6))
	for i in 520:   # threads worn through along the edge
		var x := s.rng.randf() * SLEEVE.x
		s.line(Vector2(x, 0.0), Vector2(x + s.rng.randf_range(-0.001, 0.001), absf(s.rng.randfn(0.0, 0.0017))), 0.0, Palette.WOOL_DARK if i % 3 else Palette.STRAW, 0.9, 0.0, 0.0, 0.15)
	# A patch of other cloth, sewn on by a man
	var p := PackedVector2Array([Vector2(0.196, 0.054), Vector2(0.244, 0.049), Vector2(0.251, 0.096), Vector2(0.201, 0.102)])
	var weave := s.noise(0.03, 51)
	for y in range(int(0.045 * s.ppm), int(0.106 * s.ppm)):
		for x in range(int(0.19 * s.ppm), int(0.256 * s.ppm)):
			var q := Vector2(x, y) / s.ppm
			if Geometry2D.is_point_in_polygon(q, p):
				var c := Palette.BUM_PATCH_A if weave[y * s.w + x] > 0.45 else Palette.BUM_PATCH_A.lerp(Palette.BUM_TROUSERS, 0.45)
				s.p[y * s.w + x] = c.lerp(Palette.BUM_TROUSERS, 0.4) if x % 3 == 0 or y % 3 == 0 else c
			elif Geometry2D.is_point_in_polygon(q - Vector2(0.0012, 0.0016), p):
				s.mix(x, y, Palette.FOG_CELLAR, 0.6)
	for i in 4:
		var a := p[i]
		var b := p[(i + 1) % 4]
		var into := (p[(i + 2) % 4] - b).normalized()
		var n := int(a.distance_to(b) / 0.0052)
		for k in n:
			var q := a.lerp(b, (k + 0.5) / n) + into * s.rng.randf_range(0.0008, 0.002)
			s.line(q - into * 0.0036, q + into * 0.0014 + (b - a).normalized() * 0.0012, 0.0004, Palette.WALLPAPER_LIGHT, 1.0, 0.0, 0.0)
	# Oil, a spark hole from the angle grinder with a burnt rim, whitewash off a wall
	s.dirt(Palette.FELT_BLACK, 0.72, 0.02, 61, 0.5, func(x: float, y: float) -> float: return maxf(0.0, 1.0 - Vector2((x - 0.42) * 5.2, (y - 0.42) * 4.2).length()))
	for h: Vector2 in [Vector2(0.176, 0.041), Vector2(0.168, 0.118), Vector2(0.258, 0.13)]:
		s.disc(h.x, h.y, 0.0031, Palette.WOOD_DARK, 0.9, 0.4)
		s.disc(h.x, h.y, 0.0018, Palette.NEAR_BLACK, 1.0, 0.3)
	s.scratches(0.12, 0.13, 0.12, 0.1, 26, Palette.WHITEWASH_DARK, 0.5, 0.02)
	s.grain(0.07)
	return s

func _fray() -> Sheet:  # what hangs off the edge of the cuff; the top of the picture is the free end
	var s := Title._s(SLEEVE.x, 0.011, 1800.0, 6756)
	s.clear_alpha()
	var thin := s.noise(0.05, 5)
	for i in 330:
		var x := s.rng.randf() * SLEEVE.x
		var here: float = thin[mini(int(x * s.ppm), s.w - 1)]
		var long := (0.0008 + absf(s.rng.randfn(0.0, 0.0026))) * (0.35 + here * 1.5)
		var lean := s.rng.randf_range(-0.3, 0.3)
		var c: Color = [Palette.GUARD_GREEN, Palette.WOOL_DARK, Palette.STRAW, Palette.BALLAST][i % 4]
		for k in int(long * s.ppm) + 1:
			lean += s.rng.randf_range(-0.12, 0.12)
			var q := Vector2i(posmod(int(x * s.ppm + lean * k), s.w), s.h - 1 - k)
			if q.y >= 0:
				s.p[q.y * s.w + q.x] = c
	return s

func _knit() -> Sheet:  # the cuff of the sweater under it: ribs, pilled, a dropped stitch, brown from the wrist
	var s := Title._s(0.3, 0.04, 1500.0, 6757)
	for y in s.h:
		for x in s.w:
			var rib := posmod(x, 7)
			var c := Palette.GUARD_SWEATER
			if rib < 2:
				c = Palette.BUM_TROUSERS.lerp(Palette.FOG_CELLAR, 0.35)
			elif rib == 6 or (y + (rib % 3)) % 4 == 0:
				c = c.lerp(Palette.BUM_TROUSERS, 0.6)
			elif rib == 3 and y % 4 == 1:
				c = c.lerp(Palette.WOOL, 0.3)
			s.p[y * s.w + x] = c
	s.dirt(Palette.SOOT, 0.6, 0.014, 41, 0.5, func(_x: float, y: float) -> float: return 0.75 - y * 0.6)
	for i in 60:
		s.disc(s.rng.randf() * 0.3, s.rng.randf() * 0.02, 0.0009, Palette.WOOL_DARK, 0.7, 0.4)
	s.grain(0.08)
	return s

func _skin() -> Sheet:  # on the pack's own layout: its creases and nails, our dirt; no sleeve (the jacket is a thing of its own)
	var src := Image.load_from_file(ProjectSettings.globalize_path(PACK_SKIN))
	src.convert(Image.FORMAT_RGB8)
	src.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
	var s := Title._s(1.024, 1.024, 1000.0, 6758)
	var ramp := [Palette.PLASTER_GROOVE, Palette.EYE_CREASE, Palette.GUARD_SKIN_DRIED_SHADE, Palette.GUARD_SKIN_DRIED, Palette.EYE_SKIN, Palette.GUARD_SKIN_YOUNG_SHADE]
	var blot := s.noise(0.07, 3)
	var fine := s.noise(0.012, 4)
	# The hand and the forearm are two islands that meet at the wrist (y 0.553 to x 0.974): both fade to one tone there, no seam
	var joint := func(x: float, y: float) -> float: return smoothstep(0.49, 0.545, y) if y < 0.558 else smoothstep(0.915, 0.966, x)
	for y in s.h:
		for x in s.w:
			var lum := src.get_pixel(x, y).get_luminance()
			var v := (lum - 0.33) / 0.26 * 5.0 + (blot[y * s.w + x] - 0.5) * 1.1 + s.rng.randf_range(-0.35, 0.35)
			v = lerpf(v, 3.0 + s.rng.randf_range(-0.7, 0.7), joint.call(float(x) / s.w, float(y) / s.h))
			s.p[y * s.w + x] = ramp[clampi(int(v), 0, 5)]
			if fine[y * s.w + x] > 0.7:   # pores and chapped skin
				s.mix(x, y, Palette.EYE_CREASE, 0.18)
	# Soot that no soap takes out: in the knuckles, under the nails, in the lines of the hand
	s.dirt(Palette.SOOT, 0.4, 0.05, 41, 0.52, func(x: float, y: float) -> float: return (0.62 if y < 0.56 else 0.66) * (1.0 - joint.call(x, y)))
	s.dirt(Palette.SOOT, 0.7, 0.012, 42, 0.5, func(_x: float, y: float) -> float: return maxf(0.0, 0.78 - y * 3.4))
	for i in 170:  # hair on the forearm and the back of the hand
		var arm := i < 110
		var a := Vector2(s.rng.randf_range(0.78, 0.98), s.rng.randf_range(0.6, 0.96)) if arm else Vector2(s.rng.randf_range(0.19, 0.36), s.rng.randf_range(0.36, 0.55))
		s.line(a, a + (Vector2(0.014, s.rng.randf_range(-0.006, 0.006)) if arm else Vector2(s.rng.randf_range(-0.005, 0.002), -0.011)), 0.0, Palette.PLASTER_GROOVE, 0.6, 0.0, 0.0)
	# A healed cut across the back of the hand and a fresh one on a knuckle
	for i in 3:
		s.line(Vector2(0.235 + i * 0.026, 0.47 - i * 0.014), Vector2(0.258 + i * 0.026, 0.458 - i * 0.012), 0.0, Palette.GUARD_SKIN_YOUNG, 0.6, 0.002, 0.3, 0.2)
	s.line(Vector2(0.222, 0.305), Vector2(0.246, 0.312), 0.0014, Palette.EYE_VEIN_DARK, 0.95, 0.001, 0.3)
	s.grain(0.05)
	return s
