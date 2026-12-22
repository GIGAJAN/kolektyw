# Painter of the cellar radio (#681): each picture is one whole surface of the set (the front board, the shell, the glass of the
# scale), with thirty years on it where they happened. Same hand and helpers as title_stairwell_art.gd (Sheet: metres in, hard
# pixels out). Baked by tools/bake_radio_bed.gd into materials/radio/.
extends RefCounted

const Title := preload("res://scripts/title_stairwell_art.gd")
const Sheet := Title.Sheet
const DIR := "res://materials/radio/"
const NAMES := ["front", "back", "case", "glass", "knob", "metal", "eye", "doily", "crate"]
const GLASS := Rect2(-0.15, 0.02, 0.3, 0.098)          # on the front, metres from the middle of its bottom
const PLACES := ["ЯМСК", "ТЛЕНЬ", "ПЕНЬКИ", "БОЛОТО", "ДЫРА"]   # places on no map

static func paint(n: String) -> Image:
	return (load("res://scripts/radio_set_art.gd").new().call("_" + n) as Sheet).image()

# Where a station stands on the glass, metres from its left edge.
static func station_x(mark: float, marks: int) -> float:
	return lerpf(0.034, GLASS.size.x - 0.034, mark / maxf(1.0, marks - 1))

# Veneer under old varnish: long grain, darker streaks, the varnish gone brown and crazed.
static func _veneer(s: Sheet, along_x: bool) -> void:
	s.base([Palette.VARNISH, Palette.WOOD, Palette.VARNISH, Palette.VARNISH_LIGHT], 0.2)
	var squash := Vector2(9.0, 0.5) if along_x else Vector2(0.5, 9.0)
	var grain := s.noise(0.02, 5, squash)
	var figure := s.noise(0.07, 6, squash * 0.6)
	for i in s.w * s.h:
		if grain[i] > 0.6:
			s.mix(i % s.w, i / s.w, Palette.WOOD_DARK, 0.75)
		elif grain[i] < 0.36:
			s.mix(i % s.w, i / s.w, Palette.VARNISH_LIGHT, 0.45)
		if figure[i] > 0.62:
			s.mix(i % s.w, i / s.w, Palette.RUST, 0.5)

