# Painter of the search protocol the militia leaves (#683): an invented printed form, typed on a bad typewriter, filled in by hand.
# Baked by tools/bake_heat_signs.gd: "form" (the empty form with its stamp and scrawl) and "bootprint". What was really taken is
# written on it at open time by sheet(), in ballpoint strokes. Colours only from Palette; typed letters are the game's own font.
extends RefCounted

const Title := preload("res://scripts/title_stairwell_art.gd")
const Pen := preload("res://scripts/scrapyard_scale_art.gd")
const PixelFont := preload("res://scripts/pixel_font.gd")

const DIR := "res://materials/heat/"
const NAMES := ["form", "bootprint"]
const SIZE := Vector2i(440, 304)
const ROW0 := 86          # the first ruled line's top, in pixels
const ROW := 19
const ROWS := 8
const LEFT := 26

static func paint(n: String) -> Image:
	var me: RefCounted = (load("res://scripts/raid_protocol_art.gd") as GDScript).new()
	return me.call("_" + n) as Image

# ---- at open time ----

# One sheet: {"date", "rows": [text], "fine", "remark", "page"}.
static func sheet(form: Image, boot: Image, d: Dictionary, rnd_seed: int) -> Image:
	var img := form.duplicate() as Image
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = rnd_seed
	var pen := Palette.GUARD_ARMBAND.lerp(Palette.NEAR_BLACK, 0.35)
	_hand(img, d["date"], Vector2(318, 42), pen, rng)
	var rows: Array = d["rows"]
	for i in rows.size():
		_hand(img, rows[i], Vector2(LEFT + 6, ROW0 + i * ROW + 3), pen, rng)
	if rows.size() < ROWS and not rows.is_empty():  # the empty lines are struck through, so nobody adds anything
		var y0 := ROW0 + rows.size() * ROW + 8.0
		var y1 := ROW0 + ROWS * ROW - 5.0
		if rows.size() < ROWS - 1:
			Pen._pen(img, Vector2(LEFT + 4, y1), Vector2(LEFT + 210, y0), pen, 0.8, rng, false)
	_hand(img, d["fine"], Vector2(104, 247), pen, rng)
	_hand(img, d["remark"], Vector2(86, 266), pen, rng)
	if String(d["page"]) != "":
		_hand(img, d["page"], Vector2(388, 14), pen, rng)
	var print_on := boot.duplicate() as Image
	print_on.clear_mipmaps()
	print_on.convert(Image.FORMAT_RGBA8)
	var a := img.duplicate() as Image  # the paper's torn edge stays torn under the mud
	img.blend_rect(print_on, Rect2i(Vector2i.ZERO, SIZE), Vector2i.ZERO)
	for y in SIZE.y:
		for x in SIZE.x:
			if a.get_pixel(x, y).a < 0.5:
				img.set_pixel(x, y, Color(Palette.PAPER, 0.0))
	img.generate_mipmaps()
	return img

static func _hand(img: Image, text: String, at: Vector2, c: Color, rng: RandomNumberGenerator) -> void:
	Pen.hand(img, text.to_upper().replace("Ü", "U"), at, 9.0, Vector2(6.2, 11.0), c, 0.95, rng)

# ---- the empty form ----

# Typed letters: each hit sits a little off and prints unevenly; k = 2 for the heading.
static func _type(img: Image, text: String, at: Vector2i, c: Color, rng: RandomNumberGenerator, k := 1) -> void:
	var src := (load(PixelFont.DIR + ("typewriter_body.png" if k == 1 else "typewriter_heading.png")) as Texture2D).get_image()
	src.clear_mipmaps()
	src.convert(Image.FORMAT_RGBA8)
	for i in text.length():
		var n := PixelFont.ORDER.find(text[i])
		if n < 0:
			continue
		var cell := Vector2i(n % PixelFont.COLUMNS, n / PixelFont.COLUMNS) * PixelFont.CELL * k
		var o := at + Vector2i(i * PixelFont.ADVANCE * k, rng.randi_range(-1, 1) if rng.randf() < 0.3 else 0)
		var press := rng.randf_range(0.72, 0.98)
		for y in PixelFont.CELL.y * k:
			for x in PixelFont.CELL.x * k:
				if src.get_pixelv(cell + Vector2i(x, y)).a > 0.5:
					_dot(img, o + Vector2i(x, y), c, press * (0.55 if rng.randf() < 0.08 else 1.0))

