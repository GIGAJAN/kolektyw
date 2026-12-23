# Painter of the cellar phone (#950): the set itself (phone.png) and its papers (papers.png: the pencilled card, the torn note,
# the red pencil mark). Same brush as the title stairwell (class Sheet), whole pictures, colours only from Palette and at most
# 24 of them. Baked once by tools/bake_phone.gd to materials/phone/; only what the feldsher says is written at open time: note().
extends RefCounted

const Title := preload("res://scripts/title_stairwell_art.gd")
const Pen := preload("res://scripts/scrapyard_scale_art.gd")
const GameData := preload("res://scripts/game_data.gd")
const Sheet := Title.Sheet

const DIR := "res://materials/phone/"
const NAMES := ["phone", "papers"]
const SIZE := 512
const COLOURS := [Palette.NEAR_BLACK, Palette.GUARD_BOOTS, Palette.CABLE_BLACK, Palette.SOOT, Palette.MORTAR_DARK, Palette.LEAD_GREY, Palette.FENCE_GREY,
	Palette.WHITEWASH_DARK, Palette.MUD, Palette.WOOD_DARK, Palette.WOOD, Palette.VARNISH, Palette.VARNISH_LIGHT, Palette.RUST, Palette.RUST_BRIGHT,
	Palette.WALLPAPER_DARK, Palette.WALLPAPER, Palette.WALLPAPER_LIGHT, Palette.PAPER, Palette.TEXT_PAPER, Palette.EYE_VEIN, Palette.WARNING_RED,
	Palette.BLUEPRINT, Palette.GUARD_ARMBAND]

# Where each piece lies on its sheet, in pixels.
const BODY := Rect2i(0, 0, 512, 176)      # from the left side over the front to the right side; top = the shoulder
const SHELF := Rect2i(0, 178, 512, 112)
const EDGE := Rect2i(0, 292, 512, 24)
const WHEEL := Rect2i(0, 318, 136, 136)
const PLATE := Rect2i(138, 318, 136, 136)
const GRIP := Rect2i(276, 318, 236, 72)   # round the handle; its middle line = the back of the hand
const TOP := Rect2i(276, 392, 172, 62)
const CAP := Rect2i(450, 392, 60, 60)
const CORD := Rect2i(0, 458, 128, 22)
const TAPE := Rect2i(130, 458, 96, 22)
const LINE := Rect2i(228, 458, 200, 10)
const PEG := Rect2i(228, 470, 200, 40)    # bracket wood and the pencil stub
const STEEL := Rect2i(450, 458, 50, 40)

const CARD := Rect2i(0, 0, 300, 324)      # 1280 pixels to a metre
const NOTE := Rect2i(0, 326, 300, 184)
const MARK := Rect2i(302, 0, 210, 34)
const PIN := Rect2i(302, 36, 24, 24)
const PPM := 1280.0
const ROW_TOP := 0.041                     # the first number, metres from the top of the card
const ROW := 0.034                          # six numbers fit the lid (#1036)
const LETTER := 0.0185

static func paint(n: String) -> Image:
	var me: RefCounted = (load("res://scripts/phone_art.gd") as GDScript).new()
	var out := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	out.fill(Color(Palette.SOOT, 0.0))
	for q: Array in me.call("_" + n):
		var img: Image = (q[1] as Sheet).image()
		out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), (q[0] as Rect2i).position)
	return _few_colours(out)

static func _few_colours(img: Image) -> Image:
	var seen := {}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var solid := c.a > 0.5
			c.a = 1.0
			if not seen.has(c):
				var best := INF
				for p: Color in COLOURS:
					var d := (c.r - p.r) * (c.r - p.r) * 0.8 + (c.g - p.g) * (c.g - p.g) * 1.2 + (c.b - p.b) * (c.b - p.b)
					if d < best:
						best = d
						seen[c] = p
			img.set_pixel(x, y, Color(seen[c], 1.0 if solid else 0.0))
	return img

static func _s(r: Rect2i, ppm: float, rnd_seed: int) -> Sheet:
	return Sheet.new(r.size.x / ppm, r.size.y / ppm, ppm, rnd_seed)

# ---- the set ----

func _phone() -> Array:
	return [[BODY, _body()], [SHELF, _shelf()], [EDGE, _edge()], [WHEEL, _wheel()], [PLATE, _plate()], [GRIP, _grip()], [TOP, _top()], [CAP, _cap()],
		[CORD, _cord()], [TAPE, _tape()], [LINE, _line()], [PEG, _peg()], [STEEL, _steel()]]

