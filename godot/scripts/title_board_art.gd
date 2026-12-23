# Painter of the notice board of the title stairwell (#673), its tear-off strips, and the cellar key with its tag and padlock.
# Same hand and helpers as title_stairwell_art.gd (Sheet: metres in, hard pixels out); baked by tools/bake_title_stairwell.gd.
# The papers stand here with room for words: the words are ink (world_ink.gd) and come from data/credits.json (title_board.gd).
extends RefCounted

const Base := preload("res://scripts/title_stairwell_art.gd")
const Sheet := Base.Sheet
const DIR := Base.DIR
const NAMES := ["board", "gate_board", "board_tabs", "key", "tag", "tag_back", "lock"]

const SIZE := Vector2(0.72, 0.55)
# Where the papers hang, in metres from the top left of the board.
const PAPERS := {
	"people": Rect2(0.014, 0.014, 0.318, 0.214), "poster": Rect2(0.35, 0.018, 0.218, 0.102), "note": Rect2(0.508, 0.196, 0.2, 0.17),
	"strip": Rect2(0.518, 0.39, 0.186, 0.078), "office": Rect2(0.012, 0.243, 0.484, 0.301),
}
# Where words may stand on them, in metres of the board.
const WORDS := {
	"people": Rect2(0.026, 0.066, 0.3, 0.158), "poster": Rect2(0.363, 0.03, 0.196, 0.084), "note": Rect2(0.52, 0.2145, 0.18, 0.074),
	"strip": Rect2(0.534, 0.41, 0.162, 0.052), "office": Rect2(0.026, 0.2535, 0.462, 0.284),
}
const ROWS := [0.09, 0.133, 0.176]   # the numbers of the flats painted on the list of tenants
const ROW_LEFT := 0.034              # and how far their names stand from them
const TABS := Rect2(0.52, 0.467, 0.182, 0.056)
const TAB_COUNT := 7
const TAGS := Vector2(0.09, 0.1)

static func paint(name: String) -> Image:
	return (load("res://scripts/title_board_art.gd").new().call("_" + name) as Sheet).image()

func _board() -> Sheet:
	return _corkboard(false)

func _gate_board() -> Sheet:
	return _corkboard(true)