func _front() -> Sheet:  # 0.5 x 0.29, y down from the top
	var s := Title._s(0.5, 0.29, 900.0, 6810)
	_veneer(s, true)
	# The cloth over the speaker: a coarse weave with a gold thread, sagged off its nails, stained from above
	var c := Rect2(0.022, 0.022, 0.456, 0.138)
	var stain := s.noise(0.075, 11)
	var fine := s.noise(0.02, 12)
	for y in range(int(c.position.y * s.ppm), int(c.end.y * s.ppm)):
		for x in range(int(c.position.x * s.ppm), int(c.end.x * s.ppm)):
			var u := Vector2(x / s.ppm - 0.25, y / s.ppm - 0.022)
			var sag := int(sin(PI * clampf((u.x + 0.228) / 0.456, 0.0, 1.0)) * u.y / 0.138 * 0.012 * s.ppm)
			var row := y - sag
			var t := Palette.WALLPAPER if (x / 2 + row / 2) % 2 == 0 else Palette.WALLPAPER_DARK
			if row % 8 < 2:
				t = Palette.WOOD if x % 4 < 2 else Palette.VARNISH
			if x % 14 == 0 and row % 4 < 3:
				t = Palette.GUARD_BRASS
			# the speaker's round shadow behind the weave
			var round := Vector2(u.x + 0.03, (u.y - 0.07)).length()
			if round < 0.064:
				t = t.lerp(Palette.SOOT, 0.42)
			elif round < 0.069:
				t = t.lerp(Palette.NEAR_BLACK, 0.5)
			var v := stain[y * s.w + x]
			# a glass of tea was knocked over up there: one long run down the cloth, dried to a dark rim
			var wet := Vector2((u.x - 0.105) / (0.075 - u.y * 0.25), u.y / 0.115).length() + (v - 0.5) * 0.9
			if wet < 0.93:
				t = t.lerp(Palette.VARNISH, 0.5)
			elif wet < 1.0:
				t = t.lerp(Palette.WOOD_DARK, 0.75)
			if fine[y * s.w + x] > 0.68 or u.y > 0.118 + (v - 0.5) * 0.06:
				t = t.lerp(Palette.SOOT, 0.35)
			s.mix(x, y, t, 1.0)
	s.lip(c.position.x, c.position.y, c.size.x, c.size.y, Palette.NEAR_BLACK, Palette.VARNISH_LIGHT, 0.85)
	s.lip(c.position.x + 0.0012, c.position.y + 0.0012, c.size.x, c.size.y, Palette.NEAR_BLACK, Palette.WOOD_DARK, 0.6)
	# A tear, patched from behind with something darker
	for i in 26:
		var q := Vector2(0.092 + i * 0.0011, 0.078 + i * 0.0014 + s.rng.randf_range(-0.001, 0.001))
		s.disc(q.x, q.y, 0.0042 * sin(PI * i / 25.0) + 0.0008, Palette.NEAR_BLACK, 0.95, 0.3)
		if i % 4 == 0:
			s.line(q, q + Vector2(0.008, -0.004), 0.0, Palette.WALLPAPER_LIGHT, 0.8, 0.001)
	# Two gilt strips across, one bent away and missing its end
	for k: Array in [[0.047, 0.03, 0.47], [0.136, 0.03, 0.385]]:
		s.rect(k[1], k[0], k[2] - k[1], 0.0045, Palette.GUARD_BRASS)
		s.rect(k[1], k[0], k[2] - k[1], 0.0012, Palette.BRASS_DARK, 0.9)
		s.rect(k[1], k[0] + 0.0045, k[2] - k[1], 0.002, Palette.NEAR_BLACK, 0.65)
		for i in 26:
			s.disc(lerpf(k[1], k[2], s.rng.randf()), k[0] + 0.002, s.rng.randf_range(0.001, 0.003), Palette.RUST, 0.8, 0.4)
	# The name plate: made up
	s.rect(0.05, 0.1035, 0.098, 0.0225, Palette.NEAR_BLACK, 0.55)
	s.rect(0.048, 0.101, 0.098, 0.0225, Palette.OXIDE_RED)
	for k: Array in [[0.048, 0.101, 0.098, 0.0012], [0.048, 0.101, 0.0012, 0.0225], [0.048, 0.1223, 0.098, 0.0012], [0.1448, 0.101, 0.0012, 0.0225]]:
		s.rect(k[0], k[1], k[2], k[3], Palette.GUARD_BRASS)
	s.write("ПЕЧАЛЬ 3", 0.0525, 0.106, 0.0085, 0.0125, 0.003, 0.0011, Palette.BRASS_DARK, 1.0, 0.0002, 0.0)
	s.dirt(Palette.WOOD_DARK, 0.4, 0.02, 14, 0.62, func(_x: float, _y: float) -> float: return 0.55)
	# The lower board: hands have rubbed the varnish off round the knobs, the empty shaft hole, a cigarette burn on the edge
	for k: Array in [[0.05, 0.224, 0.046], [0.45, 0.224, 0.05]]:
		s.disc(k[0], k[1], k[2], Palette.VARNISH_LIGHT, 0.55, 0.35)
		s.disc(k[0], k[1] + 0.004, k[2] * 0.76, Palette.WOOD_DARK, 0.85, 0.12)
	s.disc(0.05, 0.154, 0.02, Palette.WOOD_DARK, 0.75, 0.15)   # the clean ring the lost knob left
	s.disc(0.05, 0.154, 0.009, Palette.NEAR_BLACK)
	s.disc(0.446, 0.085, 0.026, Palette.NEAR_BLACK, 0.7, 0.2)
	s.disc(0.33, 0.286, 0.006, Palette.NEAR_BLACK, 0.95, 0.3)
	# The hole for the glass
	var g := Rect2(GLASS.position.x + 0.25, 0.29 - GLASS.end.y, GLASS.size.x, GLASS.size.y).grow(0.004)
	s.rect(g.position.x, g.position.y, g.size.x, g.size.y, Palette.GUARD_BRASS)
	s.lip(g.position.x, g.position.y, g.size.x, g.size.y, Palette.BRASS_DARK, Palette.NEAR_BLACK, 0.95)
	for i in 34:
		var q := Vector2(lerpf(g.position.x, g.end.x, s.rng.randf()), g.position.y + 0.002 if i % 2 == 0 else g.end.y - 0.002)
		s.disc(q.x, q.y, s.rng.randf_range(0.0012, 0.004), Palette.RUST, 0.85, 0.4)
	s.write("ВКЛ", 0.026, 0.257, 0.005, 0.0085, 0.002, 0.0007, Palette.WALLPAPER_LIGHT, 0.85, 0.0, 0.0)
	s.edge_wear(Palette.VARNISH_LIGHT, 0.8, 0.006, 51)
	s.scratches(0.02, 0.17, 0.46, 0.11, 26, Palette.VARNISH_LIGHT, 0.6, 0.03)
	s.dirt(Palette.SOOT, 0.6, 0.05, 41, 0.5, func(_x: float, y: float) -> float: return maxf(0.0, y - 0.55) * 1.1)
	s.grain(0.07)
	return s