# Black bakelite: brown where the polish went, dull grey where it is rubbed, dust where nobody wipes.
static func _bakelite(s: Sheet) -> void:
	s.base([Palette.NEAR_BLACK, Palette.GUARD_BOOTS, Palette.CABLE_BLACK, Palette.CABLE_BLACK], 0.03)
	s.dirt(Palette.WOOD_DARK, 0.5, 0.03, 61, 0.68, func(_x: float, _y: float) -> float: return 0.9)
	s.scratches(0.0, 0.0, s.w / s.ppm, s.h / s.ppm, int(s.w * s.h / 1400.0), Palette.MORTAR_DARK, 0.7, 0.014)

func _body() -> Sheet:
	var s := _s(BODY, 1100.0, 9501)
	_bakelite(s)
	var wide := s.w / s.ppm
	var high := s.h / s.ppm
	# Light catches the shoulder and the rim of the foot: rubbed to grey, broken up
	for q: Array in [[0.004, Palette.FENCE_GREY, 0.2], [0.121, Palette.MORTAR_DARK, 0.3], [0.146, Palette.FENCE_GREY, 0.45]]:
		s.line(Vector2(0, q[0]), Vector2(wide, q[0] + 0.001), 0.0011, q[1], 0.85, 0.0006, 0.5, q[2])
	# Dust lies on everything that looks up, thickest at the back of the sides; hands kept the middle clean
	s.dirt(Palette.FENCE_GREY, 0.7, 0.012, 71, 0.45, func(x: float, y: float) -> float: return clampf((absf(x - 0.5) - 0.08) * 2.0, 0.0, 0.75) * (1.0 - y * 0.55) + (0.5 if y > 0.8 and y < 0.88 else 0.0))
	s.dirt(Palette.WHITEWASH_DARK, 0.7, 0.008, 81, 0.62, func(x: float, y: float) -> float: return clampf((absf(x - 0.5) - 0.25) * 1.9, 0.0, 0.7) * (1.0 - y * 0.8))
	# Grease of fingers left of the dial, a burn from a cigarette on the right
	s.dirt(Palette.WALLPAPER_DARK, 0.45, 0.012, 91, 0.45, func(x: float, y: float) -> float: return clampf(0.95 - Vector2((x - 0.3) * 5.0, (y - 0.55) * 1.6).length(), 0.0, 1.0))
	s.disc(0.335, 0.03, 0.0052, Palette.WALLPAPER, 0.9, 0.5)
	s.disc(0.335, 0.03, 0.0034, Palette.NEAR_BLACK, 1.0, 0.3)
	# It fell once: a crack from the shoulder to the foot, glued with something yellow, a piece of the rim gone
	var at := Vector2(0.296, 0.0)
	for q: Vector2 in [Vector2(0.302, 0.021), Vector2(0.295, 0.038), Vector2(0.309, 0.062), Vector2(0.304, 0.085), Vector2(0.318, 0.108), Vector2(0.316, high)]:
		s.line(at, q, 0.0026, Palette.WALLPAPER, 0.75, 0.0008, 0.6, 0.12)
		s.line(at + Vector2(0.0006, 0), q, 0.0008, Palette.NEAR_BLACK, 1.0, 0.0006, 0.0)
		at = q
	s.line(Vector2(0.309, 0.062), Vector2(0.338, 0.081), 0.0008, Palette.NEAR_BLACK, 1.0, 0.0008, 0.0)
	s.line(Vector2(0.309, 0.0605), Vector2(0.338, 0.0795), 0.0004, Palette.FENCE_GREY, 0.8, 0.0008, 0.0)
	for q: Array in [[0.314, 0.15, 0.011], [0.13, 0.154, 0.007], [0.236, 0.156, 0.005]]:
		s.disc(q[0], q[1], q[2], Palette.WOOD, 1.0, 0.45)
		s.disc(q[0] + 0.0012, q[1] + 0.0018, q[2] * 0.7, Palette.WOOD_DARK, 1.0, 0.4)
		s.line(Vector2(q[0] - q[2], q[1] - q[2] * 0.6), Vector2(q[0] + q[2], q[1] - q[2] * 0.5), 0.0004, Palette.FENCE_GREY, 0.9, 0.001)
	# A brass plate under the dial, its words long rubbed off
	s.rect(0.212, 0.1275, 0.042, 0.0115, Palette.WALLPAPER)
	s.lip(0.212, 0.1275, 0.042, 0.0115, Palette.PAPER, Palette.WOOD_DARK, 0.8)
	Pen.letters(s, "АТС 6", 0.219, 0.1302, 0.0035, 0.006, 0.0013, 0.0004, Palette.WOOD_DARK, 0.7, 0.0004, 0.3, 0.25)
	s.dirt(Palette.WOOD_DARK, 0.7, 0.008, 95, 0.5, func(x: float, y: float) -> float: return 0.85 if x > 0.44 and x < 0.56 and y > 0.77 and y < 0.88 else 0.0)
	for x: float in [0.2145, 0.2515]:
		s.disc(x, 0.1332, 0.0013, Palette.SOOT)
	s.grain(0.09)
	return s

