# Painter of the stool by the bed and of the bed itself (#681): each picture is one whole surface (the seat, the clock's face,
# the mattress), with its wear where it happened. Same hand and helpers as title_stairwell_art.gd (Sheet: metres in, hard
# pixels out). Baked by tools/bake_radio_bed.gd into materials/bed/.
extends RefCounted

const Title := preload("res://scripts/title_stairwell_art.gd")
const Sheet := Title.Sheet
const DIR := "res://materials/bed/"
const NAMES := ["face", "tin", "bell", "hands", "tab", "stool", "can", "wax", "flame", "glass", "mattress", "blanket", "pillow", "pallet"]

static func paint(n: String) -> Image:
	return (load("res://scripts/bed_clock_art.gd").new().call("_" + n) as Sheet).image()

func _face() -> Sheet:  # 0.12 x 0.12: yellowed paper dial, thick numerals, an alarm made by nobody
	var s := Title._s(0.12, 0.12, 1700.0, 6820)
	s.base([Palette.TEXT_PAPER, Palette.PAPER, Palette.TEXT_PAPER, Palette.WALLPAPER_LIGHT], 0.03)
	var o := Vector2(0.06, 0.06)
	for y in s.h:
		for x in s.w:
			var r := (Vector2(x, y) / s.ppm - o).length()
			if r > 0.0545:
				s.mix(x, y, Palette.VARNISH, 0.75)
			elif r > 0.0505 and s.rng.randf() < (r - 0.0505) * 180.0:
				s.mix(x, y, Palette.WALLPAPER, 0.8)
	for i in 60:
		var d := Vector2.from_angle(TAU * i / 60.0)
		var five := i % 5 == 0
		s.line(o + d * (0.0465 if five else 0.049), o + d * 0.0525, 0.0011 if five else 0.0, Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
	for i in range(1, 13):
		var d := Vector2(sin(TAU * i / 12.0), -cos(TAU * i / 12.0)) * 0.0385
		var word := str(i)
		var wide := 0.0075 if i < 10 else 0.0142
		s.write(word, o.x + d.x - wide * 0.5 - (0.001 if i == 1 else 0.0), o.y + d.y - 0.0055, 0.0072 if i < 10 else 0.0062, 0.011, 0.002, 0.001, Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
	s.write("ТИК", 0.0525, 0.038, 0.004, 0.0062, 0.0016, 0.0005, Palette.OXIDE_RED, 1.0, 0.0, 0.0)
	s.write("4 КАМНЯ", 0.0482, 0.078, 0.0026, 0.0042, 0.0011, 0.0, Palette.WOOD_DARK, 0.9, 0.0, 0.0)
	# Damp got in below, a crack in the glass from where it fell off the stool, a dead fly's worth of dirt
	s.dirt(Palette.VARNISH, 0.6, 0.02, 31, 0.5, func(x: float, y: float) -> float: return maxf(0.0, y + x * 0.4 - 0.75) * 1.4)
	var from := Vector2(0.104, 0.03)
	for to: Vector2 in [Vector2(0.092, 0.042), Vector2(0.088, 0.058), Vector2(0.097, 0.072), Vector2(0.095, 0.088)]:
		s.line(from, to, 0.0, Palette.NEAR_BLACK, 0.8, 0.0008, 0.0)
		s.line(from + Vector2(0.0007, 0), to + Vector2(0.0007, 0), 0.0, Palette.EYE_SCLERA, 0.9, 0.0008, 0.0)
		from = to
	s.line(Vector2(0.088, 0.058), Vector2(0.072, 0.063), 0.0, Palette.WALLPAPER_DARK, 0.9, 0.0008, 0.0)
	s.disc(0.041, 0.097, 0.0014, Palette.NEAR_BLACK, 0.9)
	s.grain(0.05)
	return s

func _tin() -> Sheet:  # the case unrolled: mint oil paint, chipped to rust where it was dropped, picked up and wound
	var s := Title._s(0.38, 0.11, 620.0, 6821)
	s.base([Palette.LAMPERIA_PALE, Palette.OIL_GREEN_LIGHT, Palette.LAMPERIA_PALE, Palette.TILE_GREEN_GREY], 0.05)
	s.peel([Palette.RUST, Palette.RUST_BRIGHT], 0.68, 0.025, 12, 0.0, 0.11, func(_x: float, y: float) -> float: return maxf(0.06, (y - 0.7) * 0.75))
	s.dirt(Palette.SOOT, 0.55, 0.03, 41, 0.5, func(_x: float, y: float) -> float: return 0.3 + (1.0 - y) * 0.5)
	s.rect(0.0, 0.099, 0.38, 0.011, Palette.WOOD_DARK)   # last strip: the dregs of the tea
	s.grain(0.08)
	return s

func _bell() -> Sheet:  # nickel worn to brass, tarnished black in the hollows, rust where it is bolted on
	var s := Title._s(0.18, 0.06, 760.0, 6822)
	s.base([Palette.GUARD_BRASS, Palette.CONCRETE, Palette.WHITEWASH_DARK, Palette.GUARD_BRASS, Palette.WOOL_DARK], 0.022)
	s.dirt(Palette.SOOT, 0.8, 0.014, 41, 0.54, func(_x: float, y: float) -> float: return 0.62 + absf(y - 0.62) * 0.3)
	s.dirt(Palette.RUST, 0.9, 0.012, 43, 0.5, func(_x: float, y: float) -> float: return maxf(0.0, y - 0.7) * 1.8 + (0.55 if y < 0.36 and y > 0.3 else 0.35))
	s.scratches(0.0, 0.0, 0.18, 0.06, 26, Palette.WHITEWASH_LIGHT, 0.8, 0.012)
	s.grain(0.09)
	return s

func _hands() -> Sheet:  # left: black lacquer, right: red paint, both flaking to bare tin
	var s := Title._s(0.048, 0.068, 1500.0, 6823)
	s.base([Palette.FELT_BLACK, Palette.NEAR_BLACK, Palette.CABLE_BLACK], 0.008)
	s.base([Palette.EYE_VEIN, Palette.WARNING_RED, Palette.EYE_LID_RIM, Palette.EYE_VEIN], 0.008, s.w / 2 - 14)
	s.dirt(Palette.FENCE_GREY, 0.8, 0.004, 41, 0.66, func(_x: float, _y: float) -> float: return 0.6)
	return s

func _tab() -> Sheet:  # two strips of cloth sticking plaster, torn off by hand, still without words
	var s := Title._s(0.06, 0.042, 900.0, 6824)
	s.clear_alpha()
	for i in 2:
		var y0 := i * s.h / 2
		for y in range(y0, y0 + s.h / 2):
			var l := s.rng.randf_range(0.0, 3.0)
			var e := s.w - s.rng.randf_range(0.0, 3.0)
			for x in range(int(l), int(e)):
				var c := Palette.EYE_SCLERA if (x + y) % 2 == 0 else Palette.PAPER
				if minf(minf(x - l, e - x), minf(y - y0, y0 + s.h / 2 - 1 - y)) < 2.0 and s.rng.randf() < 0.6:
					c = Palette.VARNISH_LIGHT
				s.p[y * s.w + x] = c
		s.disc(0.045 - i * 0.03, (y0 + 6) / s.ppm, 0.005, Palette.WALLPAPER, 0.4, 0.4)
	return s

func _stool() -> Sheet:  # the seat 0.36 x 0.32 seen from above; the last quarter is wood for the legs
	var s := Title._s(0.36, 0.4267, 620.0, 6825)
	s.base([Palette.WOOD, Palette.VARNISH, Palette.WOOD, Palette.WOOD_DARK], 0.07)
	var grain := s.noise(0.014, 5, Vector2(9.0, 0.5))
	for y in s.h:
		for x in s.w:
			if grain[y * s.w + x] > 0.6:
				s.mix(x, y, Palette.WOOD_DARK, 0.7)
			elif grain[y * s.w + x] < 0.36:
				s.mix(x, y, Palette.VARNISH_LIGHT, 0.4)
	# White oil paint once; where people sat and things stood it is gone
	var flake := s.noise(0.04, 21, Vector2.ONE, 5)
	for y in int(0.32 * s.ppm):
		for x in s.w:
			var q := Vector2(x / s.ppm - 0.18, y / s.ppm - 0.17)
			var v := flake[y * s.w + x] + q.length() * -1.1 + 0.32
			if v < 0.52:
				s.mix(x, y, Palette.WHITEWASH_DARK if s.rng.randf() > 0.25 else Palette.WALLPAPER_LIGHT, 1.0)
			elif v < 0.545:
				s.mix(x, y, Palette.NEAR_BLACK, 0.6)
	for ym: float in [0.106, 0.213]:   # three boards
		s.line(Vector2(0.0, ym), Vector2(0.36, ym + 0.001), 0.0013, Palette.NEAR_BLACK, 0.95, 0.0004, 0.1)
	# Rust ring where the clock used to stand, and its two feet; rings of the glass; wax
	var ring := func(cx: float, cy: float, r: float, c: Color, thick: float, gap: float) -> void:
		for i in 110:
			var a := TAU * i / 110.0
			if sin(a * 3.0 + cx * 90.0) > -gap:
				s.disc(cx + cos(a) * r, cy + sin(a) * r, thick * s.rng.randf_range(0.6, 1.2), c, 0.75, 0.4)
	ring.call(0.205, 0.225, 0.042, Palette.RUST, 0.0028, 0.75)
	ring.call(0.199, 0.222, 0.0405, Palette.RUST_BRIGHT, 0.0013, 0.3)
	ring.call(0.07, 0.2, 0.026, Palette.WOOD_DARK, 0.0016, 0.8)
	ring.call(0.094, 0.242, 0.026, Palette.WOOD_DARK, 0.0013, 0.4)
	for i in 9:
		s.disc(0.31 + s.rng.randf_range(-0.035, 0.03), 0.255 + s.rng.randf_range(-0.03, 0.045), s.rng.randf_range(0.0015, 0.0055), Palette.COAX_CREAM, 0.95, 0.2)
	s.disc(0.262, 0.292, 0.008, Palette.NEAR_BLACK, 0.95, 0.35)   # cigarette burns on the edge
	s.disc(0.131, 0.303, 0.006, Palette.NEAR_BLACK, 0.95, 0.35)
	s.scratches(0.02, 0.03, 0.32, 0.27, 30, Palette.VARNISH_LIGHT, 0.6, 0.04)
	s.dirt(Palette.SOOT, 0.6, 0.05, 41, 0.52, func(x: float, y: float) -> float: return 0.35 + maxf(absf(x - 0.5), absf(y - 0.4)) * 0.6)
	s.grain(0.08)
	return s

func _can() -> Sheet:  # a sardine tin: bare metal, soot inside
	var s := Title._s(0.23, 0.12, 520.0, 6826)
	s.base([Palette.FENCE_GREY, Palette.ALUMINIUM, Palette.CONCRETE, Palette.FENCE_GREY], 0.03)
	s.dirt(Palette.RUST, 0.9, 0.025, 41, 0.5, func(_x: float, _y: float) -> float: return 0.55)
	s.dirt(Palette.NEAR_BLACK, 0.8, 0.03, 43, 0.4, func(_x: float, y: float) -> float: return (y - 0.5) * 1.8)
	s.grain(0.1)
	return s

func _wax() -> Sheet:
	var s := Title._s(0.08, 0.07, 800.0, 6827)
	s.base([Palette.COAX_CREAM, Palette.TEXT_PAPER, Palette.PAPER, Palette.COAX_CREAM], 0.015)
	for i in 9:
		var x := s.rng.randf() * 0.08
		s.run(x, 0.01, s.rng.randf_range(0.02, 0.05), 0.005, Palette.EYE_SCLERA, 0.9)
		s.run(x + 0.003, 0.012, s.rng.randf_range(0.02, 0.045), 0.0018, Palette.WALLPAPER, 0.8)
	s.dirt(Palette.SOOT, 0.7, 0.01, 41, 0.45, func(_x: float, y: float) -> float: return maxf(0.0, y - 0.72) * 2.6)
	s.grain(0.05)
	return s

func _flame() -> Sheet:
	var s := Title._s(0.014, 0.028, 900.0, 6828)
	s.clear_alpha()
	for y in s.h:
		for x in s.w:
			var q := Vector2((x + 0.5) / s.w * 2.0 - 1.0, float(y) / s.h)
			var wide := sqrt(maxf(0.0, sin(PI * pow(q.y, 1.7)))) * 0.92
			if absf(q.x) < wide:
				var core := absf(q.x) < wide * 0.55 and q.y > 0.34
				s.p[y * s.w + x] = Palette.GUARD_LENS if core and q.y < 0.86 else (Palette.TORCH_BULB if q.y > 0.3 else Palette.FIRE)
	return s

func _glass() -> Sheet:  # thick greenish glass, see-through, tea dried on the inside
	var s := Title._s(0.2, 0.12, 420.0, 6829)
	for y in s.h:
		for x in s.w:
			var facet := fposmod(x / float(s.w) * 10.0, 1.0)
			var c := Color(Palette.GLASS_BLOCK, 0.22)
			if facet < 0.1:
				c = Color(Palette.WHITEWASH_LIGHT, 0.5)
			elif facet > 0.88:
				c = Color(Palette.GLASS_DIRTY, 0.55)
			if y > s.h - 6:
				c = Color(Palette.WHITEWASH_LIGHT, 0.6)
			elif y > s.h * 0.33 and y < s.h * 0.4 and s.rng.randf() < 0.75:
				c = Color(Palette.VARNISH, 0.75)
			s.p[y * s.w + x] = c
	return s

func _mattress() -> Sheet:  # 1.8 x 0.8 from above, head on the left: blue-striped ticking, washed out, stained by its owners
	var s := Title._s(1.8, 0.8, 200.0, 6830)
	s.base([Palette.WALLPAPER_LIGHT, Palette.PAPER, Palette.WHITEWASH_DARK, Palette.WALLPAPER_LIGHT], 0.3)
	for x in s.w:
		var xm := x / s.ppm
		var in_row := fposmod(xm, 0.075)
		if in_row < 0.018 or (in_row > 0.032 and in_row < 0.04):
			for y in s.h:
				if s.rng.randf() > 0.12:
					s.mix(x, y, Palette.GUARD_ARMBAND, 0.55)
	var damp := s.noise(0.28, 21)
	for y in s.h:
		for x in s.w:
			var q := Vector2(x / s.ppm, y / s.ppm)
			var v := damp[y * s.w + x] * 0.5 + 0.75 - minf(minf(q.distance_to(Vector2(0.62, 0.5)) * 1.9, q.distance_to(Vector2(0.3, 0.2)) * 2.6), q.distance_to(Vector2(1.35, 0.28)) * 2.3)
			if v > 0.72:
				s.mix(x, y, Palette.VARNISH, 0.5)
			elif v > 0.68:
				s.mix(x, y, Palette.WOOD, 0.75)      # the dark rim a stain dries to
	for i in 24:   # tufts
		var q := Vector2(0.15 + (i % 8) * 0.215, 0.14 + (i / 8) * 0.26)
		s.disc(q.x, q.y, 0.022, Palette.WOOD, 0.45, 0.5)
		s.disc(q.x, q.y, 0.007, Palette.OXIDE_RED, 0.9, 0.3)
	s.dirt(Palette.SOOT, 0.6, 0.12, 41, 0.5, func(x: float, y: float) -> float: return maxf(absf(x - 0.5) * 2.0 - 0.75, absf(y - 0.5) * 2.0 - 0.62) * 1.5 + 0.15)
	s.grain(0.08)
	return s

func _blanket() -> Sheet:  # army wool 0.86 x 0.78, three stripes at its foot, darned, scorched by the stove
	var s := Title._s(0.86, 0.78, 240.0, 6831)
	s.base([Palette.GUARD_GREEN, Palette.GUARD_GREEN_DARK, Palette.GUARD_GREEN, Palette.GRASS_DULL], 0.15)
	for y in s.h:
		for x in s.w:
			if (x + y) % 3 == 0:
				s.mix(x, y, Palette.GUARD_GREEN_DARK, 0.6)
			elif s.rng.randf() < 0.07:
				s.mix(x, y, Palette.WOOL_DARK, 0.5)
	for xm: float in [0.07, 0.115, 0.7]:
		s.rect(xm, 0.0, 0.024, 0.78, Palette.WALLPAPER_DARK, 0.75)
	var folds := s.noise(0.13, 7, Vector2(1.0, 3.2))
	for i in s.w * s.h:
		if folds[i] > 0.6:
			s.mix(i % s.w, i / s.w, Palette.NEAR_BLACK, 0.4)
		elif folds[i] < 0.38:
			s.mix(i % s.w, i / s.w, Palette.MOSS_LIGHT, 0.22)
	s.rect(0.38, 0.5, 0.13, 0.11, Palette.BUM_PATCH_A, 0.95)
	s.lip(0.38, 0.5, 0.13, 0.11, Palette.WALLPAPER, Palette.WALLPAPER, 0.8)
	s.disc(0.6, 0.2, 0.03, Palette.RUST, 0.7, 0.5)
	s.disc(0.6, 0.2, 0.018, Palette.NEAR_BLACK, 0.9, 0.45)
	s.dirt(Palette.CINDER, 0.6, 0.08, 41, 0.5, func(x: float, y: float) -> float: return 0.35 + maxf(absf(x - 0.5), absf(y - 0.5)) * 0.4)
	s.grain(0.1)
	return s

func _pillow() -> Sheet:  # a flat pillow, a button missing, the hollow of a head
	var s := Title._s(0.4, 0.3, 300.0, 6832)
	s.base([Palette.PAPER, Palette.WALLPAPER_LIGHT, Palette.WHITEWASH_LIGHT, Palette.PAPER], 0.09)
	s.disc(0.21, 0.15, 0.1, Palette.WALLPAPER, 0.55, 0.25)
	s.disc(0.22, 0.155, 0.06, Palette.VARNISH_LIGHT, 0.35, 0.4)
	var folds := s.noise(0.06, 7, Vector2(2.4, 1.0))
	for i in s.w * s.h:
		if folds[i] > 0.62:
			s.mix(i % s.w, i / s.w, Palette.WOOL_DARK, 0.5)
	s.lip(0.0, 0.0, 0.4, 0.3, Palette.TEXT_PAPER, Palette.WOOL_DARK, 0.8)
	for ym: float in [0.06, 0.24]:
		s.disc(0.375, ym, 0.006, Palette.COAX_CREAM, 1.0)
	s.dirt(Palette.WOOL_DARK, 0.6, 0.05, 41, 0.5, func(x: float, y: float) -> float: return 0.35 + maxf(absf(x - 0.5), absf(y - 0.5)) * 0.5)
	s.grain(0.06)
	return s

func _pallet() -> Sheet:
	var s := Title._s(0.9, 0.2, 260.0, 6833)
	s.base([Palette.WOOD, Palette.WOOD_DARK, Palette.CONCRETE_DARK, Palette.WOOD], 0.12)
	var grain := s.noise(0.02, 5, Vector2(9.0, 0.5))
	for i in s.w * s.h:
		if grain[i] > 0.6:
			s.mix(i % s.w, i / s.w, Palette.NEAR_BLACK, 0.55)
	for i in 5:
		s.bolt(0.08 + i * 0.18, 0.06 + 0.07 * (i % 2), 0.005, 0.03)
	s.dirt(Palette.CINDER, 0.7, 0.07, 41, 0.45, func(_x: float, y: float) -> float: return 0.3 + y * 0.5)
	s.grain(0.09)
	return s