func _back() -> Sheet:  # pressed cardboard with rows of air holes, a warning, one corner snapped off
	var s := Title._s(0.5, 0.29, 420.0, 6811)
	s.base([Palette.WOOD_DARK, Palette.LOCUST_POD, Palette.WOOD_DARK, Palette.WOOD], 0.08)
	for row in 5:
		for i in 26:
			s.disc(0.07 + i * 0.0145, 0.06 + row * 0.018, 0.0045, Palette.NEAR_BLACK)
	for i in 14:
		s.disc(0.15 + i * 0.0145, 0.2, 0.0045, Palette.NEAR_BLACK)
	s.rect(0.3, 0.215, 0.12, 0.045, Palette.PAPER, 0.9)
	s.write("НЕ ОТКРЫВАТЬ", 0.306, 0.228, 0.006, 0.014, 0.0025, 0.001, Palette.EYE_VEIN, 0.9, 0.0, 0.2)
	for q: Vector2 in [Vector2(0.02, 0.05), Vector2(0.48, 0.05), Vector2(0.02, 0.27), Vector2(0.48, 0.27)]:
		s.bolt(q.x, q.y, 0.004, 0.02)
	s.dirt(Palette.WALLPAPER_DARK, 0.6, 0.05, 41, 0.45, func(_x: float, y: float) -> float: return 0.7 - y * 0.6)
	s.grain(0.09)
	return s

func _case() -> Sheet:  # the shell unrolled: right side, top, left side; y = back to front
	var s := Title._s(0.984, 0.2, 420.0, 6812)
	_veneer(s, true)
	# Standing things left their rings on the top, the sun took the varnish off one end
	for k: Array in [[0.42, 0.09, 0.034], [0.47, 0.12, 0.031]]:
		for i in 60:
			var a := TAU * i / 60.0
			if s.rng.randf() > 0.2:
				s.disc(k[0] + cos(a) * k[2], k[1] + sin(a) * k[2], 0.0022, Palette.WALLPAPER_LIGHT, 0.6, 0.4)
	s.peel([Palette.WALLPAPER_DARK, Palette.VARNISH_LIGHT], 0.8, 0.05, 21, 0.0, 0.2, func(x: float, y: float) -> float: return 0.16 + maxf(0.0, y - 0.8) * 0.9 + (0.14 if absf(x - 0.28) < 0.04 or absf(x - 0.72) < 0.04 else 0.0))
	s.dirt(Palette.WALLPAPER_DARK, 0.6, 0.06, 41, 0.5, func(x: float, y: float) -> float: return 0.62 - y * 0.35 if x > 0.28 and x < 0.72 else 0.1)
	s.dirt(Palette.SOOT, 0.7, 0.05, 43, 0.5, func(x: float, _y: float) -> float: return maxf(0.0, absf(x - 0.5) * 2.0 - 0.7) * 2.2)
	s.scratches(0.3, 0.0, 0.4, 0.2, 30, Palette.VARNISH_LIGHT, 0.6, 0.06)
	s.grain(0.08)
	return s