# The same board and papers in the same places, so the same words fit on them. `garden` = at the gate of the allotments (#1050): the
# list is that of the association's board, by plot, the water is off until May, and somebody sells manure.
func _corkboard(garden: bool) -> Sheet:
	var s := Base._s(SIZE.x, SIZE.y, 512.0, 6564)
	# Cork: crumbs of three browns; thirty years of light from the entrance door bleached what no paper covered
	s.base([Palette.VARNISH, Palette.WOOD, Palette.VARNISH_LIGHT, Palette.VARNISH], 0.012)
	for i in 900:
		s.disc(s.rng.randf() * SIZE.x, s.rng.randf() * SIZE.y, s.rng.randf_range(0.0012, 0.0028), [Palette.WOOD_DARK, Palette.VARNISH_LIGHT, Palette.WALLPAPER][i % 3], 0.55, 0.4)
	s.wash(Palette.WALLPAPER_LIGHT, 0.5, func(x: float, y: float) -> float: return 0.75 + x * 0.3 - y * 0.35)
	# What hung here before: the cork under it stayed dark
	for g: Array in [[Rect2(0.338, 0.112, 0.15, 0.118), 0.03], [Rect2(0.565, 0.01, 0.145, 0.1), -0.01], [Rect2(0.49, 0.36, 0.2, 0.16), 0.02], [Rect2(0.3, 0.02, 0.1, 0.16), -0.02]]:
		_ghost(s, g[0], g[1])
	for i in 60:  # holes of old pins, some with a ring of rust
		var q := Vector2(s.rng.randf() * SIZE.x, s.rng.randf() * SIZE.y)
		if i % 3 == 0:
			_rust_ring(s, q, 0.005)
		s.disc(q.x, q.y, 0.0014, Palette.NEAR_BLACK)
	# Older papers that show from under the newer ones
	_paper(s, Rect2(0.05, 0.17, 0.27, 0.1), 0.045, Palette.WALLPAPER_LIGHT, 21, [])
	_paper(s, Rect2(0.3, 0.33, 0.2, 0.17), -0.05, Palette.WHITEWASH_DARK, 22, [])
	_scribble(s, Rect2(0.316, 0.47, 0.17, 0.02), 1, Palette.PANEL_DARK)
	_paper(s, Rect2(0.62, 0.15, 0.085, 0.12), 0.06, Palette.PAPER, 23, [])
	_paper(s, Rect2(0.5, 0.35, 0.1, 0.12), -0.07, Palette.WALLPAPER_LIGHT, 24, [])
	# Somebody pulled one off: its corner stayed under the pin
	_corner(s, Vector2(0.462, 0.146), Palette.TEXT_PAPER)
	_corner(s, Vector2(0.352, 0.15), Palette.WALLPAPER_LIGHT)

	# No water, in red: the one that has hung since autumn
	var w := Rect2(0.556, 0.022, 0.152, 0.148)
	_paper(s, w, -0.035, Palette.WHITEWASH_LIGHT, 25, [Vector2(0.07, 0.01), Vector2(0.14, 0.012)])
	if garden:
		s.write("ВОДЫ", 0.580, 0.036, 0.020, 0.036, 0.0110, 0.0046, Palette.EYE_VEIN, 1.0, 0.0008, 0.15, 0.0, 0.12)
		s.write("НЕТ", 0.592, 0.083, 0.025, 0.036, 0.0130, 0.0050, Palette.EYE_VEIN, 1.0, 0.0008, 0.15)
		s.write("ДО МАЯ", 0.576, 0.131, 0.0145, 0.022, 0.0070, 0.0034, Palette.EYE_VEIN, 1.0, 0.0006, 0.15)
		_manure(s)
	else:
		s.write("ВОДЫ", 0.582, 0.042, 0.02, 0.045, 0.0105, 0.0052, Palette.EYE_VEIN, 1.0, 0.0008, 0.15, 0.0, 0.12)
		s.write("НЕТ", 0.587, 0.103, 0.027, 0.05, 0.0135, 0.0062, Palette.EYE_VEIN, 1.0, 0.0008, 0.15, 0.0, 0.12)

	# The tenants: the heading and the flats painted with a brush, the names typed later
	var p: Rect2 = PAPERS["people"]
	_paper(s, p, 0.006, Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.25), 26, [Vector2(0.012, 0.012), Vector2(0.305, 0.011), Vector2(0.011, 0.203)])
	if garden:
		s.write("ПРАВЛЕНИЕ", 0.036, 0.024, 0.0205, 0.034, 0.0105, 0.0042, Palette.PANEL_DARK, 1.0, 0.0006, 0.12)
	else:
		s.write("ЖИЛЬЦЫ", 0.045, 0.024, 0.027, 0.034, 0.014, 0.0044, Palette.PANEL_DARK, 1.0, 0.0006, 0.12)
	s.line(Vector2(0.03, 0.0635), Vector2(0.318, 0.0655), 0.0012, Palette.PANEL_DARK, 0.9, 0.0006, 0.2, 0.05)
	for i in ROWS.size():
		if garden:  # plots, not flats
			s.write(["7", "12", "31"][i], 0.026, ROWS[i] + 0.005, 0.0125, 0.025, 0.004, 0.0032, Palette.EYE_VEIN, 0.95, 0.0006, 0.2)
		else:
			s.write(str(i + 1), 0.03, ROWS[i] + 0.005, 0.014, 0.025, 0.0, 0.0034, Palette.EYE_VEIN, 0.95, 0.0006, 0.2)
		if i > 0:
			s.line(Vector2(0.03, ROWS[i] - 0.0035), Vector2(0.318, ROWS[i] - 0.0025), 0.0, Palette.WALLPAPER_DARK, 0.7, 0.0004, 0.0, 0.1)
	_tea(s, Vector2(0.276, 0.185), 0.026)

	# The poster: cheap grey paper with a double frame of printed rules
	p = PAPERS["poster"]
	_paper(s, p, -0.012, Palette.TEXT_PAPER, 27, [Vector2(0.01, 0.01), Vector2(0.206, 0.012)])
	for inset: float in [0.0045, 0.0075]:
		_frame(s, p.grow(-inset), Palette.OXIDE_RED, -0.012)

	# The housing office: long typed sheet, folded in three, a stamp nobody can read
	p = PAPERS["office"]
	_paper(s, p, 0.004, Palette.TEXT_PAPER.lerp(Palette.WHITEWASH_LIGHT, 0.4), 28, [Vector2(0.006, 0.007), Vector2(0.47, 0.011), Vector2(0.33, 0.008), Vector2(0.472, 0.289)])
	for y: float in [0.3465, 0.4585]:
		s.line(Vector2(p.position.x + 0.002, y), Vector2(p.end.x - 0.002, y + 0.0015), 0.0, Palette.WALLPAPER, 0.8, 0.0006, 0.0)
		s.line(Vector2(p.position.x + 0.002, y + 0.002), Vector2(p.end.x - 0.002, y + 0.0035), 0.0, Palette.COAX_CREAM, 0.8, 0.0006, 0.0)
	for i in 200:
		var a := TAU * i / 200.0
		if sin(a * 3.0 + 1.0) > -0.6:
			for r: float in [0.027, 0.022]:
				s.disc(0.452 + cos(a) * r, 0.502 + sin(a) * r * 0.96, 0.0009, Palette.GUARD_ARMBAND, 0.4, 0.6)
	s.line(Vector2(0.437, 0.496), Vector2(0.468, 0.492), 0.0014, Palette.GUARD_ARMBAND, 0.4, 0.001, 0.4, 0.2)
	s.line(Vector2(0.438, 0.507), Vector2(0.466, 0.504), 0.0014, Palette.GUARD_ARMBAND, 0.4, 0.001, 0.4, 0.2)
	for q: Array in [[0.03, 0.4, 0.012], [0.485, 0.36, 0.014], [0.21, 0.52, 0.013]]:  # thumbs
		s.disc(q[0], q[1], q[2], Palette.VARNISH, 0.2, 0.25)

	# A page of squared paper from an exercise book, with a pencil drawing
	p = PAPERS["note"]
	_paper(s, p, 0.02, Palette.WHITEWASH_LIGHT.lerp(Palette.TEXT_PAPER, 0.5), 29, [Vector2(0.1, 0.009)], true)
	_waving_guard(s, Vector2(0.612, 0.291))

	# The advertisement; its strips are real paper (board_tabs)
	p = PAPERS["strip"]
	_paper(s, p, -0.016, Palette.TEXT_PAPER, 30, [Vector2(0.007, 0.008), Vector2(0.174, 0.012)])
	s.line(Vector2(p.position.x + 0.01, p.end.y - 0.008), Vector2(p.end.x - 0.01, p.end.y - 0.0055), 0.0, Palette.PANEL_DARK, 0.8, 0.0, 0.0, 0.3)

	# Dust and hands: grey on top, greasy where people lean to read
	s.wash(Palette.WALLPAPER_DARK, 0.3, func(_x: float, y: float) -> float: return 0.55 - y * 6.0)
	s.dirt(Palette.VARNISH, 0.16, 0.14, 43, 0.64, func(_x: float, y: float) -> float: return 0.55 + y * 0.35)
	s.edge_wear(Palette.FOG_CELLAR, 0.6, 0.014, 51)
	s.grain(0.045)
	return s