static func _dot(img: Image, p: Vector2i, c: Color, a: float) -> void:
	if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
		var was := img.get_pixelv(p)
		var now := was.lerp(c, a)
		now.a = was.a
		img.set_pixelv(p, now)

func _form() -> Image:
	var s := Title.Sheet.new(SIZE.x / 100.0, SIZE.y / 100.0, 100.0, 6839)  # 100 px = one "metre" of this sheet
	s.base([Palette.PAPER, Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.35), Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.6)], 1.2)
	# Lain in a wet drawer: a brown tide mark in one corner; a glass stood on the other
	s.dirt(Palette.WALLPAPER, 0.5, 0.7, 21, 0.5, func(x: float, y: float) -> float: return clampf(1.1 - Vector2(x * 1.3, (1.0 - y) * 1.1).length() * 1.9, 0.0, 0.9))
	for i in 260:
		if s.rng.randf() < 0.7:
			var a := i / 260.0 * TAU
			s.disc(3.98 + cos(a) * 0.3, 0.42 + sin(a) * 0.29, 0.016, Palette.DOG_COAT, 0.4)
	var ink := Palette.PANEL_DARK
	for i in ROWS + 1:
		var y := (ROW0 + i * ROW - 1) / 100.0
		s.line(Vector2(0.24, y), Vector2(4.18, y + 0.01), 0.0, ink, 0.5, 0.004, 0.0, 0.06)
	for x: float in [0.24, 4.18]:
		s.line(Vector2(x, ROW0 / 100.0), Vector2(x, (ROW0 + ROWS * ROW) / 100.0), 0.0, ink, 0.5, 0.004, 0.0, 0.06)
	for q: Array in [[3.1, 0.56, 4.18], [1.0, 2.61, 2.75], [0.82, 2.80, 2.95]]:
		s.line(Vector2(q[0], q[1]), Vector2(q[2], q[1]), 0.0, ink, 0.5, 0.004, 0.0, 0.3)
	# Folded in four in somebody's pocket
	for v: Array in [[Vector2(2.19, 0.0), Vector2(2.22, 3.04)], [Vector2(0.0, 1.50), Vector2(4.4, 1.53)]]:
		s.line(v[0], v[1], 0.0, Palette.DIRT, 0.55, 0.01)
		s.line(v[0] + Vector2(0.01, 0.01), v[1] + Vector2(0.01, 0.01), 0.0, Palette.TEXT_PAPER, 0.6, 0.01)
	s.dirt(Palette.DIRT, 0.4, 0.35, 41, 0.66, func(x: float, y: float) -> float: return 0.3 + 0.75 * maxf(absf(x - 0.5), absf(y - 0.5)))
	s.grain(0.04)
	# Torn off a pad along the top, one corner gone
	var n := s.noise(0.14, 51)
	for y in s.h:
		for x in s.w:
			var d := minf(minf(x, s.w - 1 - x) * 1.6, minf(y * 0.8, (s.h - 1 - y) * 1.6))
			if d < (n[y * s.w + x] - 0.3) * 7.0 or (s.w - x) + (s.h - y) < 20 + n[y * s.w + x] * 14.0:
				s.p[y * s.w + x].a = 0.0
	var img := s.image()
	var rng := s.rng
	_type(img, "ПРОТОКОЛ", Vector2i(LEFT, 10), ink, rng, 2)
	_type(img, "обыска и изъятия", Vector2i(LEFT + 2, 43), ink, rng)
	_type(img, "№ 0683", Vector2i(200, 24), ink, rng)
	_type(img, "Data:", Vector2i(268, 41), ink, rng)
	_type(img, "Zabrano jako dowody:", Vector2i(LEFT, 66), ink, rng)
	_type(img, "Grzywna:", Vector2i(LEFT, 246), ink, rng)
	_type(img, "Uwagi:", Vector2i(LEFT, 265), ink, rng)
	_type(img, "Podpis:", Vector2i(278, 246), ink, rng)
	_stamp(img, Vector2(384, 258), rng)
	_scrawl(img, rng)
	return img