func _top() -> Sheet:  # the plate under the cradle: dust in the corners, worn where the prongs stand
	var s := _s(TOP, 1000.0, 9502)
	_bakelite(s)
	s.dirt(Palette.FENCE_GREY, 0.9, 0.012, 71, 0.5, func(x: float, y: float) -> float: return clampf(0.95 - y * 0.8 - absf(x - 0.5) * 0.3, 0.0, 0.9))
	s.grain(0.09)
	return s

func _grip() -> Sheet:  # the handset's handle unrolled, 0.21 x 0.085
	var s := _s(GRIP, 1100.0, 9503)
	_bakelite(s)
	var wide := s.w / s.ppm
	s.line(Vector2(0, 0.0195), Vector2(wide, 0.02), 0.0008, Palette.FENCE_GREY, 0.7, 0.0006, 0.4, 0.3)
	s.dirt(Palette.WALLPAPER_DARK, 0.6, 0.012, 71, 0.52, func(x: float, _y: float) -> float: return clampf(1.05 - absf(x - 0.42) * 2.8, 0.0, 1.0))  # the polish of hands, gone dull
	s.dirt(Palette.FENCE_GREY, 0.7, 0.008, 81, 0.42, func(x: float, y: float) -> float: return clampf(absf(x - 0.5) * 2.0 + 0.15, 0.0, 0.85) * clampf(1.3 - absf(y - 0.3) * 3.0, 0.0, 1.0))
	# It broke in the middle: blue tape wound round, its end coming off, black glue from a warm winter
	var x0 := 0.121
	for y in s.h:
		var ragged := s.rng.randi_range(-1, 1)
		for x in range(int(x0 * s.ppm) + ragged, int((x0 + 0.037) * s.ppm) + s.rng.randi_range(-1, 1)):
			var turn := fposmod(x + y * 0.35, 14.0)
			s.p[y * s.w + x] = Palette.GUARD_ARMBAND if turn < 1.5 else (Palette.WHITEWASH_DARK if turn < 2.6 and s.rng.randf() < 0.55 else Palette.BLUEPRINT)
		for x: int in [int(x0 * s.ppm) + ragged - 1, int((x0 + 0.037) * s.ppm) + 1]:
			s.mix(x, y, Palette.NEAR_BLACK, 0.9)
	s.dirt(Palette.SOOT, 0.7, 0.01, 95, 0.55, func(x: float, _y: float) -> float: return 0.95 if absf(x - 0.65) < 0.1 else 0.0)
	s.line(Vector2(0.118, 0.0), Vector2(0.108, 0.03), 0.0006, Palette.NEAR_BLACK, 1.0, 0.001, 0.0)
	s.line(Vector2(0.108, 0.03), Vector2(0.114, 0.065), 0.0006, Palette.WALLPAPER, 0.9, 0.001, 0.0)
	s.grain(0.09)
	return s

func _cap() -> Sheet:  # the screwed cap of the ear and the mouth piece, looked at from the front
	var s := _s(CAP, 1000.0, 9504)
	_bakelite(s)
	s.dirt(Palette.WALLPAPER_DARK, 0.6, 0.012, 71, 0.5, func(_x: float, _y: float) -> float: return 0.85)
	var o := Vector2(0.03, 0.03)
	for k in 40:
		s.mix(int((o.x + cos(k * TAU / 40) * 0.0265) * s.ppm), int((o.y + sin(k * TAU / 40) * 0.0265) * s.ppm), Palette.FENCE_GREY, 0.8)
		s.mix(int((o.x + cos(k * TAU / 40) * 0.019) * s.ppm), int((o.y + sin(k * TAU / 40) * 0.019) * s.ppm), Palette.NEAR_BLACK, 1.0)
	s.disc(o.x, o.y, 0.0018, Palette.NEAR_BLACK)
	for ring: Array in [[0.0065, 6.0], [0.0125, 11.0]]:
		for k in int(ring[1]):
			var a: float = k * TAU / ring[1] + 0.3
			s.disc(o.x + cos(a) * ring[0], o.y + sin(a) * ring[0], 0.0017, Palette.NEAR_BLACK if k % 5 != 2 else Palette.WALLPAPER)  # some holes are plugged with grease
	s.grain(0.08)
	return s