# A scrap out of an exercise book between the bigger papers, right of the tag that hangs there: manure, by the bucket, and the bucket.
static func _manure(s: Sheet) -> void:
	var ink := Palette.GUARD_ARMBAND
	_paper(s, Rect2(0.461, 0.124, 0.092, 0.072), -0.05, Palette.WHITEWASH_LIGHT.lerp(Palette.TEXT_PAPER, 0.4), 31, [Vector2(0.046, 0.006)], true)
	s.write("НАВО3", 0.468, 0.137, 0.0115, 0.021, 0.0046, 0.0024, ink, 0.95, 0.0005, 0.2)
	s.write("5 Р.", 0.469, 0.167, 0.0105, 0.017, 0.004, 0.0022, ink, 0.95, 0.0005, 0.2)
	var b := Vector2(0.530, 0.166)
	for l: Array in [[Vector2(-0.013, 0), Vector2(-0.009, 0.024)], [Vector2(0.013, 0), Vector2(0.009, 0.024)], [Vector2(-0.009, 0.024), Vector2(0.009, 0.024)], [Vector2(-0.014, 0), Vector2(0.014, 0.001)],
		[Vector2(-0.012, -0.002), Vector2(-0.004, -0.008)], [Vector2(-0.004, -0.008), Vector2(0.005, -0.007)], [Vector2(0.005, -0.007), Vector2(0.012, -0.001)]]:
		s.line(b + l[0] * 0.8, b + l[1] * 0.8, 0.0012, ink, 0.9, 0.0005, 0.2)