func _glass() -> Sheet:  # the scale, painted on the back of the glass: yellowed, cracked, three wave rows and five towns
	var s := Title._s(GLASS.size.x, GLASS.size.y, 960.0, 6813)
	s.base([Palette.WALLPAPER_LIGHT, Palette.PAPER, Palette.WALLPAPER_LIGHT, Palette.WOOL], 0.09)
	var ink := Palette.PANEL_DARK
	s.rect(0.006, 0.007, 0.288, 0.0012, ink, 0.9)
	s.rect(0.006, 0.091, 0.288, 0.0012, ink, 0.9)
	# Rows of the wave bands with their ticks
	for k: Array in [[0.028, 41], [0.08, 57]]:
		s.rect(0.012, k[0], 0.276, 0.0012, ink, 1.0)
		for i in int(k[1]):
			var x := 0.012 + 0.276 * i / float(k[1] - 1)
			s.rect(x, k[0] - (0.007 if i % 4 == 0 else 0.0035), 0.0011, 0.007 if i % 4 == 0 else 0.0035, ink, 1.0)
	for i in 6:
		s.write(["19", "25", "31", "41", "49", "75"][i], 0.022 + i * 0.0475, 0.0105, 0.0042, 0.0075, 0.0016, 0.0005, Palette.OXIDE_RED, 1.0, 0.0, 0.0)
	# The five places you can still catch: a box for the needle and the name in thick letters
	for i in PLACES.size():
		var x := station_x(i, PLACES.size())
		s.rect(x - 0.0016, 0.028, 0.0032, 0.012, ink, 1.0)
		var word: String = PLACES[i]
		var wide := word.length() * 0.0062 + (word.length() - 1) * 0.0022
		s.write(word, x - wide * 0.5, 0.0445 + (0.0016 if i % 2 == 0 else 0.0), 0.0062, 0.0155, 0.0022, 0.0009, ink, 1.0, 0.0, 0.0)
	# Somebody's red crayon where the news is
	s.line(Vector2(0.018, 0.0665), Vector2(0.051, 0.0645), 0.0009, Palette.EYE_VEIN, 0.95, 0.0007, 0.2)
	s.line(Vector2(0.05, 0.0675), Vector2(0.021, 0.0685), 0.0009, Palette.EYE_VEIN, 0.85, 0.0007, 0.2)
	# Heat of the lamps browned it from both ends, damp crept in below, the paint lets go in flakes
	s.dirt(Palette.VARNISH, 0.5, 0.05, 31, 0.5, func(x: float, y: float) -> float: return maxf(absf(x - 0.5) * 2.0 - 0.62, y - 0.78) * 1.7 + 0.12)
	s.dirt(Palette.WOOD_DARK, 0.65, 0.03, 33, 0.56, func(x: float, y: float) -> float: return maxf(maxf(0.09 - x, x - 0.91) * 5.0, maxf(0.1 - y, y - 0.9) * 4.0))
	# The crack: from a chipped corner across, with a branch
	var from := Vector2(0.3, 0.012)
	for to: Vector2 in [Vector2(0.272, 0.02), Vector2(0.247, 0.034), Vector2(0.2405, 0.06), Vector2(0.236, 0.082), Vector2(0.221, 0.098)]:
		s.line(from, to, 0.0006, Palette.NEAR_BLACK, 0.95, 0.0006, 0.0)
		s.line(from + Vector2(0.0013, 0.0), to + Vector2(0.0013, 0.0), 0.0, Palette.TEXT_PAPER, 0.95, 0.0004, 0.0)
		from = to
	s.line(Vector2(0.247, 0.034), Vector2(0.298, 0.038), 0.0, Palette.NEAR_BLACK, 0.9, 0.0008, 0.0)
	s.disc(0.3, 0.008, 0.012, Palette.NEAR_BLACK, 0.95, 0.25)
	s.grain(0.05)
	return s