const HOLES := 10
const HOLE_AT := 0.0335
static func hole_deg(i: int) -> float:  # the 1 is at the top right, they run anticlockwise
	return 62.0 + 27.5 * i

func _wheel() -> Sheet:  # the finger wheel, 0.096 across: cream plastic gone the colour of teeth
	var s := _s(WHEEL, 136.0 / 0.098, 9505)
	s.base([Palette.WALLPAPER_LIGHT, Palette.PAPER, Palette.PAPER, Palette.TEXT_PAPER], 0.03)
	var o := Vector2(0.049, 0.049)
	s.dirt(Palette.WALLPAPER, 0.8, 0.02, 71, 0.55, func(x: float, y: float) -> float: return clampf(Vector2(x - 0.5, y - 0.5).length() * 1.5 + y * 0.35, 0.0, 0.95))
	s.crack(0.072, 0.012, 0.03, 1.9, Palette.WOOD_DARK, 1.0)
	s.crack(0.02, 0.066, 0.02, 0.7, Palette.WOOD_DARK, 0.9)
	for i in HOLES:
		var a := deg_to_rad(hole_deg(i))
		var c := o + Vector2(cos(a), -sin(a)) * HOLE_AT
		s.disc(c.x, c.y, 0.0098, Palette.WALLPAPER if i > 4 else Palette.WALLPAPER_DARK, 0.75, 0.35)  # 1 to 5 are the ones that get dialled
		s.disc(c.x, c.y, 0.0081, Palette.WOOD_DARK, 1.0, 0.1)
		s.disc(c.x - 0.0005, c.y + 0.0006, 0.0073, Palette.SOOT)
	s.disc(o.x, o.y, 0.0205, Palette.WALLPAPER_DARK, 1.0, 0.05)
	s.disc(o.x, o.y, 0.0192, Palette.WALLPAPER_LIGHT, 1.0, 0.08)  # paper under a scratched cap: the number of this phone
	Pen.letters(s, "3-05", 0.0365, 0.0405, 0.0046, 0.0082, 0.0024, 0.0006, Palette.GUARD_ARMBAND, 1.0, 0.0006, 0.1)
	Pen.letters(s, "41", 0.043, 0.0515, 0.0046, 0.0082, 0.0024, 0.0006, Palette.GUARD_ARMBAND, 1.0, 0.0006, 0.1)
	s.scratches(0.03, 0.03, 0.04, 0.04, 12, Palette.TEXT_PAPER, 0.7, 0.012)
	s.grain(0.05)
	for y in s.h:
		for x in s.w:
			var q := (Vector2(x + 0.5, y + 0.5) / s.ppm) - o
			var r := q.length()
			if r > 0.0445 and r < 0.048:
				s.mix(x, y, Palette.TEXT_PAPER if q.y < -0.01 and q.x < 0.03 else Palette.WALLPAPER_DARK, 0.85)
			for i in HOLES:
				var a := deg_to_rad(hole_deg(i))
				if q.distance_to(Vector2(cos(a), -sin(a)) * HOLE_AT) < 0.0067:
					s.p[y * s.w + x].a = 0.0
	return s

func _plate() -> Sheet:  # under the wheel: black, with the figures you see through the holes
	var s := _s(PLATE, 136.0 / 0.106, 9506)
	s.base([Palette.NEAR_BLACK, Palette.CABLE_BLACK, Palette.SOOT], 0.02)
	var o := Vector2(0.053, 0.053)
	for i in HOLES:
		var a := deg_to_rad(hole_deg(i))
		var c := o + Vector2(cos(a), -sin(a)) * HOLE_AT
		Pen.letters(s, str((i + 1) % 10), c.x - 0.0024, c.y - 0.0042, 0.0048, 0.0084, 0.0, 0.0008, Palette.TEXT_PAPER if i % 4 != 3 else Palette.WALLPAPER_LIGHT, 1.0, 0.0003, 0.1)
	for k in 90:  # the rim, a worn ring of steel
		var a := k * TAU / 90
		s.disc(o.x + cos(a) * 0.0505, o.y + sin(a) * 0.0505, 0.0015, Palette.FENCE_GREY if k % 7 < 5 else Palette.RUST, 0.9, 0.3)
	s.grain(0.06)
	return s