static func _ghost(s: Sheet, r: Rect2, skew: float) -> void:
	var n := s.noise(0.03, 5)
	for y in range(int(r.position.y * s.ppm), int(r.end.y * s.ppm)):
		for x in range(int(r.position.x * s.ppm), int(r.end.x * s.ppm)):
			var q := Vector2(x, y) / s.ppm - r.get_center()
			q = Vector2(q.x + q.y * skew, q.y - q.x * skew).abs() - r.size * 0.46
			if maxf(q.x, q.y) < (n[clampi(y, 0, s.h - 1) * s.w + clampi(x, 0, s.w - 1)] - 0.5) * 0.004:
				s.mix(x, y, Palette.WOOD_DARK, 0.5)

static func _rust_ring(s: Sheet, q: Vector2, r: float) -> void:
	for i in 40:
		var a := TAU * i / 40.0
		s.disc(q.x + cos(a) * r, q.y + sin(a) * r, 0.0011, Palette.RUST_BRIGHT, 0.45, 0.6)
	s.disc(q.x, q.y, r * 0.8, Palette.RUST, 0.35, 0.5)

static func _pin(s: Sheet, q: Vector2) -> void:
	_rust_ring(s, q + Vector2(0.0005, 0.001), 0.0072)
	s.run(q.x + 0.001, q.y + 0.004, s.rng.randf_range(0.012, 0.03), 0.004, Palette.RUST_BRIGHT, 0.55)
	s.disc(q.x + 0.002, q.y + 0.0028, 0.005, Palette.NEAR_BLACK, 0.55)
	s.disc(q.x, q.y, 0.0048, Palette.GUARD_BRASS)
	s.disc(q.x + 0.0008, q.y + 0.0008, 0.0036, Palette.RUST_BRIGHT, 0.6, 0.4)
	s.disc(q.x - 0.0014, q.y - 0.0014, 0.0014, Palette.FLASHLIGHT)

# A pinned sheet, turned by `skew`: shadow under it, yellow from its edges inwards, ragged rim, pins with rings of rust.
static func _paper(s: Sheet, r: Rect2, skew: float, col: Color, off: int, pins: Array, squares := false) -> void:
	var n := s.noise(0.09, off)
	var fine := s.noise(0.008, off + 40, Vector2.ONE, 2)
	var c := r.get_center()
	var pad := 0.014
	for y in range(maxi(0, int((r.position.y - pad) * s.ppm)), mini(s.h, int((r.end.y + pad) * s.ppm))):
		for x in range(maxi(0, int((r.position.x - pad) * s.ppm)), mini(s.w, int((r.end.x + pad) * s.ppm))):
			var q := Vector2(x + 0.5, y + 0.5) / s.ppm - c
			q = Vector2(q.x + q.y * skew, q.y - q.x * skew)
			var i := y * s.w + x
			var rag := (n[i] - 0.5) * 0.004 + (fine[i] - 0.5) * 0.003
			var e := q.abs() - r.size * 0.5
			var d := -maxf(e.x, e.y) + rag  # how deep inside the sheet
			var bite := (r.size.x * 0.5 - q.x) + (r.size.y * 0.5 + q.y if off % 2 else r.size.y * 0.5 - q.y)
			if d > 0.0 and bite > 0.012 + rag * 2.0:
				var t := col.lerp(Palette.PAPER, clampf(0.75 - d / 0.022, 0.0, 0.75) * (0.4 + n[i]))
				if n[i] > 0.62:
					t = t.lerp(Palette.PAPER, 0.16)
				if squares and (fposmod(q.x, 0.0098) < 0.002 or fposmod(q.y, 0.0098) < 0.002):
					t = t.lerp(Palette.GUARD_OLD_CAP_TOP, 0.22)
				if d < 0.0025:
					t = t.lerp(Palette.WALLPAPER_DARK, 0.45)
				s.mix(x, y, t, 1.0)
			elif e.x < 0.004 and e.y < 0.0065 and q.x > -r.size.x * 0.5 + 0.004:
				s.mix(x, y, Palette.NEAR_BLACK, 0.6)
	for p: Vector2 in pins:
		_pin(s, r.position + p + Vector2(0.0, (p.x - r.size.x * 0.5) * skew))