# Top three quarters: the cap with its pointer. The last quarter: the ribbed side, unrolled.
func _knob() -> Sheet:
	var s := Title._s(0.06, 0.08, 1300.0, 6814)
	s.base([Palette.SOOT, Palette.WOOD_DARK, Palette.CABLE_BLACK, Palette.SOOT], 0.015)
	var o := Vector2(0.03, 0.03)
	s.disc(o.x, o.y, 0.03, Palette.WOOD_DARK, 0.6, 0.1)
	for y in int(0.06 * s.ppm):
		for x in s.w:
			var d := (Vector2(x, y) / s.ppm - o)
			var r := d.length()
			if r > 0.0265 and r < 0.03:
				s.mix(x, y, Palette.WALLPAPER if d.y < -0.012 else Palette.NEAR_BLACK, 0.7)
			elif r > 0.0195 and r < 0.0215:
				s.mix(x, y, Palette.GUARD_BRASS if s.rng.randf() > 0.25 else Palette.RUST, 0.9)
			elif r < 0.0195 and int(r * 900.0) % 3 == 0:
				s.mix(x, y, Palette.VARNISH, 0.45)
	s.rect(o.x - 0.0024, 0.002, 0.0048, 0.02, Palette.TEXT_PAPER, 0.95)          # the pointer
	s.rect(o.x + 0.0012, 0.006, 0.0014, 0.009, Palette.WALLPAPER_DARK, 0.9)
	s.disc(0.052, 0.046, 0.0085, Palette.WALLPAPER_LIGHT, 1.0, 0.25)              # a chip out of the edge
	s.disc(0.0535, 0.0475, 0.0062, Palette.VARNISH, 1.0, 0.3)
	s.line(Vector2(0.047, 0.04), Vector2(0.03, 0.036), 0.0, Palette.NEAR_BLACK, 1.0, 0.001, 0.0)
	s.disc(0.02, 0.043, 0.008, Palette.WALLPAPER_DARK, 0.4, 0.5)                  # grease of a thumb
	for x in s.w:
		for y in range(int(0.06 * s.ppm), s.h):
			s.mix(x, y, Palette.NEAR_BLACK if x % 4 < 2 else Palette.WOOD, 0.75)
	s.grain(0.08)
	return s

func _metal() -> Sheet:  # brass and tin gone dull
	var s := Title._s(0.06, 0.06, 700.0, 6815)
	s.base([Palette.GUARD_BRASS, Palette.WOOL_DARK, Palette.GUARD_BRASS, Palette.WALLPAPER_DARK], 0.012)
	s.dirt(Palette.RUST, 0.8, 0.012, 41, 0.55, func(_x: float, _y: float) -> float: return 0.55)
	s.scratches(0.0, 0.0, 0.06, 0.06, 12, Palette.BRASS_DARK, 0.8, 0.02)
	s.grain(0.1)
	return s

func _eye() -> Sheet:  # the tuning eye three times: dead, wide open (only hiss), closed on a station
	var s := Title._s(0.099, 0.033, 1000.0, 6816)
	for i in 3:
		var o := Vector2(0.0165 + i * 0.033, 0.0165)
		var gap: float = [0.0, 0.95, 0.12][i]
		for y in s.h:
			for x in range(i * s.w / 3, (i + 1) * s.w / 3):
				var d := Vector2(x + 0.5, y + 0.5) / s.ppm - o
				var c := Palette.DITCH_WATER.lerp(Palette.NEAR_BLACK, 0.5)
				if i > 0 and d.length() < 0.0148:
					var ray := absf(angle_difference(d.angle(), PI * 0.5))
					c = Palette.OIL_GREEN_DARK.lerp(Palette.NEAR_BLACK, 0.35) if ray < gap else Palette.MOSS_LIGHT
					if ray >= gap and s.rng.randf() < 0.2:
						c = Palette.MOSS
				if d.length() < 0.0058:
					c = Palette.NEAR_BLACK
				s.p[y * s.w + x] = c
	return s