func _shelf() -> Sheet:  # the plank from above, 0.6 x 0.3; the front edge is at the bottom of the picture
	var s := _s(SHELF, 512.0 / 0.6, 9507)
	s.base([Palette.WOOD, Palette.WOOD, Palette.VARNISH, Palette.WOOD], 0.05)
	s.dirt(Palette.WOOD_DARK, 0.7, 0.012, 65, 0.52, func(_x: float, _y: float) -> float: return 0.95, Vector2(9.0, 1.0))  # along the grain
	for i in 26:
		var y := s.rng.randf() * s.h / s.ppm
		s.line(Vector2(0, y), Vector2(0.6, y + s.rng.randf_range(-0.006, 0.006)), 0.0, Palette.WOOD_DARK if i % 3 else Palette.VARNISH_LIGHT, 0.7, 0.0008, 0.3, 0.3)
	s.dirt(Palette.WALLPAPER_DARK, 0.6, 0.03, 71, 0.55, func(x: float, y: float) -> float: return clampf(0.95 - y * 0.75 + absf(x - 0.35) * 0.3, 0.0, 0.9))  # dust at the wall
	for k in 60:  # a glass stood here
		var a := k * TAU / 60
		s.disc(0.47 + cos(a) * 0.034, 0.082 + sin(a) * 0.015, 0.0012, Palette.MUD, 0.75, 0.6)
	s.scratches(0.0, 0.05, 0.6, 0.08, 50, Palette.WALLPAPER_DARK, 0.8, 0.05)
	s.edge_wear(Palette.WALLPAPER, 0.6, 0.004, 75)
	s.grain(0.09)
	return s

func _edge() -> Sheet:
	var s := _s(EDGE, 512.0 / 0.6, 9508)
	s.base([Palette.WOOD, Palette.VARNISH, Palette.WOOD_DARK, Palette.WOOD], 0.04)
	for i in 7:
		s.line(Vector2(0, 0.003 + i * 0.0035), Vector2(0.6, 0.004 + i * 0.0033), 0.0, Palette.WOOD_DARK if i % 2 else Palette.VARNISH_LIGHT, 0.75, 0.0007, 0.3, 0.25)
	s.dirt(Palette.WALLPAPER_DARK, 0.8, 0.02, 71, 0.6, func(_x: float, y: float) -> float: return 1.0 - y * 0.6)  # splintered along the top
	for x: float in [0.082, 0.507]:
		s.disc(x, 0.013, 0.0028, Palette.RUST, 1.0, 0.3)
		s.disc(x, 0.0125, 0.0014, Palette.MORTAR_DARK)
	s.grain(0.09)
	return s

func _cord() -> Sheet:  # black cloth over the wires, the weave running round it; threads worn off
	var s := _s(CORD, 1000.0, 9509)
	s.p.fill(Palette.CABLE_BLACK)
	for y in s.h:
		for x in s.w:
			var k := posmod(x + y * 2, 9)
			if k < 2:
				s.p[y * s.w + x] = Palette.WALLPAPER_DARK if s.rng.randf() < 0.55 else Palette.MORTAR_DARK
			elif k < 4:
				s.p[y * s.w + x] = Palette.SOOT
	s.dirt(Palette.WALLPAPER, 0.8, 0.012, 71, 0.62, func(_x: float, _y: float) -> float: return 0.95)
	return s

func _tape() -> Sheet:
	var s := _s(TAPE, 1000.0, 9510)
	s.base([Palette.BLUEPRINT, Palette.BLUEPRINT, Palette.GUARD_ARMBAND, Palette.BLUEPRINT], 0.02)
	for y in s.h:
		for x in s.w:
			var turn := posmod(x + y / 3, 13)
			if turn == 0:
				s.mix(x, y, Palette.NEAR_BLACK, 0.8)
			elif turn == 1:
				s.mix(x, y, Palette.WHITEWASH_DARK, 0.6)
	s.dirt(Palette.SOOT, 0.75, 0.014, 71, 0.56, func(_x: float, _y: float) -> float: return 0.95)
	return s

func _line() -> Sheet:  # the flat telephone wire up the wall
	var s := _s(LINE, 1000.0, 9511)
	s.base([Palette.WALLPAPER, Palette.WALLPAPER_LIGHT, Palette.WALLPAPER_DARK], 0.02)
	s.line(Vector2(0, 0.005), Vector2(0.2, 0.005), 0.0005, Palette.WALLPAPER_DARK, 0.9)
	s.grain(0.1)
	return s