static func _corner(s: Sheet, at: Vector2, col: Color) -> void:
	for y in range(-3, 16):
		for x in range(-5, 12 - y + s.rng.randi_range(0, 3)):
			s.mix(int(at.x * s.ppm) + x, int(at.y * s.ppm) + y, col.lerp(Palette.PAPER, 0.4), 1.0)
	_pin(s, at + Vector2(0.004, 0.005))

static func _frame(s: Sheet, r: Rect2, c: Color, skew: float) -> void:
	var m := r.get_center()
	var p := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		s.line(m + (p[i] - m).rotated(skew), m + (p[(i + 1) % 4] - m).rotated(skew), 0.0, c, 0.8, 0.0, 0.0, 0.12)

static func _tea(s: Sheet, at: Vector2, r: float) -> void:
	for i in 220:
		var a := TAU * i / 220.0
		if sin(a * 2.0 + 0.4) > -0.7:
			s.disc(at.x + cos(a) * r, at.y + sin(a) * r * 0.97, 0.0014, Palette.VARNISH_LIGHT, 0.3, 0.6)

static func _scribble(s: Sheet, r: Rect2, lines: int, c: Color) -> void:  # typing nobody can read any more
	for j in lines:
		for i in int(r.size.x / 0.007):
			if s.rng.randf() < 0.85:
				for q in 6:
					s.mix(int((r.position.x + i * 0.007) * s.ppm) + s.rng.randi_range(0, 2), int((r.position.y + j * 0.014) * s.ppm) + s.rng.randi_range(0, 4), c, 0.7)

# The guard with his bottle in the air, in soft pencil, by somebody who was fond of him. `at` = between his boots.
static func _waving_guard(s: Sheet, at: Vector2) -> void:
	var ink := Palette.PANEL_DARK
	at.y += 0.066
	var l := func(a: Vector2, b: Vector2, thick := 0.0012) -> void: s.line(at + a, at + b, thick, ink, 0.85, 0.0007, 0.3, 0.08)
	var coat := [Vector2(-0.012, -0.041), Vector2(0.011, -0.041), Vector2(0.015, -0.012), Vector2(-0.016, -0.012), Vector2(-0.012, -0.041)]
	for i in 4:
		l.call(coat[i], coat[i + 1])
	for i in 7:  # shading of the coat
		l.call(Vector2(-0.011 + i * 0.0035, -0.038), Vector2(-0.014 + i * 0.0038, -0.014), 0.0004)
	for x: float in [-0.007, 0.007]:
		l.call(Vector2(x, -0.012), Vector2(x, -0.001))
		l.call(Vector2(x, -0.001), Vector2(x + 0.006 * signf(x), -0.001), 0.0016)
	for i in 28:  # head
		var a := TAU * i / 28.0
		s.disc(at.x - 0.0005 + cos(a) * 0.0078, at.y - 0.049 + sin(a) * 0.0078, 0.0009, ink, 0.85)
	l.call(Vector2(-0.009, -0.0545), Vector2(0.009, -0.055), 0.0022)  # the fur hat and its flaps
	l.call(Vector2(-0.0085, -0.058), Vector2(0.0075, -0.0585), 0.002)
	l.call(Vector2(-0.0098, -0.053), Vector2(-0.0098, -0.047), 0.0014)
	s.disc(at.x + 0.0005, at.y - 0.0475, 0.0018, Palette.EYE_VEIN, 0.9)
	l.call(Vector2(-0.012, -0.038), Vector2(-0.022, -0.026))  # one arm on the hip
	l.call(Vector2(-0.022, -0.026), Vector2(-0.014, -0.021))
	l.call(Vector2(0.011, -0.038), Vector2(0.027, -0.049))    # the other up, with the bottle
	l.call(Vector2(0.027, -0.049), Vector2(0.032, -0.061), 0.0026)
	l.call(Vector2(0.032, -0.061), Vector2(0.034, -0.067), 0.0008)
	for i in 3:  # it swings
		var o := Vector2(0.042 + i * 0.006, -0.064 + i * 0.002)
		l.call(o, o + Vector2(0.002, 0.006), 0.0004)
		l.call(o + Vector2(0.002, 0.006), o + Vector2(0.0, 0.012), 0.0004)
	l.call(Vector2(-0.05, 0.001), Vector2(0.055, 0.0), 0.0005)
	l.call(Vector2(-0.048, -0.001), Vector2(-0.048, -0.022), 0.0008)  # a lamp post, crooked
	l.call(Vector2(-0.048, -0.022), Vector2(-0.044, -0.045), 0.0008)
	l.call(Vector2(-0.044, -0.045), Vector2(-0.037, -0.047), 0.0008)