# A round office stamp, pressed crooked and half dry. "For papers": no institution, no emblem.
static func _stamp(img: Image, o: Vector2, rng: RandomNumberGenerator) -> void:
	var c := Palette.BUM_PATCH_B.lerp(Palette.GUARD_ARMBAND, 0.6)
	var dry := FastNoiseLite.new()
	dry.seed = 6839
	dry.frequency = 0.09
	for i in 1500:
		var a := i / 1500.0 * TAU
		for r: float in [36.0, 35.0, 31.0]:
			var p := o + Vector2.from_angle(a) * r
			if dry.get_noise_2dv(p) > -0.22:
				_dot(img, Vector2i(p), c, rng.randf_range(0.35, 0.7))
	var lines := [["ДЛЯ", 0.0], ["БУМАГ", 13.0]]
	var turn := -0.17
	for l: Array in lines:
		var text: String = l[0]
		for i in text.length():
			var g: Array = {"У": [[0, 0, 2.1, 3.4], [4, 0, 1.2, 6, 0.2, 6]]}.get(text[i], Pen.glyph(text[i]))
			for p: Array in g:
				for k in range(0, p.size() - 2, 2):
					var a := Vector2(-text.length() * 4.5 + i * 9.0 + p[k] / 4.0 * 6.0, float(l[1]) - 12.0 + p[k + 1] / 6.0 * 9.0).rotated(turn)
					var b := Vector2(-text.length() * 4.5 + i * 9.0 + p[k + 2] / 4.0 * 6.0, float(l[1]) - 12.0 + p[k + 3] / 6.0 * 9.0).rotated(turn)
					for j in 9:
						_dot(img, Vector2i(o + a.lerp(b, j / 8.0)), c, rng.randf_range(0.4, 0.75))

static func _scrawl(img: Image, rng: RandomNumberGenerator) -> void:
	var pen := Palette.GUARD_ARMBAND.lerp(Palette.NEAR_BLACK, 0.5)
	var pts := [Vector2(318, 281), Vector2(326, 258), Vector2(331, 284), Vector2(339, 268), Vector2(343, 280), Vector2(350, 270), Vector2(355, 279), Vector2(364, 272), Vector2(373, 278), Vector2(408, 262), Vector2(352, 289), Vector2(398, 283)]
	for i in pts.size() - 1:
		Pen._pen(img, pts[i], pts[i + 1], pen, 0.9, rng, i < 5)

# ---- the boot that stepped on it ----

func _bootprint() -> Image:  # wet mud: heel and sole with a worn tread, thin enough to read the ink through it
	var img := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(Palette.MUD, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 6840
	var wet := FastNoiseLite.new()
	wet.seed = 6840
	wet.frequency = 0.035
	var turn := Transform2D(0.42, Vector2(330, 150))
	var back := turn.affine_inverse()
	for y in SIZE.y:
		for x in SIZE.x:
			var q := back * Vector2(x + 0.5, y + 0.5)    # along the boot: -y = toe, 1 px = 0.68 mm
			var half := 0.0
			if q.y > -190.0 and q.y < 30.0:              # the sole, widest at the ball of the foot
				half = 74.0 * sqrt(maxf(0.0, 1.0 - pow((q.y + 90.0) / 122.0, 2.0) * 0.62)) * (0.86 if q.y > -20.0 else 1.0)
				if q.y < -150.0:
					half *= sqrt(maxf(0.0, 1.0 - pow((q.y + 150.0) / 40.0, 2.0)))
			elif q.y > 62.0 and q.y < 150.0:             # the heel
				half = 58.0 * sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, q.y - 100.0) / 52.0, 2.0)))
			if absf(q.x) > half:
				if half > 0.0 and absf(q.x) < half + 14.0 and rng.randf() < 0.02:
					img.set_pixel(x, y, Color(Palette.MUD, 0.7))
				continue
			var tread := fposmod(q.y + absf(q.x) * 0.45, 26.0) < 12.0 or absf(q.x) > half - 7.0
			var v := wet.get_noise_2d(x, y) + rng.randf_range(-0.16, 0.16)
			if tread and v > -0.18:
				img.set_pixel(x, y, Color(Palette.DIRT if v < 0.12 else Palette.CINDER, 0.34 if v < 0.12 else 0.46))
			elif not tread and v > 0.42:
				img.set_pixel(x, y, Color(Palette.DIRT, 0.25))
	return img