func _peg() -> Sheet:  # left: bracket wood; right end: the painted pencil stub
	var s := _s(PEG, 1000.0, 9512)
	s.base([Palette.WOOD_DARK, Palette.WOOD, Palette.WOOD_DARK], 0.03)
	for i in 9:
		s.line(Vector2(0, 0.003 + i * 0.0045), Vector2(0.2, 0.004 + i * 0.0045), 0.0, Palette.SOOT, 0.7, 0.0008, 0.3, 0.25)
	s.rect(0.1, 0.0, 0.1, 0.04, Palette.EYE_VEIN)
	s.dirt(Palette.WALLPAPER, 0.9, 0.006, 71, 0.6, func(x: float, _y: float) -> float: return 0.95 if x > 0.5 else 0.0)  # bitten
	s.rect(0.182, 0.0, 0.012, 0.04, Palette.WALLPAPER_LIGHT)
	s.rect(0.194, 0.0, 0.006, 0.04, Palette.NEAR_BLACK)
	s.grain(0.08)
	return s

func _steel() -> Sheet:
	var s := _s(STEEL, 1000.0, 9513)
	s.base([Palette.LEAD_GREY, Palette.FENCE_GREY, Palette.WHITEWASH_DARK], 0.01)
	s.dirt(Palette.RUST, 0.9, 0.01, 71, 0.55, func(_x: float, _y: float) -> float: return 0.9)
	return s

# ---- the papers ----

func _papers() -> Array:
	return [[CARD, _card()], [NOTE, _note()], [MARK, _mark()], [PIN, _pin()]]

# A pencil in a hand that is not used to writing: no two letters the same size, the line wanders, the lead presses and skips.
static func _scrawl(s: Sheet, text: String, xm: float, ym: float, high: float, pitch: float, c: Color, slope := 0.0, rm := 0.00105) -> float:
	var x := xm
	for ch in text:
		if ch == " ":
			x += pitch * 0.62
			continue
		var k := s.rng.randf_range(0.86, 1.12)
		var h := high * k
		var w := pitch * (0.36 if ch in "1I-" else 0.7) * s.rng.randf_range(0.9, 1.1)
		var o := Vector2(x, ym + (x - xm) * slope + high - h + s.rng.randf_range(-0.07, 0.07) * high)
		var lean := s.rng.randf_range(-0.02, 0.2) * w
		for p: Array in Pen.glyph(ch):
			for i in range(0, p.size() - 2, 2):
				var a := o + Vector2(p[i] / 4.0 * w + (6.0 - p[i + 1]) / 6.0 * lean, p[i + 1] / 6.0 * h)
				var b := o + Vector2(p[i + 2] / 4.0 * w + (6.0 - p[i + 3]) / 6.0 * lean, p[i + 3] / 6.0 * h)
				s.line(a, b, rm * s.rng.randf_range(0.85, 1.15), c, 0.94, 0.0005, 0.25, 0.012)
		x += w + pitch * 0.3
	return x

# Edges torn or cut badly; what is outside becomes a hole. `rough` = how deep the tear bites, in metres, for left, top, right, bottom.
static func _torn(s: Sheet, rough: Array, off: int) -> void:
	var n := s.noise(0.018, off)
	var fine := s.noise(0.003, off + 1)
	for y in s.h:
		for x in s.w:
			var i := y * s.w + x
			var j := (n[i] * 0.75 + fine[i] * 0.25) * s.ppm
			var d := minf(minf(x - j * rough[0], y - j * rough[1]), minf(s.w - 1 - x - j * rough[2], s.h - 1 - y - j * rough[3]))
			if d < 1.0:
				s.p[i].a = 0.0
			elif d < 2.6:
				s.mix(x, y, Palette.TEXT_PAPER, 0.8)
			elif d < 5.0 and fine[i] > 0.5:
				s.mix(x, y, Palette.WALLPAPER_DARK, 0.55)