func _board_tabs() -> Sheet:  # the strips to tear off, side by side, each with a number scribbled along it
	var s := Base._s(TABS.size.x, TABS.size.y, 512.0, 6741)
	s.base([Palette.TEXT_PAPER, Palette.TEXT_PAPER.lerp(Palette.PAPER, 0.4)], 0.05)
	var w := TABS.size.x / TAB_COUNT
	for i in TAB_COUNT:
		for j in 8:
			var o := Vector2((i + 0.32) * w, 0.007 + j * 0.0055)
			s.line(o, o + Vector2(s.rng.randf_range(0.004, 0.009), s.rng.randf_range(-0.002, 0.002)), 0.0008, Palette.GUARD_ARMBAND, 0.85, 0.0008, 0.3)
		s.rect(i * w, 0.0, 0.002, TABS.size.y, Palette.WALLPAPER_DARK, 0.8)
	s.wash(Palette.PAPER, 0.6, func(_x: float, y: float) -> float: return (y - 0.55) * 1.6)
	s.edge_wear(Palette.WALLPAPER_DARK, 0.7, 0.004, 51)
	s.grain(0.05)
	return s

func _key() -> Sheet:  # one old lever-lock key, 0.07 x 0.17, cut out by alpha
	var s := Base._s(0.07, 0.17, 512.0, 6571)
	s.base([Palette.BRASS_DARK, Palette.GUARD_BRASS, Palette.BRASS_DARK, Palette.GUARD_BRASS], 0.02)
	var inside := func(q: Vector2) -> bool:
		var bow := ((q - Vector2(0.03, 0.028)) * Vector2(1.0, 1.08)).length()
		return (bow < 0.027 and bow > 0.0135) or (absf(q.x - 0.03) < 0.0062 and q.y > 0.05 and q.y < 0.163) \
			or (absf(q.x - 0.03) < 0.0105 and absf(q.y - 0.06) < 0.005) or (absf(q.x - 0.03) < 0.0085 and absf(q.y - 0.071) < 0.002) \
			or (q.x > 0.03 and q.x < 0.062 and q.y > 0.118 and q.y < 0.155 and not (absf(q.y - 0.137) < 0.004 and q.x > 0.044) and not (absf(q.y - 0.126) < 0.0022 and q.x > 0.053))
	# Black in the hollows, green where it lay damp, rubbed bright where it goes into the lock and where fingers hold it
	s.dirt(Palette.RUST, 0.75, 0.018, 11, 0.5, func(_x: float, y: float) -> float: return 0.95 - absf(y - 0.45) * 0.7)
	s.dirt(Palette.PAINT_GREEN_FADED, 0.5, 0.02, 12, 0.6, func(_x: float, y: float) -> float: return 1.0 - y * 0.5)
	s.scratches(0.018, 0.08, 0.044, 0.08, 34, Palette.FLASHLIGHT, 0.7, 0.012)
	s.scratches(0.004, 0.004, 0.05, 0.04, 16, Palette.FLASHLIGHT, 0.6, 0.008)
	s.grain(0.06)
	var px := 1.0 / s.ppm
	for y in s.h:
		for x in s.w:
			var q := Vector2(x + 0.5, y + 0.5) * px
			if not inside.call(q):
				s.p[y * s.w + x].a = 0.0
			elif not inside.call(q - Vector2(2.0, 0.0) * px) or not inside.call(q - Vector2(0.0, 2.0) * px):
				s.mix(x, y, Palette.FLASHLIGHT, 0.75)
			elif not inside.call(q + Vector2(2.0, 0.0) * px) or not inside.call(q + Vector2(0.0, 2.0) * px):
				s.mix(x, y, Palette.RUST, 0.9)
	return s