func _doily() -> Sheet:  # grandmother's crochet, yellow from smoke; holes cut out by alpha
	var s := Title._s(0.235, 0.26, 520.0, 6817)
	s.clear_alpha()
	var o := Vector2(0.1175, 0.13)
	for y in s.h:
		for x in s.w:
			var d := (Vector2(x, y) / s.ppm - o) / Vector2(0.1175, 0.13)
			var a := d.angle()
			var r := d.length() * (1.0 + 0.045 * absf(sin(a * 9.0)))
			if r > 0.97:
				continue
			var ring := int(r * 9.0)
			var beam := fposmod(a * [6.0, 9.0, 12.0, 18.0, 18.0, 27.0, 27.0, 36.0, 36.0][mini(ring, 8)] / PI, 1.0)
			var solid := fposmod(r * 9.0, 1.0) < 0.36 or beam < 0.42 or ring == 4
			if solid:
				var c := Palette.WALLPAPER_LIGHT if (x + y) % 3 != 0 else Palette.WOOL
				if d.y > 0.35 and s.rng.randf() < 0.45:
					c = c.lerp(Palette.VARNISH, 0.45)
				s.p[y * s.w + x] = c
	return s

func _crate() -> Sheet:  # a parcel crate, 0.5 x 0.34 x 0.79: left part = the broad side, right part = the narrow one, foot = the top
	var s := Title._s(0.84, 0.94, 300.0, 6818)
	s.base([Palette.WOOD, Palette.WOOD_DARK, Palette.WOOD, Palette.VARNISH], 0.15)
	var grain := s.noise(0.03, 5, Vector2(0.4, 9.0))
	for y in s.h:
		for x in s.w:
			var ym := y / s.ppm
			var plank := fposmod(x / s.ppm, 0.1)
			var row := int(x / s.ppm / 0.1)
			s.mix(x, y, [Palette.VARNISH, Palette.WOOD_DARK, Palette.LOCUST_POD][(row * 7 + 2) % 3], 0.4)
			if grain[y * s.w + x] > 0.6:
				s.mix(x, y, Palette.WOOD_DARK, 0.8)
			if plank < 0.005:
				s.mix(x, y, Palette.NEAR_BLACK, 0.95)
			elif plank < 0.009:
				s.mix(x, y, Palette.VARNISH_LIGHT, 0.5)
			if ym > 0.795 and ym < 0.8:
				s.mix(x, y, Palette.NEAR_BLACK, 0.8)
	for ym: float in [0.03, 0.68]:  # the battens that hold the planks, with their nails
		s.rect(0.0, ym, 0.84, 0.075, Palette.WOOD_DARK, 0.7)
		s.lip(0.0, ym, 0.84, 0.075, Palette.VARNISH_LIGHT, Palette.NEAR_BLACK, 0.9)
		for i in 9:
			s.bolt(0.04 + i * 0.1, ym + 0.02 + 0.03 * (i % 2), 0.004, 0.06)
	s.write("НЕ БРОСАТЬ", 0.05, 0.3, 0.032, 0.06, 0.0105, 0.0042, Palette.NEAR_BLACK, 0.75, 0.0006, 0.35, 0.18)
	s.write("N 417", 0.655, 0.36, 0.022, 0.05, 0.01, 0.0035, Palette.NEAR_BLACK, 0.7, 0.0006, 0.35, 0.2)
	s.dirt(Palette.SOOT, 0.75, 0.12, 41, 0.45, func(_x: float, y: float) -> float: return maxf(0.0, y - 0.45) * 1.7 if y < 0.85 else 0.45)
	s.dirt(Palette.WALLPAPER_DARK, 0.5, 0.08, 43, 0.55, func(_x: float, y: float) -> float: return 0.4 if y < 0.85 else 0.75)
	s.scratches(0.0, 0.1, 0.84, 0.6, 40, Palette.VARNISH_LIGHT, 0.6, 0.06)
	s.grain(0.09)
	return s