func _card() -> Sheet:  # the lid of a shoe box: grey-brown cardboard soaked with grease, the numbers pencilled on
	var s := _s(CARD, PPM, 9521)
	s.base([Palette.PAPER, Palette.WALLPAPER_LIGHT, Palette.PAPER, Palette.PAPER], 0.05)
	s.dirt(Palette.WALLPAPER_LIGHT, 0.9, 0.004, 61, 0.66, func(_x: float, _y: float) -> float: return 1.0)  # flecks in cheap board
	# Grease: thumbs at the lower corners and down the right edge, one big soaked spot, a ring from a glass
	s.dirt(Palette.WALLPAPER, 0.85, 0.03, 71, 0.25, func(x: float, y: float) -> float: return clampf(maxf(1.05 - Vector2(x - 1.0, (y - 0.7) * 0.7).length() * 2.2, 1.0 - Vector2(x, y - 1.0).length() * 2.6), 0.0, 1.0))
	s.dirt(Palette.WALLPAPER_DARK, 0.75, 0.014, 76, 0.3, func(x: float, y: float) -> float: return clampf(1.0 - Vector2(x - 1.0, y - 0.86).length() * 3.4, 0.0, 1.0))
	for k in 170:
		var a := k * TAU / 170
		if s.rng.randf() < 0.75:
			s.disc(0.186 + cos(a) * 0.031, 0.036 + sin(a) * 0.03, 0.0011, Palette.WALLPAPER, 0.75, 0.5)
	for q: Array in [[0.028, 0.196, 0.4], [0.214, 0.105, -0.5], [0.105, 0.236, 1.2]]:  # black thumbs, the lines of the skin in them
		for y in range(-18, 19):
			for x in range(-13, 14):
				var d := Vector2(x / 12.0, y / 17.0).rotated(q[2])
				if d.length() < 1.0 and int(d.length() * 17.0 + d.y * 3.0) % 3 != 0 and s.rng.randf() < 0.75:
					s.mix(int(q[0] * s.ppm) + x, int(q[1] * s.ppm) + y, Palette.WALLPAPER_DARK, 0.75)
	# Folded once across: the fold is rubbed white and dirty beside it
	s.line(Vector2(0, 0.1235), Vector2(0.235, 0.1215), 0.0011, Palette.TEXT_PAPER, 0.8, 0.0006, 0.5, 0.15)
	s.line(Vector2(0, 0.1252), Vector2(0.235, 0.1232), 0.0006, Palette.WALLPAPER_DARK, 0.7, 0.0006, 0.4, 0.3)
	# Somebody who no longer answers
	var gone := _scrawl(s, "ТОЛЯ 1-12", 0.036, 0.0165, 0.0115, 0.0112, Palette.FENCE_GREY, 0.0, 0.0007)
	s.line(Vector2(0.031, 0.0245), Vector2(gone + 0.004, 0.0205), 0.0009, Palette.MORTAR_DARK, 0.95, 0.0009, 0.3)
	s.line(Vector2(0.038, 0.021), Vector2(gone, 0.0265), 0.0008, Palette.MORTAR_DARK, 0.9, 0.0009, 0.3, 0.1)
	var calls: Array = GameData.load_data("phone")["PHONE"]["calls"]
	for i in calls.size():
		var y := ROW_TOP + ROW * i
		var lead: Color = [Palette.SOOT, Palette.CABLE_BLACK, Palette.SOOT, Palette.NEAR_BLACK, Palette.SOOT][i % 5]
		var slope: float = [0.004, -0.022, 0.012, -0.012, 0.008][i % 5]
		_scrawl(s, str(i + 1), 0.0235, y + 0.001, LETTER * 0.9, 0.0145, lead)
		s.disc(0.0355, y + LETTER, 0.0012, lead, 0.9, 0.3)
		var name := String(calls[i]["name"]).to_upper()
		var x := _scrawl(s, name, 0.043, y, LETTER, minf(0.0149, 0.126 / name.length()), lead, slope, 0.0012)
		_scrawl(s, calls[i]["number"], clampf(x + 0.004, 0.174 - i % 2 * 0.005, 0.182), y + 0.004, LETTER * 0.75, 0.0112, lead, slope * 0.5, 0.0009)
	s.grain(0.04)
	_torn(s, [0.004, 0.005, 0.004, 0.012], 81)
	for y in 30:  # the lower left corner is gone
		for x in range(0, 30 - y + s.rng.randi_range(0, 3)):
			s.p[(s.h - 1 - y) * s.w + x].a = 0.0
	return s