static func _cardboard(rnd_seed: int) -> Sheet:
	var s := Base._s(TAGS.x, TAGS.y, 512.0, rnd_seed)
	s.base([Palette.PAPER, Palette.PAPER.lerp(Palette.WALLPAPER_LIGHT, 0.5), Palette.PAPER], 0.05)
	s.dirt(Palette.WALLPAPER, 0.45, 0.03, 11, 0.5, func(x: float, y: float) -> float: return 0.35 + 1.1 * maxf(absf(x - 0.5), absf(y - 0.5)))
	s.disc(TAGS.x * 0.5, 0.0095, 0.0068, Palette.WALLPAPER_DARK, 0.9, 0.2)  # a ring of tougher paper round the hole
	s.disc(TAGS.x * 0.5, 0.0095, 0.0038, Palette.NEAR_BLACK)
	for i in 5:  # fibres of the board, scuffed
		s.line(Vector2(0.004, 0.02 + i * 0.017), Vector2(TAGS.x - 0.004, 0.022 + i * 0.017), 0.0, Palette.WALLPAPER, 0.35, 0.001, 0.0, 0.45)
	return s

static func _cut_corners(s: Sheet) -> void:
	s.edge_wear(Palette.VARNISH_LIGHT, 0.7, 0.004, 51)
	var n := s.noise(0.01, 77)
	for y in s.h:
		for x in s.w:
			var i := y * s.w + x
			var d := minf(minf(x, s.w - 1 - x), minf(y, s.h - 1 - y))
			if minf(x, s.w - 1 - x) + y < 9 or d < (n[i] - 0.55) * 7.0:  # the two upper corners are cut off
				s.p[i].a = 0.0
	s.grain(0.05)

func _tag() -> Sheet:  # the side you see on the hook: flat number one
	var s := _cardboard(6572)
	s.write("1", 0.026, 0.028, 0.044, 0.058, 0.0, 0.0068, Palette.EYE_VEIN, 0.95, 0.001, 0.2)
	s.disc(0.07, 0.075, 0.012, Palette.VARNISH, 0.3, 0.3)
	_cut_corners(s)
	return s

func _tag_back() -> Sheet:  # the side with the question: only its paper, the words are ink
	var s := _cardboard(6742)
	s.disc(0.012, 0.088, 0.013, Palette.VARNISH, 0.35, 0.3)
	s.disc(0.084, 0.05, 0.011, Palette.VARNISH, 0.3, 0.3)
	s.line(Vector2(0.0, 0.0905), Vector2(0.09, 0.087), 0.0, Palette.WALLPAPER_DARK, 0.7, 0.0008, 0.0)  # it was bent once
	s.line(Vector2(0.012, 0.018), Vector2(0.076, 0.0165), 0.0009, Palette.EYE_VEIN, 0.8, 0.0006, 0.3, 0.1)
	_cut_corners(s)
	return s

func _lock() -> Sheet:  # body of the cellar padlock, 0.108 x 0.09
	var s := Base._s(0.108, 0.09, 448.0, 6574)
	s.base([Palette.FENCE_GREY, Palette.LEAD_GREY, Palette.FENCE_GREY], 0.03)
	s.lip(0.0, 0.0, 0.108, 0.09, Palette.ALUMINIUM_LIGHT, Palette.STEEL_DARK, 0.8)
	s.lip(0.008, 0.008, 0.092, 0.074, Palette.ALUMINIUM_LIGHT, Palette.STEEL_DARK, 0.5, false)
	s.dirt(Palette.RUST, 0.85, 0.03, 41, 0.52, func(_x: float, y: float) -> float: return 0.6 + y * 0.35)
	s.disc(0.054, 0.042, 0.015, Palette.GUARD_BRASS)  # brass plate of the keyhole, scratched by keys in the dark
	s.scratches(0.036, 0.026, 0.036, 0.04, 26, Palette.FLASHLIGHT, 0.6, 0.012)
	s.disc(0.054, 0.038, 0.0055, Palette.NEAR_BLACK)
	s.rect(0.0515, 0.038, 0.0055, 0.019, Palette.NEAR_BLACK)
	for q: Vector2 in [Vector2(0.014, 0.014), Vector2(0.094, 0.014), Vector2(0.014, 0.076), Vector2(0.094, 0.076)]:
		s.bolt(q.x, q.y, 0.0035, 0.015)
	s.edge_wear(Palette.RUST, 0.8, 0.005, 51)
	s.grain(0.06)
	return s