func _note() -> Sheet:  # half a page of squared exercise paper, torn off along the top
	var s := _s(NOTE, PPM, 9522)
	s.base([Palette.TEXT_PAPER, Palette.TEXT_PAPER, Palette.PAPER, Palette.TEXT_PAPER], 0.07)
	for i in 40:
		s.line(Vector2(0.003 + i * 0.0062, 0), Vector2(0.004 + i * 0.0062, 0.15), 0.0, Palette.PAPER, 0.9)
	for i in 24:
		s.line(Vector2(0, 0.004 + i * 0.0062), Vector2(0.24, 0.0045 + i * 0.0062), 0.0, Palette.PAPER, 0.9)
	s.dirt(Palette.WALLPAPER_LIGHT, 0.6, 0.03, 71, 0.52, func(x: float, y: float) -> float: return clampf(1.0 - Vector2(x - 0.95, y - 0.95).length() * 1.8, 0.0, 1.0))
	s.dirt(Palette.WALLPAPER, 0.6, 0.012, 76, 0.58, func(x: float, y: float) -> float: return clampf(1.0 - Vector2(x - 0.03, (y - 0.8) * 0.7).length() * 4.0, 0.0, 1.0))
	s.line(Vector2(0.121, 0), Vector2(0.119, 0.15), 0.0006, Palette.PAPER, 0.9, 0.0004, 0.3, 0.1)
	s.grain(0.03)
	_torn(s, [0.004, 0.017, 0.003, 0.005], 81)
	return s

func _mark() -> Sheet:  # red pencil: an arrow in the margin, a line under the name gone over twice
	var s := _s(MARK, PPM, 9523)
	s.clear_alpha()
	var ink := func(a: Vector2, b: Vector2, r: float, c: Color) -> void:
		var n := int(a.distance_to(b) * s.ppm * 2.0)
		for i in n + 1:
			var q := a.lerp(b, float(i) / n) * s.ppm + Vector2(0, sin(i * 0.05) * 0.8)
			for o in 9:
				var p := Vector2i(q + Vector2(o % 3 - 1, o / 3 - 1) * r)
				if s.rng.randf() < 0.86 and p.x >= 0 and p.y >= 0 and p.x < s.w and p.y < s.h:
					s.p[p.y * s.w + p.x] = c
	ink.call(Vector2(0.002, 0.012), Vector2(0.0165, 0.0115), 1.0, Palette.WARNING_RED)
	ink.call(Vector2(0.0105, 0.0055), Vector2(0.017, 0.0115), 1.0, Palette.WARNING_RED)
	ink.call(Vector2(0.0105, 0.0175), Vector2(0.017, 0.0115), 1.0, Palette.WARNING_RED)
	ink.call(Vector2(0.036, 0.0242), Vector2(0.158, 0.0228), 1.0, Palette.EYE_VEIN)
	ink.call(Vector2(0.156, 0.0232), Vector2(0.041, 0.0258), 1.0, Palette.WARNING_RED)
	return s

func _pin() -> Sheet:  # the head of a nail, hammered crooked
	var s := _s(PIN, 1000.0, 9524)
	s.clear_alpha()
	for y in s.h:
		for x in s.w:
			var d := Vector2(x - 11.5, (y - 11.5) * 1.1).length()
			if d < 9.5 + s.rng.randf():
				s.p[y * s.w + x] = Palette.WOOD_DARK if d > 8.0 else (Palette.WHITEWASH_DARK if x + y < 17 else (Palette.RUST if s.rng.randf() < 0.45 else Palette.FENCE_GREY))
	return s

# ---- what she says, written at open time ----

const NOTE_LINES := [0.0265, 0.0215]   # the first line of her words, and how far the lines stand apart
const YES_AT := Vector2(0.041, 0.0985)

static func note(papers: Image, line: String, yes: String) -> Image:
	var s := _s(NOTE, PPM, 9525 + absi(line.hash()) % 97)
	var blank := papers.get_region(NOTE)
	for y in s.h:
		for x in s.w:
			s.p[y * s.w + x] = blank.get_pixel(x, y)
	var words := line.replace("\"", "").to_upper().split(" ")
	var rows: Array[String] = [""]
	for w in words:
		if rows[-1] != "" and rows[-1].length() + w.length() + 1 > 19:
			rows.append("")
		rows[-1] += ("" if rows[-1] == "" else " ") + w
	for i in rows.size():
		_scrawl(s, rows[i], 0.0165 + i % 2 * 0.004, NOTE_LINES[0] + i * NOTE_LINES[1], 0.0135, 0.0112, Palette.GUARD_ARMBAND, [-0.01, 0.012, -0.006][i % 3], 0.0011)
	if yes != "":
		var parts := yes.to_upper().split(" (")
		_scrawl(s, parts[0], YES_AT.x, YES_AT.y, 0.0165, 0.0135, Palette.NEAR_BLACK, 0.0, 0.0011)
		if parts.size() > 1:
			_scrawl(s, "(" + parts[1], YES_AT.x + 0.018, YES_AT.y + 0.0225, 0.0155, 0.013, Palette.NEAR_BLACK, 0.008, 0.0011)
	var img := s.image()
	img.generate_mipmaps()
	return img
